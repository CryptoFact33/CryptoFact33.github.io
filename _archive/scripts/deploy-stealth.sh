#!/usr/bin/env bash
set -euo pipefail

# ═══════════════════════════════════════════════════════════════════════
#  deploy-stealth.sh — Ghost deployment wrapper for ENDPOOR
#
#  Reads an encrypted .env (SOPS or GPG), runs a Foundry dry-run,
#  and outputs tx hashes without leaking secrets.
#
#  Usage:
#    ./scripts/deploy-stealth.sh [--live] [--chain <chain_id>]
#
#  Without --live, runs in simulation mode (default, safe).
#  With --live, broadcasts real transactions.
#  --chain overrides RPC_URL with a known public RPC for that chain.
# ═══════════════════════════════════════════════════════════════════════

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
CONTRACTS_DIR="$ROOT_DIR/contracts"
ENV_ENC="$ROOT_DIR/.env.enc"
ENV_DEC=""
LIVE_MODE=false
TARGET_CHAIN=""

cleanup() {
    if [[ -n "$ENV_DEC" && -f "$ENV_DEC" ]]; then
        rm -f "$ENV_DEC"
    fi
}
trap cleanup EXIT

# ── Known public RPCs (bash 3.2 compatible) ────────────────────────
get_rpc() {
    case "$1" in
        1)     echo "https://eth.llamarpc.com" ;;
        42161) echo "https://arb1.arbitrum.io/rpc" ;;
        8453)  echo "https://mainnet.base.org" ;;
        10)    echo "https://mainnet.optimism.io" ;;
        137)   echo "https://polygon-rpc.com" ;;
        56)    echo "https://bsc-dataseed.bnbchain.org" ;;
        43114) echo "https://api.avax.network/ext/bc/C/rpc" ;;
        *)     echo "" ;;
    esac
}

get_chain_name() {
    case "$1" in
        1)     echo "Ethereum" ;;
        42161) echo "Arbitrum" ;;
        8453)  echo "Base" ;;
        10)    echo "Optimism" ;;
        137)   echo "Polygon" ;;
        56)    echo "BNB Chain" ;;
        43114) echo "Avalanche" ;;
        *)     echo "Chain $1" ;;
    esac
}

# ── Parse args ──────────────────────────────────────────────────────
while [[ $# -gt 0 ]]; do
    case "$1" in
        --live) LIVE_MODE=true; shift ;;
        --chain)
            TARGET_CHAIN="$2"
            if [[ -z "$(get_rpc "$TARGET_CHAIN")" ]]; then
                echo "[!] Unknown chain ID: $TARGET_CHAIN"
                echo "    Supported: 1 42161 8453 10 137 56 43114"
                exit 1
            fi
            shift 2 ;;
        *) echo "Unknown arg: $1"; exit 1 ;;
    esac
done

# ── Step 1: Decrypt .env ─────────────────────────────────────────────
if [[ -f "$ENV_ENC" ]]; then
    ENV_DEC=$(mktemp "${TMPDIR:-/tmp}/endpoor-env.XXXXXX")
    chmod 600 "$ENV_DEC"

    if command -v sops &>/dev/null; then
        echo "[*] Decrypting .env.enc with SOPS..."
        sops -d "$ENV_ENC" > "$ENV_DEC"
    elif command -v gpg &>/dev/null; then
        echo "[*] Decrypting .env.enc with GPG..."
        gpg --quiet --batch --decrypt "$ENV_ENC" > "$ENV_DEC"
    else
        echo "[!] Neither sops nor gpg found. Install one to decrypt .env.enc"
        exit 1
    fi

    set -a
    # shellcheck disable=SC1090
    source "$ENV_DEC"
    set +a
    echo "[+] Environment loaded ($(wc -l < "$ENV_DEC" | tr -d ' ') vars)"
elif [[ -f "$ROOT_DIR/.env" ]]; then
    echo "[*] Using plaintext .env (encrypt with: sops -e .env > .env.enc)"
    set -a
    # shellcheck disable=SC1091
    source "$ROOT_DIR/.env"
    set +a
else
    echo "[!] No .env.enc or .env found at project root"
    exit 1
fi

# Override RPC_URL if --chain was specified
if [[ -n "$TARGET_CHAIN" ]]; then
    RPC_URL="$(get_rpc "$TARGET_CHAIN")"
    echo "[*] Using $(get_chain_name "$TARGET_CHAIN") RPC: $RPC_URL"
fi

# ── Step 2: Validate required vars ───────────────────────────────────
: "${RPC_URL:?RPC_URL is required}"
: "${PRIVATE_KEY:?PRIVATE_KEY is required}"
: "${POOL_TOKEN:?POOL_TOKEN is required}"
: "${COLD_ADDRESS:?COLD_ADDRESS is required}"

# Validate addresses are not zero
if [[ "$POOL_TOKEN" == "0x0000000000000000000000000000000000000000" ]]; then
    echo "[!] POOL_TOKEN is the zero address - set it to your ERC-20 token (e.g. USDC)"
    exit 1
fi
if [[ "$COLD_ADDRESS" == "0x0000000000000000000000000000000000000000" ]]; then
    echo "[!] COLD_ADDRESS is the zero address - set it to your cold wallet"
    exit 1
fi

# ── Step 2b: Chain-ID safety check ───────────────────────────────────
if command -v cast &>/dev/null; then
    CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || echo "unknown")
    CHAIN_LABEL="$(get_chain_name "$CHAIN_ID")"
    echo "[*] Target: $CHAIN_LABEL (chain $CHAIN_ID)"
    if $LIVE_MODE && [[ "$CHAIN_ID" == "1" ]]; then
        echo "[!] Target is ETHEREUM MAINNET (chain 1)."
        read -rp "    Type 'MAINNET' to confirm: " confirm
        [[ "$confirm" == "MAINNET" ]] || { echo "Aborted."; exit 1; }
    fi
else
    echo "[*] cast not found - skipping chain-ID check"
fi

# ── Step 2c: Production safety guards ────────────────────────────────
if $LIVE_MODE; then
    if [[ "${USE_MOCK_VERIFIER:-false}" == "true" ]]; then
        echo "[!] REFUSING: USE_MOCK_VERIFIER=true on --live deploy"
        exit 1
    fi
    if [[ "${USE_MOCK_HASHER:-false}" == "true" ]]; then
        echo "[!] REFUSING: USE_MOCK_HASHER=true on --live deploy"
        exit 1
    fi
    if [[ -z "${HASHER_ADDRESS:-}" ]]; then
        echo "[*] No HASHER_ADDRESS set - Deploy.s.sol will deploy PoseidonHasherAdapter inline."
    fi
    if [[ -z "${DEST_COUNTERPARTY:-}" ]]; then
        echo "[*] WARNING: No DEST_COUNTERPARTY set - bridge relay will not be configured."
        echo "    You can set it later with: cast send <bridge> 'setChainCounterparty(uint16,address)' ..."
    fi
fi

echo ""
echo "==================================================================="
echo "  ENDPOOR Deployment - $(date -u '+%Y-%m-%d %H:%M UTC')"
echo "  Mode: $(if $LIVE_MODE; then echo 'LIVE BROADCAST'; else echo 'SIMULATION (dry-run)'; fi)"
echo "  RPC:  ${RPC_URL%%/*}//***"
echo "  Pool Token:  $POOL_TOKEN"
echo "  Cold Addr:   $COLD_ADDRESS"
echo "  Hasher:      ${HASHER_ADDRESS:-NOT SET}"
echo "  Counterparty:${DEST_COUNTERPARTY:- NOT SET}"
echo "==================================================================="
echo ""

# ── Step 3: Build ────────────────────────────────────────────────────
echo "[*] Compiling contracts..."
cd "$CONTRACTS_DIR"
forge build --force --silent

# ── Step 4: Deploy (simulate or broadcast) ───────────────────────────
FORGE_ARGS=(
    script script/Deploy.s.sol:Deploy
    --rpc-url "$RPC_URL"
    -vvv
)

if $LIVE_MODE; then
    FORGE_ARGS+=(--broadcast --private-key "$PRIVATE_KEY")
    echo "[*] Broadcasting transactions..."
else
    echo "[*] Running simulation (no on-chain state changes)..."
fi

OUTPUT=$(forge "${FORGE_ARGS[@]}" 2>&1) || {
    echo "[!] Deployment failed:"
    echo "$OUTPUT" | tail -30

    # ── Telegram alert on failure ────────────────────────────────
    if command -v python3 &>/dev/null && [[ -n "${TELEGRAM_BOT_TOKEN:-}" ]] && [[ -n "${TELEGRAM_CHAT_ID:-}" ]]; then
        python3 "$SCRIPT_DIR/tele-alert.py" "DeployFailed" \
            "mode=$(if $LIVE_MODE; then echo live; else echo simulation; fi)" \
            "chain=${CHAIN_ID:-unknown}" \
            "cold=$COLD_ADDRESS" || true
    fi
    exit 1
}

# ── Step 5: Extract and display results ──────────────────────────────
echo ""
echo "==================================================================="
echo "  Deployment Output"
echo "==================================================================="

echo "$OUTPUT" | grep -E '(EndpoorAccount|EndpoorRelayer|Groth16Verifier|MockGroth16|PoseidonHasher|LiquidityFragmenter|AtomicBridgeRelay|ZKLiquidityPool|ColdSettler|InboundLiquidityHandler|Authorization|Cold address|Bridge counter|WARNING)' || true

# ── Step 5b: Save deployed addresses ─────────────────────────────────
if $LIVE_MODE; then
    ADDR_FILE="$ROOT_DIR/deployed-addresses-${CHAIN_ID:-unknown}-$(date +%Y%m%d-%H%M%S).env"
    {
        echo "# ENDPOOR Deployed Addresses - $(date -u '+%Y-%m-%d %H:%M UTC')"
        echo "# Chain: ${CHAIN_LABEL:-$CHAIN_ID}"
        echo "CHAIN_ID=${CHAIN_ID:-unknown}"
        echo ""
        echo "$OUTPUT" | grep -oE '(EndpoorAccount|EndpoorRelayer|Groth16Verifier|MockGroth16Verifier|PoseidonHasher|MockPoseidonHasher|LiquidityFragmenter|AtomicBridgeRelay|ZKLiquidityPool|ColdSettler|InboundLiquidityHandler)[^:]*: 0x[0-9a-fA-F]{40}' | while IFS=': ' read -r name addr; do
            clean_name=$(echo "$name" | tr -d ' ')
            echo "${clean_name}=${addr}"
        done
    } > "$ADDR_FILE" 2>/dev/null || true
    echo ""
    echo "[+] Addresses saved to: $ADDR_FILE"
fi

if $LIVE_MODE; then
    echo ""
    echo "[+] Broadcast complete. Check explorer for confirmation."
    echo "$OUTPUT" | grep -i "tx hash" || true
else
    echo ""
    echo "[+] Simulation passed. Re-run with --live to broadcast."
fi

# ── Step 6: Telegram notification ────────────────────────────────────
if command -v python3 &>/dev/null && [[ -n "${TELEGRAM_BOT_TOKEN:-}" ]] && [[ -n "${TELEGRAM_CHAT_ID:-}" ]]; then
    python3 "$SCRIPT_DIR/tele-alert.py" "DeployComplete" \
        "mode=$(if $LIVE_MODE; then echo live; else echo simulation; fi)" \
        "chain=${CHAIN_ID:-unknown}" \
        "cold=$COLD_ADDRESS" || true
fi

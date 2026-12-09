#!/usr/bin/env bash
set -euo pipefail

# ═══════════════════════════════════════════════════════════════════════
#  generate-poseidon.sh — Install the production Poseidon T3 hasher
#
#  Installs poseidon-solidity via Foundry and creates the adapter
#  contract that implements IPoseidonHasher using the optimized
#  PoseidonT3 library.
#
#  Usage:
#    ./scripts/generate-poseidon.sh
# ═══════════════════════════════════════════════════════════════════════

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONTRACTS_DIR="$(dirname "$SCRIPT_DIR")/contracts"

cd "$CONTRACTS_DIR"

# ── Step 1: Install poseidon-solidity ────────────────────────────────
if [[ ! -d "lib/poseidon-solidity" ]]; then
    echo "[*] Installing poseidon-solidity..."
    forge install vimwitch/poseidon-solidity
else
    echo "[+] poseidon-solidity already installed"
fi

# ── Step 2: Add remapping if not present ─────────────────────────────
REMAP="poseidon-solidity/=lib/poseidon-solidity/contracts/"
if ! grep -qF "$REMAP" remappings.txt 2>/dev/null; then
    echo "$REMAP" >> remappings.txt
    echo "[+] Added remapping: $REMAP"
fi

# ── Step 3: Generate adapter contract ────────────────────────────────
ADAPTER_PATH="src/lib/PoseidonHasherAdapter.sol"
if [[ ! -f "$ADAPTER_PATH" ]]; then
    echo "[*] Generating PoseidonHasherAdapter.sol..."
    mkdir -p "$(dirname "$ADAPTER_PATH")"
    cat > "$ADAPTER_PATH" << 'SOLEOF'
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {IPoseidonHasher} from "../interfaces/IPoseidonHasher.sol";
import {PoseidonT3} from "poseidon-solidity/PoseidonT3.sol";

/// @title PoseidonHasherAdapter — Production Poseidon T3 wrapper
/// @dev Wraps the gas-optimized PoseidonT3 library as an IPoseidonHasher.
///      Deploy this contract and pass its address to ZKLiquidityPool.
contract PoseidonHasherAdapter is IPoseidonHasher {
    function poseidon(uint256[2] memory inputs) external pure returns (uint256) {
        return PoseidonT3.hash(inputs);
    }
}
SOLEOF
    echo "[+] Created $ADAPTER_PATH"
else
    echo "[+] $ADAPTER_PATH already exists"
fi

echo ""
echo "Done. Update Deploy.s.sol to deploy PoseidonHasherAdapter"
echo "instead of MockPoseidonHasher for mainnet."
echo ""
echo "  import {PoseidonHasherAdapter} from \"../src/lib/PoseidonHasherAdapter.sol\";"
echo "  hasherAddr = address(new PoseidonHasherAdapter());"

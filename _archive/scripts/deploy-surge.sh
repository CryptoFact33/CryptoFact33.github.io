#!/usr/bin/env bash
set -euo pipefail

# ═══════════════════════════════════════════════════════════════════════
#  deploy-surge.sh — Deploy ENDPOOR Mini App to surge.sh (free, HTTPS)
#
#  Usage:
#    ./scripts/deploy-surge.sh [subdomain]
#
#  Default subdomain: endpoor-app
#  Result: https://<subdomain>.surge.sh
# ═══════════════════════════════════════════════════════════════════════

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
DIST_DIR="$ROOT_DIR/dist"
SUBDOMAIN="${1:-endpoor-app}"
DOMAIN="${SUBDOMAIN}.surge.sh"

if [[ ! -d "$DIST_DIR" || ! -f "$DIST_DIR/index.html" ]]; then
    echo "[*] Building first..."
    cd "$ROOT_DIR"
    npm run build
fi

# SPA fallback: copy index.html to 200.html so surge serves it for all routes
cp "$DIST_DIR/index.html" "$DIST_DIR/200.html"

echo ""
echo "═══════════════════════════════════════════════════════════"
echo "  Deploying ENDPOOR Mini App"
echo "  Domain: https://$DOMAIN"
echo "═══════════════════════════════════════════════════════════"
echo ""

cd "$DIST_DIR"
npx surge . "$DOMAIN"

echo ""
echo "[+] Deployed to: https://$DOMAIN"
echo ""
echo "Next steps:"
echo "  1. Set MINIAPP_URL=https://$DOMAIN in .env"
echo "  2. Run: python3 bot/main.py"
echo "  3. Open your bot in Telegram and send /start"

#!/usr/bin/env python3
"""
tele-alert.py — Lightweight Telegram notification hook for ENDPOOR events.

Uses only stdlib (urllib) — no external dependencies.

Environment variables:
    TELEGRAM_BOT_TOKEN  — BotFather token (required)
    TELEGRAM_CHAT_ID    — Target chat/group ID (required)

Usage:
    # As a module
    from scripts.tele_alert import send_alert
    send_alert("FundsDrained", {"pool": "0x...", "amount": "1000"})

    # CLI
    python3 scripts/tele-alert.py "FundsDrained" "pool=0xABC amount=1000"
"""

import json
import os
import sys
import urllib.request
import urllib.error
from datetime import datetime, timezone


def _get_env(name: str) -> str:
    val = os.environ.get(name, "").strip()
    if not val:
        raise RuntimeError(f"{name} environment variable is not set")
    return val


def send_alert(
    event: str,
    details: dict[str, str] | None = None,
    *,
    bot_token: str | None = None,
    chat_id: str | None = None,
) -> bool:
    """Send a formatted alert to Telegram. Returns True on success."""
    token = bot_token or _get_env("TELEGRAM_BOT_TOKEN")
    cid = chat_id or _get_env("TELEGRAM_CHAT_ID")

    ts = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")
    lines = [
        f"⚠️ <b>ENDPOOR Alert</b>",
        f"<b>Event:</b> <code>{event}</code>",
        f"<b>Time:</b> {ts}",
    ]
    if details:
        for k, v in details.items():
            lines.append(f"<b>{k}:</b> <code>{v}</code>")

    text = "\n".join(lines)

    payload = json.dumps({
        "chat_id": cid,
        "text": text,
        "parse_mode": "HTML",
        "disable_web_page_preview": True,
    }).encode("utf-8")

    url = f"https://api.telegram.org/bot{token}/sendMessage"
    req = urllib.request.Request(
        url,
        data=payload,
        headers={"Content-Type": "application/json"},
        method="POST",
    )

    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            result = json.loads(resp.read().decode("utf-8"))
            return result.get("ok", False)
    except urllib.error.HTTPError as e:
        body = e.read().decode("utf-8", errors="replace")
        print(f"[tele-alert] HTTP {e.code}: {body}", file=sys.stderr)
        return False
    except urllib.error.URLError as e:
        print(f"[tele-alert] Network error: {e.reason}", file=sys.stderr)
        return False


def _cli():
    if len(sys.argv) < 2:
        print("Usage: tele-alert.py <event_name> [key=value ...]")
        sys.exit(1)

    event = sys.argv[1]
    details = {}
    for arg in sys.argv[2:]:
        if "=" in arg:
            k, v = arg.split("=", 1)
            details[k] = v

    ok = send_alert(event, details or None)
    if ok:
        print(f"[tele-alert] Sent: {event}")
    else:
        print(f"[tele-alert] Failed to send: {event}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    _cli()

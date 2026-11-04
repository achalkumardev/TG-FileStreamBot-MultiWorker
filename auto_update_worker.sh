#!/bin/bash
set -e

DIR="/home/achal/TG-FileStreamBot"
WORKER_DIR="$DIR/cloudflare-worker"

# Load Cloudflare credentials from environment or gitignored env file
if [ -f "$DIR/fsb.env" ]; then
    export $(grep -E '^CLOUDFLARE_API_TOKEN|^CLOUDFLARE_ACCOUNT_ID' "$DIR/fsb.env" | xargs)
fi

CF_TOKEN="${CLOUDFLARE_API_TOKEN:-}"
CF_ACCOUNT="${CLOUDFLARE_ACCOUNT_ID:-}"
LAST_URL=""

while true; do
    if [ -f "$DIR/cloudflared.log" ]; then
        URL=$(grep -o 'https://[-a-z0-9]*\.trycloudflare\.com' "$DIR/cloudflared.log" | tail -n 1 || true)
        if [ -n "$URL" ] && [ "$URL" != "$LAST_URL" ]; then
            echo "[$(date)] New tunnel URL detected: $URL"
            sed -i "s|\"ORIGIN_URL\": \".*\"|\"ORIGIN_URL\": \"$URL\"|" "$WORKER_DIR/wrangler.jsonc"
            cd "$WORKER_DIR"
            CLOUDFLARE_API_TOKEN="$CF_TOKEN" CLOUDFLARE_ACCOUNT_ID="$CF_ACCOUNT" npx -y wrangler deploy >/dev/null 2>&1 || true
            LAST_URL="$URL"
            echo "[$(date)] Cloudflare Worker successfully synced to $URL"
        fi
    fi
    sleep 15
done

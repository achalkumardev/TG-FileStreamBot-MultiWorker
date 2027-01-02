#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

ENV_FILE="$ROOT_DIR/fsb.env"
LOG_DIR="$ROOT_DIR/logs"
FSB_BIN="$ROOT_DIR/fsb"
FSB_PID_FILE="$LOG_DIR/fsb.pid"
FSB_OUT_LOG="$LOG_DIR/fsb.stdout.log"
CF_PID_FILE="$LOG_DIR/cloudflared.pid"
CF_LOG="$ROOT_DIR/cloudflared.log"
LAST_URL_FILE="$LOG_DIR/last_tunnel_url.txt"
LOCK_FILE="$LOG_DIR/start.lock"

mkdir -p "$LOG_DIR"

# Prevent concurrent executions on overlapping start hooks
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  echo "[start.sh] Another start.sh instance is already running; skipping."
  exit 0
fi

get_env_val() {
  local key="$1"
  local file_val=""
  if [ -f "$ENV_FILE" ]; then
    file_val="$(grep -m1 -E "^${key}=" "$ENV_FILE" | cut -d= -f2- | tr -d '\r' || true)"
  fi
  printf '%s' "$file_val"
}

if [ ! -f "$ENV_FILE" ]; then
  echo "[start.sh] ERROR: $ENV_FILE not found. Create gitignored fsb.env before starting the engine." >&2
  exit 1
fi

PORT="$(get_env_val PORT)"
PORT="${PORT:-8080}"
CF_TOKEN="${CLOUDFLARE_API_TOKEN:-$(get_env_val CLOUDFLARE_API_TOKEN)}"
CF_ACCOUNT="${CLOUDFLARE_ACCOUNT_ID:-$(get_env_val CLOUDFLARE_ACCOUNT_ID)}"
KV_NAMESPACE="${CLOUDFLARE_KV_NAMESPACE:-$(get_env_val CLOUDFLARE_KV_NAMESPACE)}"
KV_NAMESPACE="${KV_NAMESPACE:-3792d7403876417f95c620111e6d6ce6}"
STREAM_WORKER="${CLOUDFLARE_STREAM_WORKER:-$(get_env_val CLOUDFLARE_STREAM_WORKER)}"
STREAM_WORKER="${STREAM_WORKER:-stream}"
PUBLIC_HEALTH_URL="${CLOUDFLARE_STREAM_HEALTH_URL:-https://${STREAM_WORKER}.stream-bot.workers.dev/health}"
NOTIFY_URL="${CLOUDFLARE_NOTIFY_URL:-https://tg-stream-edge.stream-bot.workers.dev/api/engine-online}"
CF_FRESH_START=0
TUNNEL_URL=""
CF_SYNCED=0

# 1. Ensure cloudflared is installed (outside repo)
ensure_cloudflared() {
  if command -v cloudflared >/dev/null 2>&1; then
    return 0
  fi
  echo "[start.sh] Installing cloudflared..."
  local tmp_bin="/tmp/cloudflared.$$"
  curl -fsSL "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64" -o "$tmp_bin"
  chmod +x "$tmp_bin"
  if command -v sudo >/dev/null 2>&1 && sudo -n true >/dev/null 2>&1; then
    sudo mv "$tmp_bin" /usr/local/bin/cloudflared
  else
    mkdir -p "$HOME/.local/bin"
    mv "$tmp_bin" "$HOME/.local/bin/cloudflared"
    export PATH="$HOME/.local/bin:$PATH"
  fi
}

# 2. Ensure reusable ./fsb binary exists
ensure_fsb_binary() {
  if [ -x "$FSB_BIN" ]; then
    return 0
  fi
  echo "[start.sh] Building ./fsb binary..."
  CGO_ENABLED=0 go build -ldflags="-w -s" -o "$FSB_BIN" "$ROOT_DIR/cmd/fsb"
}

is_pid_running() {
  local pid_file="$1"
  local pattern="$2"
  [ -f "$pid_file" ] || return 1
  local pid
  pid="$(cat "$pid_file" 2>/dev/null || true)"
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  kill -0 "$pid" 2>/dev/null || return 1
  tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -qE "$pattern"
}

wait_for_local_health() {
  local tries=60
  for _ in $(seq 1 "$tries"); do
    if curl -fsS --max-time 2 "http://127.0.0.1:${PORT}/health" >/dev/null 2>&1; then
      return 0
    fi
    sleep 1
  done
  return 1
}

# 3. Launch ./fsb run idempotently (non-blocking so cloudflared can start in parallel)
launch_fsb() {
  if is_pid_running "$FSB_PID_FILE" "(^|[[:space:]/])fsb[[:space:]]+run"; then
    echo "[start.sh] fsb already running (PID $(cat "$FSB_PID_FILE"))."
  elif curl -fsS --max-time 2 "http://127.0.0.1:${PORT}/health" >/dev/null 2>&1; then
    echo "[start.sh] Healthy service already listening on port ${PORT}; leaving it running."
  else
    echo "[start.sh] Starting ./fsb run on port ${PORT}..."
    setsid "$FSB_BIN" run </dev/null >>"$FSB_OUT_LOG" 2>&1 9>&- &
    local pid=$!
    echo "$pid" > "$FSB_PID_FILE"
    echo "[start.sh] Started fsb (PID $pid)."
  fi
}

ensure_local_health() {
  if ! wait_for_local_health; then
    echo "[start.sh] ERROR: fsb did not become healthy on http://127.0.0.1:${PORT}/health" >&2
    tail -n 30 "$FSB_OUT_LOG" >&2 || true
    exit 1
  fi
  echo "[start.sh] Local engine healthy: $(curl -fsS --max-time 3 "http://127.0.0.1:${PORT}/health")"
}

# 4. Start/stop cloudflared Quick Tunnel idempotently
stop_cloudflared() {
  if is_pid_running "$CF_PID_FILE" "cloudflared.*tunnel.*127\.0\.0\.1:${PORT}"; then
    local pid
    pid="$(cat "$CF_PID_FILE" 2>/dev/null || true)"
    echo "[start.sh] Stopping cloudflared (PID $pid)..."
    kill "$pid" 2>/dev/null || true
    for _ in $(seq 1 10); do
      if ! kill -0 "$pid" 2>/dev/null; then
        break
      fi
      sleep 0.5
    done
    if kill -0 "$pid" 2>/dev/null; then
      kill -9 "$pid" 2>/dev/null || true
    fi
  fi
  rm -f "$CF_PID_FILE" "$CF_LOG"
}

launch_cloudflared() {
  local cf_bin
  cf_bin="$(command -v cloudflared)"
  if is_pid_running "$CF_PID_FILE" "cloudflared.*tunnel.*127\.0\.0\.1:${PORT}"; then
    CF_FRESH_START=0
    echo "[start.sh] cloudflared already running (PID $(cat "$CF_PID_FILE"))."
    return 0
  fi

  CF_FRESH_START=1
  rm -f "$CF_LOG"
  echo "[start.sh] Starting cloudflared Quick Tunnel -> http://127.0.0.1:${PORT}..."
  setsid "$cf_bin" tunnel --no-autoupdate --url "http://127.0.0.1:${PORT}" --logfile "$CF_LOG" </dev/null >/dev/null 2>&1 9>&- &
  local pid=$!
  echo "$pid" > "$CF_PID_FILE"
  echo "[start.sh] Started cloudflared (PID $pid)."
}

wait_for_tunnel_ready() {
  TUNNEL_URL=""
  local url=""
  local registered=0
  for _ in $(seq 1 45); do
    if ! is_pid_running "$CF_PID_FILE" "cloudflared.*tunnel.*127\.0\.0\.1:${PORT}"; then
      echo "[start.sh] ERROR: cloudflared exited early before registering a tunnel connection." >&2
      if [ -f "$CF_LOG" ]; then
        tail -n 30 "$CF_LOG" >&2 || true
      fi
      return 1
    fi
    if [ -f "$CF_LOG" ]; then
      url="$(grep -oE 'https://[-a-z0-9]+\.trycloudflare\.com' "$CF_LOG" | tail -n 1 || true)"
      if grep -q "Registered tunnel connection" "$CF_LOG" 2>/dev/null; then
        registered=1
      fi
      if [ -n "$url" ] && [ "$registered" -eq 1 ]; then
        TUNNEL_URL="$url"
        return 0
      fi
    fi
    sleep 1
  done
  echo "[start.sh] ERROR: Timed out waiting for trycloudflare.com URL and 'Registered tunnel connection' in $CF_LOG" >&2
  if [ -f "$CF_LOG" ]; then
    tail -n 30 "$CF_LOG" >&2 || true
  fi
  return 1
}

wait_for_tunnel_reachable() {
  local url="$1"
  local deadline=$((SECONDS + 120))
  while [ "$SECONDS" -lt "$deadline" ]; do
    if ! is_pid_running "$CF_PID_FILE" "cloudflared.*tunnel.*127\.0\.0\.1:${PORT}"; then
      echo "[start.sh] ERROR: cloudflared exited while probing ${url}/health" >&2
      return 1
    fi
    if curl -fsS --max-time 6 "${url}/health" >/dev/null 2>&1; then
      return 0
    fi
    sleep 4
  done
  return 1
}

wait_for_public_health() {
  local deadline=$((SECONDS + 120))
  local body=""
  while [ "$SECONDS" -lt "$deadline" ]; do
    if ! is_pid_running "$CF_PID_FILE" "cloudflared.*tunnel.*127\.0\.0\.1:${PORT}"; then
      echo "[start.sh] ERROR: cloudflared exited while verifying ${PUBLIC_HEALTH_URL}" >&2
      return 1
    fi
    body="$(curl -fsS --max-time 6 -H "X-FSB-Probe: 1" "$PUBLIC_HEALTH_URL" 2>/dev/null || true)"
    if printf '%s' "$body" | grep -q '"healthy"'; then
      echo "[start.sh] Public health verified: ${body}"
      return 0
    fi
    sleep 4
  done
  return 1
}

notify_edge_online() {
  local bot_token
  bot_token="$(get_env_val BOT_TOKEN)"
  if [ -z "$bot_token" ] || ! command -v sha256sum >/dev/null 2>&1; then
    return 0
  fi
  local sig
  sig="$(printf 'fsb-online:%s' "$bot_token" | sha256sum | awk '{print $1}')"
  curl -fsS --max-time 8 -X POST -H "X-FSB-Notify-Sig: ${sig}" "$NOTIFY_URL" >/dev/null 2>&1 || true
  echo "[start.sh] Sent engine-online notification signal."
}

# 5. Sync KV tunnel:url and stream worker ORIGIN_URL binding (NO worker JS overwrite)
sync_cloudflare() {
  local url="$1"
  CF_SYNCED=0
  if [ -z "$CF_TOKEN" ] || [ -z "$CF_ACCOUNT" ]; then
    echo "[start.sh] WARN: CLOUDFLARE_API_TOKEN or CLOUDFLARE_ACCOUNT_ID not set; skipping Cloudflare sync." >&2
    return 0
  fi

  # Sync KV tunnel:url only if different
  local kv_endpoint="https://api.cloudflare.com/client/v4/accounts/${CF_ACCOUNT}/storage/kv/namespaces/${KV_NAMESPACE}/values/tunnel:url"
  local current_kv
  current_kv="$(curl -fsS --max-time 10 -H "Authorization: Bearer ${CF_TOKEN}" "$kv_endpoint" 2>/dev/null || true)"
  if [ "$current_kv" != "$url" ]; then
    echo "[start.sh] Updating Cloudflare KV tunnel:url -> ${url}"
    curl -fsS --max-time 15 -X PUT "$kv_endpoint" \
      -H "Authorization: Bearer ${CF_TOKEN}" \
      --data "$url" >/dev/null
  else
    echo "[start.sh] Cloudflare KV tunnel:url already synced (${url})."
  fi

  # Sync stream worker ORIGIN_URL binding via settings PATCH (preserves all other bindings & NEVER alters JS code)
  local settings_endpoint="https://api.cloudflare.com/client/v4/accounts/${CF_ACCOUNT}/workers/scripts/${STREAM_WORKER}/settings"
  local current_settings
  current_settings="$(curl -fsS --max-time 15 -H "Authorization: Bearer ${CF_TOKEN}" "$settings_endpoint")"
  local current_origin
  current_origin="$(printf '%s' "$current_settings" | jq -r '.result.bindings[]? | select(.name=="ORIGIN_URL") | .text // empty')"

  if [ "$current_origin" != "$url" ]; then
    local patch_json
    patch_json="$(printf '%s' "$current_settings" | jq -c --arg url "$url" '
      {
        bindings: (
          ((.result.bindings // []) | map(select(.name != "ORIGIN_URL")))
          + [{type: "plain_text", name: "ORIGIN_URL", text: $url}]
        )
      }
    ')"
    echo "[start.sh] Patching ${STREAM_WORKER} worker ORIGIN_URL binding -> ${url}"
    local patch_resp
    patch_resp="$(curl -fsS --max-time 15 -X PATCH "$settings_endpoint" \
      -H "Authorization: Bearer ${CF_TOKEN}" \
      -F "settings=${patch_json};type=application/json")"
    if ! printf '%s' "$patch_resp" | jq -e '.success == true' >/dev/null; then
      echo "[start.sh] ERROR: Failed to patch ${STREAM_WORKER} settings: ${patch_resp}" >&2
      exit 1
    fi
  else
    echo "[start.sh] Worker ${STREAM_WORKER} ORIGIN_URL already synced (${url})."
  fi

  printf '%s\n' "$url" > "$LAST_URL_FILE"
  CF_SYNCED=1
}

ensure_cloudflared
ensure_fsb_binary

# Launch fsb and cloudflared in parallel before blocking on local health
launch_fsb
launch_cloudflared
ensure_local_health

MAX_TUNNEL_ATTEMPTS=3
tunnel_verified=0

for attempt in $(seq 1 "$MAX_TUNNEL_ATTEMPTS"); do
  if [ "$attempt" -gt 1 ]; then
    echo "[start.sh] WARN: Restarting cloudflared for a fresh Quick Tunnel (attempt ${attempt}/${MAX_TUNNEL_ATTEMPTS})..." >&2
    stop_cloudflared
    launch_cloudflared
  fi

  if ! wait_for_tunnel_ready; then
    continue
  fi
  echo "[start.sh] Tunnel registered: ${TUNNEL_URL}"

  # Sync immediately once registered so edge never stays stuck on a previous dead tunnel URL
  sync_cloudflare "$TUNNEL_URL"

  if [ "$CF_FRESH_START" -eq 1 ]; then
    echo "[start.sh] Fresh tunnel start; waiting 4s before health probe to avoid negative DNS caching..."
    sleep 4
  fi

  if [ "$CF_SYNCED" -eq 1 ]; then
    if wait_for_public_health; then
      notify_edge_online
      tunnel_verified=1
      break
    fi
    echo "[start.sh] WARN: Public health check failed for ${PUBLIC_HEALTH_URL} (attempt ${attempt}/${MAX_TUNNEL_ATTEMPTS})." >&2
  else
    echo "[start.sh] Cloudflare sync skipped; verifying tunnel URL directly..."
    if wait_for_tunnel_reachable "$TUNNEL_URL"; then
      echo "[start.sh] Tunnel URL reachable: ${TUNNEL_URL}/health"
      tunnel_verified=1
      break
    fi
    echo "[start.sh] WARN: Tunnel URL not reachable: ${TUNNEL_URL}/health (attempt ${attempt}/${MAX_TUNNEL_ATTEMPTS})." >&2
  fi
done

if [ "$tunnel_verified" -ne 1 ]; then
  echo "[start.sh] ERROR: Failed to establish and verify a healthy tunnel after ${MAX_TUNNEL_ATTEMPTS} attempts." >&2
  exit 1
fi

echo "[start.sh] Done."

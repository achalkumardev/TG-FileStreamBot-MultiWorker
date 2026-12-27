#!/usr/bin/env bash
set -u

echo "Container started"
trap "exit 0" 15

# Preserve standard Codespaces init hooks (SSH + Docker-in-Docker)
if [ -x /usr/local/share/ssh-init.sh ]; then
  /usr/local/share/ssh-init.sh true || true
fi
if [ -x /usr/local/share/docker-init.sh ]; then
  /usr/local/share/docker-init.sh true || true
fi

# Launch engine + tunnel auto-start in the background so container boot is never blocked
(
  REPO_DIR="/workspaces/TG-FileStreamBot-MultiWorker"
  START_SCRIPT="${REPO_DIR}/.devcontainer/start.sh"
  ENV_FILE="${REPO_DIR}/fsb.env"
  LOG_FILE="/tmp/fsb-entrypoint.log"
  PATH_VAL="/usr/local/bin:/usr/local/go/bin:/go/bin:/home/codespace/.local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

  echo "[$(date -u '+%Y-%m-%dT%H:%M:%SZ')] fsb-entrypoint boot hook started" >> "$LOG_FILE"

  # Wait for workspace mount and gitignored fsb.env to become available
  ready=0
  for _ in $(seq 1 90); do
    if [ -f "$START_SCRIPT" ] && [ -f "$ENV_FILE" ]; then
      ready=1
      break
    fi
    sleep 1
  done

  if [ "$ready" -ne 1 ]; then
    echo "[$(date -u '+%Y-%m-%dT%H:%M:%SZ')] WARN: start.sh or fsb.env not found after 90s; skipping auto-start." >> "$LOG_FILE"
    exit 0
  fi

  if [ "$(id -u)" -eq 0 ] && command -v runuser >/dev/null 2>&1; then
    runuser -u codespace -- env HOME=/home/codespace PATH="$PATH_VAL" bash "$START_SCRIPT" >> "$LOG_FILE" 2>&1 || true
  else
    env HOME=/home/codespace PATH="$PATH_VAL" bash "$START_SCRIPT" >> "$LOG_FILE" 2>&1 || true
  fi
  echo "[$(date -u '+%Y-%m-%dT%H:%M:%SZ')] fsb-entrypoint boot hook finished" >> "$LOG_FILE"
) </dev/null >/dev/null 2>&1 &

if [ "$#" -gt 0 ]; then
  exec "$@"
fi

while sleep 1 & wait $!; do :; done

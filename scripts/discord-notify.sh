#!/usr/bin/env bash
# Send a Discord message straight through the bot API. Works even when Claude isn't running,
# which is why systemd uses it for crash alerts.
# Usage: discord-notify.sh "message text"
# Needs DISCORD_BOT_TOKEN (from the Discord channel plugin's .env) and DISCORD_ALERT_CHANNEL_ID.

set -euo pipefail

PLUGIN_ENV="${DISCORD_PLUGIN_ENV:-$HOME/.claude/channels/discord/.env}"
FP_ENV="${FLOWPILOT_ENV:-${FLOWPILOT_HOME:-$HOME/flowpilot}/.env}"

# Read the two values we need instead of sourcing the files. A password with $ or ( in it is fine
# for systemd and supabase.sh, but would stop this script before it sent the alert.
read_env() {
  local key="$1" f line value found=""
  for f in "$PLUGIN_ENV" "$FP_ENV"; do
    [[ -f "$f" ]] || continue
    while IFS= read -r line || [[ -n "$line" ]]; do
      line="${line%$'\r'}"
      [[ "$line" =~ ^[[:space:]]*(export[[:space:]]+)?"$key"=(.*)$ ]] || continue
      value="${BASH_REMATCH[2]}"
      if [[ "$value" =~ ^\"(.*)\"[[:space:]]*$ || "$value" =~ ^\'(.*)\'[[:space:]]*$ ]]; then
        value="${BASH_REMATCH[1]}"
      else
        value="${value%%[[:space:]]*}"
      fi
      found="$value"
    done < "$f"
  done
  printf '%s' "$found"
}

for key in DISCORD_BOT_TOKEN DISCORD_ALERT_CHANNEL_ID; do
  value="$(read_env "$key")"
  if [[ -n "$value" ]]; then printf -v "$key" '%s' "$value"; fi
done

: "${DISCORD_BOT_TOKEN:?DISCORD_BOT_TOKEN not set}"
: "${DISCORD_ALERT_CHANNEL_ID:?DISCORD_ALERT_CHANNEL_ID not set}"

MESSAGE="${1:-No message provided}"
PAYLOAD=$(python3 -c 'import json,sys; print(json.dumps({"content": sys.argv[1]}))' "$MESSAGE")

curl -sf -X POST \
  "https://discord.com/api/v10/channels/${DISCORD_ALERT_CHANNEL_ID}/messages" \
  -H "Authorization: Bot ${DISCORD_BOT_TOKEN}" \
  -H "Content-Type: application/json" \
  -d "$PAYLOAD" > /dev/null

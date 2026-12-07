#!/usr/bin/env bash
# Add or remove an IP in an OPNsense alias through the API, then apply it.
#
#   ./alias.sh add    192.168.1.100 [alias_name]
#   ./alias.sh remove 192.168.1.100 [alias_name]
#
# Config (same files Hurl uses, both plain name=value):
#   automation/.env      KEY=... / SECRET=...   (API user needs Firewall: Aliases + Firewall: Alias: Edit)
#   hurls/local.env      url=https://192.168.1.1
set -euo pipefail

# CHANGED: paths are relative to this script's folder, not to the current
# directory. Before, "../hurls/local.env" only worked when run from automation/.
DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="${ENV_FILE:-$DIR/.env}"
URL_FILE="${URL_FILE:-$DIR/../hurls/local.env}"
ALIAS="${ALIAS:-ADMIN_HOSTS}"

# NEW: IPs the script refuses to remove (192.168.1.250 = the host; removing it
# could lock us out of the webGUI/API).
PROTECTED=("192.168.1.250")

usage() {
  echo "Usage: $0 <add|remove> <ip_or_cidr> [alias_name]" >&2
  exit 1
}

[ "$#" -lt 2 ] || [ "$#" -gt 3 ] && usage

ACTION="$1"
TARGET="$2"
ALIAS="${3:-$ALIAS}"

case "$ACTION" in
add | remove) ;;
*) usage ;;
esac

# Only checks the shape (999.1.1.1 passes); OPNsense validates the real value
# and the setItem check below reports it.
if ! [[ "$TARGET" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}(/([0-9]|[1-2][0-9]|3[0-2]))?$ ]]; then
  echo "Error: invalid IPv4 address or CIDR: $TARGET" >&2
  exit 1
fi

# NEW: lockout guard.
if [ "$ACTION" = "remove" ]; then
  for ip in "${PROTECTED[@]}"; do
    if [ "$TARGET" = "$ip" ]; then
      echo "Error: refusing to remove protected address $ip" >&2
      exit 1
    fi
  done
fi

# CHANGED: both files are name=value, so let bash load them (set -a exports
# every variable they define). Before, the parser expected "KEY:SECRET" lines
# and read KEY as the literal "KEY=Hz..." and the URL as "url=https://...".
for f in "$ENV_FILE" "$URL_FILE"; do
  [ -r "$f" ] || { echo "Error: cannot read $f" >&2; exit 1; }
done
set -a
# shellcheck source=/dev/null
source "$ENV_FILE"
# shellcheck source=/dev/null
source "$URL_FILE"
set +a

: "${KEY:?KEY missing in $ENV_FILE}"
: "${SECRET:?SECRET missing in $ENV_FILE}"
: "${url:?url missing in $URL_FILE}"

BASE_URL="${url%/}"
AUTH=(-u "${KEY}:${SECRET}")

# CHANGED: added -k (--insecure). OPNsense's webGUI cert is self-signed, so
# without it every call failed with "curl: (60) SSL: no alternative ...".
api_get() {
  curl -kfsS "${AUTH[@]}" "${BASE_URL}$1"
}

api_post() {
  curl -kfsS -X POST "${AUTH[@]}" \
    -H "Content-Type: application/json" \
    -d "$2" \
    "${BASE_URL}$1"
}

# 1. Find the alias: UUID and current content in ONE call.
# CHANGED: content now comes from search_item, where it is a plain
# "ip\nip" string. getItem returns it as a map ({"ip": {"value","selected"}}),
# which the line-based code below turned into garbage.
ROW=$(api_get "/api/firewall/alias/search_item" |
  jq -c --arg name "$ALIAS" '[.rows[]? | select(.name == $name)][0] // empty')

if [ -z "$ROW" ]; then
  echo "Error: alias '$ALIAS' not found" >&2
  exit 1
fi

UUID=$(jq -r '.uuid' <<<"$ROW")
CURRENT=$(jq -r '.content // ""' <<<"$ROW")

# 2. Idempotency (NEW): nothing to do if the list already is what we want.
# Before, it always saved + reconfigured and printed "Success".
if grep -qxF -- "$TARGET" <<<"$CURRENT"; then present=yes; else present=no; fi

if [ "$ACTION" = "add" ] && [ "$present" = yes ]; then
  echo "Nothing to do: $TARGET is already in $ALIAS"
  exit 0
fi
if [ "$ACTION" = "remove" ] && [ "$present" = no ]; then
  echo "Nothing to do: $TARGET is not in $ALIAS"
  exit 0
fi

# 3. Build the new full list (setItem replaces the whole field).
# CHANGED: removed "paste -sd $'\n'" (joined lines with newlines = no-op).
if [ "$ACTION" = "add" ]; then
  NEW_CONTENT=$(printf '%s\n%s\n' "$CURRENT" "$TARGET" | awk 'NF && !seen[$0]++')
else
  NEW_CONTENT=$(printf '%s\n' "$CURRENT" | awk -v rem="$TARGET" 'NF && $0 != rem && !seen[$0]++')
fi

# 4. Save (config layer). OPNsense answers 200 even on validation errors, so
# check .result, not only the HTTP code.
PAYLOAD=$(jq -n --arg content "$NEW_CONTENT" '{ alias: { content: $content } }')
SAVE_RES=$(api_post "/api/firewall/alias/setItem/${UUID}" "$PAYLOAD")

if [ "$(jq -r '.result // empty' <<<"$SAVE_RES")" != "saved" ]; then
  echo "Error: setItem failed: $SAVE_RES" >&2
  exit 1
fi

# 5. Apply (runtime layer: pf table).
RECONF_RES=$(api_post "/api/firewall/alias/reconfigure" "{}")

if [ "$(jq -r '.status // empty' <<<"$RECONF_RES")" != "ok" ]; then
  echo "Error: reconfigure failed: $RECONF_RES" >&2
  exit 1
fi

# CHANGED: "${ACTION}ed" printed "removeed".
case "$ACTION" in
add) verb="Added" ;;
remove) verb="Removed" ;;
esac
echo "$verb $TARGET in $ALIAS ($UUID). Now: $(paste -sd, <<<"$NEW_CONTENT")"

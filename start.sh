#!/bin/bash
set -euo pipefail

# ---- validate required environment variables ----
if [ -z "${UUID:-}" ]; then
  echo "ERROR: UUID environment variable is not set." >&2
  exit 1
fi

if [ -z "${ARGO_TOKEN:-}" ]; then
  echo "ERROR: ARGO_TOKEN environment variable is not set." >&2
  exit 1
fi

# UUID must be a valid RFC-4122 format (8-4-4-4-12 hex digits)
case "$UUID" in
  [0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]-[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]-[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]-[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]-[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F])
    ;; # valid
  *)
    echo "ERROR: UUID is not a valid RFC-4122 format (expected xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx)." >&2
    exit 1
    ;;
esac

# ---- substitute UUID into sing-box config ----
# Use '|' as sed delimiter since it cannot appear in a valid UUID
sed -i "s|PASTE_YOUR_UUID_HERE|${UUID}|g" config.json

# ---- start services ----
# Run sing-box in the background; exit the container if either process dies
sing-box run -c config.json &
SING_BOX_PID=$!

# Trap to ensure cleanup on exit
trap 'kill $SING_BOX_PID 2>/dev/null; exit 1' INT TERM

# Run cloudflared in the foreground (quoted token prevents word-splitting)
cloudflared tunnel --no-autoupdate run --token "$ARGO_TOKEN" &
CLOUDFLARED_PID=$!

# Wait for either process to exit; if one dies the container should stop
wait -n 2>/dev/null || wait $SING_BOX_PID $CLOUDFLARED_PID
echo "ERROR: a child process exited unexpectedly." >&2
exit 1

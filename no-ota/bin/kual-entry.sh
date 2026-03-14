#!/bin/sh

LOG_FILE="/mnt/us/extensions/no-ota/no-ota.log"
SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
SCRIPT="$SELF_DIR/no-ota.sh"

mkdir -p /mnt/us/extensions/no-ota/var 2>/dev/null || true
touch "$LOG_FILE" 2>/dev/null || true

{
    printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "KUAL entry: $0 $*"
    if [ ! -f "$SCRIPT" ]; then
        printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "Missing script: $SCRIPT"
        exit 1
    fi
    exec /bin/sh "$SCRIPT" "$@"
} >>"$LOG_FILE" 2>&1

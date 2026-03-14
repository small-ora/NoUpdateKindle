#!/bin/sh

LOG_FILE="/mnt/us/extensions/no-ota/diagnose.log"

mkdir -p /mnt/us/extensions/no-ota/var 2>/dev/null || true
touch "$LOG_FILE" 2>/dev/null || true

{
    printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "Diagnostic entry started: $0 $*"
    printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "PWD=$(pwd)"
    printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "UID=$(id 2>/dev/null || echo unknown)"
} >>"$LOG_FILE" 2>&1

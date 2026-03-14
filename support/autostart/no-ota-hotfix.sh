#!/bin/sh

NO_OTA_SCRIPT="/mnt/us/extensions/no-ota/bin/no-ota.sh"
LOG_FILE="/mnt/us/extensions/no-ota/no-ota-autostart.log"

if [ -x "$NO_OTA_SCRIPT" ]; then
    "$NO_OTA_SCRIPT" ensure >>"$LOG_FILE" 2>&1
fi

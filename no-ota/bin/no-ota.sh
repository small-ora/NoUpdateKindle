#!/bin/sh

set -eu

SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
EXTENSION_DIR=$(CDPATH= cd -- "$SELF_DIR/.." && pwd)
STATE_DIR="$EXTENSION_DIR/var"
PREFERENCES_FILE="$STATE_DIR/preferences.env"
LOG_FILE="$EXTENSION_DIR/no-ota.log"
NETWORK_BLOCKLIST="$EXTENSION_DIR/etc/network-blocklist.conf"
HOSTS_FILE="/etc/hosts"
HOSTS_BEGIN="# BEGIN NO_OTA_BLOCK"
HOSTS_END="# END NO_OTA_BLOCK"
LEGACY_MARKER_DIR="/mnt/us/update.bin.tmp.partial"
OTA_BINARIES="/usr/bin/otaupd /usr/bin/otav3"
NETWORK_FALLBACK=0

mkdir -p "$STATE_DIR"
touch "$LOG_FILE"
exec 2>>"$LOG_FILE"

timestamp() {
    date '+%Y-%m-%d %H:%M:%S'
}

log() {
    printf '%s %s\n' "$(timestamp)" "$*" >>"$LOG_FILE"
}

say() {
    printf '%s\n' "$*"
    log "$*"
}

log "Launcher: $0 $*"

load_preferences() {
    if [ -f "$PREFERENCES_FILE" ]; then
        # shellcheck disable=SC1090
        . "$PREFERENCES_FILE"
    fi
    NETWORK_FALLBACK=${NETWORK_FALLBACK:-0}
}

save_preferences() {
    mkdir -p "$STATE_DIR"
    cat >"$PREFERENCES_FILE" <<EOF
NETWORK_FALLBACK=$NETWORK_FALLBACK
EOF
}

remount_root() {
    mode="$1"

    if command -v mntroot >/dev/null 2>&1; then
        mntroot "$mode" >/dev/null 2>&1 && return 0
    fi

    case "$mode" in
        rw)
            mount -o remount,rw / >/dev/null 2>&1
            ;;
        ro)
            mount -o remount,ro / >/dev/null 2>&1
            ;;
        *)
            return 1
            ;;
    esac
}

stop_ota_processes() {
    for name in otaupd otav3; do
        if command -v stop >/dev/null 2>&1; then
            stop "$name" >/dev/null 2>&1 || true
        fi
        if command -v killall >/dev/null 2>&1; then
            killall "$name" >/dev/null 2>&1 || true
        fi
    done
}

normalize_version() {
    awk -v version="$1" '
        BEGIN {
            count = split(version, parts, ".")
            for (i = 1; i <= 4; i++) {
                current = (i <= count) ? parts[i] : 0
                printf "%04d", current + 0
            }
        }
    '
}

version_ge() {
    left=$(normalize_version "$1")
    right=$(normalize_version "$2")
    [ "$left" \> "$right" ] || [ "$left" = "$right" ]
}

get_firmware_version() {
    for file in /etc/version.txt /etc/prettyversion.txt /etc/otaversion.txt; do
        if [ -f "$file" ]; then
            version=$(grep -Eo '5\.[0-9]+(\.[0-9]+){0,3}' "$file" | head -n 1 || true)
            if [ -n "$version" ]; then
                printf '%s\n' "$version"
                return 0
            fi
        fi
    done

    if command -v lipc-get-prop >/dev/null 2>&1; then
        for target in \
            "com.lab126.appmgrd appVersion" \
            "com.lab126.swupdate firmwareVersion"
        do
            set -- $target
            version=$(lipc-get-prop "$1" "$2" 2>/dev/null | grep -Eo '5\.[0-9]+(\.[0-9]+){0,3}' | head -n 1 || true)
            if [ -n "$version" ]; then
                printf '%s\n' "$version"
                return 0
            fi
        done
    fi

    printf '%s\n' "unknown"
}

get_block_mode() {
    firmware_version=$(get_firmware_version)

    if [ "$firmware_version" = "unknown" ]; then
        printf '%s\n' "legacy"
        return 0
    fi

    if version_ge "$firmware_version" "5.11.0"; then
        printf '%s\n' "modern"
    else
        printf '%s\n' "legacy"
    fi
}

binary_status() {
    path="$1"
    backup="$path.disabled"

    if [ -e "$path" ] && [ -e "$backup" ]; then
        printf '%s\n' "conflict"
    elif [ -e "$backup" ]; then
        printf '%s\n' "blocked"
    elif [ -e "$path" ]; then
        printf '%s\n' "active"
    else
        printf '%s\n' "missing"
    fi
}

describe_block_mode() {
    case "$1" in
        modern)
            printf '%s\n' "modern"
            ;;
        legacy)
            printf '%s\n' "legacy"
            ;;
        *)
            printf '%s\n' "$1"
            ;;
    esac
}

describe_binary_status() {
    case "$1" in
        conflict)
            printf '%s\n' "conflict"
            ;;
        blocked)
            printf '%s\n' "blocked"
            ;;
        active)
            printf '%s\n' "active"
            ;;
        missing)
            printf '%s\n' "missing"
            ;;
        *)
            printf '%s\n' "$1"
            ;;
    esac
}

apply_modern_block() {
    remount_root rw
    trap 'remount_root ro >/dev/null 2>&1 || true' EXIT INT TERM

    stop_ota_processes

    for path in $OTA_BINARIES; do
        backup="$path.disabled"

        if [ -e "$backup" ] && [ -e "$path" ]; then
            say "Conflict: both $path and $backup exist."
            continue
        fi

        if [ -e "$backup" ]; then
            say "Already blocked: $path"
            continue
        fi

        if [ ! -e "$path" ]; then
            say "Skipping missing updater binary: $path"
            continue
        fi

        mv "$path" "$backup"
        say "Renamed $path -> $backup"
    done

    remount_root ro >/dev/null 2>&1 || true
    trap - EXIT INT TERM
}

restore_modern_block() {
    remount_root rw
    trap 'remount_root ro >/dev/null 2>&1 || true' EXIT INT TERM

    for path in $OTA_BINARIES; do
        backup="$path.disabled"

        if [ -e "$backup" ] && [ ! -e "$path" ]; then
            mv "$backup" "$path"
            say "Restored $backup -> $path"
            continue
        fi

        if [ -e "$path" ] && [ -e "$backup" ]; then
            say "Conflict: both $path and $backup exist."
            continue
        fi

        say "No backup to restore for $path"
    done

    remount_root ro >/dev/null 2>&1 || true
    trap - EXIT INT TERM
}

apply_legacy_block() {
    if [ -d "$LEGACY_MARKER_DIR" ]; then
        say "Legacy marker already present: $LEGACY_MARKER_DIR"
        return 0
    fi

    mkdir -p "$LEGACY_MARKER_DIR"
    say "Created legacy OTA marker directory: $LEGACY_MARKER_DIR"
}

restore_legacy_block() {
    if [ -d "$LEGACY_MARKER_DIR" ]; then
        rmdir "$LEGACY_MARKER_DIR" 2>/dev/null || {
            say "Cannot remove $LEGACY_MARKER_DIR because it is not empty."
            return 1
        }
        say "Removed legacy OTA marker directory: $LEGACY_MARKER_DIR"
    else
        say "Legacy marker not present: $LEGACY_MARKER_DIR"
    fi
}

hosts_section_present() {
    [ -f "$HOSTS_FILE" ] && grep -Fq "$HOSTS_BEGIN" "$HOSTS_FILE"
}

rewrite_hosts_without_managed_block() {
    temp_file="$STATE_DIR/hosts.tmp"

    if [ -f "$HOSTS_FILE" ]; then
        awk -v begin="$HOSTS_BEGIN" -v end="$HOSTS_END" '
            $0 == begin { skip = 1; next }
            $0 == end   { skip = 0; next }
            !skip       { print }
        ' "$HOSTS_FILE" >"$temp_file"
    else
        : >"$temp_file"
    fi

    mv "$temp_file" "$HOSTS_FILE"
}

append_managed_hosts_block() {
    {
        printf '%s\n' "$HOSTS_BEGIN"
        while IFS= read -r domain || [ -n "$domain" ]; do
            case "$domain" in
                ""|\#*)
                    continue
                    ;;
            esac
            printf '127.0.0.1 %s\n' "$domain"
        done <"$NETWORK_BLOCKLIST"
        printf '%s\n' "$HOSTS_END"
    } >>"$HOSTS_FILE"
}

enable_network_fallback() {
    if [ ! -f "$NETWORK_BLOCKLIST" ]; then
        say "Missing blocklist: $NETWORK_BLOCKLIST"
        return 1
    fi

    remount_root rw
    trap 'remount_root ro >/dev/null 2>&1 || true' EXIT INT TERM

    rewrite_hosts_without_managed_block
    append_managed_hosts_block

    remount_root ro >/dev/null 2>&1 || true
    trap - EXIT INT TERM

    NETWORK_FALLBACK=1
    save_preferences
    say "Enabled network fallback via $HOSTS_FILE"
}

disable_network_fallback() {
    remount_root rw
    trap 'remount_root ro >/dev/null 2>&1 || true' EXIT INT TERM

    rewrite_hosts_without_managed_block

    remount_root ro >/dev/null 2>&1 || true
    trap - EXIT INT TERM

    NETWORK_FALLBACK=0
    save_preferences
    say "Disabled network fallback"
}

report_update_payloads() {
    found=0
    for pattern in /mnt/us/*.bin /mnt/us/*.partial /mnt/us/Update*.bin /mnt/us/update*.bin; do
        if [ -f "$pattern" ]; then
            if [ "$found" -eq 0 ]; then
                say "Potential update payload files detected on USB storage:"
                found=1
            fi
            say "  $pattern"
        fi
    done
}

status() {
    firmware_version=$(get_firmware_version)
    block_mode=$(get_block_mode)

    if [ "$firmware_version" = "unknown" ]; then
        say "Firmware version: unknown"
    else
        say "Firmware version: $firmware_version"
    fi
    say "Selected block mode: $(describe_block_mode "$block_mode")"

    for path in $OTA_BINARIES; do
        say "Binary status [$path]: $(describe_binary_status "$(binary_status "$path")")"
    done

    if [ -d "$LEGACY_MARKER_DIR" ]; then
        say "Legacy marker: present"
    else
        say "Legacy marker: absent"
    fi

    if hosts_section_present; then
        say "Network fallback: enabled"
    else
        say "Network fallback: disabled"
    fi

    report_update_payloads
}

enable() {
    block_mode=$(get_block_mode)

    case "$block_mode" in
        modern)
            apply_modern_block
            ;;
        legacy)
            if [ "$(get_firmware_version)" = "unknown" ]; then
                say "Firmware detection failed; using legacy marker as the safer fallback."
            fi
            apply_legacy_block
            ;;
        *)
            say "Unknown block mode: $block_mode"
            return 1
            ;;
    esac

    say "OTA blocking enabled"
}

disable() {
    restore_modern_block || true
    restore_legacy_block || true
    say "OTA blocking restore finished"
}

ensure() {
    load_preferences
    enable

    if [ "$NETWORK_FALLBACK" = "1" ]; then
        enable_network_fallback
    else
        say "Network fallback preference is disabled; skipping /etc/hosts changes."
    fi
}

usage() {
    cat <<EOF
Usage: $0 <command>

Commands:
  enable
  disable
  status
  ensure
  enable-network
  disable-network
EOF
}

main() {
    load_preferences

    command=${1:-status}

    case "$command" in
        enable)
            enable
            ;;
        disable)
            disable
            ;;
        status)
            status
            ;;
        ensure)
            ensure
            ;;
        enable-network)
            enable_network_fallback
            ;;
        disable-network)
            disable_network_fallback
            ;;
        *)
            usage
            exit 1
            ;;
    esac
}

main "$@"

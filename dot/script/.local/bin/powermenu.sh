#!/usr/bin/env bash
set -euo pipefail

readonly WINDOWS_ENTRY="Windows Boot Manager (on /dev/nvme1n1p1)"
readonly HIBERNATE_STATE_FILE="${MAMBODOT_HIBERNATE_STATE_FILE:-/sys/power/disk}"

usage() {
    printf 'Usage: %s <shutdown|hibernate|reboot|windows|suspend|logout|lock>\n' "${0##*/}"
}

reset_stuck_kio_fuse() {
    if ! ps -eLo stat=,comm=,wchan= | awk \
        '$1 ~ /^D/ && $2 == "KIO::WorkerThre" && $3 == "request_wait_answer" { stuck = 1 } END { exit !stuck }'; then
        return
    fi

    while IFS= read -r mountpoint; do
        fusermount3 -uz -- "$mountpoint"
    done < <(findmnt -rn -t fuse.kio-fuse -o TARGET)

    if ! systemctl --user restart kio-fuse.service; then
        printf 'Could not reset the stuck KDE file-search service; hibernate cancelled.\n' >&2
        return 1
    fi
}

run_action() {
    case "$1" in
        shutdown) systemctl poweroff ;;
        hibernate)
            # Bitwarden's memfd_secret backend disables kernel hibernation while running.
            flatpak kill com.bitwarden.desktop 2>/dev/null || true
            reset_stuck_kio_fuse
            for _ in {1..40}; do
                if [[ -r $HIBERNATE_STATE_FILE ]] && ! grep -qw disabled "$HIBERNATE_STATE_FILE"; then
                    systemctl hibernate
                    return
                fi
                sleep 0.25
            done
            printf 'Hibernate is still unavailable after closing Bitwarden.\n' >&2
            return 1
            ;;
        reboot) systemctl reboot ;;
        windows)
            pkexec /usr/bin/grub-reboot "$WINDOWS_ENTRY"
            if ! systemctl reboot; then
                pkexec /usr/bin/grub-editenv /boot/grub/grubenv unset next_entry
                return 1
            fi
            ;;
        suspend) systemctl suspend ;;
        logout) hyprshutdown ;;
        lock) /usr/bin/hyprlock ;;
        *)
            printf 'Unknown power action: %s\n' "$1" >&2
            return 2
            ;;
    esac
}

if (($# != 1)); then
    usage >&2
    exit 2
fi

if [[ $1 == --help || $1 == -h ]]; then
    usage
    exit 0
fi

run_action "$1"

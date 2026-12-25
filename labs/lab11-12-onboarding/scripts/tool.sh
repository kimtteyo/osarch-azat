#!/usr/bin/env bash
set -euo pipefail
trap 'echo "tool.sh: error on line $LINENO" >&2' ERR
export LC_ALL=C

usage() {
    cat <<'USAGE'
Usage: tool.sh [entry] [username]
  disk             disk usage
  users            who is logged on
  check USERNAME   show one account and its groups
  newuser USERNAME onboard a new employee (run with sudo)
  -h               this help
USAGE
}

# Bad input: one line, then usage, exit code 2
bad_call() {
    echo "tool.sh: $1" >&2
    usage >&2
    exit 2
}

require_name() {
    local entry="$1" user="$2"
    if [[ -z "$user" ]]; then
        bad_call "give a user name, for example: tool.sh $entry dabenova"
    fi
    if [[ ! "$user" =~ ^[a-z][a-z0-9]{2,15}$ ]]; then
        bad_call "user name must be 3-16 lowercase letters or digits, got '$user'"
    fi
}

disk_usage() {
    date
    df -h
}

logged_on() {
    local out
    out="$(who)"
    echo "${out:-nobody is logged on}"
}

check_user() {
    local user="$1"
    if id "$user" &>/dev/null; then
        id "$user"
    else
        echo "account '$user' does not exist"
    fi
}

new_user() {
    local user="$1"
    if [[ "$EUID" -ne 0 ]]; then
        echo "tool.sh: newuser needs root, run: sudo ./tool.sh newuser $user" >&2
        exit 4
    fi
    if id "$user" &>/dev/null; then
        echo "tool.sh: account '$user' already exists - nothing changed" >&2
        exit 3
    fi
    getent group staff >/dev/null || groupadd staff
    useradd -m -s /bin/bash -G staff "$user"
    chmod 750 "/home/$user"
    until passwd "$user"; do
        echo "tool.sh: password not set, try again" >&2
    done
    chage -d 0 "$user"
    echo "account '$user' created"
}

main() {
    local entry="${1:-}" user=""
    if [[ $# -gt 1 ]]; then
        user="${*:2}"
    fi

    if [[ $# -eq 0 ]]; then
        printf '1) disk\n2) users\n3) check\n4) newuser\n'
        read -r -p "Choose an entry: " entry
        case "$entry" in
            1) entry=disk ;;
            2) entry=users ;;
            3) entry=check ;;
            4) entry=newuser ;;
        esac
        if [[ "$entry" == check || "$entry" == newuser ]]; then
            read -r -p "User name: " user
        fi
    fi

    case "$entry" in
        disk) disk_usage ;;
        users) logged_on ;;
        check) require_name check "$user"; check_user "$user" ;;
        newuser) require_name newuser "$user"; new_user "$user" ;;
        -h) usage ;;
        *) bad_call "'$entry' is not an entry. Use disk, users, check or newuser." ;;
    esac
}

main "$@"

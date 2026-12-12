#!/usr/bin/env bash
set -euo pipefail
unset CDPATH

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
APP_NAME='FrameMaker 3.0.2'
source "$root/scripts/common.sh"
source "$root/scripts/launch-common.sh"

trace=()
while (( $# )); do
    case $1 in
        --help)
            printf 'Usage: %s [--trace]\n' "${0##*/}"
            exit 0
            ;;
        --trace) trace=(-t '~0') ;;
        *) die 'Use --help for usage. Open documents from the FrameMaker dialog.' ;;
    esac
    shift
done

use_host_xauthority
cd -- "$root"
license=$root/state/framepasswd
require_runtime -d "$root/compat"
require_commands bwrap xauth flock
lock_runtime "$root/.setup.lock"
require_runtime -x "$root/compat/bin/ibcs-us"
require_runtime -x "$root/app/usr/frame/bin/bin.iABI/maker3X.exe"
[[ -r "$license" && -s "$license" ]] || die "Missing or empty license $license. Run ./setup.sh."
socket=$(local_x_socket)

auth=$(mktemp)
trap 'rm -f -- "$auth"' EXIT
# The Dell transport uses guest display :0. Copy only the selected display's
# cookie, and give it the matching guest display number.
if [[ -r ${XAUTHORITY:-$HOME/.Xauthority} ]]; then
    while read -r _ protocol cookie; do
        if [[ $protocol == MIT-MAGIC-COOKIE-1 && $cookie =~ ^[[:xdigit:]]{32}$ ]]; then
            printf 'add :0 %s %s\n' "$protocol" "$cookie" | xauth -q -f "$auth"
            break
        fi
    done < <(xauth list "$DISPLAY")
fi

mkdir -p state/home
run_application direct bwrap --unshare-user --uid 0 --gid 0 --unshare-net --unshare-pid --die-with-parent \
    --dev /dev --proc /proc --tmpfs /tmp --dir /tmp/.X11-unix \
    --ro-bind "$socket" /tmp/.X11-unix/X0 \
    --ro-bind "$auth" /xauth \
    --dir /usr --ro-bind "$root/compat/usr/lib" /usr/lib \
    --ro-bind "$root/compat/usr/X4" /usr/X4 --symlink /tmp /usr/tmp \
    --ro-bind "$root/app/usr/frame" /usr/frame \
    --ro-bind "$root/compat/bin/ibcs-us" /ibcs \
    --bind "$root/state/home" /home \
    --ro-bind "$license" /home/.fminit2.0/framepasswd \
    --chdir /usr/frame/.fminit2.0/docs --clearenv \
    --setenv HOME /home --setenv FMHOME /usr/frame --setenv FMARCH iABI \
    --setenv DISPLAY :0 --setenv XLOCAL NAMED --setenv XAUTHORITY /xauth \
    --setenv LD_LIBRARY_PATH /usr/X4/lib:/usr/lib -- \
    /ibcs "${trace[@]}" --exec=/usr/frame/bin/bin.iABI/maker3X.exe maker

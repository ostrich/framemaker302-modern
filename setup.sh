#!/usr/bin/env bash
set -euo pipefail
unset CDPATH

caller_dir=$PWD
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
APP_NAME='FrameMaker 3.0.2'
source "$root/scripts/common.sh"
source "$root/scripts/setup-common.sh"

cd -- "$root"
begin_setup
[[ $(uname -s)/$(uname -m) == Linux/x86_64 ]] || die "Setup requires x86-64 Linux."
require_commands bsdtar sha256sum gcc make patch flock unshare strip tar

lock_runtime "$root/.setup.lock"
mkdir -p downloads state/home
stage=$(mktemp -d "$root/.setup.XXXXXXXX")
build_work=
cleanup() {
    cleanup_setup
    if [[ -n "$build_work" ]]; then
        rm -rf -- "$build_work"
    fi
}
trap cleanup EXIT

mirror=https://files.42718.net/mirror/tenox
frame_sha=32e08b82d266f22d7a3790e0eaef25475b95a2b70f51860433d155a2689bd7c0
dell_sha=d430159bbbbc00e14d98cf7ff793aae06fb4031cb0cd51e61044cba19783b607
# Accept the older archive for existing caches and offline installs.
dell_previous_sha=28de92bc50ce9bf4d6c0e3f24233768833da1a81a1a77982c483fc5e932f4df8
ibcs_revision=d425d6b84fa03be84455947e6c848ed5d76ae953
ibcs_sha=4e018fabe42643cfd6e5c170c510ea0d23a142d35b479a70bce46afd1bb53d16

setup_step "Resolving FrameMaker and Dell UNIX media"
resolve_media FRAMEMAKER_ARCHIVE frame30-iabi-installed.tar.gz \
    "$mirror/apps/framemaker/unix/3.x/frame30-iabi-installed.tar.gz" \
    "$root/downloads/frame30-iabi-installed.tar.gz" "$frame_sha"
frame=$media_path
resolve_media DELL_ARCHIVE dellunix22-lemu.tar.lz \
    "$mirror/os/dellunix/virt/dellunix22-lemu.tar.lz" \
    "$root/downloads/dellunix22-lemu.tar.lz" "$dell_sha" "$dell_previous_sha"
dell=$media_path

setup_step "Resolving the iBCS-US source"
ibcs="$root/downloads/ibcs-us-$ibcs_revision.tar.gz"
fetch_verified "https://codeload.github.com/mcpp-community/ibcs-us/tar.gz/$ibcs_revision" "$ibcs" "$ibcs_sha"

setup_step "Extracting FrameMaker and preparing its license"
mkdir -p "$stage/app" "$stage/compat/usr/lib" "$stage/compat/usr/X4/lib"
bsdtar -xf "$frame" --no-same-owner --no-same-permissions --exclude '*/framepasswd' -C "$stage/app"
if [[ ! -s state/framepasswd ]]; then
    (
        umask 077
        bsdtar -xOf "$frame" usr/frame/.fminit2.0.ps/framepasswd >"$stage/framepasswd"
    )
    [[ -s $stage/framepasswd ]] || die 'The archive did not supply a nonempty framepasswd.'
fi
setup_step "Extracting the Dell UNIX runtime libraries"
gcc -std=c99 -O2 -Wall -Wextra -o "$stage/extract-dell-library" tools/extract-dell-library.c
bsdtar -xOf "$dell" dellunix22-lemu/dellunix.qcow2 >"$stage/dellunix.qcow2"

extract_library() {
    local inode=$1 path=$2 checksum=$3
    "$stage/extract-dell-library" "$stage/dellunix.qcow2" "$inode" >"$stage/compat/usr/$path"
    verify_sha256 "$stage/compat/usr/$path" "$checksum"
}

extract_library 17951 lib/libc.so.1 48cf891b9b7419984695951bf1e2cba44fda2f2968b91012fa9e1d3cac23c5a7
extract_library 17989 lib/libnsl.so 531acbad91d2a35fae2a62bfb3de49323c57d8ada547fda84afc4465f76bb77f
extract_library 63943 X4/lib/libX11.so 4d1eacacc00f2cb890c41775cd3d1fe23a21cbca551f613e1148bc07853da693

setup_step "Building iBCS-US"
# The upstream Makefiles interpolate build paths without escaping spaces.
build_work=$(mktemp -d /tmp/framemaker302-build.XXXXXXXX)
bsdtar -xf "$ibcs" -C "$build_work"
source_dir="$build_work/ibcs-us-$ibcs_revision"
cp patches/framemaker-svr4.patch "$source_dir/patches/zz-framemaker-svr4.patch"
cat >"$build_work/guest-gcc" <<'COMPILER'
#!/usr/bin/env bash
exec gcc -fno-stack-protector -mno-sse -mno-sse2 -mno-mmx "$@"
COMPILER
chmod +x "$build_work/guest-gcc"
CC="$build_work/guest-gcc" "$source_dir/build.sh" "$build_work/build" "$build_work/compat"
setup_step "Testing iBCS-US"
"$source_dir/tests/run.sh" "$build_work/compat/bin/ibcs-us"
cp -a "$build_work/compat/." "$stage/compat/"

[[ -x "$stage/compat/bin/ibcs-us" && -x "$stage/app/usr/frame/bin/bin.iABI/maker3X.exe" ]] ||
    die "The staged FrameMaker runtime is incomplete."

setup_step "Installing the runtime"
paths=(app compat)
if [[ -f "$stage/framepasswd" ]]; then
    mkdir "$stage/state"
    mv -- "$stage/framepasswd" "$stage/state/framepasswd"
    paths+=(state/framepasswd)
fi
publish_paths "$stage" "$root" "${paths[@]}"
setup_ready run-framemaker.sh

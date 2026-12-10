#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
root=$PWD

fail() {
  printf '%s\n' "$*" >&2
  exit 1
}

verify() {
  printf '%s  %s\n' "$1" "$2" | sha256sum --check --status ||
    fail "SHA-256 mismatch: $2"
}

fetch() {
  local file=$1 url=$2 checksum=$3
  if [[ ! -f $file ]]; then
    curl -fL --retry 2 -o "$stage/download" "$url"
    verify "$checksum" "$stage/download"
    mv -- "$stage/download" "$file"
  fi
}

[[ $(uname -m) == x86_64 ]] || fail 'This build targets x86-64 Linux.'
for tool in bsdtar qemu-img icat curl sha256sum gcc make patch bwrap xauth flock unshare; do
  command -v "$tool" >/dev/null || fail "Missing required command: $tool"
done

exec 9>"$root/.setup.lock"
flock 9
mkdir -p downloads state/home
stage=$(mktemp -d "$root/.setup.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT

mirror=https://files.42718.net/mirror/tenox
frame_sha=32e08b82d266f22d7a3790e0eaef25475b95a2b70f51860433d155a2689bd7c0
dell_sha=28de92bc50ce9bf4d6c0e3f24233768833da1a81a1a77982c483fc5e932f4df8
ibcs_revision=d425d6b84fa03be84455947e6c848ed5d76ae953
ibcs_sha=4e018fabe42643cfd6e5c170c510ea0d23a142d35b479a70bce46afd1bb53d16

if [[ -v FRAMEMAKER_ARCHIVE ]]; then
  frame=$FRAMEMAKER_ARCHIVE
elif [[ -f frame30-iabi-installed.tar.gz ]]; then
  frame=frame30-iabi-installed.tar.gz
else
  frame=downloads/frame30-iabi-installed.tar.gz
  fetch "$frame" "$mirror/apps/framemaker/unix/3.x/frame30-iabi-installed.tar.gz" "$frame_sha"
fi
verify "$frame_sha" "$frame"

if [[ -v DELL_ARCHIVE ]]; then
  dell=$DELL_ARCHIVE
elif [[ -f dellunix22-lemu.tar.lz ]]; then
  dell=dellunix22-lemu.tar.lz
else
  dell=downloads/dellunix22-lemu.tar.lz
  fetch "$dell" "$mirror/os/dellunix/virt/dellunix22-lemu.tar.lz" "$dell_sha"
fi
verify "$dell_sha" "$dell"

ibcs="downloads/ibcs-us-$ibcs_revision.tar.gz"
fetch "$ibcs" "https://codeload.github.com/mcpp-community/ibcs-us/tar.gz/$ibcs_revision" "$ibcs_sha"
verify "$ibcs_sha" "$ibcs"

mkdir -p "$stage/app" "$stage/compat/usr/lib" "$stage/compat/usr/X4/lib"
bsdtar -xf "$frame" --no-same-owner --no-same-permissions --exclude '*/framepasswd' -C "$stage/app"
if [[ ! -s state/framepasswd ]]; then
  (
    umask 077
    bsdtar -xOf "$frame" usr/frame/.fminit2.0.ps/framepasswd >"$stage/framepasswd"
  )
  [[ -s $stage/framepasswd ]] || fail 'The archive did not supply a nonempty framepasswd.'
fi
bsdtar -xOf "$dell" dellunix22-lemu/dellunix.qcow2 >"$stage/dellunix.qcow2"
qemu-img convert -f qcow2 -O raw "$stage/dellunix.qcow2" "$stage/dellunix.raw"

extract_library() {
  local inode=$1 path=$2 checksum=$3
  # The pinned image has its root UFS slice at sector 114282.
  # icat reads these inodes without mounting the old filesystem.
  icat -f ufs1 -o 114282 "$stage/dellunix.raw" "$inode" >"$stage/compat/usr/$path"
  verify "$checksum" "$stage/compat/usr/$path"
}

extract_library 17951 lib/libc.so.1 48cf891b9b7419984695951bf1e2cba44fda2f2968b91012fa9e1d3cac23c5a7
extract_library 17989 lib/libnsl.so 531acbad91d2a35fae2a62bfb3de49323c57d8ada547fda84afc4465f76bb77f
extract_library 63943 X4/lib/libX11.so 4d1eacacc00f2cb890c41775cd3d1fe23a21cbca551f613e1148bc07853da693

bsdtar -xf "$ibcs" -C "$stage"
source_dir="$stage/ibcs-us-$ibcs_revision"
cp patches/framemaker-svr4.patch "$source_dir/patches/zz-framemaker-svr4.patch"
cat >"$stage/guest-gcc" <<'COMPILER'
#!/usr/bin/env bash
exec gcc -fno-stack-protector -mno-sse -mno-sse2 -mno-mmx "$@"
COMPILER
chmod +x "$stage/guest-gcc"
CC="$stage/guest-gcc" "$source_dir/build.sh" "$stage/build" "$stage/compat"
"$source_dir/tests/run.sh" "$stage/compat/bin/ibcs-us"

# Stage all inputs before replacing a working install.
for dir in app compat; do
  if [[ -e $dir ]]; then
    mv -- "$dir" "$stage/previous-$dir"
  fi
  mv -- "$stage/$dir" "$dir"
done
if [[ -f $stage/framepasswd ]]; then
  mv -- "$stage/framepasswd" state/framepasswd
fi
printf '\nReady. Run ./run-framemaker.sh from your desktop terminal.\n'

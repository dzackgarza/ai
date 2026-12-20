#!/bin/bash
set -euo pipefail
export PATH="$HOME/.local/bin:$HOME/bin:/usr/local/bin:/usr/bin:/bin"
d="$HOME/.local/state/rack-working-set-cloud-storage-20261209"
b="$HOME/.local/state/rack-remote-container-production-20261208"
tools="$HOME/.local/state/rack-remote-container-probe-20261208/tools"
name="$1"; source="$2"
[[ "$name" =~ ^[a-zA-Z0-9._-]+$ ]]
test -d "$source"; test ! -L "$source"; test ! -e "$source.rack-before-cloud-20261209"
mkdir -p "$d/images" "$d/$name-lower" "$d/$name-upper" "$d/$name-work"
exec 9>"$d/$name.lock"; flock -n 9
stage="$d/images/$name.sqfs"
remote="dropbox:Cloud Archive/rack-container-runtime/working-set/$name-20261209.sqfs"
if test -f "$d/$name.verified" && test -f "$d/$name.env" && ! test -e "$stage"; then exit 0; fi
m="$d/$name-probe"
mkdir -p "$m"
test ! -L "$m"
state=$(systemctl --user show "rack-cloud-tree-image@$name.service" -p ActiveState --value)
case "$state" in
    active|inactive|failed) ;;
    *) exit 1 ;;
esac
if mountpoint -q "$d/$name-lower"; then
    test -f "$d/$name.env"
else
    test "$?" = 32
    test "$state" != active
fi
if mountpoint -q "$m"; then
    mount_id=$(findmnt -rn -M "$m" -o ID)
    [[ "$mount_id" =~ ^[0-9]+$ ]]
    [[ "$(findmnt -rn -M "$m" -o FSTYPE)" == fuse.squashfuse* ]]
    test -f "$stage"
    python3 - "$m" "$stage" "$tools/usr/bin/squashfuse_ll" <<'PY'
import os
import sys
from pathlib import Path

probe, archive, executable = sys.argv[1:]
owners = 0
for process in Path("/proc").glob("[0-9]*"):
    if process.name == str(os.getpid()):
        continue
    try:
        if process.stat().st_uid != os.getuid():
            continue
        args = os.fsdecode((process / "cmdline").read_bytes()).split("\0")[:-1]
        if not any(arg == probe or arg.startswith(probe + "/") for arg in args):
            continue
        if args[-2:] == [archive, probe] and (process / "exe").samefile(executable):
            owners += 1
        else:
            sys.exit(f"Live probe reference in {process}")
    except (FileNotFoundError, ProcessLookupError):
        continue
if owners != 1:
    sys.exit(f"Cannot establish probe ownership for {probe}")
PY
    if busy=$(fuser -mM "$m" 2>&1); then exit 1; else test "$?" = 1; fi
    test -z "$busy"
    test "$(findmnt -rn -M "$m" -o ID)" = "$mount_id"
    fusermount3 -u "$m"
else
    test "$?" = 32
fi
if test -e "$stage"; then
    printf "RESUME %s\n" "$stage"
    if test -f "$d/$name.sha256"; then sha256sum -c "$d/$name.sha256"; fi
else
    test "$(df -B1 --output=avail / | tail -1)" -gt 6000000000
    printf "BUILD %s from %s\n" "$name" "$source"
    /usr/bin/time -f "elapsed %e sec, RSS %M KiB" mksquashfs "$source" "$stage" -noappend -exit-on-error -comp zstd -Xcompression-level 3 -b 1048576 -processors 2 -mem 128M -no-progress > "$d/$name.build.log" 2>&1
fi
stat -c "compressed bytes %s" "$stage"
sha256sum "$stage" > "$d/$name.sha256"
printf "VERIFY %s\n" "$name"
LD_LIBRARY_PATH="$tools/usr/lib/x86_64-linux-gnu" "$tools/usr/bin/squashfuse_ll" -o ro "$stage" "$m" 9>&-
trap 'fusermount3 -u "$m"' EXIT
"$HOME/bin/rootlesskit" --net=host rsync -aHAXnc --checksum-choice=xxh128 --numeric-ids --delete --itemize-changes "$source/" "$m/" > "$d/$name.compare.log" 2>"$d/$name.compare.err"
test ! -s "$d/$name.compare.err"
test ! -s "$d/$name.compare.log" || { head -30 "$d/$name.compare.log"; exit 1; }
trap - EXIT
fusermount3 -u "$m"
environment=$(printf "TARGET=%s\nIMAGE=%s/cloud/working-set/%s-20261209.sqfs" "$source" "$b" "$name")
if test -e "$d/$name.env"; then
    test "$(cat "$d/$name.env")" = "$environment"
fi
printf "UPLOAD %s\n" "$name"
rclone copyto "$stage" "$remote" --immutable --checksum --dropbox-chunk-size 32M --stats 15s --stats-one-line --log-level INFO
rclone lsjson "$remote" --stat --hash > "$d/$name.remote.json"
localhash=$(rclone hashsum Dropbox "$stage" | awk 'NR==1{print $1}')
remotehash=$(jq -r ".Hashes.dropbox" "$d/$name.remote.json")
test -n "$localhash"; test "$localhash" = "$remotehash"
rclone moveto "$stage" "$remote" --immutable --checksum --log-level INFO
test ! -e "$stage"
if ! test -e "$d/$name.env"; then printf '%s\n' "$environment" > "$d/$name.env"; fi
entry=$(printf "%s\t%s" "$name" "$source")
if ! test -e "$d/prepared.tsv"; then touch "$d/prepared.tsv"; fi
if ! grep -Fx -- "$entry" "$d/prepared.tsv" >/dev/null; then
    printf '%s\n' "$entry" >> "$d/prepared.tsv"
fi
touch "$d/$name.verified"
echo "VERIFIED $name"; df -h /

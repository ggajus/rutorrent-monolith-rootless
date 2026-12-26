#!/bin/sh
# Exercise discovery and application without network access or a working tree edit.
set -eu
cd "$(dirname "$0")/.."
update=$PWD/scripts/update.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
export PATH="$tmp:$PATH"
cat >curl <<'STUB'
#!/bin/sh
case "$*" in
  *Novik/ruTorrent*) version=$RUT ;;
  *rakshasa/rtorrent*) version=$RT ;;
  *) exit 1 ;;
esac
printf '{"tag_name":"%s"}' "$version"
STUB
cat >git <<'STUB'
#!/bin/sh
[ "$*" = "ls-remote --exit-code https://github.com/rakshasa/libtorrent.git refs/tags/$RT" ] && [ "$LIB" = "$RT" ]
STUB
chmod +x curl git

printf 'ARG RUT_VER=v5.3.9\nARG RT_VER=v0.16.28\n' >Dockerfile
export RUT=v5.3.10 RT=v0.16.29 LIB=v0.16.28
if "$update"; then exit 1; fi
LIB=$RT
tag=$("$update")
[ "$tag" = v5.3.10-v0.16.29-r0 ]
"$update" "$tag"
grep -Fxq "ARG RUT_VER=$RUT" Dockerfile
grep -Fxq "ARG RT_VER=$RT" Dockerfile
RUT=v5.3.9
result=$("$update")
[ -z "$result" ]
if RT=v0.16.30-rc1 "$update"; then exit 1; fi
if "$update" "invalid-tag"; then exit 1; fi
echo "ok   - release discovery and Dockerfile updates"

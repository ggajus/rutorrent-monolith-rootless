#!/bin/sh
# Print a new release tag, or apply a previously resolved tag to this checkout.
set -eu

valid='v[0-9]+[.][0-9]+[.][0-9]+'
case "${1:-}" in *[!0-9vr.-]*) exit 1 ;; esac
if [ "$#" -eq 1 ]; then
  printf '%s\n' "$1" | grep -Eq "^${valid}-${valid}-r0$" || exit 1
  rt=${1#*-}
  sed -i -e "s/^ARG RUT_VER=.*/ARG RUT_VER=${1%%-*}/" \
         -e "s/^ARG RT_VER=.*/ARG RT_VER=${rt%-r0}/" Dockerfile
  exit
fi

latest() {
  current=$(sed -n "s/^ARG $1=//p" Dockerfile)
  release=$(curl -fsSL --retry 3 "https://api.github.com/repos/$2/releases/latest")
  candidate=$(printf '%s' "$release" | jq -er '.tag_name | strings')
  for version in "$current" "$candidate"; do
    case "$version" in *[!0-9v.]*) exit 1 ;; esac
    printf '%s\n' "$version" | grep -Eq "^$valid$" || exit 1
  done
  printf '%s\n' "$current" "$candidate" | sort -V | tail -1
}

rut=$(latest RUT_VER Novik/ruTorrent)
rt=$(latest RT_VER rakshasa/rtorrent)
if ! grep -Fxq "ARG RT_VER=$rt" Dockerfile; then
  # Both libraries are built from the same tag.
  git ls-remote --exit-code https://github.com/rakshasa/libtorrent.git "refs/tags/$rt" >/dev/null
elif grep -Fxq "ARG RUT_VER=$rut" Dockerfile; then
  exit 0
fi
echo "$rut-$rt-r0"

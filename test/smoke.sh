#!/bin/sh
# Smoke test: boots the image with the repo's rtorrent.custom and checks that
# rtorrent, nginx, php-fpm and ruTorrent work together.
# Usage: test/smoke.sh <image>   (DOCKER=podman test/smoke.sh <image> for podman)
# Everything runs through `exec` inside the container, so no ports or bind mounts are needed.
set -eu

IMAGE=${1:?usage: $0 <image>}
D=${DOCKER:-docker}
C=
custom=$(mktemp)
cd "$(dirname "$0")/.."

RT_VER=$(sed -n 's/^ARG RT_VER=v//p' Dockerfile)
RUT_VER=$(sed -n "s/^ARG RUT_VER=v//p" Dockerfile)

fails=0
pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; fails=$((fails + 1)); }
ex() { $D exec "$C" "$@"; }
cleanup() { [ -z "$C" ] || $D rm -f "$C" >/dev/null || true; }
trap 'cleanup; rm -f "$custom"' EXIT

rpc() { # rpc <method> [curl args...]  -> prints first scalar value of the response
  m=$1; shift
  ex curl -sf --max-time 5 "$@" -H 'Content-Type: text/xml' \
    -d "<?xml version=\"1.0\"?><methodCall><methodName>$m</methodName><params><param><value><string></string></value></param></params></methodCall>" \
    http://localhost:8080/RPC2 | sed -nE 's/.*<(string|i4|i8)>([^<]*)<.*/\2/p' | head -1
}

start() { # start [docker create args...]
  cleanup
  C=$($D create --network none "$@" "$IMAGE")
  # Append a sentinel so we can tell the whole custom file was parsed, not just its first lines
  { cat rtorrent.custom; echo 'trackers.numwant.set = 4242'; } > "$custom"
  chmod 644 "$custom"
  $D cp "$custom" "$C:/config/rtorrent.custom"
  $D start "$C" >/dev/null
}

wait_ready() { # wait_ready [curl args...]
  i=0
  until [ -n "$(rpc system.client_version "$@" 2>/dev/null)" ]; do
    i=$((i + 1))
    if [ $i -ge 30 ]; then
      echo "container did not become ready, logs:"; $D logs "$C" 2>&1 | tail -50
      exit 1
    fi
    sleep 1
  done
}

# --- No auth ---
start
wait_ready

[ "$(ex id -u)" = 1000 ] && pass "running as UID 1000" || fail "unexpected UID"
ex sh -ec "touch /config/probe /downloads/probe" && pass "writable data directories" || fail "data directories"
ex curl -sf --max-time 10 http://localhost:8080/js/webui.js | grep -Fq "version: \"$RUT_VER\"" && pass "ruTorrent $RUT_VER" || fail "ruTorrent version"

v=$(rpc system.client_version)
[ "$v" = "$RT_VER" ] && pass "rtorrent version $v" || fail "rtorrent version: got '$v', want '$RT_VER'"

v=$(rpc trackers.numwant)
[ "$v" = 4242 ] && pass "rtorrent.custom fully imported" || fail "rtorrent.custom not fully imported (numwant='$v')"

ex curl -sf --max-time 10 http://localhost:8080/ | grep -Fq js/webui.js && pass "web UI served" || fail "web UI not served"

# getplugins.php runs ruTorrent's diagnostics and every plugin's init; failures show up as noty(...,'error')
out=$(ex curl -sf --max-time 10 http://localhost:8080/php/getplugins.php) || fail "getplugins.php failed"
errs=$(printf %s "$out" | grep -o "noty([^;]*,'error')" || true)
[ -z "$errs" ] && pass "ruTorrent plugins init without errors" || fail "ruTorrent plugin errors: $errs"

# Upload a minimal torrent through ruTorrent (PHP -> rtorrent over SCGI, writes into /config)
info='d6:lengthi5e4:name9:smoke.txt12:piece lengthi16384e6:pieces20:aaaaaaaaaaaaaaaaaaaae'
hash=$(printf %s "$info" | sha1sum | cut -c1-40 | tr a-f A-F)
ex sh -c "printf %s 'd4:info${info}e' > /tmp/smoke.torrent"
ex curl -sf --max-time 10 -o /dev/null -F torrent_file=@/tmp/smoke.torrent -F torrents_start_stopped=1 \
  http://localhost:8080/php/addtorrent.php || fail "addtorrent.php failed"
i=0
until ex curl -sf --max-time 10 -d mode=list http://localhost:8080/plugins/httprpc/action.php | grep -q "$hash"; do
  i=$((i + 1)); [ $i -ge 10 ] && break; sleep 1
done
[ $i -lt 10 ] && pass "torrent added via ruTorrent" || fail "torrent not visible in ruTorrent list"

logs=$($D logs "$C" 2>&1)
bad=$(printf %s "$logs" | grep -iE 'php (fatal|warning|parse)|\[error\]|\[emerg\]|\[crit\]|error in option file' || true)
[ -z "$bad" ] && pass "no errors in container logs" || fail "errors in container logs:
$bad"

# --- Basic auth ---
start -e HTTP_USERNAME=smoke -e HTTP_PASSWORD=s3cret
wait_ready -u smoke:s3cret

code=$(ex curl -s --max-time 10 -o /dev/null -w '%{http_code}' http://localhost:8080/)
[ "$code" = 401 ] && pass "auth: anonymous web UI rejected" || fail "auth: anonymous web UI got $code"
code=$(ex curl -s --max-time 10 -o /dev/null -w '%{http_code}' -d x http://localhost:8080/RPC2)
[ "$code" = 401 ] && pass "auth: anonymous RPC2 rejected" || fail "auth: anonymous RPC2 got $code"
code=$(ex curl -s --max-time 10 -o /dev/null -w '%{http_code}' -u smoke:s3cret http://localhost:8080/)
[ "$code" = 200 ] && pass "auth: credentials accepted" || fail "auth: credentials got $code"

[ $fails -eq 0 ] && echo "all checks passed" || { echo "$fails check(s) failed"; exit 1; }

#!/bin/sh
# Exercise a real transfer without a public tracker, peers or published ports.
set -eu
image=${1:?usage: test/transfer.sh <image>}
D=${DOCKER:-docker}

cleanup() {
  if [ "$?" -ne 0 ]; then
    "$D" logs "$client" || true
  fi
  "$D" rm -fv "$client" >/dev/null || true
}

rpc() {
  "$D" exec "$client" curl -fsS --max-time 5 -H 'Content-Type: text/xml' \
    -d "<methodCall><methodName>$1</methodName><params><param><value><string>$hash</string></value></param>${2:-}</params></methodCall>" \
    http://localhost:8080/RPC2
}

wait_complete() {
  for i in $(seq 1 30); do
    if rpc d.complete | grep -Eq '<(i4|i8|int)>1<'; then return; fi
    if [ "$1" = download ] && [ $((i % 5)) -eq 1 ]; then
      rpc add_peer "<param><value><string>127.0.0.1:50001</string></value></param>" >/dev/null
    fi
    sleep 1
  done
  echo "Timed out waiting for $1"
  rpc d.message
  exit 1
}

client=$("$D" run -d --network none "$image")
trap cleanup EXIT
hash=$("$D" exec "$client" php -r '
  $data = random_bytes(1048576);
  file_put_contents("/tmp/test.bin", $data);
  $info = "d6:lengthi1048576e4:name8:test.bin12:piece lengthi1048576e6:pieces20:".sha1($data, true)."e";
  file_put_contents("/tmp/test.torrent", "d4:info".$info."e");
  echo strtoupper(sha1($info));
')
# Run a second rTorrent on loopback with a separate download directory.
"$D" exec -d "$client" rtorrent -n \
  -o system.daemon.set=true,network.listen.port.set=50001,directory.default.set=/tmp,load.start=/tmp/test.torrent
"$D" exec "$client" curl -fsS --retry 5 --retry-connrefused --max-time 5 \
  http://localhost:8080/php/getplugins.php >/dev/null
"$D" exec "$client" curl -fsS -F torrent_file=@/tmp/test.torrent \
  http://localhost:8080/php/addtorrent.php >/dev/null
wait_complete download
"$D" exec "$client" cmp /tmp/test.bin /downloads/test.bin
echo "ok   - downloaded file matches seeder"

"$D" stop -t 20 "$client" >/dev/null
[ "$("$D" inspect --format '{{.State.ExitCode}}' "$client")" = 0 ]
"$D" start "$client" >/dev/null
wait_complete restart
echo "ok   - completed torrent restored after restart"

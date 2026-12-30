#!/bin/sh
# 专门测 YouTube 免登录新办法（SABR 版 yt-dlp + PO 令牌 + mweb）：
# 网页服务要把 SABR 版当第一个办法、参数带上 formats=duplicate/player_client=mweb、
# 令牌插件、QuickJS；不用 cookies 就能下完；SABR 失败时还能自动退回老办法。
# 用法：sh tests/test_sabr.sh
cd "$(dirname "$0")/.." || exit 1
command -v perl >/dev/null 2>&1 || { echo "没有 perl，跳过"; exit 0; }
command -v curl >/dev/null 2>&1 || { echo "没有 curl，跳过"; exit 0; }

T=$(mktemp -d)
PORT=${TEST_PORT:-18574}
B=http://127.0.0.1:$PORT
fail=0
ok() { printf 'ok %s\n' "$1"; }
bad() { printf 'FAIL %s\n' "$1" >&2; fail=1; }
check() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1 got [$2] want [$3]"; fi; }
has() { if printf '%s' "$2" | grep -q -- "$3"; then ok "$1"; else bad "$1: [$2] 里没有 [$3]"; fi; }

sed -n "/<<'YTDLP_WEB_SERVER_EOF'$/,/^YTDLP_WEB_SERVER_EOF$/p" install.sh | sed '1d;$d' > "$T/server.pl"
hash=$(perl -e 'print crypt("testpass1", "\$6\$testsalt\$")')
mkdir -p "$T/bin" "$T/pot-pl" "$T/plugins"
cp tests/fake-ffmpeg.sh "$T/bin/ffmpeg"
cp tests/fake-ffmpeg.sh "$T/bin/ffprobe"
chmod +x "$T/bin/ffmpeg" "$T/bin/ffprobe"
printf '#!/bin/sh\necho bgutil-pot 0.8.1\n' > "$T/pot-bin"; chmod +x "$T/pot-bin"
cat > "$T/web.conf" <<CONF
port=$PORT
listen=127.0.0.1
user=admin
pass_hash=$hash
data=$T/data
ytdlp=$PWD/tests/fake-ytdlp.sh
sabr=$PWD/tests/fake-sabr.sh
js=quickjs:/usr/local/bin/qjs
pot=$T/pot-bin
pot_plugins=$T/pot-pl
cookies=$T/cookies.txt
plugins=$T/plugins
ffmpeg=$T/bin/ffmpeg
log=$T/server.log
grace=2
sweep_secs=2
min_free_mb=10
CONF
FAKE_LOG=$T/calls.log perl "$T/server.pl" "$T/web.conf" >> "$T/server.log" 2>&1 &
spid=$!
cleanup() {
  kill "$(cat "$T/data/state/server.pid" 2>/dev/null || echo "$spid")" 2>/dev/null
  sleep 1
  rm -rf "$T"
}
trap cleanup EXIT INT TERM

i=0
until curl -s --noproxy 127.0.0.1 "$B/health" 2>/dev/null | grep -q 'ytdlp-web ok'; do
  i=$((i + 1))
  [ "$i" -gt 50 ] && { cat "$T/server.log"; bad "网页没启动"; exit 1; }
  sleep 0.2
done
ok health

C="curl -s --noproxy 127.0.0.1 -m 20"
J=$T/jar
check login-ok "$($C -c "$J" -o /dev/null -w '%{http_code}' -d 'user=admin&pass=testpass1' "$B/login")" 302
add() { $C -b "$J" -H 'X-YTW: 1' --data-urlencode "url=$1" -d "q=${2:-mac}" "$B/api/add"; }
job_id() { sed -n 's/.*"id":"\([0-9a-f]*\)".*/\1/p'; }
wait_job() {
  n=0
  while [ "$n" -lt 100 ]; do
    js=$($C -b "$J" "$B/api/jobs" | perl -ne 'while(/(\{"[^{}]*?"id":"'"$1"'"[^{}]*\})/g){print $1}')
    case "$js" in
      *'"state":"done"'*|*'"state":"error"'*) printf '%s' "$js"; return 0 ;;
    esac
    n=$((n + 1))
    sleep 0.3
  done
  printf '%s' "$js"
}

# 1) 旧办法会要求 cookies 的“被拦”视频：SABR 第一个办法直接下完，全程没有 cookies 文件
id=$(add 'https://www.youtube.com/watch?v=botbotbotbo' | job_id)
[ -n "$id" ] && ok add || bad add
js=$(wait_job "$id")
has sabr-done "$js" '"state":"done"'
has sabr-sticky "$(cat "$T/data/state/sticky" 2>/dev/null)" 'key=sabr'
[ -f "$T/data/jobs/$id/免登录测试视频.mp4" ] && ok sabr-file || bad sabr-file
if [ -e "$T/cookies.txt" ]; then bad sabr-no-cookies; else ok sabr-no-cookies; fi
first=$(head -n 1 "$T/calls.log")
check sabr-called-first "$(printf '%s' "$first" | grep -c 'youtube:formats=duplicate;player_client=mweb')" 1
has sabr-args-mweb "$first" 'youtube:formats=duplicate;player_client=mweb'
has sabr-args-pot "$first" "youtubepot-bgutilcli:cli_path=$T/pot-bin"
has sabr-args-js "$first" 'quickjs:/usr/local/bin/qjs'
has sabr-log-method "$(cat "$T/data/jobs/$id/log")" 'SABR'

# 2) SABR 这次失败：自动换回老办法，不影响出片
mark=$(wc -l < "$T/calls.log" | tr -d ' ')
id=$(add 'https://www.youtube.com/watch?v=sabrfail01' | job_id)
js=$(wait_job "$id")
has fallback-done "$js" '"state":"done"'
has fallback-sticky "$(cat "$T/data/state/sticky" 2>/dev/null)" 'key=direct'
tailcalls=$(tail -n +"$((mark + 1))" "$T/calls.log")
check fallback-sabr-tried "$(printf '%s\n' "$tailcalls" | grep -c 'youtube:formats=duplicate;player_client=mweb')" 1
check fallback-direct-tried "$(printf '%s\n' "$tailcalls" | grep -v 'youtube:formats=duplicate' | grep -c 'https://www.youtube.com/watch?v=sabrfail01')" 1

# 3) 设了代理出口：SABR 优先走代理，仍然不用 cookies
has px-save "$($C -b "$J" -H 'X-YTW: 1' --data-urlencode 'url=socks5://127.0.0.1:7890' "$B/api/proxy")" '"ok":true'
mark=$(wc -l < "$T/calls.log" | tr -d ' ')
id=$(add 'https://www.youtube.com/watch?v=botproxy002' | job_id)
js=$(wait_job "$id")
has px-sabr-done "$js" '"state":"done"'
pxcall=$(tail -n +"$((mark + 1))" "$T/calls.log" | grep -m 1 'youtube:formats=duplicate' || true)
has px-sabr-proxy "$pxcall" '--proxy socks5h://127.0.0.1:7890'
has px-sabr-sticky "$(cat "$T/data/state/sticky" 2>/dev/null)" 'key=sabr_proxy'

if [ "$fail" = 0 ]; then printf '\n全部通过。\n'; exit 0; fi
printf '\n有测试没通过。\n' >&2
exit 1

#!/bin/sh
# 假的 SABR 版 yt-dlp，只给 test_sabr.sh 用：
# 检查网页服务有没有把 SABR + mweb + PO 令牌插件 + JS 运行时都传对；
# 链接里带 sabrfail 时模拟失败，给后面的老办法接手。
for a in "$@"; do
  case "$a" in
    -U) echo "yt-dlp is up to date (fake sabr)"; exit 0 ;;
    --version) echo 2026.12.13.183948; exit 0 ;;
  esac
done
home=; url=; ext_yt=0; pot=0; plug=0; js=0; proxy=
prev=
for a in "$@"; do
  case "$prev" in
    --paths) case "$a" in home:*) home=${a#home:} ;; esac ;;
    --proxy) proxy=$a ;;
  esac
  case "$a" in
    *formats=duplicate\;player_client=mweb*) ext_yt=1 ;;
    youtubepot-bgutilcli:cli_path=*) pot=1 ;;
    --plugin-dirs) plug=1 ;;
    quickjs:*) js=1 ;;
  esac
  prev=$a
  url=$a
done
[ -n "${FAKE_LOG:-}" ] && echo "$@" >> "$FAKE_LOG"
[ "$ext_yt" = 1 ] && [ "$pot" = 1 ] && [ "$plug" = 1 ] && [ "$js" = 1 ] || {
  echo "ERROR: [youtube] SABR 参数不全"; exit 1; }
case "$url" in
  *sabrfail*) echo "ERROR: [youtube] abc: Sign in to confirm you're not a bot. Use --cookies"; exit 1 ;;
esac
echo "TITLE 免登录测试视频"
f="$home/免登录测试视频.mp4"
head -c 262144 /dev/urandom > "$f.part"
for p in 20 60 100; do echo "PROG $((p * 2621)) 267000 NA 1048576.5 1"; sleep 0.1; done
mv "$f.part" "$f"
echo "POST Merger"
echo "FILE $f"

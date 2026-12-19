# yt-dlp 网页一键脚本：贴链接，视频先留在 VPS

下好以后先留在 VPS。点「保存到本地」才下载到你正在用的电脑，浏览器完整收下后再删掉 VPS 上的文件。画质可以选：Mac 能直接播放、最高画质、720p、480p、360p、240p、144p，或者只要声音（m4a、mp3）。

## 下载速度与线路

- **平时不限速。** 正常下载不再有 512K/1M 的人为限速；只有内存真的不够、进程被系统杀掉后，才会自动切到 512KB/s 的救急模式保命，任务恢复后照常全速。
- **多连接跑满带宽。** 安装脚本会顺手装上可选的 `aria2c`：同一个视频直链拆成最多 16 段同时拉，YouTube、B 站、抖音、小红书、TikTok、推特、Instagram 等直接下载都走它。装不上也不影响使用，yt-dlp 自带的 HLS/DASH 分片下载照样 16 路并发（内存越小自动少开几路）。
- **加速器坏了不误判。** `aria2c` 某条线路失败时，会立刻在同一条线路上退回 yt-dlp 内置下载器重试，不会把一次下载器故障当成平台拦截去乱换线路。
- **线路记 30 天。** 每个平台上次成功的线路排第一并记住 30 天（B 站也记）；双栈机器上非 YouTube 平台先走 IPv4、再试 IPv6、WARP、cookies，后续直接进下载，不再每次从头试错。B 站分轨在内置下载器下保留分块 Range，避免节点返回 HTTP 567。
- **保存到本地也更快。** 发给浏览器的读块从 256KB 提到 1MB，关闭 Nagle 等待并加大 TCP 发送缓冲，断点续传不变。
- **WARP 线路能真正打开了。** 修复端口探测把「连接被拒绝」误判成端口已开、导致 wireproxy 从未启动、YouTube 一直卡在「正在打开 Cloudflare WARP 线路」的问题。现在会先起 wireproxy 再用 `warp=on` 验证隧道，清掉上次残留的死代理，探测超时放宽到 10 秒 × 3 次；WARP 走内置下载器（aria2c 不支持 SOCKS5）。
- **YouTube 多两种过拦办法。** 客户端方法补上 `tv_samsung`、`visionos`，并新增「浏览器指纹（Chrome）+ 网页客户端」方法；被拦时按顺序多试几个，仍不行就上传 cookies。
- **页面精简。** 去掉了侧栏的「服务运行中 / yt-dlp 版本 / 硬盘剩余」状态卡和页面底部的长状态行。

同一台 VPS 上还装了 [文件传输（minishare）](https://github.com/imthnio/wenjianchuanshu) 1.7.0 以上时，「保存到本地」旁边会多一个「上传到文件传输」：选一个分享（比如「动态壁纸」），视频直接放进去，传完就从这里删掉。不用做任何设置。

B 站支持普通 BV、av 视频和分享短链接。下载分 P 时请保留链接里的 `?p=2` 等参数。默认优先下载单个 MP4，失败后会尝试分开下载画面和声音再合并。选 480p 或更低画质、只要声音时，装有 ffmpeg 的服务器会优先使用分轨下载。实际可用画质取决于 B 站返回的内容。

## 安装（用 root 运行，一行）

```sh
sh -c 'c(){ command -v "$1" >/dev/null 2>&1; }; c curl || c wget || { for pm in "apk add --no-cache" "apt-get install -y" "dnf install -y" "yum install -y" "pacman -Sy --noconfirm" "zypper --non-interactive install" "opkg install"; do b=${pm%% *}; c $b || continue; [ "$b" = apt-get ] && { apt-get update -qq 2>/dev/null || sudo apt-get update -qq 2>/dev/null; }; $pm curl wget ca-certificates 2>/dev/null || sudo $pm curl wget ca-certificates 2>/dev/null; break; done; c curl || c wget || { echo "装不上 curl / wget，请手动装一个"; exit 1; }; }; f=$(mktemp /tmp/ytdlp-install.XXXXXX) || exit 1; ok=""; for u in https://raw.githubusercontent.com/imthnio/videoxiazai/main/install.sh https://cdn.jsdelivr.net/gh/imthnio/videoxiazai@main/install.sh; do (wget -T 15 -t 1 -qO "$f" "$u" || curl -fsSL --connect-timeout 8 --max-time 30 -o "$f" "$u") 2>/dev/null && [ -s "$f" ] && head -n 1 "$f" | grep -q "^#!/bin/sh" && grep -q ytdlp-onekey-begin "$f" && sh -n "$f" >/dev/null 2>&1 && { ok=1; break; }; done; [ -n "$ok" ] || { rm -f "$f"; echo "下载 install.sh 失败，请检查网络"; exit 1; }; sh "$f"; rc=$?; rm -f "$f"; exit "$rc"'
```

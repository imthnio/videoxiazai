# yt-dlp 网页一键脚本：贴链接，视频先留在 VPS

下好以后先留在 VPS。点「保存到本地」才下载到你正在用的电脑，浏览器完整收下后再删掉 VPS 上的文件。画质可以选：Mac 能直接播放、最高画质、720p、480p、360p、240p、144p，或者只要声音（m4a、mp3）。

- **v2.8.4 网页可保存多条代理出口。** 打开「代理出口」能看到已添加的代理，并标明当前正在使用的那一条；可以测试、切换或删除其中一条。密码仍然打码。
- **v2.8.3 进一步降低播放器解析的内存占用。** 嵌入播放器使用对应的精简脚本，减少小内存 VPS 上解析进程被系统终止的情况。
- **v2.8.2 修复小内存 VPS 下载 YouTube 失败。** 直连失败后单独尝试嵌入播放器，保留播放器网页，使用内置下载器下载分片。内存不超过 256 MB 的 amd64 机器优先试用 32 位 QuickJS，内核不支持时回退到原生版。
- **v2.8.1 公开视频优先免登录下载。** 即使上一条 YouTube 视频用过 cookies，下一条也先匿名下载。某个客户端找不到视频格式时会自动换下一种方式。旧 cookies 的失效标记不会再自动展开上传面板。
- **v2.8.0 增加 SABR 下载支持。** 组件可用时，先尝试 SABR 预发布版和自动 PO 令牌，再尝试其他客户端。YouTube 可能限制服务器的匿名请求，无法保证所有公网出口都能下载。年龄限制和会员内容仍需有权限的账号。详见 [yt-dlp 的 YouTube 说明](https://github.com/yt-dlp/yt-dlp/wiki/Extractors#youtube) 和 [mweb 格式变化](https://github.com/yt-dlp/yt-dlp/issues/17666)。
- **v2.7.0 强化 YouTube 无 cookie 下载。** 新增 `ios_producer` / `tv_simply` 与跳过网页（`player_skip=webpage,initial_data`）策略，去掉已失效的 `android_vr`；修复双栈机器没装 PO 令牌时跳过 IPv4 的问题；WARP 改为 `socks5h://` 远程解析、分别尝试 IPv6 与 IPv4 出口并增加多端点/备用 UDP 端口回退；网页新增「不用 cookies？设置代理出口」（支持一键测试、只限 root 读取、网页与日志自动脱敏）。




## 安装（用 root 运行，一行）

```sh
sh -c 'c(){ command -v "$1" >/dev/null 2>&1; }; c curl || c wget || { for pm in "apk add --no-cache" "apt-get install -y" "dnf install -y" "yum install -y" "pacman -Sy --noconfirm" "zypper --non-interactive install" "opkg install"; do b=${pm%% *}; c $b || continue; [ "$b" = apt-get ] && { apt-get update -qq 2>/dev/null || sudo apt-get update -qq 2>/dev/null; }; $pm curl wget ca-certificates 2>/dev/null || sudo $pm curl wget ca-certificates 2>/dev/null; break; done; c curl || c wget || { echo "装不上 curl / wget，请手动装一个"; exit 1; }; }; f=$(mktemp /tmp/ytdlp-install.XXXXXX) || exit 1; ok=""; for u in https://raw.githubusercontent.com/imthnio/videoxiazai/main/install.sh https://cdn.jsdelivr.net/gh/imthnio/videoxiazai@main/install.sh; do (wget -T 15 -t 1 -qO "$f" "$u" || curl -fsSL --connect-timeout 8 --max-time 30 -o "$f" "$u") 2>/dev/null && [ -s "$f" ] && head -n 1 "$f" | grep -q "^#!/bin/sh" && grep -q ytdlp-onekey-begin "$f" && sh -n "$f" >/dev/null 2>&1 && { ok=1; break; }; done; [ -n "$ok" ] || { rm -f "$f"; echo "下载 install.sh 失败，请检查网络"; exit 1; }; sh "$f"; rc=$?; rm -f "$f"; exit "$rc"'
```

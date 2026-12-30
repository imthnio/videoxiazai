# yt-dlp 网页一键脚本：贴链接，视频先留在 VPS

下好以后先留在 VPS。点「保存到本地」才下载到你正在用的电脑，浏览器完整收下后再删掉 VPS 上的文件。画质可以选：Mac 能直接播放、最高画质、720p、480p、360p、240p、144p，或者只要声音（m4a、mp3）。

- **v2.8.0 真正不用 cookies 下 YouTube。** 换成带 SABR 下载器的 yt-dlp 预发布版（维护者 bashonly/yt-dlp 的 sabr 分支），配合已装的自动 PO 令牌程序，走 YouTube 手机网页端（mweb）。就算 YouTube 把服务器 IP 判成机器人、提示「要求登录」，也能直接下到 1080p 完整画质，不需要账号或 cookies。老的免登录办法全部保留做后备；只有年龄限制、会员专属这类视频才需要 cookies。
- **v2.7.0 强化 YouTube 无 cookie 下载。** 新增 `ios_producer` / `tv_simply` 与跳过网页（`player_skip=webpage,initial_data`）策略，去掉已失效的 `android_vr`；修复双栈机器没装 PO 令牌时跳过 IPv4 的问题；WARP 改为 `socks5h://` 远程解析、分别尝试 IPv6 与 IPv4 出口并增加多端点/备用 UDP 端口回退；网页新增「不用 cookies？设置代理出口」（支持一键测试、只限 root 读取、网页与日志自动脱敏）。




## 安装（用 root 运行，一行）

```sh
sh -c 'c(){ command -v "$1" >/dev/null 2>&1; }; c curl || c wget || { for pm in "apk add --no-cache" "apt-get install -y" "dnf install -y" "yum install -y" "pacman -Sy --noconfirm" "zypper --non-interactive install" "opkg install"; do b=${pm%% *}; c $b || continue; [ "$b" = apt-get ] && { apt-get update -qq 2>/dev/null || sudo apt-get update -qq 2>/dev/null; }; $pm curl wget ca-certificates 2>/dev/null || sudo $pm curl wget ca-certificates 2>/dev/null; break; done; c curl || c wget || { echo "装不上 curl / wget，请手动装一个"; exit 1; }; }; f=$(mktemp /tmp/ytdlp-install.XXXXXX) || exit 1; ok=""; for u in https://raw.githubusercontent.com/imthnio/videoxiazai/main/install.sh https://cdn.jsdelivr.net/gh/imthnio/videoxiazai@main/install.sh; do (wget -T 15 -t 1 -qO "$f" "$u" || curl -fsSL --connect-timeout 8 --max-time 30 -o "$f" "$u") 2>/dev/null && [ -s "$f" ] && head -n 1 "$f" | grep -q "^#!/bin/sh" && grep -q ytdlp-onekey-begin "$f" && sh -n "$f" >/dev/null 2>&1 && { ok=1; break; }; done; [ -n "$ok" ] || { rm -f "$f"; echo "下载 install.sh 失败，请检查网络"; exit 1; }; sh "$f"; rc=$?; rm -f "$f"; exit "$rc"'
```

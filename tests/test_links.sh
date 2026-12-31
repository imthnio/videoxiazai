#!/bin/sh
# 不开网页、不联网，只测网页服务里的几个小函数：
# 从分享文字里挑网址、认平台、剥追踪参数、cookies 按平台分、英文报错翻成中文、zip 打包。
# 用法：sh tests/test_links.sh
cd "$(dirname "$0")/.." || exit 1
command -v perl >/dev/null 2>&1 || { echo "没有 perl，跳过"; exit 0; }
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT INT TERM
sed -n "/<<'YTDLP_WEB_SERVER_EOF'$/,/^YTDLP_WEB_SERVER_EOF$/p" install.sh | sed '1d;$d' > "$T/server.pl"
mkdir -p "$T/plugins"
WARP_PORT=$(perl -MIO::Socket::INET -e 'my $s=IO::Socket::INET->new(LocalAddr=>"127.0.0.1",LocalPort=>0,Listen=>1,ReuseAddr=>1,Proto=>"tcp") or exit 1; print $s->sockport')
cat > "$T/fake-wireproxy" <<'WP'
#!/usr/bin/env perl
use IO::Socket::INET;
my $port = $ENV{FAKE_WARP_PORT} or exit 1;
my $s = IO::Socket::INET->new(LocalAddr => '127.0.0.1', LocalPort => $port, Listen => 8, ReuseAddr => 1, Proto => 'tcp') or exit 1;
while (1) { my $c = $s->accept; close $c if $c; }
WP
chmod +x "$T/fake-wireproxy"
printf 'WGConfig = /dev/null\n\n[Socks5]\nBindAddress = 127.0.0.1:%s\n' "$WARP_PORT" > "$T/fake-warp.conf"
printf 'port=1\nuser=xiaoming\npass_hash=$6$x$y\ndata=%s/data\ncookies=%s/cookies.txt\nlog=%s/log\naria2c=/bin/sh\nplugins=%s/plugins\nwireproxy=%s/fake-wireproxy\nwarp_conf=%s/fake-warp.conf\nwarp_port=%s\nsabr=%s/sabr-bin\npot=%s/pot-bin\npot_plugins=%s/pot-pl\n' \
  "$T" "$T" "$T" "$T" "$T" "$T" "$WARP_PORT" "$T" "$T" "$T" > "$T/web.conf"
FAKE_WARP_PORT=$WARP_PORT YTDLP_WEB_NO_MAIN=1 T="$T" perl -e '
  @ARGV = ("$ENV{T}/web.conf");
  do "$ENV{T}/server.pl" or die "load: $@ $!";
  my $fail = 0;
  sub is { my ($n, $got, $want) = @_; $got = "" unless defined $got;
    if ($got eq $want) { print "ok $n\n" } else { print STDERR "FAIL $n got [$got] want [$want]\n"; $fail = 1 } }
  sub like { my ($n, $got, $re) = @_; $got = "" unless defined $got;
    if ($got =~ $re) { print "ok $n\n" } else { print STDERR "FAIL $n [$got] !~ $re\n"; $fail = 1 } }

  # 用户给的真分享文字
  my $dy = "6.99 复制打开抖音，看看【有点意思的作品】人和人的差距 # 搞笑 # 日常 https://v.douyin.com/qZn98J7Dp00/ 8\@5.com :2pm 03/21 fBt:/ Jvs:/";
  is("douyin-share", (check_url($dy))[0], "https://v.douyin.com/qZn98J7Dp00/");
  my $xhs = "一口气带你认识各种各样的楼 http://xhslink.cn/o/AahIzgf95oX 复制后打开【小红书】查看笔记！";
  is("xhs-share", (check_url($xhs))[0], "https://xhslink.cn/o/AahIzgf95oX");
  is("xhs-plat", platform_of("http://xhslink.cn/o/AahIzgf95oX"), "xhs");
  is("xhs-long-keep-token", (check_url("https://www.xiaohongshu.com/discovery/item/6ac217cf000000001500e6d8?type=video&xsec_token=CBB12x="))[0],
    "https://www.xiaohongshu.com/discovery/item/6ac217cf000000001500e6d8?type=video&xsec_token=CBB12x=");
  is("bili-clean", (check_url("https://www.bilibili.com/video/BV1tHaA6qEXL/?trackid=web_pegasus_0.router-web-pegasus-2479516-f6fct.1791128443880.967&spm_id_from=333.1007.tianma.3-4-10.click&vd_source=bb26ce30756da1f2b9de51fa1d1980d1"))[0],
    "https://www.bilibili.com/video/BV1tHaA6qEXL/");
  is("bili-page", (check_url("https://m.bilibili.com/video/BV1bK411W797?p=2&share_source=copy"))[0], "https://www.bilibili.com/video/BV1bK411W797/?p=2");
  is("bili-lower-bv", (check_url("https://www.bilibili.com/video/bv1tHaA6qEXL/?spm_id_from=333"))[0], "https://www.bilibili.com/video/BV1tHaA6qEXL/");
  is("bili-av", (check_url("https://www.bilibili.com/video/AV170001/?p=3"))[0], "https://www.bilibili.com/video/av170001/?p=3");
  is("bili-share-text", (check_url("【标题】 https://b23.tv/AbCdEf1"))[0], "https://b23.tv/AbCdEf1");
  is("bili-short-bare", (check_url("分享 bili2233.cn/aBc123"))[0], "https://bili2233.cn/aBc123");
  is("bili-mixed-av", (check_url("www.bilibili.com/video/Av170001/"))[0], "https://www.bilibili.com/video/av170001/");
  is("bili-plat", platform_of("https://b23.tv/AbCdEf1"), "bili");
  is("ig-clean", (check_url("https://www.instagram.com/p/Ddr-AMmDxqn/?stkn=MTl2emdjbXY4OGMxOQ=="))[0], "https://www.instagram.com/p/Ddr-AMmDxqn/");
  is("ig-plat", platform_of("https://www.instagram.com/p/Ddr-AMmDxqn/"), "ig");
  is("tiktok-short", (check_url("https://www.tiktok.com/t/ZPLR4LN5f/"))[0], "https://www.tiktok.com/t/ZPLR4LN5f/");
  is("tiktok-plat", platform_of("https://vm.tiktok.com/ZPLR4LN5f/"), "tiktok");
  is("x-clean", (check_url("https://x.com/vivienyxxx/status/2106683215293657589?s=46"))[0], "https://x.com/vivienyxxx/status/2106683215293657589");
  is("x-photo", (check_url("https://twitter.com/a/status/123/photo/1"))[0], "https://twitter.com/a/status/123");
  is("x-plat", platform_of("https://twitter.com/a/status/123"), "x");
  is("yt-same", (check_url("https://www.youtube.com/watch?v=dQw4w9WgXcQ&si=abc"))[0], "https://www.youtube.com/watch?v=dQw4w9WgXcQ&si=abc");
  is("yt-bare", (check_url("youtu.be/dQw4w9WgXcQ"))[0], "https://youtu.be/dQw4w9WgXcQ");
  is("yt-plat", platform_of("https://youtu.be/x"), "youtube");
  is("box-not-x", platform_of("https://dropbox.com/s/a"), "other");
  is("bare-not-x", extract_link("看看 inbox.com/abc"), "");
  is("trailing-punct", extract_link("链接：https://youtu.be/abc123。"), "https://youtu.be/abc123");
  is("trailing-paren", extract_link("(https://youtu.be/abc123)"), "https://youtu.be/abc123");
  like("no-url", (check_url("复制打开抖音，看看"))[1], qr/不像网址/);
  like("empty", (check_url("  "))[1], qr/粘贴/);
  like("yt-playlist", (check_url("https://www.youtube.com/playlist?list=PL1"))[1], qr/播放列表/);
  like("douyin-user", (check_url("https://www.douyin.com/user/MS4wLjAB"))[1], qr/主页/);

  # cookies 按平台
  is("ck-yt", cookie_plat(".youtube.com"), "youtube");
  is("ck-httponly", cookie_plat("#HttpOnly_.douyin.com"), "douyin");
  is("ck-xhs", cookie_plat("www.xiaohongshu.com"), "xhs");
  is("ck-bili", cookie_plat(".bilibili.com"), "bili");
  is("ck-x", cookie_plat(".x.com"), "x");
  is("ck-other", cookie_plat(".example.com"), "");
  my ($e1) = save_cookies(".example.com\tTRUE\t/\tFALSE\t0\ta\tb\n");
  like("ck-unknown", $e1, qr/认得出/);
  my ($e2, $n2) = save_cookies("#HttpOnly_.bilibili.com\tTRUE\t/\tFALSE\t0\tSESSDATA\tb\n.tiktok.com\tTRUE\t/\tFALSE\t0\tsid\tc\n");
  is("ck-save", $e2, "");
  is("ck-names", join(",", @$n2), "B站,TikTok");
  save_cookies(".bilibili.com\tTRUE\t/\tFALSE\t0\tbuvid3\tnew\n");
  my $ck = slurp("$ENV{T}/cookies.txt");
  like("ck-replace-plat", $ck, qr/buvid3/);
  is("ck-old-plat-gone", ($ck =~ /SESSDATA/ ? 1 : 0), 0);
  like("ck-other-kept", $ck, qr/tiktok/);
  is("has-ck-bili", has_cookies("bili"), 1);
  is("has-ck-yt", has_cookies("youtube"), 0);
  # 删除 cookies：不认识的平台名不能当成“全删”；只有明确不指定平台时才全部清空
  is("ck-del-bogus", delete_cookies("bogus"), 0);
  like("ck-del-bogus-kept", slurp("$ENV{T}/cookies.txt") || "", qr/buvid3/);
  like("ck-del-bogus-kept2", slurp("$ENV{T}/cookies.txt") || "", qr/tiktok/);
  is("ck-del-plat-ok", delete_cookies("tiktok"), 1);
  like("ck-del-plat-leaves-bili", slurp("$ENV{T}/cookies.txt") || "", qr/buvid3/);
  is("ck-del-all", delete_cookies(), 1);
  is("ck-del-all-gone", slurp("$ENV{T}/cookies.txt") || "gone", "gone");

  # 报错翻译
  is("cls-douyin", (classify("ERROR: [Douyin] 1: Fresh cookies (not necessarily logged in) are needed", 0, "douyin"))[0], "blocked");
  like("cls-douyin-msg", (classify("ERROR: [Douyin] 1: Fresh cookies (not necessarily logged in) are needed", 0, "douyin"))[1], qr/抖音/);
  is("cls-bili-cdn", (classify("ERROR: unable to download video data: HTTP Error 404: Not Found", 0, "bili"))[0], "blocked");
  is("cls-bili-page", (classify("ERROR: [ytweb] YTWEB_BAD_PAGE", 0, "bili"))[0], "fatal");
  is("cls-bili-412", (classify("ERROR: [BiliBili] x: Unable to download webpage: HTTP Error 412: Precondition Failed", 0, "bili"))[0], "blocked");
  is("cls-x-novideo", (classify("ERROR: [twitter] 1: No video could be found in this tweet", 0, "x"))[0], "no_video");
  like("cls-nomedia", (classify("ERROR: [ytweb] YTWEB_NO_MEDIA", 0, "x"))[1], qr/没有视频也没有图片/);
  like("cls-gone", (classify("ERROR: [ytweb] YTWEB_GONE", 0, "xhs"))[1], qr/删除/);
  like("cls-need", (classify("ERROR: [ytweb] YTWEB_NEED_COOKIES xhs login page", 0, "xhs"))[1], qr/小红书/);
  is("cls-need-hint", (classify("ERROR: [ytweb] YTWEB_NEED_COOKIES xhs login page", 0, "xhs"))[2], "cookies");
  like("cls-ig-login", (classify("ERROR: [Instagram] x: Requested content is not available, rate-limit reached or login required", 0, "ig"))[1], qr/Instagram/);
  like("cls-tiktok-ip", (classify("ERROR: [TikTok] 1: Your IP address is blocked from accessing this post", 0, "tiktok"))[1], qr/TikTok/);
  like("cls-geo", (classify("ERROR: [BiliBili] 1: This video is not available in your country (geo restricted)", 0, "bili"))[1], qr/国家/);
  like("cls-timeout", (classify("ERROR: [TikTok] 1: timed out", 0, "tiktok"))[1], qr/TikTok/);
  like("cls-yt-same", (classify("ERROR: [youtube] x: Sign in to confirm you’re not a bot", 0, "youtube"))[1], qr/YouTube 认为/);
  is("cls-extract-not-404", (classify("ERROR: [TikTok] 1: Unable to extract video url; not found", 0, "tiktok"))[0], "blocked");
  is("cls-oom", (classify("", 9, "bili"))[0], "fatal");
  like("cls-oom-msg", (classify("", 9, "youtube"))[1], qr/360p/);
  is("is-oom-sig9", is_oom("", 9), 1);
  is("is-oom-py", is_oom("Traceback: MemoryError", 0), 1);
  is("is-oom-normal", is_oom("ERROR: video unavailable", 0), 0);

  # 速度档：任何内存档位平时都不限速；只有 OOM 救急模式才限速 512K。
  {
    local $ENV{YTDLP_WEB_NO_TURBO} = 1;
    local $ENV{YTDLP_WEB_MEM_MB} = 1024;
    local $ENV{YTDLP_WEB_SWAP_MB} = 0;
    is("mem-lvl-1g", low_mem_level(), 0);
    is("base-1g-norate", (grep { $_ eq "--limit-rate" } base_args("/tmp")) ? 1 : 0, 0);
    like("base-1g-fast", join(" ", base_args("/tmp")), qr/--concurrent-fragments 16 --no-resize-buffer --buffer-size 1M/);
    is("base-1g-nodownloader", (grep { $_ eq "--downloader" } base_args("/tmp")) ? 1 : 0, 0);
  }
  {
    local $ENV{YTDLP_WEB_NO_TURBO} = 1;
    local $ENV{YTDLP_WEB_MEM_MB} = 256;
    local $ENV{YTDLP_WEB_SWAP_MB} = 512;
    is("mem-lvl-256", low_mem_level(), 1);
    like("base-256", join(" ", base_args("/tmp")), qr/--concurrent-fragments 12 --no-resize-buffer --buffer-size 512K/);
    is("base-256-norate", (grep { $_ eq "--limit-rate" } base_args("/tmp")) ? 1 : 0, 0);
  }
  {
    local $ENV{YTDLP_WEB_NO_TURBO} = 1;
    local $ENV{YTDLP_WEB_MEM_MB} = 64;
    local $ENV{YTDLP_WEB_SWAP_MB} = 512;
    is("mem-lvl-64-swap", low_mem_level(), 2);
    like("base-64-swap", join(" ", base_args("/tmp")), qr/--concurrent-fragments 8 --no-resize-buffer --buffer-size 128K/);
    is("base-64-swap-norate", (grep { $_ eq "--limit-rate" } base_args("/tmp")) ? 1 : 0, 0);
  }
  {
    local $ENV{YTDLP_WEB_NO_TURBO} = 1;
    local $ENV{YTDLP_WEB_MEM_MB} = 64;
    local $ENV{YTDLP_WEB_SWAP_MB} = 0;
    is("mem-lvl-64-noswap", low_mem_level(), 3);
    like("base-64-noswap", join(" ", base_args("/tmp")), qr/--concurrent-fragments 6 --no-resize-buffer --buffer-size 64K/);
    is("base-64-noswap-norate", (grep { $_ eq "--limit-rate" } base_args("/tmp")) ? 1 : 0, 0);
  }
  {
    local $ENV{YTDLP_WEB_NO_TURBO};
    delete $ENV{YTDLP_WEB_NO_TURBO};
    local $ENV{YTDLP_WEB_MEM_MB} = 1024;
    local $ENV{YTDLP_WEB_SWAP_MB} = 0;
    my @fast = base_args("/tmp");
    like("turbo-downloader", join(" ", @fast), qr/--downloader \/bin\/sh/);
    like("turbo-args", join(" ", @fast), qr/aria2c:--max-connection-per-server=16 --split=16 --min-split-size=1M/);
    my @emergency = base_args("/tmp", { ultra_low => 1 });
    like("emergency-rate", join(" ", @emergency), qr/--buffer-size 16K --concurrent-fragments 1 --http-chunk-size 512K --limit-rate 512K/);
    is("emergency-no-turbo", (grep { $_ eq "--downloader" } @emergency) ? 1 : 0, 0);
    my @native = base_args("/tmp", { no_turbo => 1 });
    is("turbo-fallback-native", (grep { $_ eq "--downloader" } @native) ? 1 : 0, 0);
    like("turbo-fallback-frags", join(" ", @native), qr/--concurrent-fragments 16/);
  }
  {
    local $ENV{YTDLP_WEB_NO_TURBO} = 1;
    local $ENV{YTDLP_WEB_MEM_MB} = 1024;
    is("turbo-env-off", (grep { $_ eq "--downloader" } base_args("/tmp")) ? 1 : 0, 0);
    delete $ENV{YTDLP_WEB_NO_TURBO};
  }
  # 线路顺序：双栈机器上非 YouTube 平台先 IPv4、再 IPv6；上次成功的线路 30 天内优先（含 B 站）。
  {
    local *has_global_ipv6 = sub { 1 };
    local $C{wireproxy} = "";
    local $C{cookies} = "$ENV{T}/no-such-cookies";
    local $C{plugins} = "$ENV{T}/plugins";
    local $C{ffmpeg} = "";
    mkdir "$ENV{T}/plugins";
    my @tk = grep { $_->{ok} } all_methods("tiktok");
    is("ip-order", join(",", map { $_->{key} } @tk[0, 1]), "ipv4,ipv6");
    is("ip-labels", join(",", map { $_->{ip} } @tk[0, 1]), "IPv4,IPv6");
    kv_write(sticky_file("tiktok"), { key => "ipv6", at => time - 10 * 86400 });
    is("sticky-10d", (method_order("tiktok", "mac"))[0]->{key}, "ipv6");
    kv_write(sticky_file("tiktok"), { key => "ipv6", at => time - 31 * 86400 });
    is("sticky-expired", (method_order("tiktok", "mac"))[0]->{key}, "ipv4");
    kv_write(sticky_file("bili"), { key => "ipv6", at => time });
    is("sticky-bili", (method_order("bili", "mac"))[0]->{key}, "ipv6");
    unlink sticky_file("tiktok"), sticky_file("bili");
  }
  {
    local $C{ffmpeg} = "/bin/sh";
    is("q-yt-nomerge", join(" ", quality_args("p480", "youtube", { no_merge => 1 })), "-f b -S vcodec:h264,res:480,acodec:aac --merge-output-format mp4");
  }

  # 方法表：YouTube 照旧以直接下载开头；其他平台每一步都写明走哪种网络
  {
    save_cookies(".youtube.com\tTRUE\t/\tTRUE\t2000000000\tSID\ttest\n");
    kv_write(sticky_file("youtube"), { key => "cookies", at => time });
    my @order = method_order("youtube", "mac");
    is("yt-public-first", $order[0]->{key}, "direct");
    is("yt-cookies-last", $order[-1]->{key}, "cookies");
    unlink sticky_file("youtube");
    delete_cookies("youtube");
  }
  is("yt-no-formats-fallback", (classify("ERROR: [youtube] abc: No video formats found!", 0, "youtube"))[0], "blocked");
  is("yt-bad-url-fatal", (classify("ERROR: [youtube] Incomplete YouTube ID", 0, "youtube"))[0], "fatal");
  my @yt = map { $_->{key} } all_methods("youtube");
  is("yt-methods", join(",", @yt[0..2]), "direct,embedded,noweb");
  my ($embedded) = grep { $_->{key} eq "embedded" } all_methods("youtube");
  is("yt-embed-no-turbo", $embedded->{no_turbo}, 1);
  is("yt-embed-anonymous", join(" ", @{$embedded->{args}}), "--no-cookies --no-cookies-from-browser --abort-on-unavailable-fragments --extractor-args youtube:player_client=web_embedded;player_js_variant=embed_es6,001>embed_es6_tcl");
  my ($ynw) = grep { $_->{key} eq "noweb" } all_methods("youtube");
  like("yt-noweb-clients", join(" ", @{$ynw->{args}}), qr/player_client=ios_producer,visionos;player_skip=webpage,configs,initial_data/);
  my ($ycl) = grep { $_->{key} eq "clients" } all_methods("youtube");
  like("yt-clients-new", join(" ", @{$ycl->{args}}), qr/ios_producer,.*tv_simply.*player_skip=webpage,initial_data/);
  is("yt-clients-no-dead-vr", (join(" ", @{$ycl->{args}}) =~ /android_vr/ ? 1 : 0), 0);
  {
    no warnings "redefine";
    local *has_global_ipv6 = sub { 1 };
    local $C{pot} = "";
    my ($y4) = grep { $_->{key} eq "ipv4" } all_methods("youtube");
    is("yt-ipv4-no-pot-ok", $y4->{ok}, 1);
    like("yt-ipv4-args", join(" ", @{$y4->{args}}), qr/--force-ipv4 .*player_skip=webpage,initial_data/);
  }
  my ($yw) = grep { $_->{key} eq "webimp" } all_methods("youtube");
  like("yt-webimp", join(" ", @{$yw->{args}}), qr/--impersonate chrome/);
  is("yt-webimp-clients", ($yw->{args}[-1] =~ /player_client=web_safari,web_embedded,web,tv_samsung,visionos/ ? 1 : 0), 1);
  my ($ywar) = grep { $_->{key} eq "warp" } all_methods("youtube");
  is("yt-warp-present", ($ywar ? 1 : 0), 1);
  is("yt-warp-mode", $ywar->{warp}, "ipv6");
  is("yt-warp-noturbo", $ywar->{no_turbo}, 1);
  like("yt-warp-proxy", join(" ", @{$ywar->{args}}), qr/--proxy socks5h:\/\/127\.0\.0\.1:$ENV{FAKE_WARP_PORT}/);
  is("yt-warp-no-pot", (join(" ", @{$ywar->{args}}) =~ /youtubepot/ ? 1 : 0), 0);
  my ($ywar4) = grep { $_->{key} eq "warp4" } all_methods("youtube");
  is("yt-warp4-present", ($ywar4 ? 1 : 0), 1);
  is("yt-warp4-mode", $ywar4->{warp}, "ipv4");
  like("yt-warp4-proxy", join(" ", @{$ywar4->{args}}), qr/--proxy socks5h:\/\/127\.0\.0\.1:$ENV{FAKE_WARP_PORT}/);
  # 有了 SABR 版 yt-dlp + PO 令牌程序：免登录新办法排最前面，带 mweb + SABR 提取参数
  {
    mkdir "$ENV{T}/pot-pl";
    open(my $sb, ">", "$ENV{T}/sabr-bin"); print $sb "#!/bin/sh\necho 2026.12.13.183948\n"; close $sb; chmod 0755, "$ENV{T}/sabr-bin";
    open(my $pb, ">", "$ENV{T}/pot-bin"); print $pb "#!/bin/sh\necho bgutil-pot 0.8.1\n"; close $pb; chmod 0755, "$ENV{T}/pot-bin";
    my @ys = map { $_->{key} } all_methods("youtube");
    is("yt-sabr-first", join(",", @ys[0..3]), "sabr,sabr_warp,sabr_warp4,direct");
    my ($ysb) = grep { $_->{key} eq "sabr" } all_methods("youtube");
    is("yt-sabr-bin", $ysb->{bin}, "$ENV{T}/sabr-bin");
    is("yt-sabr-flag", $ysb->{sabr}, 1);
    is("yt-sabr-noturbo", $ysb->{no_turbo}, 1);
    my $sa = join(" ", @{$ysb->{args}});
    like("yt-sabr-extractor", $sa, qr/youtube:formats=duplicate;player_client=mweb/);
    like("yt-sabr-pot-cli", $sa, qr/youtubepot-bgutilcli:cli_path=\Q$ENV{T}\/pot-bin\E/);
    like("yt-sabr-pot-dir", $sa, qr/--plugin-dirs \Q$ENV{T}\/pot-pl\E/);
    my ($ysw) = grep { $_->{key} eq "sabr_warp" } all_methods("youtube");
    is("yt-sabr-warp-mode", $ysw->{warp}, "ipv6");
    like("yt-sabr-warp-proxy", join(" ", @{$ysw->{args}}), qr/--proxy socks5h:\/\/127\.0\.0\.1:$ENV{FAKE_WARP_PORT}/);
    my ($ysw4) = grep { $_->{key} eq "sabr_warp4" } all_methods("youtube");
    is("yt-sabr-warp4-mode", $ysw4->{warp}, "ipv4");
    # 没有 PO 令牌程序时，SABR 办法不会出现（没令牌拿不到流，白试一次还慢）
    rmdir "$ENV{T}/pot-pl";
    my @ynp = map { $_->{key} } all_methods("youtube");
    is("yt-sabr-needs-pot", join(",", @ynp[0..2]), "direct,embedded,noweb");
    # 没有 SABR 版时，就算有 POT 也不会出现 SABR 办法
    mkdir "$ENV{T}/pot-pl";
    unlink "$ENV{T}/sabr-bin";
    my @yns = map { $_->{key} } all_methods("youtube");
    is("yt-sabr-needs-bin", join(",", @yns[0..2]), "direct,embedded,noweb");
    open($sb, ">", "$ENV{T}/sabr-bin"); print $sb "#!/bin/sh\necho 2026.12.13.183948\n"; close $sb; chmod 0755, "$ENV{T}/sabr-bin";
  }
  my ($xwar) = grep { $_->{key} eq "warp" } all_methods("xhs");
  is("xhs-warp-noturbo", $xwar->{no_turbo}, 1);
  like("xhs-warp-socks5h", join(" ", @{$xwar->{args}}), qr/--proxy socks5h:\/\//);
  my @xm = grep { $_->{ok} } all_methods("xhs");
  like("xhs-helper", join(",", map { $_->{helper} } @xm), qr/^(xhs,?)*$/);
  is("xhs-ip-label", (grep { !$_->{ip} } all_methods("tiktok")) ? "missing" : "ok", "ok");
  like("q-other", join(" ", quality_args("mac", "ig")), qr/vcodec\^=avc/);
  is("q-yt", join(" ", quality_args("mac", "youtube")), "-f b -S vcodec:h264,res,acodec:aac --merge-output-format mp4");

  # 代理工具：socks5 自动升级成 socks5h，密码脱敏，保存后排在 YouTube 办法最前面
  my ($px1, $pe1) = normalize_proxy("socks5://u:s3cr3t\@127.0.0.1:7890");
  is("px-norm-ok", $pe1, "");
  is("px-norm-upgrade", $px1, "socks5h://u:s3cr3t\@127.0.0.1:7890");
  is("px-norm-http", (normalize_proxy("HTTP://proxy.example.com:8080/"))[0], "http://proxy.example.com:8080");
  is("px-norm-v6", (normalize_proxy("socks5h://[::1]:1080"))[0], "socks5h://[::1]:1080");
  like("px-norm-bad-scheme", (normalize_proxy("ftp://1.2.3.4:21"))[1], qr/协议/);
  like("px-norm-bad-space", (normalize_proxy("http://1.2.3.4:8080 bad"))[1], qr/空格/);
  like("px-norm-bad-port", (normalize_proxy("http://1.2.3.4:99999"))[1], qr/端口/);
  is("px-mask", mask_proxy($px1), "socks5h://u:***\@127.0.0.1:7890");
  is("px-mask-token", mask_proxy("http://tok\@1.2.3.4:8080"), "http://***\@1.2.3.4:8080");
  is("px-redact-cmd", join(" ", redact_cmd("--proxy", $px1, "https://example.com")), "--proxy socks5h://u:***\@127.0.0.1:7890 https://example.com");
  my ($ps_err, $ps_mask) = save_proxy("socks5://alice:topsecret\@127.0.0.1:1080");
  is("px-save-ok", $ps_err, "");
  is("px-save-mask", $ps_mask, "socks5h://alice:***\@127.0.0.1:1080");
  is("px-yt-first", (all_methods("youtube"))[0]->{key}, "sabr_proxy");
  is("px-yt-second", (all_methods("youtube"))[1]->{key}, "sabr");
  {
    my @yp = all_methods("youtube");
    is("px-sabr-first", $yp[0]->{key}, "sabr_proxy");
    is("px-sabr-second", $yp[1]->{key}, "sabr");
    like("px-sabr-uses-px", join(" ", @{$yp[0]->{args}}), qr/--proxy socks5h:\/\/alice:topsecret\@127\.0\.0\.1:1080/);
  }
  my ($xpx) = grep { $_->{key} eq "proxy" } all_methods("xhs");
  is("px-xhs-ok", $xpx->{ok}, 1);
  my ($b_err, $b_mask) = save_proxy("http://bob:hunter2\@proxy.example:8080");
  is("px-add-second-ok", $b_err, "");
  is("px-add-second-mask", $b_mask, "http://bob:***\@proxy.example:8080");
  my @listed = list_proxies();
  is("px-list-count", scalar(@listed), 2);
  is("px-list-active", $listed[0], "socks5h://alice:topsecret\@127.0.0.1:1080");
  is("px-list-second", $listed[1], "http://bob:hunter2\@proxy.example:8080");
  is("px-active-still-first", active_proxy(), "socks5h://alice:topsecret\@127.0.0.1:1080");
  my $id_b = proxy_id($listed[1]);
  like("px-id-shape", $id_b, qr/^[0-9a-f]{8}$/);
  my ($u_err, $u_mask) = use_proxy($id_b);
  is("px-use-ok", $u_err, "");
  is("px-use-mask", $u_mask, "http://bob:***\@proxy.example:8080");
  is("px-active-after-use", active_proxy(), "http://bob:hunter2\@proxy.example:8080");
  my ($dup_err, $dup_mask) = save_proxy("socks5://alice:topsecret\@127.0.0.1:1080");
  is("px-dup-ok", $dup_err, "");
  is("px-dup-mask", $dup_mask, "socks5h://alice:***\@127.0.0.1:1080");
  is("px-dup-count", scalar(list_proxies()), 2);
  is("px-dup-becomes-active", active_proxy(), "socks5h://alice:topsecret\@127.0.0.1:1080");
  my @pub = proxy_list_public();
  is("px-public-count", scalar(@pub), 2);
  is("px-public-mask", $pub[0]{url}, "socks5h://alice:***\@127.0.0.1:1080");
  is("px-public-active", $pub[0]{active} ? 1 : 0, 1);
  is("px-public-no-secret", (grep { ($_->{url} || "") =~ /topsecret|hunter2/ } @pub) ? 1 : 0, 0);
  delete_proxy(proxy_id(active_proxy()));
  is("px-del-one-left", scalar(list_proxies()), 1);
  is("px-del-promotes", active_proxy(), "http://bob:hunter2\@proxy.example:8080");
  delete_proxy();
  is("px-del-gone", active_proxy(), "");
  {
    my $pf = "$ENV{T}/proxy.conf";
    open(my $bf, ">", $pf) or die $!;
    print $bf "# comment\nnot-a-proxy\nsocks5h://ok:pw\@127.0.0.1:1080\n\nhttp://good.example:8080\n";
    close $bf;
    my @kept = list_proxies();
    is("px-bad-line-count", scalar(@kept), 2);
    is("px-bad-line-active", active_proxy(), "socks5h://ok:pw\@127.0.0.1:1080");
    is("px-bad-line-second", $kept[1], "http://good.example:8080");
    delete_proxy();
  }
  {
    my $pf = "$ENV{T}/proxy.conf";
    open(my $bf, ">", $pf) or die $!;
    print $bf "socks5://alice:topsecret\@127.0.0.1:1080\n";
    close $bf;
    my @old = list_proxies();
    is("px-old-headerless-count", scalar(@old), 1);
    is("px-old-headerless-active", active_proxy(), "socks5h://alice:topsecret\@127.0.0.1:1080");
    my @oldpub = proxy_list_public();
    is("px-old-headerless-mask", $oldpub[0]{url}, "socks5h://alice:***\@127.0.0.1:1080");
    is("px-old-headerless-on", $oldpub[0]{active} ? 1 : 0, 1);
    delete_proxy();
  }
  {
    delete_proxy();
    for my $n (1 .. 20) {
      my ($e) = save_proxy("http://p$n.example:8080");
      is("px-cap-add-$n", $e, "") if $n == 1 || $n == 20;
    }
    is("px-cap-count", scalar(list_proxies()), 20);
    my ($cap_err) = save_proxy("http://p21.example:8080");
    is("px-cap-reject", $cap_err, "最多保存 20 条代理。");
    is("px-cap-still-20", scalar(list_proxies()), 20);
    delete_proxy();
  }

  # port_open 必须真的看连接有没有建立：带 Timeout 的 IO::Socket::INET 连被拒绝也会返回对象。
  # 端口没开时 warp_start 要自己拉起 wireproxy；这里用会监听端口的假 wireproxy 代跑，warp_ready 先假定通。
  {
    my $wp = $ENV{FAKE_WARP_PORT};
    is("port-closed-detect", port_open($wp), 0);
    no warnings "redefine";
    local *warp_ready = sub { 1 };
    my $wpid = warp_start("ipv6");
    is("warp-start-pid", (defined $wpid && $wpid > 0) ? 1 : 0, 1);
    is("warp-start-open", port_open($wp), 1);
    like("warp-conf-v6", slurp("$ENV{T}/data/state/wireproxy-ipv6.conf") || "", qr/ResolveStrategy = ipv6/);
    warp_stop($wpid) if defined $wpid && $wpid > 0;
    select(undef, undef, undef, 0.4);
    is("warp-start-closed", port_open($wp), 0);
    my $wpid4 = warp_start("ipv4");
    like("warp-conf-v4", slurp("$ENV{T}/data/state/wireproxy-ipv4.conf") || "", qr/ResolveStrategy = ipv4/);
    warp_stop($wpid4) if defined $wpid4 && $wpid4 > 0;
    select(undef, undef, undef, 0.4);
  }

  is("utf8-cut", utf8_prefix("abc中文", 5), "abc");
  is("utf8-boundary", utf8_prefix("abc中文", 6), "abc中");
  is("utf8-emoji", utf8_prefix("abc🎬", 6), "abc");
  # 自定义登录名（上面配置里是 xiaoming）要回填到登录页，不能写死 admin
  my $lp = page_login("");
  like("login-user-prefill", $lp, qr/value="xiaoming"/);
  is("login-user-no-hardcoded-admin", index($lp, qq(value="admin")) >= 0 ? 1 : 0, 0);
  # 磁盘空间查询不经过 shell：目录名带单引号也能正常算出数字，不会报语法错
  like("disk-free-ok", disk_free_mb("$ENV{T}"), qr/^\d+$/);
  my $qdir = "$ENV{T}/a" . chr(39) . "b";
  mkdir $qdir;
  like("disk-free-quote", disk_free_mb($qdir), qr/^\d+$/);
  # zip：标准格式，中文名
  mkdir "$ENV{T}/z"; open my $f, ">", "$ENV{T}/z/图1.jpg"; print $f "abc" x 1000; close $f;
  open $f, ">", "$ENV{T}/z/图2.jpg"; print $f "xyz"; close $f;
  is("zip-n", make_zip("$ENV{T}/z/a.zip", "$ENV{T}/z", "图1.jpg", "图2.jpg"), 2);
  is("zip-missing", make_zip("$ENV{T}/z/b.zip", "$ENV{T}/z", "图1.jpg", "不存在.jpg"), 0);
  is("crc", sprintf("%08x", crc32_update(0, "123456789")), "cbf43926");
  is("est-720", transcode_estimate(100, 720), 130);
  exit $fail;
' || exit 1
if command -v python3 >/dev/null 2>&1; then
  python3 - "$T/z/a.zip" <<'PY' || exit 1
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
assert z.testzip() is None
assert z.namelist() == ['图1.jpg', '图2.jpg'], z.namelist()
assert z.read('图1.jpg') == b'abc' * 1000
print('ok zip-python')
PY
fi
printf '\n全部通过。\n'

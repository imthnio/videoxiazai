#!/bin/sh
# 不联网测我们自己的 yt-dlp 插件（ytdlp_web.py）：用假的页面喂给它，看它挑的地址和文件名对不对。
# 需要 python3；不需要装 yt-dlp（用一个很小的假 yt_dlp 模块代替）。
# 用法：sh tests/test_plugin.sh
cd "$(dirname "$0")/.." || exit 1
command -v python3 >/dev/null 2>&1 || { echo "没有 python3，跳过"; exit 0; }
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT INT TERM
mkdir -p "$T/yt_dlp/extractor"
sed -n "/<<'YTDLP_WEB_PLUGIN_EOF'$/,/^YTDLP_WEB_PLUGIN_EOF$/p" install.sh | sed '1d;$d' > "$T/ytdlp_web.py"
: > "$T/yt_dlp/__init__.py"
: > "$T/yt_dlp/extractor/__init__.py"
cat > "$T/yt_dlp/utils.py" <<'PY'
class ExtractorError(Exception):
    def __init__(self, msg, expected=False):
        super().__init__(msg)
PY
cat > "$T/yt_dlp/extractor/common.py" <<'PY'
import re
class InfoExtractor:
    def _configuration_arg(self, key, default, *, ie_key):
        assert (key, ie_key) == ('mode', 'ytweb')
        return getattr(self, 'mode', default)
    def _match_valid_url(self, url):
        return re.match(self._VALID_URL, url)
    def _search_regex(self, pattern, string, name, default=None):
        m = re.search(pattern, string or '')
        return m.group(1) if m else default
PY
cd "$T" && python3 - <<'PY'
import json, sys
from ytdlp_web import YtdlpWebIE
from yt_dlp.utils import ExtractorError
fail = 0
def check(name, got, want):
    global fail
    if got == want: print('ok', name)
    else: print('FAIL', name, 'got', repr(got), 'want', repr(want), file=sys.stderr); fail = 1

class H:  # 假的网络回应
    def __init__(self, url): self.url = url

def douyin_page(item):
    data = {'loaderData': {'video_(id)/page': {'videoInfoRes': {'item_list': [item]}}}}
    return '<script>window._ROUTER_DATA = ' + json.dumps(data, ensure_ascii=False) + '</script>'

def run(item, link='https://www.douyin.com/video/7691993909329522314'):
    ie = YtdlpWebIE()
    ie._get = lambda url, vid, headers=None, note=None, fatal=True: (douyin_page(item), H(url))
    return ie._douyin(link)

play = {'url_list': ['https://aweme.snssdk.com/aweme/v1/playwm/?line=0&logo_name=aweme_diversion_search&ratio=720p&video_id=v0200abc']}
# 1) 没写描述：用「作者 的抖音 作品编号」；优先原分辨率（ratio=default），去水印
r = run({'aweme_id': '7691993909329522314', 'desc': '', 'author': {'nickname': 'glbl'},
         'video': {'play_addr': play, 'width': 496, 'height': 864, 'duration': 10055}})
check('dy-title-fallback', r['title'], 'glbl 的抖音 7691993909329522314')
best = max(r['formats'], key=lambda f: f.get('quality', 0))
check('dy-default-first', best['format_id'], 'nowm-default')
check('dy-nowm', '/playwm/' in best['url'], False)
check('dy-ratio-default', 'ratio=default' in best['url'], True)
check('dy-backup-1080p', any('ratio=1080p' in f['url'] for f in r['formats']), True)
check('dy-height', best['height'], 864)
# 2) 有描述：用描述，空白合并，最长 80 个字
r = run({'aweme_id': '1', 'desc': '  人和人的差距\n其实从小就开始了 #搞笑  ' + '长' * 100, 'author': {'nickname': 'x'},
         'video': {'play_addr': play}})
check('dy-title-desc', r['title'].startswith('人和人的差距 其实从小就开始了 #搞笑'), True)
check('dy-title-len', len(r['title']) <= 80, True)
# 3) 没作者也没描述
r = run({'aweme_id': '7', 'desc': '', 'video': {'play_addr': play}})
check('dy-title-noauthor', r['title'], '抖音 7691993909329522314')
# 4) 分享页给了 bit_rate 列表：都列出来，H.265 标成 hvc1
r = run({'aweme_id': '7', 'desc': 'a', 'video': {'play_addr': play, 'bit_rate': [
    {'gear_name': 'normal_1080_0', 'bit_rate': 3000000, 'is_h265': 1, 'play_addr': {'url_list': ['https://v/1080h265'], 'height': 1920}},
    {'gear_name': 'normal_720_0', 'bit_rate': 1500000, 'is_h265': 0, 'play_addr': {'url_list': ['https://v/720h264'], 'height': 1280}}]}})
codecs = {f['format_id']: f['vcodec'] for f in r['formats']}
check('dy-br-h265', codecs.get('br-normal_1080_0'), 'hvc1')
check('dy-br-h264', codecs.get('br-normal_720_0'), 'avc1')
# 5) 图文：多张图
r = run({'aweme_id': '7', 'desc': '图', 'images': [{'url_list': ['https://p/1.jpeg']}, {'url_list': ['https://p/2.jpeg']}]})
check('dy-images', (r['_type'], len(r['entries'])), ('playlist', 2))
# 5b) 没带问号的播放地址：自动用 ?ratio=default
r = run({'aweme_id': '7', 'desc': '无问号', 'video': {'play_addr': {'url_list': ['https://aweme.snssdk.com/aweme/v1/playwm/']}}})
check('dy-noquery-sep', r['formats'][0]['url'], 'https://aweme.snssdk.com/aweme/v1/play/?ratio=default')
# 6) 分享页没数据：报 YTWEB_NEED_COOKIES
ie = YtdlpWebIE()
ie._get = lambda url, vid, headers=None, note=None, fatal=True: ('<html>nothing</html>', H(url))
import ytdlp_web; ytdlp_web.time.sleep = lambda s: None
try:
    ie._douyin('https://www.douyin.com/video/7691993909329522314'); check('dy-need-cookies', 'no error', 'error')
except ExtractorError as e:
    check('dy-need-cookies', str(e).split()[0], 'YTWEB_NEED_COOKIES')

# 7) B站：优先走 web-interface/view JSON 接口（不碰 m.bilibili.com 验证码页）
ie = YtdlpWebIE()
ie._cookies = {}
ie._set_cookie = lambda dom, k, v: ie._cookies.update({k: v})
ie._get = lambda *a, **kw: (_ for _ in ()).throw(AssertionError('should not fetch m.bilibili.com when view API works'))
def fake_bili_json(url, vid, note=None, headers=None, fatal=True):
    if 'finger/spi' in url:
        return {'code': 0, 'data': {'b_3': 'B3', 'b_4': 'B4'}}
    if 'web-interface/view' in url:
        return {'code': 0, 'data': {'bvid': 'BV1CcuH6sESW', 'aid': 123, 'cid': 456, 'title': '测试B站视频', 'duration': 195}}
    if 'player/playurl' in url:
        return {'code': 0, 'data': {'quality': 64, 'durl': [{'url': 'https://cdn.bili/v.mp4', 'size': 9999}]}}
    return {}
ie._download_json = fake_bili_json
r = ie._bili('https://www.bilibili.com/video/BV1CcuH6sESW/')
check('bili-api-title', r['title'], '测试B站视频')
check('bili-api-url', r['formats'][0]['url'], 'https://cdn.bili/v.mp4')
check('bili-api-cookies', ie._cookies, {'buvid3': 'B3', 'buvid4': 'B4'})

# 8) B站：view 接口返回 -404 时直接报 YTWEB_GONE
ie = YtdlpWebIE()
ie._set_cookie = lambda *a: None
ie._download_json = lambda url, *a, **kw: {'code': -404} if 'web-interface/view' in url else {'code': 0, 'data': {}}
try:
    ie._bili('https://www.bilibili.com/video/BV1CcuH6sESW/'); check('bili-gone', 'no error', 'error')
except ExtractorError as e:
    check('bili-gone', str(e).split()[0], 'YTWEB_GONE')

# 分 P 的 cid、时长和名称要对应。失败时不能把第一 P 或第一段当成整条视频。
link = 'https://www.bilibili.com/video/BV1WebTest99/'
ie = YtdlpWebIE()
ie._set_cookie = lambda *a: None
ie._get = lambda *a, **kw: ('', H(link + '?p=2'))
pages = [{'cid': 1}, {'cid': 2, 'part': '第二集', 'duration': 42}]
media = {'dash': {'video': [
    {'baseUrl': 'https://cdn/v', 'id': 32, 'height': 480, 'codecs': 'avc1.64', 'bandwidth': 360000},
    {'id': 16}], 'audio': [{'base_url': 'https://cdn/a', 'id': 30280, 'codecs': 'mp4a.40.2'}]}}
requests = []
def parts_json(url, *args, **kwargs):
    requests.append(url)
    if 'web-interface/view' in url:
        return {'code': 0, 'data': {'cid': 1, 'title': '分集', 'pages': pages}}
    if 'player/playurl' in url:
        return {'code': 0, 'data': media}
    return {}
ie._download_json = parts_json
ie.mode = ['dash']
r = ie._bili('https://b23.tv/example')
check('bili-part', (r['title'], r['duration']), ('分集 P2 第二集', 42))
check('bili-cid', '&cid=2&' in requests[-1] and 'fnval=16' in requests[-1], True)
v, a = r['formats']
check('bili-dash-video', (v['height'], v['tbr'], v['acodec']), (480, 360, 'none'))
check('bili-dash-audio', (a['url'], a['ext'], a['vcodec']), ('https://cdn/a', 'm4a', 'none'))
check('bili-dash-ref', a['http_headers']['Referer'], 'https://www.bilibili.com/')
def expect_error(name, url, code):
    try:
        ie._bili(url)
        check(name, 'no error', code)
    except ExtractorError as e:
        check(name, str(e).split()[0], code)
expect_error('bili-page-range', link + '?p=3', 'YTWEB_BAD_PAGE')
pages[1].pop('cid')
expect_error('bili-page-no-cid', link + '?p=2', 'YTWEB_BILI_NO_STREAM')
ie.mode = ['mp4']
media = {'durl': [{'url': 'https://cdn/part1'}, {'url': 'https://cdn/part2'}]}
expect_error('bili-no-truncation', link, 'YTWEB_BILI_NO_STREAM')
media = {'durl': [{}]}
expect_error('bili-empty-stream', link, 'YTWEB_BILI_NO_STREAM')
ie.mode = ['low']
media = {'quality': 16, 'durl': [{'url': 'https://cdn/low'}]}
check('bili-low-height', ie._bili(link)['formats'][0]['height'], 360)
check('bili-low-query', '&qn=16&' in requests[-1], True)

sys.exit(fail)
PY
[ $? -eq 0 ] || exit 1
printf '\n全部通过。\n'

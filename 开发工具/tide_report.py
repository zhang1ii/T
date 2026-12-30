"""生成本地打开的海况对照、冲浪动作与音效试听页。仅使用 Python 标准库。

python3 开发工具/tide_report.py /absolute/path/to/output
将 weather_views.gd 和 surf_tricks_views.gd 的 shots 输出分别放到天气、冲浪子目录。
从 assets 自动生成试听海上音效.html。可选的混音子目录接收音频测试导出的 WAV。
根目录若有风雨与冲浪.mp4，会加入带章节的影片。
"""
import argparse
from html import escape
import json
import math
from pathlib import Path
import struct
import wave


VIEWS = {"tern": "燕鸥号", "mana": "玛纳码头", "spawn": "木筏视角"}
SKIES = {"clear": "晴朗", "cloudy": "多云", "rain": "阵雨", "storm": "雷暴", "flash": "闪电"}
TIMES = {"day": "白天", "dusk": "黄昏"}
EXTRAS = {"mana_pov_rain_paused_dusk": "阵雨中定格", "mana_help_rain_dusk": "驾驶帮助页"}
STEPS = {
    "00_south": ("抵达南湾", "在船上按 E 掌舵，再按 6 前往南湾长浪。"),
    "01_help": ("冲浪指南", "停船后按 E 上板，按 H 查看操作。"),
    "02_paddle": ("划水迎浪", "按住 W 划水，接近正在卷起的浪。"),
    "03_pop_up": ("起乘", "顺着浪向前滑行，观察双脚从趴板到站稳的过程。"),
    "04_charge": ("贴浪蓄力", "按住 Shift 压低重心，右手探向浪壁。"),
    "05_hand_side": ("指尖掠水", "侧面检查右手与水面的接触，以及指尖划出的水迹。"),
    "06_climb": ("攀上浪壁", "按 D 让板头朝向浪壁，借坡度抬高滑行线。"),
    "07_cutback": ("回切加速", "向上爬升后按 A，转向下切。"),
    "08_cutback_side": ("压板转弯", "从侧面观察身体倾斜、板沿切水和水花方向。"),
    "09_lip": ("浪肩起跳", "再次按 D 爬升，蓄力后在浪肩按空格，松开 Shift。"),
    "10_grab": ("空中抓板", "离开浪面后按住 E 抓板，按 D 开始转体。"),
    "11_spin_side": ("抓板转体", "从侧面观察抓板手势、收腿和空中朝向。"),
    "12_360": ("整圈落板", "板头接近前进方向时松开 D 和 E，屈膝吸收落板冲击。"),
    "13_clear": ("晴天滑行", "与下一张对照，观察同一时刻的能见度和光照。"),
    "14_rain": ("阵雨滑行", "保持游戏时间不变，切到阵雨。"),
    "15_off_axis": ("偏转过度", "第二次起跳后刻意只转半圈，保留错误的落板方向。"),
    "16_wipeout": ("失衡落水", "观察落板角度偏差导致的摔落与水花。"),
    "17_reboard": ("重新上板", "稍等片刻，角色重新趴回板上。"),
    "18_ride_again": ("再追一道浪", "按住 W 划水，在下一道可用的浪上重新起乘。"),
    "19_back": ("返回船上", "按 R 回到停船处，结束这次冲浪。"),
    "20_outer_rain": ("外海巨浪", "按 7 选择外海巨浪，沿航线抵达后，在阵雨中起乘。"),
    "21_outer_lip": ("外海起跳", "按住 Shift，朝外海的浪肩爬升，到达高处后按空格。"),
    "22_outer_spin": ("雨中转体", "腾空后抓板转体，观察浪壁与板底的间距。"),
    "23_outer_360": ("外海落板", "看准前进方向，完成整圈转体后顺浪落板。"),
}
MIXES = {
    "06_voyage": "玛纳码头出航与雷暴穿浪", "07_surf": "划水、切浪与浪管",
    "01_mana": "玛纳码头", "02_storm": "雷暴", "03_pause": "定格", "04_mute": "静音", "05_barrel": "浪管",
}
# Seek to the lead-in of each cue in ocean_audio_demo.gd. The actual recorded
# duration can differ slightly from the simulation time with the Dummy driver.
CUES = {
    "06_voyage": (24, [(2, "出航"), (5, "风雨"), (12, "雷声"), (20, "穿浪")]),
    "07_surf": (14, [(0, "划水"), (4, "浪管"), (6, "切浪"), (9, "起跳")]),
}


def check(ok, message):
    if not ok:
        raise ValueError(message)


def load(folder, keys):
    data = json.loads((folder / "shots.json").read_text(encoding="utf-8"))
    settings, shots = data["settings"], data["results"]
    check(settings["mode"] == "shots" and settings["sandbox"], f"{folder} 需要沙盒截图")
    check(not data["errors"], f"{folder} 截图回归有错误 {data['errors']}")
    check(set(keys) == set(shots), f"{folder} 截图清单不匹配 {set(keys) ^ set(shots)}")
    for key in keys:
        path = folder / (key + ".png")
        with path.open("rb") as f:
            header = f.read(24)
        check(header[:8] == b"\x89PNG\r\n\x1a\n" and len(header) == 24
              and list(struct.unpack(">II", header[16:])) == settings["window_px"], f"请检查原图 {path}")
    return settings, shots


def weather_data(folder):
    frames = {}
    groups = {}
    for view in VIEWS:
        for time in TIMES:
            groups[view, time] = [f"{view}_{sky}_{time}" for sky in SKIES if sky != "flash" or view == "tern"]
    settings, shots = load(folder, [key for group in groups.values() for key in group] + list(EXTRAS))
    for group in groups.values():
        base = shots[group[0]]
        for key in group:
            d = shots[key]
            for field in ("time_s", "eye", "direction", "fov", "boat", "dusk"):
                check(d[field] == base[field], f"{key} 与 {group[0]} 的 {field} 不一致")
            wind = math.hypot(*d["wind_m_s"])
            info = f"风速 {wind:.1f} m/s"
            if d["rain_instances"]:
                info += f"　雨线 {d['rain_instances']:,} 条"
            if "thunder_delay_s" in d:
                info += f"　预计 {d['thunder_delay_s']:.2f} 秒后传来雷声"
            frames[key] = info
    return settings, frames


def ride_data(folder):
    settings, shots = load(folder, STEPS)
    items = []
    for key, (title, note) in STEPS.items():
        d = shots[key]
        check(d["valid"], f"动作未通过检查 {key}")
        stats = ["侧拍" if d["view"] == "side" else "玩家视角", d["weather"]]
        if d.get("height_m", 0) > 0:
            stats.append(f"离浪 {d['height_m']:.2f} m")
            if d["spin_rad"]:
                stats.append(f"转体 {math.degrees(d['spin_rad']):.0f}°")
        if key in ("04_charge", "05_hand_side") and "finger_to_water_m" in d:
            stats.append(f"指尖与水面相差 {abs(d['finger_to_water_m']) * 1000:.1f} mm")
        if key.endswith("_360"):
            stats += [f"落板 {d['last_rotation_deg']}°", f"落板质量 {d['landing_quality']:.0%}"]
        if d.get("chain"):
            stats.append(f"{d['chain']} 连招")
        items.append([key, title, note, "　·　".join(stats)])
    clear, rain = shots["13_clear"], shots["14_rain"]
    for field in ("time_s", "eye", "direction", "fov", "boat", "dusk"):
        check(clear[field] == rain[field], f"南湾对照的 {field} 不一致")
    board = {
        key: f"游戏时间 {shots[key]['time_s']:.2f} 秒　冲浪板高度 {shots[key]['board'][1]:.2f} m"
        for key in ("13_clear", "14_rain")
    }
    return settings, items, board


def recordings(folder):
    long, short = [], []
    for stem, label in MIXES.items():
        path = folder / (stem + ".wav")
        if not path.is_file():
            continue
        with wave.open(str(path), "rb") as audio:
            seconds = audio.getnframes() / audio.getframerate()
        check(seconds > 0, f"空录音 {path}")
        if stem in CUES:
            duration, markers = CUES[stem]
            buttons = "".join(f'<button data-at="{t * seconds / duration:.2f}">{name}</button>' for t, name in markers)
            long.append(f'<div><h3>{label} · {seconds:.1f} 秒</h3>'
                        f'<audio controls preload="auto" aria-label="{label}" src="混音/{path.name}"></audio>'
                        f'<div class="row" role="group" aria-label="跳到{label}片段">{buttons}</div></div>')
        else:
            short.append(f'<a href="混音/{path.name}" target="_blank">{label} · {seconds:.2f} 秒</a>')
    content = '<h3>游戏内混音实录</h3><div class="tracks">' + "".join(long) + '</div>' if long else ""
    if short:
        content += '<details><summary>音量测试短样本，含定格与静音</summary><div class="row">' + "".join(short) + '</div></details>'
    return content


def selector(choices):
    return "".join(f'<option value="{key}">{label}</option>' for key, label in choices.items())


def film(root):
    name = "风雨与冲浪.mp4"
    if not (root / name).is_file():
        return "", ""
    chapters = [(0.0, "码头晴转雨"), (5.62, "燕鸥号穿浪"), (11.82, "南湾四连"), (20.48, "外海雨中抓板")]
    buttons = "".join(f'<button data-at="{time}">{label}</button>' for time, label in chapters)
    movie = f"""<section id="film"><header><div><h2>风雨与冲浪</h2>
<p>游戏原声 · 26 秒 · 含短暂闪电亮光。可直接跳至冲浪段落。</p></div>
<a href="{name}">打开影片 ↗</a></header>
<video controls playsinline preload="metadata" poster="冲浪/11_spin_side.png" src="{name}" aria-label="漂流小镇实机演示"></video>
<div class="row" aria-label="跳转到影片章节">{buttons}</div></section>"""
    return '<a href="#film">演示短片</a>', movie


def build(root):
    from tide_sounds import build_audio_page
    weather, frames = weather_data(root / "天气")
    surf, steps, board = ride_data(root / "冲浪")
    for key in ["window_px", "godot", "gpu", "driver", "renderer", "scale_3d"]:
        check(weather[key] == surf[key], f"两次截图的 {key} 不一致")
    x, y = weather["window_px"]
    setup = f"Godot {weather['godot']}　·　{weather['gpu']}　·　{weather['driver'].title()}　·　{x} × {y}　·　3D 缩放 {weather['scale_3d']:.0%}"
    controls = "".join(f'<button data-i="{i}"><b>{i+1:02}</b>{d[1]}</button>' for i, d in enumerate(steps))
    extras = "".join(f'<a target="_blank" href="天气/{k}.png">{v} ↗</a>' for k, v in EXTRAS.items())
    movie_link, movie = film(root)
    values = {
        "movie_link": movie_link, "movie": movie,
        "views": selector({**VIEWS, "surf": "南湾冲浪"}), "times": selector(TIMES),
        "skies": selector({k: v for k, v in SKIES.items() if k != "clear"}),
        "setup": escape(setup), "extras": extras, "steps": controls, "mix": recordings(root / "混音"),
        "payload": json.dumps([{**frames, **board}, steps], ensure_ascii=False, allow_nan=False).replace("<", "\\u003c"),
    }
    page = TEMPLATE
    for key, value in values.items():
        page = page.replace("@@" + key + "@@", value)
    build_audio_page(root / "试听海上音效.html")
    output = root / "index.html"
    output.write_text(page, encoding="utf-8")
    print(f"{len(frames) + len(EXTRAS)} 张天气实拍 · {len(steps)} 步冲浪回放 · {output}")


TEMPLATE = """<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>漂流小镇 · 冲浪 3.0 与海上天气</title>
<style>
:root{color-scheme:dark;--sea:#78e4c9;--faint:#aec6cf;--line:#2b4d5c;--paper:#0c2937;--ink:#ecf7fa;--split:46%}
*{box-sizing:border-box}body{margin:0;background:#071d2a;color:var(--ink);font:16px/1.6 system-ui,sans-serif}
main{width:min(1120px,92%);margin:auto;padding:27px 0 42px}
h1,h2,h3,p{margin:0}h1,h2{font-size:clamp(22px,3vw,32px);font-weight:650;line-height:1.35}
h3{font-size:18px;font-weight:600}b{font:600 13px ui-monospace,monospace;color:var(--sea);margin-right:.7em}
a{color:var(--sea);text-decoration:none}a:hover{text-decoration:underline}a,button,select,summary{cursor:pointer}
nav,footer,.row,header,.bar{display:flex;align-items:center;flex-wrap:wrap;gap:10px 19px}
nav,footer,header,.bar{justify-content:space-between}nav,footer,.row,.bar{font-size:14px}
nav{padding-bottom:22px;border-bottom:1px solid var(--line)}nav strong{letter-spacing:.1em;color:var(--sea)}
svg{vertical-align:-4px;margin-right:9px}header{margin:0 0 15px}p,footer,.bar,summary{color:var(--faint)}
p{font-size:15px;margin-top:7px}section{padding-top:34px}section+section,footer{margin-top:38px;border-top:1px solid var(--line)}
footer{padding-top:20px;font-size:13px}button,select{font:inherit;color:inherit;background:var(--paper);border:1px solid var(--line);border-radius:8px;padding:8px 11px}
button:hover,select:hover{border-color:var(--sea)}button[aria-pressed=true]{background:var(--sea);color:#082a31;border-color:var(--sea)}
button[aria-pressed=true] b{color:inherit}button:disabled{opacity:.44;cursor:default}
:focus-visible,.split:focus-within{outline:2px solid #f9cb87;outline-offset:3px}
img{width:100%;display:block}.split,.ride{position:relative;aspect-ratio:16/9;overflow:hidden;border-radius:12px;background:var(--paper)}
.split{max-width:1024px;margin:auto}.split img,.split input{position:absolute;inset:0;width:100%;height:100%;margin:0}
#left{clip-path:inset(0 calc(100% - var(--split)) 0 0)}
.split input{opacity:0;cursor:ew-resize;touch-action:pan-y}
.split i{position:absolute;left:var(--split);height:100%;width:2px;background:white;transform:translateX(-50%);pointer-events:none}
.split i:after{content:"‹  ›";white-space:pre;position:absolute;top:50%;left:50%;transform:translate(-50%,-50%);width:40px;height:40px;line-height:37px;text-align:center;background:white;color:#082a31;border-radius:50%;font:bold 23px/37px system-ui}
.split span{position:absolute;top:12px;padding:4px 12px;background:#051728ce;border-radius:6px;font-size:14px;pointer-events:none}
#ls{left:12px}#rs{right:12px}.bar{padding:10px 0 0;gap:5px 16px;font-size:13px;font-variant-numeric:tabular-nums}
.legend{max-width:1024px;margin:auto}.extras{margin-top:14px}.controls{gap:8px}.pair{display:grid;grid-template-columns:minmax(0,1fr) 250px;gap:17px}
#steps{display:grid;grid-template-columns:1fr 1fr;gap:5px;align-content:stretch}#steps button{text-align:left;font-size:14px;padding:6px 8px;white-space:nowrap}
#steps b{font-size:12px}.caption{margin-top:12px}.caption p{margin-top:4px}.count{font:15px ui-monospace,monospace;color:var(--sea)}
.tracks{display:grid;grid-template-columns:1fr 1fr;gap:14px;margin-top:12px}.tracks>div{min-width:0;border-radius:12px;padding:16px;background:var(--paper)}
.tracks h3{font-size:16px;font-weight:500}#sound>h3{margin-top:24px}
.tracks .row{gap:6px;margin-top:12px}.tracks button{padding:5px 10px;font-size:13px;color:var(--sea)}
video{width:100%;aspect-ratio:16/9;display:block;background:#05151d;border-radius:12px;margin-bottom:14px}audio{width:100%;height:40px;display:block;margin-top:13px}details{margin-top:16px;font-size:14px}summary{margin-bottom:8px}
.play{border-radius:8px;background:var(--sea);color:#052a34;padding:10px 18px;font-weight:650}
@media(max-width:890px){.pair{grid-template-columns:1fr}#steps{grid-template-columns:repeat(4,1fr)}.tracks{grid-template-columns:1fr}}
@media(max-width:590px){main{padding-top:18px}nav{padding-bottom:15px}.row{gap:7px 13px}.controls{gap:5px}
section{padding-top:25px}section+section,footer{margin-top:25px}.split i:after{width:32px;height:32px;font-size:18px;line-height:30px}
.split span{font-size:12px;padding:2px 8px}#steps{grid-template-columns:repeat(3,1fr)}#steps button{font-size:13px;padding:8px 4px}
select{padding:7px 5px}.caption p{font-size:14px}.bar{font-size:12px}header{gap:12px}.count{font-size:13px}}
@media(max-width:379px){#steps{grid-template-columns:1fr 1fr}}
</style></head>
<body><main>
<nav><strong><svg aria-hidden="true" width="33" height="21" viewBox="0 0 33 21" fill="none" stroke="currentColor" stroke-width="2"><path d="M1 13Q7 14 13 6T28 6Q21 4 22 10T32 14M1 18Q8 19 15 15Q25 20 32 18"/></svg>MANA　漂流小镇</strong>
<div class="row"><a href="#sea">天气对照</a><a href="#surf">冲浪 3.0</a><a href="#sound">音效试听</a>@@movie_link@@</div></nav>
<noscript>请启用 JavaScript 查看交互对照。原图保存在天气与冲浪目录中。</noscript>
<section id="sea">
<header><div><h1>同一片海，四种天气</h1><p>拖动分界线对比同一时刻的海况。游戏里按 Y 切换天气。</p></div>
<div class="row controls"><select id="view" aria-label="机位">@@views@@</select><select id="time" aria-label="时段">@@times@@</select><select id="sky" aria-label="右侧天气">@@skies@@</select></div></header>
<div class="split" id="split">
<img id="right" alt=""><img id="left" alt=""><i aria-hidden="true"></i>
<span id="ls">晴朗</span><span id="rs"></span>
<input id="balance" type="range" aria-label="左侧晴天占比" value="46" min="0" max="100"></div>
<div class="legend" aria-live="polite"><div class="bar"><a target="_blank" id="leftFile"></a><span id="leftData"></span></div>
<div class="bar"><a target="_blank" id="rightFile"></a><span id="rightData"></span></div></div>
<div class="row extras">玛纳码头 · 黄昏　@@extras@@</div>
</section>
<section id="surf"><header><div><h2>冲浪 3.0 · 从南湾到外海</h2><p>逐步查看抓板转体、落板与失衡重试的按键回放。</p></div>
<div class="row controls"><button id="prev">← 上一步</button><span class="count" id="counter"></span><button id="next">下一步 →</button></div></header>
<div class="pair"><div><a target="_blank" class="ride" id="rideFile" style="display:block"><img id="rider" alt=""></a>
<div class="caption" aria-live="polite"><h3 id="name"></h3><p id="note"></p><div class="bar"><span id="stats"></span><a target="_blank" id="raw">查看原图 ↗</a></div></div></div>
<div id="steps" role="group" aria-label="冲浪步骤">@@steps@@</div></div></section>
<section id="sound"><header><div><h2>海上的声音</h2><p>分轨听涌浪、浪花、阵风、落雨、远雷、船木和鱼线。游戏里按 M 切换静音。</p></div>
<a class="play" href="试听海上音效.html" target="_blank">试听 7 段原声 ↗</a></header>@@mix@@</section>
@@movie@@
<footer><span>@@setup@@</span><div class="row"><a href="天气/shots.json" target="_blank">天气记录 ↗</a><a href="冲浪/shots.json" target="_blank">冲浪记录 ↗</a></div></footer>
</main>
<script>
const [weather,steps]=@@payload@@;
const el=id=>document.getElementById(id);
const view=el('view'),time=el('time'),sky=el('sky'),balance=el('balance');
const label=select=>select.selectedOptions[0].text;
let saved;
function compare(){
  const tern=view.value==='tern', surf=view.value==='surf';
  if(surf){
    saved=[time.value,sky.value];
    time.value='day';sky.value='rain';
  }else if(saved){
    [time.value,sky.value]=saved;
    saved=null;
  }
  time.disabled=sky.disabled=surf;
  if(!tern&&sky.value==='flash')sky.value='storm';
  sky.querySelector('[value="flash"]').disabled=!tern;
  for(const side of ['left','right']){
    const left=side==='left', skyName=left?'晴朗':label(sky);
    const key=surf?(left?'13_clear':'14_rain'):[view.value,left?'clear':sky.value,time.value].join('_');
    const file=(surf?'冲浪/':'天气/')+key+'.png';
    el(side).src=file;
    el(side).alt=[label(view),label(time),skyName].join(' · ');
    el(side+'File').href=file;
    el(side+'File').textContent=skyName+'原图 ↗';
    el(side+'Data').textContent=weather[key];
  }
  el('rs').textContent=label(sky);
}
function slide(){
  el('split').style.setProperty('--split',balance.value+'%');
  el('ls').hidden=balance.value<21;
  el('rs').hidden=balance.value>79;
  balance.setAttribute('aria-valuetext','晴朗 '+balance.value+'%');
}
sky.value='storm';
for(const control of [view,time,sky])control.onchange=compare;
balance.oninput=slide;
compare();slide();
const buttons=Array.from(el('steps').querySelectorAll('button'));
let index=0;
function show(i){
  index=Math.max(0,Math.min(i,steps.length-1));
  const [key,title,note,stats]=steps[index];
  el('raw').href=el('rideFile').href=el('rider').src='冲浪/'+key+'.png';
  el('rider').alt=el('name').textContent=title;
  el('note').textContent=note;
  el('stats').textContent=stats;
  el('counter').textContent=String(index+1).padStart(2,'0')+' / '+steps.length;
  el('prev').disabled=index===0;
  el('next').disabled=index===steps.length-1;
  buttons.forEach((b,n)=>b.setAttribute('aria-pressed',String(n===index)));
}
buttons.forEach((b,i)=>b.onclick=()=>{
  show(i);
  if(el('rideFile').getBoundingClientRect().top<0)el('surf').scrollIntoView();
});
el('prev').onclick=()=>show(index-1);
el('next').onclick=()=>show(index+1);
el('surf').onkeydown=event=>{
  if(!['ArrowLeft','ArrowRight'].includes(event.key))return;
  event.preventDefault();
  show(index+(event.key==='ArrowRight'?1:-1));
  buttons[index].focus({preventScroll:true});
};
show(0);
const tracks=Array.from(document.querySelectorAll('audio,video'));
tracks.forEach(track=>track.onplay=()=>tracks.forEach(other=>{if(other!==track)other.pause()}));
document.querySelectorAll('button[data-at]').forEach(button=>button.onclick=()=>{
  const track=button.parentElement.previousElementSibling;
  track.currentTime=Number(button.dataset.at);
  track.play().catch(()=>track.focus());
});
</script></body></html>
"""


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, help="包含天气和冲浪截图的目录")
    try:
        build(parser.parse_args().root)
    except (OSError, ValueError, KeyError, wave.Error) as exc:
        parser.error(str(exc))

"""Create an offline gallery in the --graphics output directory of sea_checks.py.

    python3 开发工具/sea_gallery.py /absolute/path/to/mana-check-xxxx

Only gallery.html is written. Keep it alongside summary.json when moving the report.
"""
import argparse
import json
import re
import struct
from collections import Counter
from html import escape
from pathlib import Path
from urllib.parse import quote


GROUPS = {
    "boat_scene": ("离舵与下锚", "两艘船按相同顺序离舵、下锚、定格，再从纸质海图选择航点。"),
    "tern": ("燕鸥号", "按 Z 切换跟船距离。到达外海后，从船边上板。"),
    "surf": ("南湾冲浪", "从选航点到冲浪后回船，按实机操作顺序排列。"),
    "fishing_views": ("抛竿与沉漂", "浮漂高度以当时的水面为零。正值表示露出水面，负值表示已经下沉。"),
    "ocean_gust": ("浪尖飞沫", "固定镜头和海洋时间，沿礁线施加 15 米/秒的局部风，再撤去。留意浪尖水雾。读数是画面采样点相对首图的平均 RGB 差。"),
    "boat_occlusion": ("浪唇遮挡", "在四趟穿浪中抽取容易遮挡驾驶视线的帧。舱顶读数为采样区内识别出的红色点数，低于 35 点需复查。"),
    "surf_port": ("工坊与相册", "选择浪区，查看操作，定格拍照并在相册中回看。"),
    "story": ("三港故事", "从出海、上岛到交付照片和父女合影。"),
    "seat": ("坐姿", "四处座位向下看，核对腿部姿态和接触位置。"),
    "sun": ("光照角度", "太阳高度固定为 41°，分别从甲板、屋前和岸边观察三个方位角。"),
}
CAPTIONS = {
    "boat_scene": {ship + "_" + k: vessel + " · " + action
                   for ship, vessel in (("Raft", "木筏"), ("Tern", "燕鸥号"))
                   for k, action in (("drifting", "熄火漂流"), ("anchored", "下锚"), ("still", "定格"),
                                     ("map", "纸质海图"), ("course", "恢复领航"))},
    "tern": {"chase": "近距离跟船", "wide": "远距离跟船", "offshore": "外海冲浪"},
    "surf": {"00_deck": "甲板", "01_chart": "选航点", "02_sailing": "领航", "03_arrival": "抵达南湾",
             "04_waiting": "等浪", "05_paddle": "划水", "06_stand": "起乘", "07_tube": "进入浪管",
             "08_air": "腾空", "09_cut": "回切", "09_high_line": "沿浪壁爬升", "09_drop": "下切",
             "10_sunset": "日落", "11_spill": "落水", "11_remount": "重新上板", "12_again": "再乘一道浪",
             "13_return": "回到船上"},
    "surf_port": {"01_workshop": "冲浪工坊", "02_help": "查看操作", "03_photo": "定格拍摄", "04_album": "相册回看"},
    "story": {"qa_chart": "展开海图", "qa_helm": "掌舵", "qa_deck": "码头甲板", "qa_sina": "与西娜交谈",
              "qa_bench": "码头长椅", "qa_landing": "走进村庄", "qa_photo": "灯塔取景", "qa_giving": "送出照片",
              "qa_tug": "拖船启程", "qa_reunion": "父女重聚", "qa_bell": "门外摇铃", "qa_portrait": "父女合影",
              "qa_keepsake": "照片留念"},
    "seat": {"rest1": "船尾", "rest2": "奥诺躺椅", "rest3": "码头长椅", "rest4": "沙滩长椅"},
    "sun": {view + str(deg): f"{label} · 方位角 {deg}°"
            for view, label in (("solar", "甲板"), ("house", "屋前"), ("sea", "岸边"))
            for deg in (123, -122, 72)},
    "ocean_gust": {"before": "原有海风", "wind": "加入局部风", "restored": "撤去局部风"},
    "fishing_views": {prefix + "_" + key + "_" + light: f"{fish} · {action} · {period}"
                      for prefix, fish, dusk in (("silver", "银鳞沙丁", False), ("amber", "金背鰤", True))
                      for key, action in (("aim", "瞄准"), ("cast", "抛竿"), ("float", "漂浮"),
                                          ("bite", "咬钩"), ("held", "鱼获"))
                      for light, period in (("day", "白天"), ("dusk", "黄昏"))
                      if key == "held" or (light == "dusk") == dusk},
}
TRACES = ("高速正向", "高速反向", "低速正向", "低速反向")


def png_size(file):
    with file.open("rb") as stream:
        header = stream.read(24)
    if len(header) != 24 or not header.startswith(b"\x89PNG\r\n\x1a\n") or header[12:16] != b"IHDR":
        raise ValueError(f"无效的 PNG 文件 {file}")
    size = struct.unpack(">II", header[16:])
    if min(size) <= 0:
        raise ValueError(f"图片尺寸错误 {file}")
    return size


def metadata(folder, pictures):
    name = "fishing_views.json" if folder.name == "fishing_views" else "shots.json"
    file = folder / name
    if not file.is_file():
        return {}, ""
    data = json.loads(file.read_text(encoding="utf-8"))
    rows = data.get("results", data)
    if set(rows) != set(pictures):
        raise ValueError(f"{file} 与截图不对应")
    return rows, f'<a href="{quote(folder.name)}/{name}" target="_blank" rel="noopener">采样数据 ↗</a>'


def caption(group, key, row):
    label = CAPTIONS.get(group, {}).get(key, key)
    note = ""
    if group == "boat_occlusion":
        match = re.fullmatch(r"trace_([0-3])_(\d+)", key)
        if match:
            label = TRACES[int(match[1])] + " · 第 " + match[2] + " 帧"
        if row:
            note = f"舱顶 {row['roof_samples']} 点　升沉 {row['heave']:+.2f} 米"
    elif group == "fishing_views":
        if "bobber_above_surface" in row:
            note = f"浮漂高度 {row['bobber_above_surface'] * 100:+.1f} 厘米"
        elif "mm" in row and "grams" in row:
            note = f"体长 {row['mm'] / 10:.1f} 厘米　重量 {row['grams']:,} 克"
    elif group == "ocean_gust" and row:
        note = f"海洋时间 {row['time_s']:.2f} 秒"
        if "mean_change" in row:
            note += f"　RGB 差 {row['mean_change']:.5f}"
    return label, note


def build(root):
    """Return a portable HTML string. Its paths are relative to the report directory."""
    root = Path(root)
    checks = json.loads((root / "summary.json").read_text(encoding="utf-8"))
    passed = sum(item.get("ok") is True for item in checks.values())
    by_size, sections, links = Counter(), [], []
    for group in dict.fromkeys([*(key for key in GROUPS if key in checks), *checks]):
        if not re.fullmatch(r"[A-Za-z0-9_-]+", group):
            raise ValueError(f"无效分组 {group}")
        folder = root / group
        pictures = {p.stem: p for p in sorted(folder.glob("*.png"))}
        if len(pictures) != checks[group]["screenshots"]:
            raise ValueError(f"{group} 的截图数与 summary.json 不一致")
        if not pictures:
            continue
        title, intro = GROUPS.get(group, (group, ""))
        rows, data = metadata(folder, pictures)
        source = (f'<a href="{group}/stdout.txt" target="_blank" rel="noopener">测试日志 ↗</a>'
                  if (folder / "stdout.txt").is_file() else "")
        labels = CAPTIONS.get(group, {})
        items = []
        for key in dict.fromkeys([*(k for k in labels if k in pictures), *pictures]):
            picture = pictures[key]
            w, h = png_size(picture)
            by_size[(w, h)] += 1
            file = quote(picture.relative_to(root).as_posix())
            text, sub = caption(group, key, rows.get(key, {}))
            items.append(f'<a class="shot" target="_blank" rel="noopener" href="{file}">'
                         f'<img src="{file}" width="{w}" height="{h}" loading="lazy" decoding="async" alt="{escape(text)}">'
                         f'<div>{escape(text)}<small>{escape(sub or picture.name)}</small></div></a>')
        count = len(items)
        mark = "" if checks[group]["ok"] else " · 需复查"
        links.append(f'<a href="#{group}">{escape(title)} <b>{count}</b></a>')
        sections.append(f'<section id="{group}"><header><h2>{escape(title)} <b>{count} 张{mark}</b></h2>'
                        f'{data}{source}<a href="#top">回目录 ↑</a></header><p>{escape(intro)}</p>'
                        f'<div class="grid">{"".join(items)}</div></section>')
    sizes = "　·　".join(f"{w} × {h}　{count} 张" for (w, h), count in sorted(by_size.items(), reverse=True))
    gpu = checks.get("ocean_gpu")
    extra = ""
    if gpu:
        detail = "已通过" if gpu["ok"] else "需复查"
        match = re.search(r"(\d+) samples, RMS ([.0-9]+) m, max ([.0-9]+) m", gpu["summary"])
        if match:
            detail += (f"。共 {match[1]} 个采样点，均方根误差 {float(match[2]) * 1000:.3f} 毫米，"
                       f"最大误差 {float(match[3]) * 1000:.3f} 毫米")
        extra = f'<p>GPU 水面高度回读{detail}。该组只记录数值。</p>'
    status = f"{passed} / {len(checks)} 组通过　·　{len(sections)} 组有图　·　共 {sum(by_size.values())} 张"
    return f"""<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>漂流小镇 · 图形回归</title><style>{CSS}</style></head><body><main id="top">
<header><h1>漂流小镇 · 图形回归</h1><a target="_blank" rel="noopener" href="summary.json">测试汇总 ↗</a></header>
<p class="status">{status}</p><p>{sizes}</p>{extra}
<p>选择分组跳转，点击图片查看该组保存的 PNG。剧情、光照和坐姿按原测试脚本缩放保存。</p>
<nav aria-label="图集目录">{''.join(links)}</nav>
{''.join(sections)}
<footer><a href="#top">回目录 ↑</a></footer></main></body></html>
"""


CSS = """
*{box-sizing:border-box}
:root{color-scheme:dark;--sea:#77e6ce;--ink:#edf7f5;--dim:#a0b8c0;--line:#2e4854}
body{margin:0;color:var(--ink);background:#0a1921;font:15px/1.6 system-ui,sans-serif;font-variant-numeric:tabular-nums}
main{max-width:1280px;margin:auto;padding:28px clamp(12px,3vw,36px) 60px}
header,nav,footer{display:flex;gap:10px 16px;flex-wrap:wrap;align-items:center}
h1,h2{margin:0 auto 0 0;font-weight:600;line-height:1.35}
h1{font-size:clamp(22px,3vw,29px)}h2{font-size:21px}
b,small,p{color:var(--dim);font-size:14px;font-weight:400}
p{margin:7px 0}.status{color:var(--sea);font-size:17px;margin-top:16px}
a{color:var(--sea);font-size:14px;text-underline-offset:4px}
nav{margin:20px 0;gap:8px}
nav a,.shot{background:#112733;border:1px solid var(--line);border-radius:9px;text-decoration:none}
nav a{padding:7px 12px}nav b,h2 b{margin-left:6px}
section{border-top:1px solid var(--line);padding-top:24px;margin:28px 0;scroll-margin-top:6px}
.grid{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:14px;margin-top:14px}
.shot{overflow:hidden;color:var(--ink);font-size:16px}
.shot div{padding:10px 14px;overflow-wrap:anywhere}
.shot img{display:block;width:100%;height:auto;background:#102b37}
small{display:block;margin-top:2px}
nav a:hover,.shot:hover{border-color:var(--sea);background:#193440}
a:focus-visible{outline:3px solid #ffc883;outline-offset:2px}
@media (max-width:940px){.grid{grid-template-columns:repeat(2,minmax(0,1fr))}}
@media (max-width:615px){
 .grid{grid-template-columns:1fr}main{padding-top:18px}nav a{padding:6px 10px}
 h1,h2{width:100%}.status{font-size:15px}header{gap:8px 12px}
}
"""


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, help="Directory containing summary.json and the screenshot subfolders")
    args = parser.parse_args()
    try:
        path = args.root / "gallery.html"
        path.write_text(build(args.root), encoding="utf-8")
        print(path)
    except (KeyError, TypeError, OSError, ValueError) as error:
        parser.error(str(error))

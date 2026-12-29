"""Build a self-contained local HTML viewer alongside sea_benchmark.gd output.

python3 sea_report.py /absolute/report_root
Required subfolders: before, after (shots.json, PNGs and frames.json).
Optional pair: before_uncapped, after_uncapped (frames.json only).
Optional subfolder: boats (shots.json and PNGs from boat_views.gd).
Optional video: passage.mp4 and passage/*.json from sea_passage.gd.
For repeated benchmarks use --pool run1 run2, with the same before/after
frame directories under each run. Originals are retained for inspection.
"""
import argparse
import json
import math
from html import escape
from pathlib import Path

SCENES = {
    "spawn": "出生点", "mana": "玛纳码头", "beach": "沙滩浅水", "reef": "珊瑚礁",
    "nearshore": "普通近海", "open": "开放海域", "raft": "木筏近景", "far": "远洋 12 公里",
    "south": "南湾长浪", "outer": "外海巨浪", "tube": "浪管内部", "crossing": "燕鸥号穿浪",
    "wake": "燕鸥号尾流", "rider": "冲浪者",
}
CASES = {
    "spawn": "出生点", "mana": "玛纳码头", "open": "开放海域", "far": "远洋 12 公里",
    "outer": "外海巨浪", "tern": "燕鸥号穿浪", "surf": "南湾冲浪",
}
METRICS = [
    ("fps", "平均 FPS", ".1f"), ("mean_ms", "平均 ms", ".2f"), ("p95_ms", "P95 ms", ".2f"),
    ("max_ms", "最长 ms", ".2f"), ("over_33ms", "＞33.33 ms", ".0f"), ("over_50ms", "＞50 ms", ".0f"),
    ("draw_calls", "绘制调用", ",.1f"), ("primitives", "图元", ",.0f"),
]
SETTINGS = {
    "godot": "Godot", "platform": "系统", "os_version": "系统版本", "cpu": "CPU", "gpu": "GPU",
    "driver": "驱动", "renderer": "渲染器", "window_px": "窗口", "scale_3d": "3D 缩放",
    "taa": "TAA", "ssao": "SSAO", "glow": "辉光", "vsync": "垂直同步", "fps_limit": "限帧",
    "sandbox": "隔离存档", "step_s": "模拟步长", "warmup": "预热帧", "samples": "采样帧",
}
CAMERA = {"time_s": "时间", "eye": "视点", "direction": "朝向", "fov": "视野", "dusk": "时段"}
CONTEXT = {"boat": "船位", "course_rad": "航向", "tern": "船型", "reflection": "倒影开关"}


def read(path, mode, warnings=None):
    src = path / (mode + ".json")
    data = json.loads(src.read_text(encoding="utf-8"))
    if data["settings"]["mode"] != mode or (data["errors"] and warnings is None):
        raise ValueError(f"{src} 测试未完整通过 {data.get('errors', '')}")
    if warnings is not None:
        warnings.extend(data["errors"])
    return data["settings"], data["results"]


def diff(a, b, fields):
    """Ignore floating-point noise in camera transforms. Report missing fields."""
    def equal(x, y):
        if isinstance(x, list) and isinstance(y, list):
            return len(x) == len(y) and all(equal(i, j) for i, j in zip(x, y))
        if isinstance(x, (int, float)) and isinstance(y, (int, float)):
            return math.isclose(x, y, abs_tol=1e-5, rel_tol=0.)
        return x == y
    return [name for key, name in fields.items()
            if key not in a or key not in b or not equal(a[key], b[key])]


def value(key, v):
    if v is None:
        return "缺失"
    if isinstance(v, bool):
        return "开" if v else "关"
    if key == "window_px":
        return " × ".join(escape(str(n)) for n in v)
    if key == "step_s":
        return f"{v * 1000:.4f} ms"
    if key == "scale_3d":
        return f"{v:.1%}"
    if key == "vsync":
        return {0: "关", 1: "开", 2: "自适应", 3: "邮箱模式"}.get(v, str(v))
    if key == "fps_limit":
        return "不限" if v == 0 else str(v)
    return escape(str(v))


def settings(a, b, frames):
    fields = {k: n for k, n in SETTINGS.items() if frames or k not in ("warmup", "samples")}
    changed = diff(a, b, fields)
    info = []
    for k, name in fields.items():
        x, y = value(k, a.get(k)), value(k, b.get(k))
        info.append(f"<dt>{name}</dt><dd>{x if x == y else f'{x} → {y}'}</dd>")
    summary = ("<strong>设置不同，分开解读</strong> · " + "、".join(changed)
               if changed else "两次记录的硬件和渲染参数一致")
    if not changed:
        summary += f" · {value('gpu', a['gpu'])} · {value('driver', a['driver'])} · {value('window_px', a['window_px'])}"
        if frames:
            count = a.get("runs", 1)
            summary += f" · {count} 轮，每轮预热 {value('warmup', a['warmup'])} 帧，每版每场景共采样 {value('samples', a['samples'])} 帧"
    return f"<details><summary>{summary}</summary><dl>{''.join(info)}</dl></details>"


def heading(rad):
    # Match the Tern's compass. Pilot.course increases towards port.
    return f"{round(-math.degrees(rad), 2) % 360:.2f}°"


def parameter(key, state):
    if key not in state:
        return "未记录"
    v = state[key]
    if key == "course_rad":
        return heading(v)
    if key == "fov":
        return f"{v:.4f}°"
    if key == "tern":
        return "燕鸥号" if v else "木筏"
    if key == "dusk":
        return "黄昏" if v else "白天"
    if key == "reflection":
        return "开" if v else "关"
    return v


def check_image(root, key):
    path = root / (key + ".png")
    if not path.is_file() or not path.stat().st_size:
        raise ValueError(f"缺少截图 {path}")


def shots(root):
    (a, old), (b, new) = [read(root / d, "shots") for d in ("before", "after")]
    pairs = {}
    for scene in SCENES:
        for light in ("day", "dusk"):
            key = f"{scene}_{light}"
            for folder in ("before", "after"):
                check_image(root / folder, key)
            x, y = old[key], new[key]
            if any(record["dusk"] != (light == "dusk") for record in (x, y)):
                raise ValueError(f"截图时段不匹配 {key}")
            camera = diff(x, y, CAMERA)
            context = diff(x, y, CONTEXT)
            note = "、".join(camera) + "有差异" if camera else "相同机位和时刻"
            if context:
                note += " · " + "、".join(context) + "不同"
            fields = {**CAMERA, **CONTEXT, "black_pixels": "纯黑像素"}
            pairs[key] = {"note": note, "shift": bool(camera), "params": [
                [name, parameter(k, x), parameter(k, y)] for k, name in fields.items()
            ]}
    return settings(a, b, False), pairs


def statistics(times, count):
    us = sorted(times)
    if not us or len(us) != count or us[0] <= 0:
        raise ValueError("帧耗时序列不完整")
    mean = sum(us) / count / 1000
    return {"fps": 1000 / mean, "mean_ms": mean,
            "p95_ms": us[math.ceil(count * .95) - 1] / 1000,
            "max_ms": us[-1] / 1000, "over_33ms": sum(x > 33333 for x in us),
            "over_50ms": sum(x > 50000 for x in us)}


def check_frames(data, count):
    expected = statistics(data["frame_us"], count)
    if any(not math.isclose(data[k], v, rel_tol=1e-5) for k, v in expected.items()):
        raise ValueError("帧统计与原始采样不符")
    if not (data["draw_calls"] > 0 and data["primitives"] > 0):
        raise ValueError("缺少真实绘制计数")


def pool(root, names):
    """Concatenate raw frame times. Never average FPS or percentiles."""
    folders = [(root / n).resolve() for n in names]
    if root in folders or len(set(folders)) != len(names):
        raise ValueError("每轮须使用独立的采样目录")
    outputs = {}
    for name in ("before", "after", "before_uncapped", "after_uncapped"):
        if name.endswith("_uncapped") and not any((f / name).exists() for f in folders):
            continue
        runs = [read(f / name, "frames") for f in folders]
        setup = runs[0][0]
        if any(settings_ != setup for settings_, _ in runs):
            raise ValueError(f"{name} 的各轮渲染设置不同，不能合并")
        count = setup["samples"]
        total = count * len(runs)
        combined = dict(settings=dict(setup, runs=len(runs), samples=total,
                                      samples_per_run=count), results={}, errors=[])
        for scene in CASES:
            rows = [data[scene] for _, data in runs]
            result = {}
            for phase in ("initial", "final"):
                result[phase] = rows[0][phase]
                if any(diff(result[phase], row[phase], {**CAMERA, **CONTEXT}) for row in rows[1:]):
                    raise ValueError(f"{scene} 机位或航迹在多轮记录中发生偏移")
            for row in rows:
                check_frames(row, count)
            for key in ("draw_calls", "objects", "primitives"):
                result[key] = sum(row[key] for row in rows) / len(rows)
            result["frame_us"] = [t for row in rows for t in row["frame_us"]]
            result.update(statistics(result["frame_us"], total))
            result["runs"] = [{key: row[key] for key, _, _ in METRICS} for row in rows]
            combined["results"][scene] = result
        outputs[name] = combined
    for name, combined in outputs.items():
        path = root / name / "frames.json"
        path.parent.mkdir(exist_ok=True)
        path.write_text(json.dumps(combined, ensure_ascii=False, allow_nan=False, indent=2)+"\n",
                        encoding="utf-8")


def performance(root, suffix, title):
    folders = ("before" + suffix, "after" + suffix)
    if suffix and not any((root / d).exists() for d in folders):
        return ""
    (a, old), (b, new) = [read(root / d, "frames") for d in folders]
    rows, changes, offsets = [], [], []
    for scene, name in CASES.items():
        x, y = old[scene], new[scene]
        for item, setup in ((x, a), (y, b)):
            check_frames(item, setup["samples"])
        for phase, label in (("initial", "起点"), ("final", "终点")):
            fields = diff(x[phase], y[phase], {**CAMERA, **CONTEXT})
            if fields:
                boat = math.dist(x[phase]["boat"], y[phase]["boat"])
                eye = math.dist(x[phase]["eye"], y[phase]["eye"])
                lens = abs(x[phase]["fov"] - y[phase]["fov"])
                changes.append(f"{name} · {label} · {'、'.join(fields)}不同"
                               f"（船位相距 {boat:.2f} 米，视点相距 {eye:.2f} 米，视野相差 {lens:.2f}°）")
                offsets.append((boat, name, label, eye))
        cells = "".join(f"<td><span>{x[k]:{fmt}}</span> → <b>{y[k]:{fmt}}</b></td>"
                        for k, _, fmt in METRICS)
        rows.append(f'<tr><th scope="row">{name}</th>{cells}</tr>')
    hdr = "".join(f"<th>{label}</th>" for _, label, _ in METRICS)
    sources = " · ".join(f'<a href="{folder}/frames.json" target="_blank">{label}数据</a>'
                         for folder, label in zip(folders, ("原版", "改版")))
    info = settings(a, b, True)
    if suffix and any(s["vsync"] or s["fps_limit"] for s in (a, b)):
        info += "<p><strong>诊断记录仍启用了垂直同步或限帧。</strong></p>"
    if changes:
        boat, name, phase, eye = max(offsets)
        if boat >= .1:
            info += (f"<p>两版使用相同输入，航行中允许船和镜头随浪运动。起末帧中，{name}的{phase}船位相差最大，"
                     f"相距 {boat:.2f} 米，视点相距 {eye:.2f} 米。帧耗时差也包含画面内容的变化。</p>")
        info += ("<details><summary>航迹或相机有变化，展开查看起末帧差异</summary>"
                 + "<br>".join(changes) + "</details>")
    return f"""<section><header><h2>{title}</h2>{sources}</header>{info}
    <div class="scroll" tabindex="0"><table><thead><tr><th>原版 → 改版</th>{hdr}</tr></thead>
    <tbody>{''.join(rows)}</tbody></table></div></section>"""


def boats(root):
    """The two boats share a capture schedule, but not a path or a camera."""
    if not (root / "boats").is_dir():
        return "", {}
    warnings, runs = [], {}
    setup, results = read(root / "boats", "shots", warnings)
    for ship in ("raft", "tern"):
        runs[ship] = {}
        for view in ("helm", "flank", "turn"):
            # Keep the step number shared when switching views or boats.
            if view == "turn":
                names = ["turn", "stopped"]
            else:
                prefix = ship + ("_side_" if view == "flank" else "_")
                names = sorted(name[len(prefix):] for name in results
                               if name.startswith(prefix) and name[len(prefix):].isdigit())
                if len(names) != (9 if view == "helm" else 3):
                    raise ValueError(f"{ship} {view} 穿浪截图数量不完整")
            order = []
            for name in names:
                key = ship + ("_side_" if view == "flank" else "_") + name
                check_image(root / "boats", key)
                shot = results[key]
                if shot["tern"] != (ship == "tern") or shot["exterior"] != (view != "helm"):
                    raise ValueError(f"船型或镜头与文件名不符 {key}")
                x, z = shot["boat"]
                values = [
                    ["位置 X / Z", f"{x:.2f} / {z:.2f} m"],
                    ["船体升沉", f"{shot['heave']:+.2f} m"],
                    ["航向", heading(shot["course_rad"])],
                    ["纵摇 / 横摇", f"{math.degrees(shot['pitch']):+.1f}° / {math.degrees(shot['roll']):+.1f}°"],
                    ["拍水强度", f"{shot['impact']:.3f}"],
                    ["尾流采样点", shot["wake_knots"]],
                    ["纯黑像素", shot["black_pixels"]],
                ]
                flags = ["检查黑点"] if shot["black_pixels"] > 8 else []
                if ship == "tern" and view == "helm":
                    values.append(["舱顶采样点", shot["roof_samples"]])
                    if shot["roof_samples"] < 35:
                        flags.append("舱顶可能被挡")
                order.append({"key": key, "tick": name, "time": round(shot["time_s"], 3),
                              "values": values, "warning": " · ".join(flags)})
            runs[ship][view] = order
    status = ""
    if warnings:
        status = "<strong>本轮有异常，请核对截图</strong><br>" + "<br>".join(map(escape, warnings))
    hardware = " · ".join(value(k, setup[k]) for k in ("gpu", "driver", "window_px"))
    return BOAT_SECTION.replace("@@STATUS@@", status).replace("@@HW@@", hardware), runs


CHAPTERS = {"south": "南湾来浪", "raft": "木筏侧漂", "tern": "燕鸥号越峰",
            "turn": "转弯尾流", "rider": "冲浪入管", "mana": "黄昏归港"}


def passage(root):
    """The original frame index, not the sea clock, orders the six shots."""
    folder = root / "passage"
    if not folder.exists():
        return "", None
    data = json.loads((folder / "passage.json").read_text(encoding="utf-8"))
    if (data["errors"] or data["mode"] != "sequence" or data["fps"] != 30
            or [s["id"] for s in data["shots"]] != list(CHAPTERS)):
        raise ValueError("航行片段缺少完整的六段采样记录")
    frames, buttons = [], []
    for shot in data["shots"]:
        key = shot["id"]
        rows = json.loads((folder / (key + ".json")).read_text(encoding="utf-8"))
        if len(rows) != shot["count"] or len(frames) != shot["start_frame"]:
            raise ValueError(f"{key} 画面与航行记录的起止帧不匹配")
        sec = len(frames) // data["fps"]
        buttons.append(f'<button data-frame="{len(frames)}">0:{sec:02d}　{CHAPTERS[key]}</button>')
        for row in rows:
            if row["frame"] != len(frames):
                raise ValueError(f"{key} 航行帧不连续")
            frames.append([*(round(x, 2) for x in row["boat"]), heading(row["course_rad"]),
                           round(row["heave"], 2), round(row["speed_over_ground"], 2),
                           round(row["speed_m_s"], 2), round(row["surf_speed"], 2) if "surf_speed" in row else None])
    if len(frames) != data["frames"] or len(frames) != 750:
        raise ValueError("航行记录应包含 750 帧")
    controls = f"""<nav id="chapters" aria-label="跳到片段">{''.join(buttons)}</nav>
    <div id="telemetry"><button id="backFrame" aria-label="上一帧">‹</button>
    <span id="frameNo"></span><button id="nextFrame" aria-label="下一帧">›</button>
    <span id="record"></span><a href="passage/passage.json" target="_blank">采集记录 ↗</a></div>
    <p>点击章节可跳转，使用左右小箭头逐帧查看。坐标和航向对应船体，航向从正北顺时针计算。
    木筏侧漂段全程熄火，燕鸥号越峰段持续给定加速指令。冲浪时原船下锚，板速为沿浪线的分量。</p>"""
    return controls, frames


def build(root):
    shot_settings, pairs = shots(root)
    gallery, runs = boats(root)
    link = '<a href="#boats">船体受浪</a>' if runs else ""
    video, frames = "", None
    if (root / "passage.mp4").is_file():
        link += '<a href="#passage">连续航行</a>'
        controls, frames = passage(root)
        video = f"""<section id="passage"><header><h2>从南湾到玛纳 · 25 秒实机片段</h2>
        <a href="passage.mp4" target="_blank">打开视频 ↗</a></header>
        <video id="clip" controls playsinline preload="metadata" poster="after/south_day.png" src="passage.mp4"></video>
        {controls}
        <p>依次展示南湾来浪、木筏熄火侧漂、燕鸥号越峰、转弯尾流、冲浪入管和黄昏归港。游戏内分段录制，无声，每秒 30 帧。片段不参与帧率统计。</p></section>"""
    options = "".join(f'<option value="{key}">{num:02}　{name}</option>'
                      for num, (key, name) in enumerate(SCENES.items(), 1))
    tables = performance(root, "", "实机帧耗时") + performance(root, "_uncapped", "独立诊断 · 解除限帧")
    data = json.dumps([pairs, runs, frames], ensure_ascii=False, allow_nan=False).replace("<", r"\u003c")
    output = root / "index.html"
    output.write_text(PAGE.replace("@@OPTIONS@@", options).replace("@@SETTINGS@@", shot_settings)
                      .replace("@@BOATS@@", gallery).replace("@@BOAT_LINK@@", link)
                      .replace("@@VIDEO@@", video).replace("@@TABLES@@", tables)
                      .replace("@@DATA@@", data), encoding="utf-8")
    print(output)


BOAT_SECTION = """<section id="boats">
<header><h2>船体受浪 · 改版</h2><a href="boats/shots.json" target="_blank">原始记录 ↗</a><a href="#top">回到顶部 ↑</a></header>
@@STATUS@@
<nav aria-label="船型和机位">
 <div class="group"><button id="raft">木筏</button><button id="tern">燕鸥号</button></div>
 <div class="group"><button id="helm">驾驶</button><button id="flank">舷侧</button><button id="turn">转向与停船</button></div>
</nav>
<div class="voyage">
 <figure><a id="original" target="_blank" title="查看原图"><img id="vessel" loading="lazy"></a><figcaption id="instant"></figcaption></figure>
 <aside>
  <div id="ticks" role="group" aria-label="选择采样帧"></div>
  <dl id="motion" aria-live="polite"></dl>
  <strong id="flag" role="status"></strong>
 </aside>
</div>
<p>切换船型可查看相同步数的画面。驾驶与舷侧取自同一次穿浪，转向和停船另行拍摄。点图可看原图。</p>
<details><summary>读数与遮挡检查 · @@HW@@</summary>
航向以正北为 0°，顺时针增加。升沉相对静水面计算，拍水强度取值为 0 到 1。
燕鸥号驾驶画面中，红色舱顶的采样点少于 35 个时提示检查遮挡。纯黑像素超过 8 个时提示复核水面。</details>
</section>"""


PAGE = """<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>漂流小镇 · 海洋实机对照</title>
<style>
*{box-sizing:border-box}
:root{color-scheme:dark;--sea:#77e6ce;--ink:#edf7f5;--dim:#a0b8c0;--line:#2e4854}
body{background:#0a1921;color:var(--ink);margin:0;font:15px/1.6 system-ui,sans-serif;font-variant-numeric:tabular-nums}
video{display:block;width:100%;aspect-ratio:16/9;border-radius:10px}
#chapters,#telemetry{display:flex;gap:8px;align-items:center;flex-wrap:wrap;margin:14px 0}
#chapters button{flex:auto;font-size:14px;padding:7px}
#telemetry{font-size:14px;row-gap:10px}
#telemetry button{padding:0 12px;font-size:21px}
#telemetry a{margin-left:auto}
#record{color:var(--sea)}
main{max-width:1280px;margin:auto;padding:22px clamp(12px,3vw,36px) 72px}
h1,h2{font-weight:600;line-height:1.3;margin:0 auto 0 0}
h1{font-size:clamp(21px,3vw,29px)}h2{font-size:21px}
small,em{color:var(--sea);font:600 12px/1.5 system-ui;letter-spacing:.15em}
a{color:var(--sea);text-underline-offset:4px}
header,nav,footer,.group{display:flex;align-items:center;gap:12px;flex-wrap:wrap}
header{margin-bottom:16px}nav{margin-bottom:12px}.group{gap:4px}
nav .group:first-child{margin-right:auto}
select,button{font:inherit;background:#193440;color:var(--ink);padding:7px 14px;border:1px solid var(--line);border-radius:7px;cursor:pointer}
button:hover,select:hover{border-color:var(--sea)}
button[aria-pressed=true]{background:var(--sea);color:#0a252d}
:focus-visible{outline:3px solid #ffc883;outline-offset:2px}
#stage{display:grid;position:relative;isolation:isolate;overflow:hidden;border-radius:10px;--x:50%;background:#102b37}
figure{grid-area:1/1;position:relative;margin:0;min-width:0}
img{width:100%;height:auto;display:block;aspect-ratio:16/9}
#old{z-index:1;clip-path:inset(0 calc(100% - var(--x)) 0 0)}
figcaption{position:absolute;top:10px;left:12px;font-weight:600;background:#07151ebd;padding:4px 12px;border-radius:5px}
#new figcaption{left:auto;right:12px}
#slider{position:absolute;inset:0;width:100%;height:100%;margin:0;opacity:0;cursor:ew-resize;z-index:3}
#rail{position:absolute;top:0;bottom:0;left:var(--x);width:2px;background:#fff;box-shadow:0 0 6px #0008;z-index:2}
#rail:after{content:"‹  ›";position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);white-space:pre;
 background:white;border-radius:30px;color:#10323c;padding:0 10px;font:bold 24px/42px system-ui;box-shadow:0 4px 18px #0005}
#slider:focus-visible + #rail:after{outline:4px solid #ffb650}
#stage.side{grid-template-columns:1fr 1fr;gap:3px}
#stage.side #old{clip-path:none}
#stage.side #new{grid-area:1/2}
.side #rail,.side #slider{display:none}
footer{margin:12px 0 6px}output{margin-right:auto}strong,output.warn{color:#ffca86}
details,p,footer,header a{font-size:14px;color:var(--dim)}
footer a,header a{color:var(--sea)}
summary{cursor:pointer;padding:4px 0}
dl{display:grid;grid-template-columns:auto 1fr auto 1fr;gap:6px 16px}
dd{margin:0;color:var(--ink);overflow-wrap:anywhere}
section{border-top:1px solid var(--line);padding-top:24px;margin-top:24px}
.scroll{overflow:auto;margin-top:12px;border-radius:9px}
table{width:100%;border-collapse:collapse;text-align:right;white-space:nowrap;font-size:14px}
td,th{padding:10px 8px;border-bottom:1px solid var(--line);color:var(--dim)}
th:first-child{text-align:left;position:sticky;left:0;background:#112733;color:var(--ink)}
thead th{background:#15313d}b{font-weight:550;color:var(--sea)}
tbody tr:hover{background:#122c38}
.voyage{display:grid;grid-template-columns:minmax(0,1fr) 294px;gap:16px;align-items:start}
.voyage img,.voyage aside{border-radius:9px}
.voyage aside{background:#112733;padding:15px;font-size:14px}
.voyage dl{grid-template-columns:auto 1fr;color:var(--dim);gap:9px;margin:15px 0 0}
.voyage dd{text-align:right}
#ticks{display:grid;grid-template-columns:repeat(3,1fr);gap:4px}
#ticks button{padding:6px 4px}
#ticks button.warn{border-color:#ffb650}
#flag:not(:empty){display:block;margin-top:10px}
@media(max-width:939px){
 .voyage{grid-template-columns:1fr}
 #ticks{grid-template-columns:repeat(auto-fit,minmax(54px,1fr))}
 .voyage dl{grid-template-columns:auto 1fr auto 1fr}
}
@media(min-width:940px){
 #stage{width:clamp(790px,calc((100vh - 215px) * 16 / 9),100%);margin-inline:auto}
 #stage.side{width:100%}
}
@media(max-width:740px){
 main{padding-top:14px}nav{gap:8px}.group:first-child{width:100%}select{flex:1}
 button,select{padding:7px 11px;font-size:14px}
 dl{grid-template-columns:auto 1fr}
 .voyage dl{grid-template-columns:auto 1fr}
 #ticks{grid-template-columns:repeat(3,1fr)}
 #stage.side{grid-template-columns:1fr}#stage.side #new{grid-area:2/1}
 output{width:100%}td,th{padding:8px}
}
</style>
<main id="top">
<header><h1>漂流小镇 · 海洋实机对照</h1><a href="#views">昼暮对照</a>@@BOAT_LINK@@<a href="#timing">实机帧耗时</a></header>
<nav id="views" aria-label="对照选项">
 <div class="group"><button id="prev" aria-label="上个机位">←</button>
 <select id="scene" aria-label="机位">@@OPTIONS@@</select><button id="next" aria-label="下个机位">→</button></div>
 <div class="group"><button id="day">白天</button><button id="dusk">黄昏</button></div>
 <div class="group"><button id="split">滑动</button><button id="side">并排</button></div>
</nav>
<div id="stage">
 <figure id="old"><img id="before"><figcaption>原版</figcaption></figure>
 <figure id="new"><img id="after"><figcaption>改版</figcaption></figure>
 <input id="slider" type="range" value="50" aria-label="原版可见比例，使用左右方向键调整">
 <div id="rail" aria-hidden="true"></div>
</div>
<footer><output id="note" aria-live="polite"></output>
 <a id="oldLink" target="_blank">原版原图 ↗</a><a id="newLink" target="_blank">改版原图 ↗</a></footer>
<details><summary>当前截图参数 · 原版与改版</summary><dl id="params"></dl>
 <p>倒影开关指码头倒影视口。纯黑像素用于筛查水面黑点，未记录的截图不计为零。</p>
 <a href="before/shots.json" target="_blank">原版机位记录</a> · <a href="after/shots.json" target="_blank">改版机位记录</a></details>
@@SETTINGS@@
@@BOATS@@
@@VIDEO@@
<div id="timing">@@TABLES@@</div>
<p>场景由脚本驱动，每次绘制推进一个模拟步长。帧耗时取实际绘制完成回调之间的时间，平均帧率按总帧数除以实测时长计算。
P95 表示 95% 的帧耗时不超过该数值。两档慢帧分别统计超过 33,333 和 50,000 微秒的帧数。
绘制调用和图元为逐帧平均值。截图单独采集。同一航行脚本下，船位与视角会随海浪变化。</p>
<a href="#top">回到顶部 ↑</a>
</main>
<script>
const [shots,runs,frames]=@@DATA@@;
const byId=id=>document.getElementById(id);
const scene=byId('scene'), stage=byId('stage'), slider=byId('slider');
let light='day';
function mark(id,on){byId(id).setAttribute('aria-pressed',String(on))}
function layout(side){
 stage.classList.toggle('side',side);
 mark('side',side);mark('split',!side);
}
function fmt(v){
 if(Array.isArray(v))return v.map(fmt).join(', ');
 if(typeof v==='boolean')return v?'是':'否';
 if(typeof v==='number')return String(+v.toFixed(6));
 return v??'缺失';
}
function show(){
 const file=scene.value+'_'+light, pair=shots[file];
 for(const [folder,link,label] of [['before','oldLink','原版'],['after','newLink','改版']]){
  const url=folder+'/'+file+'.png';
  byId(folder).src=url;
  byId(folder).alt=scene.selectedOptions[0].text+' '+byId(light).textContent+' '+label;
  byId(link).href=url;
 }
 mark('day',light==='day');mark('dusk',light==='dusk');
 byId('note').textContent=pair.note;
 byId('note').classList.toggle('warn',pair.shift);
 byId('params').replaceChildren();
 for(const [k,a,b] of pair.params){
  const dt=document.createElement('dt'),dd=document.createElement('dd');
  dt.textContent=k; dd.textContent=fmt(a)===fmt(b)?fmt(a):fmt(a)+' → '+fmt(b);
  byId('params').append(dt,dd);
 }
}
function step(n){scene.selectedIndex=(scene.selectedIndex+n+scene.length)%scene.length;show()}
scene.onchange=show;
byId('prev').onclick=()=>step(-1);byId('next').onclick=()=>step(1);
byId('day').onclick=()=>{light='day';show()};
byId('dusk').onclick=()=>{light='dusk';show()};
byId('split').onclick=()=>layout(false);byId('side').onclick=()=>layout(true);
slider.oninput=()=>stage.style.setProperty('--x',slider.value+'%');
scene.value='south';layout(false);slider.oninput();show();

if(frames){
 const video=byId('clip'),buttons=[...byId('chapters').children];
 let current=-1;
 function record(t){
  const i=Math.max(0,Math.min(frames.length-1,Math.floor(t*30+0.0001)));
  if(i===current)return;
  current=i;
  const [x,z,course,y,speed,motor,board]=frames[i];
  const status=board===null?'对地 '+speed.toFixed(2)+' m/s　动力指令 '+motor.toFixed(2)+' m/s':'沿浪板速 '+board.toFixed(2)+' m/s';
  byId('frameNo').textContent='帧 '+String(i).padStart(3,'0');
  byId('record').textContent='X '+x.toFixed(2)+'　Z '+z.toFixed(2)+'　航向 '+course+'　升沉 '+y.toFixed(2)+' m　'+status;
  buttons.forEach((b,j)=>b.setAttribute('aria-pressed',String(i>=+b.dataset.frame && (j+1===buttons.length || i<+buttons[j+1].dataset.frame))));
 }
 function seek(n,stop){
  if(stop)video.pause();
  video.currentTime=(Math.max(0,Math.min(n,frames.length-1))+.1)/30;
  record(video.currentTime);
 }
 for(const b of buttons)b.onclick=()=>seek(+b.dataset.frame,false);
 byId('backFrame').onclick=()=>seek(current-1,true);
 byId('nextFrame').onclick=()=>seek(current+1,true);
 video.onseeked=()=>record(video.currentTime);
 if(video.requestVideoFrameCallback){
  const frame=(now,meta)=>{if(!video.seeking)record(meta.mediaTime);video.requestVideoFrameCallback(frame)};
  video.requestVideoFrameCallback(frame);
 }else{video.ontimeupdate=()=>record(video.currentTime)}
 record(0);
}

if(byId('boats')){
 let ship='tern',view='helm',frame='126',eventFrame='turn';
 const ticks=byId('ticks'),motion=byId('motion');
 function renderFrame(index){
  const row=runs[ship][view][index];
  if(view==='turn')eventFrame=row.tick;else frame=row.tick;
  for(const [i,b] of Array.from(ticks.children).entries())b.setAttribute('aria-pressed',String(index===i));
  const name=byId(ship).textContent+' · '+ticks.children[index].textContent+' · '+row.time.toFixed(3)+' s';
  const url='boats/'+row.key+'.png';
  byId('vessel').src=url;byId('vessel').alt=name;
  byId('instant').textContent=name;byId('original').href=url;
  byId('flag').textContent=row.warning;
  motion.replaceChildren();
  for(const [label,value] of row.values){
   const dt=document.createElement('dt'),dd=document.createElement('dd');
   dt.textContent=label;dd.textContent=value;
   motion.append(dt,dd);
  }
 }
 function setView(selected){
  view=selected;
  for(const id of ['raft','tern','helm','flank','turn'])mark(id,id===ship || id===view);
  ticks.replaceChildren();
  let selectedIndex=0;
  const rows=runs[ship][view];
  rows.forEach((row,i)=>{
   const b=document.createElement('button');
   b.textContent=({turn:'转向',stopped:'停船'})[row.tick]||'帧 '+row.tick;
   if(row.warning){b.classList.add('warn');b.title=row.warning}
   b.onclick=()=>renderFrame(i);
   ticks.append(b);
   const nearer=Math.abs(row.tick-frame)<Math.abs(rows[selectedIndex].tick-frame);
   if(view==='turn'?row.tick===eventFrame:nearer)selectedIndex=i;
  });
  renderFrame(selectedIndex);
 }
 for(const id of ['raft','tern'])byId(id).onclick=()=>{ship=id;setView(view)};
 for(const id of ['helm','flank','turn'])byId(id).onclick=()=>setView(id);
 setView(view);
}
</script></html>"""


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("--pool", nargs="+", metavar="RUN", help="Combine repeated frames under RUN/before and RUN/after")
    try:
        args = parser.parse_args()
        root = args.root.resolve()
        if args.pool:
            pool(root, args.pool)
        build(root)
    except (OSError, ValueError, KeyError, TypeError) as error:
        parser.error(str(error))

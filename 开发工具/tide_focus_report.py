"""生成晴天、雷暴的离线实机对照网页及 Markdown 摘要。

python3 开发工具/tide_focus_report.py /绝对输出目录 [--old 原版提交号] [--new 新版提交号]
从 a1/frames.json 识别测试。原版 a1…aN、新版 b1…bN 默认各测 3 轮码头与穿浪，
或 4 轮码头正面与黄昏。可另加 ah、bh 两份 tide_harbor 结果。
码头专项可选 at1、bt1 等成对的 tide 补测，只取燕鸥号穿浪。
as1、bs1 等为从白天切入黄昏的 wharf_switch 补测。
只复核原始帧耗时可使用 --timings-only，不读取截图，也不写入文件。
before、after 存放 tide_focus_views 的 shots.json、trace.json 和 PNG。
pier_before、pier_after 存放补充的码头专项机位。可选安装 Pillow 加速逐像素对比。
"""
import argparse
from concurrent.futures import ProcessPoolExecutor
from html import escape
import json
import math
from pathlib import Path
import struct
import zlib

WEATHER = {"clear": "晴天", "storm": "雷暴"}
COURSES = {"mana": "玛纳码头", "tern": "燕鸥号穿浪", "boost": "高速迎浪"}
LENSES = {
    "mana": {"day": "正对码头", "left": "向左环视", "right": "向右环视", "dusk": "黄昏"},
    "tern": {"approach": "接近浪区", "sky": "远眺海天", "climb": "爬升", "crest": "越过浪峰", "impact": "重新接水"},
    "boost": {"entry": "高速入浪", "landing": "冲上浪壁", "lip": "穿过浪唇"},
}
SCENES = {f"{k}_{w}": f"{COURSES[k]} · {v}" for k in ("mana", "tern") for w, v in WEATHER.items()}
PIER = {f"mana{suffix}_{w}": f"{lens} · {v}" for w, v in WEATHER.items()
        for suffix, lens in (("", "正面"), ("_dusk", "黄昏"))}
SWITCH = {f"mana_switch_{w}": f"切换至黄昏 · {v}" for w, v in WEATHER.items()}
PIER_LENSES = {
    "day": ("正面", 90), "day_flash": ("正面闪电", 211), "day_end": ("正面末帧", 390),
    "dusk": ("黄昏开灯", 90), "dusk_flash": ("黄昏闪电", 211), "dusk_end": ("黄昏末帧", 390),
    "left": ("向左环视", 165), "right": ("向右环视", 315), "lamp_day": ("日间灯具近景", 90),
    "lamp_dusk": ("亮灯近景", 91), "hull": ("燕鸥号船体", 144), "foliage": ("枝叶接缝", 362),
    "mirror": ("黄昏水面倒影", 211), "shop": ("造板室灯光", 124), "shore": ("岸边侧看", 336),
    "return": ("重返白天", 390),
}
PIER_TRACKS = {f"{track}_{w}": 390 for track in ("mana", "mana_dusk", "tour") for w in WEATHER}
LIGHTS = {"lamp_count", "lamp_on", "lamp_energy", "bulb_power", "led_power", "beacon_power",
          "raft_lamp", "raft_energy", "mirror_lights"}
HARBOR = {f"mana_{k}_{w}": f"{lens} · {v}" for k, lens in (("pan", "码头环视"), ("dusk", "码头黄昏"))
          for w, v in WEATHER.items()}
LIMIT_US = 16670
PIXELS = 1600 * 900


def check(ok, reason):
    if not ok:
        raise ValueError(reason)


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def run_data(path, mode, reference=None):
    d = read(path / (mode + ".json"))
    cfg = d["settings"]
    check(not d["errors"] and cfg["mode"] == mode, f"{path} 采集未通过 {d['errors']}")
    check(cfg["sandbox"] and cfg["renderer"] == "forward_plus" and cfg["window_px"] == [1600, 900]
          and cfg["taa"] and cfg["ssao"] and cfg["glow"] and math.isclose(cfg["scale_3d"], .85, abs_tol=1e-6),
          f"{path} 不符合原画质设置")
    if reference:
        skip = {"mode", "weather", "audio_driver", "warmup", "samples", "vsync", "fps_limit"} if mode == "shots" else set()
        diff = [k for k in (cfg.keys() | reference.keys()) - skip if cfg.get(k) != reference.get(k)]
        check(not diff, f"{path} 与基线设置不同 {diff}")
    return cfg, d["results"]


def summarize(records):
    # Use aggregate frame count and elapsed time. Round only the displayed values.
    samples = [dt for item in records for dt in item["frame_us"]]
    sorted_us = sorted(samples)
    n = len(samples)
    slow_count = sum(t > LIMIT_US for t in samples)
    return dict(fps=n * 1e6 / sum(samples), p95=sorted_us[math.ceil(n * .95) - 1] / 1000,
                slow=slow_count * 100 / n, slow_count=slow_count,
                draws=sum(r["draw_calls"] * len(r["frame_us"]) for r in records) / n,
                runs=[len(r["frame_us"]) * 1e6 / sum(r["frame_us"]) for r in records],
                samples=samples)


def primary_cases(root):
    keys = read(root / "a1" / "frames.json")["results"].keys()
    return PIER if keys == PIER.keys() else SCENES


def timings(root, rounds=None):
    primary = primary_cases(root)
    if rounds is None:
        rounds = 4 if primary is PIER else 3
    cfg = None
    totals = {}
    batches = [(primary, [str(i + 1) for i in range(rounds)])]
    if any((root / k).exists() for k in ["ah", "bh"]):
        batches.append((HARBOR, ["h"]))
    if primary is PIER:
        for code, scenes in (("s", SWITCH), ("t", SCENES)):
            tags = {p.name[1:] for p in root.glob(f"[ab]{code}[0-9]*") if p.is_dir() and p.name[2:].isdigit()}
            if tags:
                legs = [f"{code}{i + 1}" for i in range(len(tags))]
                check(tags == set(legs), f"{code} 补测的序号须从 1 开始且连续")
                batches.append((scenes, legs))
    for scenes, tags in batches:
        measurements = {}
        for side in "ab":
            for trial in tags:
                path = root / (side + trial)
                cfg, records = run_data(path, "frames", cfg)
                check(cfg["audio_driver"] == "Dummy" and cfg["samples"] == 300 and cfg["warmup"] == 90
                      and cfg["vsync"] == 1 and cfg["fps_limit"] == 0 and cfg["weather"] == "晴朗 / 雷暴"
                      and math.isclose(cfg["step_s"], 1 / 60), f"{path} 并非默认同步下的完整混音基准")
                check(records.keys() == scenes.keys(), f"{path} 场景不全")
                for k, v in records.items():
                    us = v["frame_us"]
                    if scenes is SWITCH:
                        check(not v["initial"]["dusk"] and v["final"]["dusk"], f"{path} 未切换至黄昏")
                    if scenes is PIER:
                        check(all(v[t]["dusk"] == k.startswith("mana_dusk_") for t in ("initial", "final")),
                              f"{path} 的 {k} 光照状态与场景不符")
                    check(len(us) == cfg["samples"] and all(type(t) is int and t > 0 for t in us)
                          and v["primitives"] > 0 and v["draw_calls"] > 0 and math.isfinite(v["draw_calls"])
                          and math.isclose(v["fps"], len(us) * 1e6 / sum(us), abs_tol=.001), f"{path} 的 {k} 计时无效")
                    for state in ("initial", "final"):
                        if measurements:
                            check(v[state] == next(iter(measurements.values()))[k][state],
                                  f"{path} 运动或镜头状态不同，无法比较 {k} {state}")
                measurements[side + trial] = records
        for key, label in scenes.items():
            if key in totals:
                # Never double count the repeated pier and sunset views.
                continue
            a, b = [summarize([measurements[prefix + tag][key] for tag in tags]) for prefix in "ab"]
            totals[key] = dict(label=label, a=a, b=b, change=(b["fps"] / a["fps"] - 1) * 100)
    return cfg, totals


def check_pose(key, item, cols, frames):
    """Check shot metadata against its own replay, accounting for JSON rounding."""
    check(type(item["tick"]) is int and 0 < item["tick"] <= len(frames), f"{key} 帧号无效")
    row = dict(zip(cols, frames[item["tick"] - 1]))
    values = {k: item[k] for k in ("heave", "pitch", "roll", "impact", "rain", "rain_count", "flash", "fov", "dusk")}
    values.update(game_s=item["time_s"], heading=item["course_rad"], speed=item["speed_m_s"],
                  x=item["boat"][0], z=item["boat"][1])
    for i, axis in enumerate("xyz"):
        values["eye_" + axis] = item["eye"][i]
        values["back_" + axis] = -item["direction"][i]
    if "lamp_count" in row:
        # The wharf camera also records the lamp, mirror, foliage and hull state.
        values.update((k, item[k]) for k in cols[63:])
        for i, axis in enumerate("xyz"):
            values["mirror_" + axis] = item["mirror_eye"][i]
    check(all(math.isclose(row[k], v, abs_tol=1e-7) for k, v in values.items()), f"{key} 截图与逐帧记录不匹配")


def trace_summary(root, tracks, step, shots, prefix=""):
    old, new = (read(root / (prefix + side) / "trace.json") for side in ("before", "after"))
    cols = old["columns"]
    check(cols == new["columns"] and len(cols) == len(set(cols)) and old["step_s"] == new["step_s"]
          and math.isclose(old["step_s"], step, abs_tol=1e-8), "运动轨迹的采样步长或字段不匹配")
    required = {"heave", "pitch", "roll", "speed", "impact", "eye_x", "fov", "wind_x", "wind_z", "flash", "rain",
                "fog", "thunder", "bolts", "rain_count", "wake_count", "spray_count", *(f"h{i}" for i in range(1, 8)),
                *(f"contact{i}" for i in range(1, 8))}
    if prefix:
        required.update(LIGHTS, {"mirror_x", "mirror_y", "mirror_z", "mirror_fov", "mirror_width", "mirror_height",
                                 "tern_y", "foliage_instances", "rain_visible", "bolt_visible", "shadow_distance"})
    check(len(cols) >= (95 if prefix else 63) and required.issubset(cols)
          and old["tracks"].keys() == new["tracks"].keys() == set(tracks),
          "缺少船体、探针、镜头或天气轨迹")
    rows = []
    for key, count in tracks.items():
        a, b = old["tracks"][key], new["tracks"][key]
        check(len(a) == len(b) == count and all(len(r) == len(cols) and all(map(math.isfinite, r)) for r in a + b),
              f"{key} 帧数不符或存在非法采样")
        mismatch = [k for i, k in enumerate(cols) if any(x[i] != y[i] for x, y in zip(a, b))]
        for items, values in zip(shots, (a, b)):
            wet = key.endswith("_storm")
            check(all((r[cols.index("rain_count")] > 0) == wet and (r[cols.index("rain")] > 0) == wet for r in values),
                  f"{key} 雨量或雨幕实例数异常")
            for name, item in items.items():
                if item["track"] == key:
                    check_pose(name, item, cols, values)
        label, sky = key.rsplit("_", 1)
        course = {"mana": "专项正面", "mana_dusk": "专项黄昏", "tour": "专项环视"} if prefix else COURSES
        rows.append(dict(label=course[label] + " · " + WEATHER[sky], frames=count, diff=mismatch,
                         pier=bool(prefix), columns=len(cols),
                         bad=sum(x != y for x, y in zip(a, b)),
                         peak=max(r[cols.index("heave")] for r in b), impact=max(r[cols.index("impact")] for r in b),
                         drops=max(r[cols.index("rain_count")] for r in b)))
        if prefix:
            indices = [cols.index(k) for k in LIGHTS]
            rows[-1]["lamp_diffs"] = sum(any(x[j] != y[j] for j in indices) for x, y in zip(a, b))
            rows[-1]["count_diffs"] = sum(any(x[cols.index(k)] != y[cols.index(k)] for k in ("lamp_count", "lamp_on"))
                                          for x, y in zip(a, b))
    return rows, len(cols)


def png_stream(path):
    # Godot captures non-interlaced RGB8 or RGBA8. Compare identical filtered
    # streams directly, but never infer a pixel change from different PNG bytes.
    data = path.read_bytes()
    check(data[:8] == b"\x89PNG\r\n\x1a\n", f"无效 PNG {path}")
    pos = 8
    blocks = []
    channels = None
    while pos < len(data):
        size, kind = struct.unpack_from(">I4s", data, pos)
        stop = pos + size + 8
        check(zlib.crc32(data[pos + 4:stop]) == struct.unpack_from(">I", data, stop)[0], f"PNG 校验失败 {path}")
        if kind == b"IHDR":
            w, h, bits, color, *opts = struct.unpack_from(">IIBBBBB", data, pos + 8)
            check((w, h, bits) == (1600, 900, 8) and color in (2, 6) and not any(opts), f"PNG 格式不符 {path}")
            channels = 3 if color == 2 else 4
        elif kind == b"IDAT":
            blocks.append(data[pos + 8:stop])
        elif kind == b"IEND":
            break
        pos = stop + 4
    check(channels and kind == b"IEND", f"PNG 不完整 {path}")
    return channels, b"".join(blocks)


def decode_rows(stream, channels):
    stride = 1600 * channels
    raw = zlib.decompress(stream)
    check(len(raw) == 900 * (stride + 1), "PNG 数据长度异常")
    prev = bytearray(stride + channels)
    for pos in range(0, len(raw), stride + 1):
        row = bytearray(channels)
        row.extend(raw[pos + 1:pos + 1 + stride])
        mode = raw[pos]
        check(mode <= 4, "PNG 行过滤格式不支持")
        if mode == 4:
            for i in range(channels, len(row)):
                a, b, c = row[i - channels], prev[i], prev[i - channels]
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                predictor = a if pa <= pb and pa <= pc else b if pb <= pc else c
                row[i] = (row[i] + predictor) & 255
        elif mode:
            for i in range(channels, len(row)):
                a, b = row[i - channels], prev[i]
                row[i] = (row[i] + (a if mode == 1 else b if mode == 2 else (a + b) // 2)) & 255
        yield row[channels:]
        prev = row


def pixel_diff(pair):
    (ca, a), (cb, b) = map(png_stream, pair)
    check(ca == cb, "两次截图的颜色格式不同")
    changed = large = peak = 0
    if a != b:
        try:
            from PIL import Image, ImageChops
        except ImportError:
            pass
        else:
            # Each pixel contributes once, based on the largest difference across channels.
            with Image.open(pair[0]) as left, Image.open(pair[1]) as right:
                delta, *others = ImageChops.difference(left, right).split()
            for band in others:
                delta = ImageChops.lighter(delta, band)
            hist = delta.histogram()
            return dict(changed=sum(hist[1:]), large=sum(hist[16:]), peak=delta.getextrema()[1])
        for x, y in zip(decode_rows(a, ca), decode_rows(b, cb)):
            if x == y:
                continue
            for i in range(0, len(x), ca):
                d = max(abs(x[j] - y[j]) for j in range(i, i + ca))
                changed += d > 0
                large += d > 15
                peak = max(peak, d)
    return dict(changed=changed, large=large, peak=peak)


def shot_specs(pier):
    if pier:
        for weather, sky in WEATHER.items():
            for lens, (label, tick) in PIER_LENSES.items():
                leg = "mana" if lens.startswith("day") else "mana_dusk" if lens.startswith("dusk") else "tour"
                if weather == "clear":
                    label = label.replace("闪电", "同刻")
                yield f"mana_{weather}_{lens}", f"{leg}_{weather}", tick, f"专项 · {sky} · {label}"
        return
    for group, lenses in LENSES.items():
        for weather, sky in WEATHER.items():
            track = group + "_" + weather
            for lens, label in lenses.items():
                name = track + "_" + lens
                if name == "tern_storm_sky":
                    label = "闪电"
                yield name, track, None, f"{COURSES[group]} · {sky} · {label}"


def capture_set(root, cfg, pier=False):
    prefix = "pier_" if pier else ""
    tracks = PIER_TRACKS if pier else {f"{k}_{w}": n for k, n in (("mana", 180), ("tern", 390), ("boost", 210))
                                      for w in WEATHER}
    old, new = [run_data(root / (prefix + side), "shots", cfg)[1] for side in ("before", "after")]
    specs = list(shot_specs(pier))
    expected = {row[0] for row in specs}
    check(old.keys() == new.keys() == expected, f"{prefix}before 和 {prefix}after 应各有 {len(specs)} 张截图")
    traces, column_count = trace_summary(root, tracks, cfg["step_s"], (old, new), prefix)
    views = {}
    for name, track, tick, title in specs:
        a, b = old[name], new[name]
        weather = track.rsplit("_", 1)[1]
        for item in (a, b):
            check(item["track"] == track and item["weather"] == ("晴朗" if weather == "clear" else "雷暴")
                  and 0 <= item["black_pixels"] <= 8, f"错误的截图记录 {name}")
            if name == "tern_storm_sky":
                check(item["flash"] > 0, "闪电帧未捕获")
            if pier:
                flash = weather == "storm" and tick == 211
                check(item["tick"] == tick and item["flash"] == int(flash) and item["bolt_visible"] == flash
                      and (item["lamp_on"] > 0) == item["dusk"] and item["reflection"]
                      and item["reflection_size"] == [item["mirror_width"], item["mirror_height"]]
                      and math.isclose(item["mirror_time_s"], item["time_s"], abs_tol=1e-7),
                      f"专项帧号、闪电、开灯或倒影记录异常 {name}")
        diff = sorted(k for k in a.keys() | b.keys() if k not in a or k not in b or a[k] != b[k])
        view = dict(title=title, sky=weather, file=name, prefix=prefix, tick=b["tick"], diff=diff,
                    rain=b["rain_count"], flash=b["flash"], heave=b["heave"], impact=b["impact"])
        if pier:
            view["lamps"] = " → ".join(f"{v['lamp_on']} / {v['lamp_count']}" for v in (a, b))
            view["mirror"] = " → ".join(f"{v['mirror_width']} × {v['mirror_height']}" for v in (a, b))
        views[prefix + name] = view
    return views, traces, column_count


def captures(root, cfg, workers):
    views, traces, column_count = capture_set(root, cfg)
    if any((root / d).exists() for d in ("pier_before", "pier_after")):
        extra, rows, _ = capture_set(root, cfg, True)
        views = {**extra, **views}
        traces += rows
    paths = [tuple(root / (v["prefix"] + side) / (v["file"] + ".png") for side in ("before", "after"))
             for v in views.values()]
    # Join all comparisons before writing either file, even for parallel decodes.
    if workers > 1:
        with ProcessPoolExecutor(workers) as pool:
            differences = list(pool.map(pixel_diff, paths))
    else:
        differences = map(pixel_diff, paths)
    for view, counts in zip(views.values(), differences):
        view.update(counts)
        view["percent"] = counts["changed"] * 100 / PIXELS
    return views, traces, column_count


def table(headers, rows):
    """Both outputs share the same source data and formatting."""
    md = ["| " + " | ".join(line) + " |" for line in [headers, ["---"] * len(headers), *rows]]
    cells = "".join(f"<th scope='col'>{escape(x)}</th>" for x in headers)
    body = "".join("<tr>" + "".join(f"<td>{escape(v)}</td>" for v in row) + "</tr>" for row in rows)
    return (f"<div class='overflow'><table><thead><tr>{cells}</tr></thead><tbody>{body}</tbody></table></div>",
            "\n".join(md))


def performance(totals):
    rows, trials = [], []
    for t in totals.values():
        a, b = t["a"], t["b"]
        rows.append([t["label"], f"{a['fps']:.2f}", f"{b['fps']:.2f}", f"{t['change']:+.1f}%",
                     f"{a['p95']:.3f} → {b['p95']:.3f}", f"{a['slow']:.2f}% → {b['slow']:.2f}%",
                     f"{a['draws']:.1f} → {b['draws']:.1f}"])
        trials.append([t["label"], *[" / ".join(f"{x:.2f}" for x in v["runs"]) for v in (a, b)],
                       f"{len(b['samples']):,}", f"{a['slow_count']:,} → {b['slow_count']:,}",
                       f"{max(a['samples']) / 1000:.3f} → {max(b['samples']) / 1000:.3f}"])
    return (table(["场景", "原版 FPS", "新版 FPS", "变化", "P95 毫秒", "慢帧占比", "每帧绘制调用"], rows),
            table(["场景", "原版各轮 FPS", "新版各轮 FPS", "每版帧数", "慢帧数", "最长帧毫秒"], trials))


def highlights(totals, primary):
    cards = []
    for index, key in enumerate(primary):
        t = totals[key]
        a, b = t["a"], t["b"]
        n = len(b["samples"])
        fps_class = "good" if b["fps"] >= 60 else "warn"
        tail_class = "good" if b["p95"] <= LIMIT_US / 1000 else "warn"
        cards.append(f"""
<a class="case" href="#profile" data-scene="{index}">
  <span>{escape(t['label'])} <span aria-hidden="true">↘</span></span>
  <strong class="{fps_class}">{b['fps']:.2f} <small>FPS</small></strong>
  <span>原版 {a['fps']:.2f}　{t['change']:+.1f}%</span>
  <span class="{tail_class}">P95　{b['p95']:.3f} 毫秒</span>
  <span>慢帧 {b['slow_count']:,} / {n:,}（{b['slow']:.2f}%）</span>
</a>""")
    return '<div class="highlights">' + "".join(cards) + '</div>'


def trace_table(traces):
    return table(["场景", "采样帧", "差异帧", "最高升沉（米）", "冲击峰值", "雨滴峰值", "变化字段"],
                 [[t["label"], str(t["frames"]), str(t["bad"]), f"{t['peak']:.3f}", f"{t['impact']:.3f}",
                   f"{t['drops']:,}", "、".join(t["diff"]) or "无"] for t in traces])


def image_table(views):
    header = ["同机位截图", "帧号", "差异像素", "差异占比", "通道差值超过 15", "最大通道差", "状态变化字段"]
    rows = [[v["title"], str(v["tick"]), f"{v['changed']:,}", f"{v['percent']:.4f}%", f"{v['large']:,}",
             str(v["peak"]), "、".join(v["diff"]) or "无"] for v in views.values()]
    if any(v["prefix"] for v in views.values()):
        header.append("已亮 / 昼夜联动灯")
        for row, view in zip(rows, views.values()):
            row.append(view.get("lamps", "—"))
    return table(header, rows)


def chart(totals):
    # Keep spikes visible at full height. Never connect the endpoints of different runs.
    charts, options = [], []
    for i, t in enumerate(totals.values()):
        label = escape(t["label"])
        options.append(f"<option>{label}</option>")
        top = math.ceil(max(20000, max(t["a"]["samples"]), max(t["b"]["samples"])) / 5000) * 5000

        def y(us):
            return 187 - us * 168 / top

        lines = [f'<svg role="img" aria-label="{label}逐帧用时" viewBox="0 0 1000 215">',
                 f'<text x="8" y="21">{top // 1000} ms</text><text x="8" y="191">0 ms</text>']
        for side, color in (("a", "#f3b679"), ("b", "#60ebcf")):
            samples = t[side]["samples"]
            for start in range(0, len(samples), 300):
                x = 64 + 932 * start / len(samples)
                if side == "a":
                    lines.append(f'<path d="M{x:g} 12 V187" stroke="#425a65"/>'
                                 f'<text x="{x:g}" y="209">第 {1 + start // 300} 轮</text>')
                points = " ".join(f"{64 + 932 * j / (len(samples) - 1):.2f},{y(dt):.2f}"
                                  for j, dt in enumerate(samples[start:start + 300], start))
                lines.append(f'<polyline points="{points}" fill="none" stroke="{color}" stroke-width="1.3"/>')
        lines.append(f'<path d="M64 {y(LIMIT_US)} H996" stroke="#fff" stroke-dasharray="5 5"/>'
                     '<path class="cursor" stroke="white" stroke-opacity=".8"/></svg>')
        data = json.dumps([t["a"]["samples"], t["b"]["samples"]], separators=(",", ":"))
        charts.append(f"<div class='series' data-us='{data}'" + (" hidden" if i else "") + ">" + "".join(lines) + "</div>")
    return ("<div class='controls' id='profile'><label>逐帧耗时 <select id='scene'>" + "".join(options)
            + "</select></label><span><b class='old'>━ 原版</b>　<b>━ 新版</b>　┄ 16.67 毫秒</span></div>"
            + "".join(charts) + """<div class="controls scrub">
<input id="frame" type="range" min="1" value="1" aria-label="按采集顺序选择帧">
<output for="frame" id="timing"></output></div>
<div class="jumps"><button id="peakA">原版最长帧</button><button id="peakB">新版最长帧</button>
<button id="slow">新版下一慢帧</button></div>""")


def viewer(views):
    options = "".join(f'<option value="{k}">{escape(v["title"])}</option>' for k, v in views.items())
    payload = json.dumps(views, ensure_ascii=False, allow_nan=False).replace("<", "\\u003c")
    filters = {"all": ("全部机位", len(views)), "pier": ("码头专项", sum(bool(v["prefix"]) for v in views.values())),
               "base": ("常规航线", sum(not v["prefix"] for v in views.values())),
               "changed": ("像素有变化", sum(v["changed"] > 0 for v in views.values())),
               "storm": ("雷暴", sum(v["sky"] == "storm" for v in views.values())),
               "clear": ("晴天", sum(v["sky"] == "clear" for v in views.values()))}
    scopes = "".join(f'<option value="{k}">{label}（{n}）</option>' for k, (label, n) in filters.items()
                     if n and (k == "all" or n < len(views)))
    picks = {"pier_mana_clear_day": "码头正面", "pier_mana_clear_lamp_dusk": "灯具近景",
             "pier_mana_storm_mirror": "雷暴倒影", "tern_storm_impact": "燕鸥号接水", "boost_storm_lip": "高速穿浪"}
    shortcuts = "".join(f'<button data-shot="{k}">{label}</button>' for k, label in picks.items() if k in views)
    return """
<div class="jumps">""" + shortcuts + """</div>
<div class="controls">
 <select id="scope" aria-label="机位分组">""" + scopes + """</select>
 <div><button id="prev" aria-label="上一张">←</button> <select id="view" aria-label="对照机位">""" + options + """</select>
 <button id="next" aria-label="下一张">→</button></div>
 <label><input id="size" type="checkbox"> 原始尺寸 1600 × 900</label>
</div>
<div class="overflow" id="pan"><div id="photo">
 <img id="newpic" alt="新版截图"><img id="oldpic" alt="原版截图"><i></i>
</div></div>
<div id="slider"><a id="oldurl" target="_blank" rel="noopener" class="old">原版原图 ↗</a>
<input type="range" aria-label="原版画面所占比例" id="ratio" value="50" min="0" max="100">
<a id="newurl" target="_blank" rel="noopener">新版原图 ↗</a></div>
<p id="metadata" aria-live="polite"></p><p id="pose"></p>
<script>
const views = """ + payload + """;
const el = id => document.getElementById(id);
const select = el('view');
const photo = el('photo');
const options = Array.from(select.options);
el('scope').onchange = () => {
  const scope = el('scope').value;
  select.replaceChildren(...options.filter(option => {
    const v = views[option.value];
    if (scope === 'changed') return v.changed > 0;
    if (scope === 'pier') return Boolean(v.prefix);
    if (scope === 'base') return !v.prefix;
    return scope === 'all' || scope === v.sky;
  }));
  select.selectedIndex = 0;
  update();
};
document.querySelectorAll('[data-shot]').forEach(button => button.onclick = () => {
  el('scope').value = 'all';
  select.replaceChildren(...options);
  select.value = button.dataset.shot;
  update();
});
function update() {
  const view = views[select.value];
  el('oldurl').href = el('oldpic').src = view.prefix + 'before/' + view.file + '.png';
  el('newurl').href = el('newpic').src = view.prefix + 'after/' + view.file + '.png';
  el('metadata').textContent = '第 ' + view.tick + ' 帧　·　' + view.changed.toLocaleString('zh-CN')
    + ' 个像素有差异（' + view.percent.toFixed(4) + '%）　·　其中 ' + view.large.toLocaleString('zh-CN')
    + ' 个像素的通道差超过 15　·　最大通道差 ' + view.peak + ' / 255'
    + (view.diff.length ? '　·　采集状态变化 ' + view.diff.join('、') : '　·　采集状态相同');
  el('pose').textContent = (view.lamps ? '已亮 / 昼夜联动灯 ' + view.lamps + '　·　倒影尺寸 ' + view.mirror
      : '新版升沉 ' + view.heave.toFixed(3) + ' 米　·　冲击 ' + view.impact.toFixed(3))
    + '　·　雨滴 ' + view.rain.toLocaleString('zh-CN') + '　·　闪电强度 ' + view.flash.toFixed(2);
}
function move(delta) {
  select.selectedIndex = (select.selectedIndex + delta + select.length) % select.length;
  update();
}
select.onchange = update;
el('prev').onclick = () => move(-1);
el('next').onclick = () => move(1);
el('size').onchange = () => {
  photo.classList.toggle('native', el('size').checked);
  el('pan').scrollLeft = photo.clientWidth * el('ratio').value / 100 - el('pan').clientWidth / 2;
};
el('ratio').oninput = () => photo.style.setProperty('--split', el('ratio').value + '%');
function split(e) {
  const r = photo.getBoundingClientRect();
  el('ratio').value = Math.round(100 * (e.clientX - r.left) / r.width);
  el('ratio').oninput();
}
photo.onpointerdown = e => {
  if (e.button !== 0 || (e.pointerType === 'touch' && el('size').checked)) return;
  photo.setPointerCapture(e.pointerId);
  split(e);
};
photo.onpointermove = e => { if (photo.hasPointerCapture(e.pointerId)) split(e); };
const charts = Array.from(document.querySelectorAll('.series'));
const frame = el('frame');
let times, slow;
function inspect() {
  const i = Number(frame.value) - 1;
  const sample = side => (times[side][i] / 1000).toFixed(3) + ' 毫秒' + (times[side][i] > 16670 ? '（慢帧）' : '');
  el('timing').textContent = '第 ' + (1 + Math.floor(i / 300)) + ' 轮，第 ' + (1 + i % 300) + ' 帧　'
    + '原版 ' + sample(0) + '　新版 ' + sample(1);
  const x = 64 + i * 932 / (times[0].length - 1);
  charts[el('scene').selectedIndex].querySelector('.cursor').setAttribute('d', 'M' + x + ' 8 V187');
}
function jump(i) {
  frame.value = i + 1;
  inspect();
}
function longest(side) {
  jump(times[side].indexOf(Math.max(...times[side])));
}
el('peakA').onclick = () => longest(0);
el('peakB').onclick = () => longest(1);
el('slow').onclick = () => jump(slow.find(i => i >= Number(frame.value)) ?? slow[0]);
function choose() {
  charts.forEach((chart, index) => chart.hidden = index !== el('scene').selectedIndex);
  const active = charts[el('scene').selectedIndex];
  times = JSON.parse(active.dataset.us);
  frame.max = times[0].length;
  slow = times[1].map((t,i) => t > 16670 ? i : -1).filter(i => i >= 0);
  el('slow').disabled = !slow.length;
  el('slow').textContent = slow.length ? '新版下一慢帧' : '新版无慢帧';
  longest(1);
}
charts.forEach(chart => {
  const svg = chart.querySelector('svg');
  svg.onpointermove = event => {
    const box = svg.getBoundingClientRect();
    const f = (1000 * (event.clientX - box.left) / box.width - 64) / 932;
    frame.value = 1 + Math.round(f * (times[0].length - 1));
    inspect();
  };
});
document.querySelectorAll('.case').forEach(card => card.onclick = () => {
  el('scene').selectedIndex = Number(card.dataset.scene);
  choose();
});
frame.oninput = inspect;
el('scene').onchange = choose;
choose();
update();
</script>"""


STYLE = """
:root{color-scheme:dark;--ink:#eaf7fb;--mute:#abc3ce;--mint:#60ebcf;--rule:#294351;--panel:#0c212d}
*{box-sizing:border-box}
body{margin:0 auto;padding:1.6rem clamp(12px,3.6vw,54px) 4rem;max-width:1260px;background:#071721;
 color:var(--ink);font:16px/1.7 system-ui,"PingFang SC",sans-serif;font-variant-numeric:tabular-nums}
header,section{padding-bottom:1.4rem;border-bottom:1px solid var(--rule)}
nav,.controls,#slider{display:flex;align-items:center;gap:1rem}
nav,.controls{flex-wrap:wrap;justify-content:space-between;font-size:.94rem}
nav{margin:0 0 2.3rem;font-weight:600}
nav span{letter-spacing:.1em}
a,b,summary{color:var(--mint);text-decoration:none}
a:hover{text-decoration:underline}
h1,h2{line-height:1.3;letter-spacing:.015em;margin:1rem 0 .7rem}
h1{font-size:clamp(1.7rem,3vw,2.65rem)}
h2{margin-top:1.8rem;font-size:1.32rem}
p{color:var(--mute);margin:.48rem 0}
.overflow{overflow:auto}
table{width:100%;border-collapse:collapse;font-size:.94rem;white-space:nowrap}
td,th{padding:10px 12px;border-bottom:1px solid var(--rule);text-align:right}
th{color:var(--mute);font-weight:500}
th,tbody tr:hover{background:var(--panel)}
td:first-child,th:first-child{position:sticky;left:0;background:var(--panel);text-align:left}
#speed>div:first-of-type td:nth-child(3){font-weight:650}
.highlights{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:10px;margin:1.25rem 0 .2rem}
.case{display:grid;gap:.1rem;background:var(--panel);padding:.8rem 1rem;border:1px solid var(--rule);
 border-radius:10px;color:var(--mute);font-size:.88rem}
.case:hover,.case:focus-visible{border-color:var(--mint);text-decoration:none}
.case>span:first-child{font-size:1rem;color:var(--ink);display:flex;justify-content:space-between}
.case strong{font-size:clamp(1.6rem,2.7vw,2.15rem);line-height:1.45}
.case small{font-size:.82rem}
.case>span:nth-child(4){margin-top:.45rem;padding-top:.4rem;border-top:1px solid var(--rule)}
.good{color:var(--mint)}.warn{color:#ffd29b}
.scrub{margin:.35rem 0;font-size:.85rem}
.jumps{display:flex;gap:.5rem;flex-wrap:wrap;font-size:.82rem;margin:.6rem 0}
.jumps button:disabled{cursor:default;opacity:.65;border-color:var(--rule)}
#frame{flex:1;min-width:160px}
#profile{scroll-margin-top:1rem}
@media(max-width:980px){.highlights{grid-template-columns:repeat(2,minmax(0,1fr))}}
.controls{margin:1.5rem 0 .7rem}
select,button,input,summary{cursor:pointer;accent-color:var(--mint)}
button,select{font:inherit;color:inherit;padding:.35rem .6rem;border:1px solid #40606f;
 border-radius:6px;background:var(--panel)}
button:hover,select:hover{border-color:var(--mint)}
summary{padding:.75rem 0}
.old{color:#f3b679}
.series{overflow:auto}
svg{width:100%;min-width:620px;fill:var(--mute);font-size:13px}
#photo{--split:50%;position:relative;aspect-ratio:16/9;cursor:ew-resize;user-select:none;touch-action:pan-y}
#photo.native{width:1600px;touch-action:auto}
#photo img{width:100%;height:100%;position:absolute;inset:0;pointer-events:none}
#oldpic{clip-path:inset(0 calc(100% - var(--split)) 0 0)}
#photo i{position:absolute;top:0;bottom:0;left:var(--split);transform:translateX(-50%);
 border-left:2px solid white;box-shadow:0 0 6px #071721}
#slider{margin-top:.75rem;font-size:.9rem}
#ratio{flex:1;min-width:60px}
#metadata,#pose{font-size:.9rem}
@media(max-width:560px){
 .highlights{gap:6px}.case{padding:.6rem;font-size:.76rem}.case>span:first-child{font-size:.85rem}
 .controls{gap:.5rem;font-size:.86rem}select{max-width:59vw}
 td,th{padding:7px 8px;font-size:.85rem}nav{gap:.5rem;margin-bottom:1.2rem}nav span{width:100%}
}
"""


def report(root, cfg, totals, views, traces, columns, args):
    speed, trials = performance(totals)
    trajectory, images = trace_table(traces), image_table(views)
    primary = primary_cases(root)
    pier = primary is PIER
    title = "玛纳码头 · 晴天与雷暴实测" if pier else "玛纳码头与燕鸥号穿浪实测"
    versions = f"原版 {args.old} → 新版 {args.new}"
    device = (f"{cfg['gpu']} · {cfg['platform']} {cfg['os_version']} · Godot {cfg['godot']} · "
              f"{cfg['driver'].capitalize()} Forward+")
    settings = ("两版均使用 1600 × 900 窗口、85% 三维渲染比例，开启垂直同步、TAA、SSAO 与辉光。"
                "实测保留音效混音，使用 Dummy 驱动静音输出。")
    focus = "码头正面和黄昏" if pier else "码头和穿浪"
    tests = f"{focus}在每种天气下各测 {args.rounds} 轮，每轮预热 90 帧后记录 300 帧。"
    if "mana_pan_clear" in totals:
        tests += "环视单独补测 1 轮，补测中的黄昏数据未并入主测。" if pier else "环视和黄昏各补测 1 轮。"
    if "mana_switch_clear" in totals:
        switches = len(totals["mana_switch_clear"]["a"]["runs"])
        tests += f"另测 {switches} 轮开灯过程，在白天预热，从切换至黄昏的操作开始计时。"
    if pier and "tern_clear" in totals:
        legs = len(totals["tern_clear"]["a"]["runs"])
        tests += f"燕鸥号穿浪另测 {legs} 轮，重复的码头正面数据也未并入主测。"
    metric = ("FPS 按总帧数除以总耗时计算。P95 取合并帧耗时排序后第 95 百分位，慢帧为用时超过 16.67 毫秒的帧。"
              "箭头从原版指向新版。平均帧率达到 60 时，仍需结合慢帧占比判断稳定性。")
    regular = [r for r in traces if not r["pier"]]
    extra = [r for r in traces if r["pier"]]
    count = sum(r["frames"] for r in regular)
    physics = (f"以每秒 {1 / cfg['step_s']:.0f} 步回放常规航线 {count:,} 帧，每帧核对 {columns} 个字段，"
               f"共 {count * columns:,} 个值。其中 {sum(r['bad'] for r in regular):,} 帧存在差异。"
               "检查涵盖七个采样点的水高与接触、船体姿态、镜头、风雨、闪电和尾迹。")
    if extra:
        frames = sum(r["frames"] for r in extra)
        width = extra[0]["columns"]
        physics += (f"码头专项另核对 {frames:,} 帧，每帧 {width} 个字段，共 {frames * width:,} 个值。"
                    f"专项有 {sum(r['bad'] for r in extra):,} 帧存在差异，其中昼夜联动灯总数或亮灯数变化 "
                    f"{sum(r['count_diffs'] for r in extra):,} 帧。计入发光强度、木筏灯和倒影灯光后，灯光差异共 "
                    f"{sum(r['lamp_diffs'] for r in extra):,} 帧。")
    physics += "下表的升沉、冲击和雨滴峰值取自新版。"
    n_equal = sum(not v["changed"] for v in views.values())
    n_state = sum(not v["diff"] for v in views.values())
    total_pixels = sum(v["changed"] for v in views.values())
    visuals = (f"{len(views)} 组中有 {n_state} 组采集状态一致，{n_equal} 组逐像素相同，合计 {total_pixels:,} 个像素有变化。"
               "单个像素按各颜色通道绝对差的最大值计，范围为 0 到 255。")
    if extra:
        shots = [v for v in views.values() if v["prefix"]]
        visuals += (f"其中码头专项有 {len(shots)} 组，{sum(not v['changed'] for v in shots)} 组逐像素相同。"
                    f"全部机位中有 {sum(v['large'] for v in views.values()):,} 个像素的通道差超过 15。")
    elif pier:
        visuals += "本次未提供码头专项机位，仅核对了常规航线。"
    html = f"""<!DOCTYPE html>
<html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>{title}</title><style>{STYLE}</style></head>
<body>
<nav><span>漂流小镇　/　实机对照</span><div><a href="#speed">帧率</a>　<a href="#views">画面对照</a>　
<a href="#motion">受浪与天气</a>　<a href="数据摘要.md" download>下载摘要 ↓</a></div></nav>
<header><b>{escape(versions)}</b><h1>{title}</h1><p>{escape(device)}</p>
{highlights(totals, primary)}<p>选择场景查看逐帧耗时。慢帧指超过 16.67 毫秒的帧。</p></header>
<main>
<section id="speed"><h2>帧率与稳定性</h2><p>{tests}</p>{speed[0]}<p>{metric}</p><p>{settings}</p>
{chart(totals)}<details><summary>各轮结果、慢帧数与最长帧</summary>{trials[0]}</details></section>
<section id="views"><h2>同机位画面对照</h2><p>{visuals}</p><p>左右拖动画面或滑杆。左侧为原版，右侧为新版。勾选原始尺寸后可滚动查看细节。</p>
{viewer(views)}<details><summary>所有机位的像素与状态差异</summary>{images[0]}</details></section>
<section id="motion"><h2>船体受浪与天气回放</h2><p>{physics}</p>{trajectory[0]}</section>
</main></body></html>
"""
    markdown = "\n\n".join(["# " + title, versions, device, settings, "## 晴天与雷暴下的帧率", tests, speed[1],
                            metric, "### 各轮结果、慢帧数与最长帧", trials[1], "## 船体受浪与天气回放", physics,
                            trajectory[1], "## 同机位画面对照", "[打开离线对照网页](index.html)", visuals, images[1]])
    (root / "index.html").write_text(html, encoding="utf-8")
    (root / "数据摘要.md").write_text(markdown + "\n", encoding="utf-8")
    print(speed[1], physics, visuals, sep="\n")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("root", type=Path, help="实机采集目录")
    cli.add_argument("--old", help="原版标识，默认码头专项 b4cdc89，穿浪版 a781e6c")
    cli.add_argument("--new", default="本地优化版", help="新版标识")
    cli.add_argument("--rounds", type=int, help="每版轮数，默认码头专项 4 轮，穿浪版 3 轮")
    cli.add_argument("--workers", type=int, default=2, choices=range(1, 5), help="PNG 对比进程数")
    cli.add_argument("--timings-only", action="store_true", help="只校验并输出帧耗时表格")
    args = cli.parse_args()
    if args.rounds is not None and args.rounds < 1:
        cli.error("测试轮数至少为 1")
    try:
        cfg, totals = timings(args.root, args.rounds)
        if args.timings_only:
            speed, trials = performance(totals)
            print(speed[1], trials[1], sep="\n\n")
            return
        args.rounds = len(totals["mana_clear"]["a"]["runs"])
        args.old = args.old or ("b4cdc89" if primary_cases(args.root) is PIER else "a781e6c")
        views, traces, columns = captures(args.root, cfg, args.workers)
        report(args.root, cfg, totals, views, traces, columns, args)
    except (OSError, ValueError, KeyError, TypeError, struct.error, zlib.error) as exc:
        cli.error(f"无法生成报告，请核对采集数据。{exc}")


if __name__ == "__main__":
    main()

"""汇总玛纳码头和燕鸥号四轮交错复测，生成独立的离线报告。

python3 focus_report.py 输出目录 --source 数据目录 --old 原版提交 --new 改版提交
数据目录下 test/{a1,b1,b2,a2,b3,a3,a4,b4}/frames.json 来自 sandbox focus。
可选 test/{u1,v1}/frames.json 为关闭同步的一轮补测。
可选 test/{harbor_before,harbor_after}/frames.json 来自 sandbox harbor。
可选 shots/{before,after}/ 提供 shots.json 与 PNG，比较截图需安装 Pillow。
"""
import argparse
import csv
from html import escape
import json
import math
from pathlib import Path
import shutil

HERE = Path(__file__).resolve().parent
CASES = {"mana": "玛纳码头", "tern": "燕鸥号穿浪"}
HARBOR = {"mana_pan": "码头左右环视", "mana_dusk": "黄昏正视码头"}
VIEWS = {
    "spawn": "出生点", "mana": "玛纳码头", "beach": "沙滩浅水", "reef": "珊瑚礁",
    "nearshore": "普通近海", "open": "开放海域", "raft": "木筏近景", "far": "远洋 12 公里",
    "south": "南湾长浪", "outer": "外海巨浪", "tube": "浪管内部", "crossing": "燕鸥号穿浪",
    "wake": "燕鸥号尾流", "rider": "冲浪者",
}
MAIN = "a1 b1 b2 a2 b3 a3 a4 b4".split()
FREE = ["u1", "v1"]
EXTRA = ["harbor_before", "harbor_after"]
DRAW = ["draw_calls", "primitives", "objects"]
CAMERA = ["eye", "direction", "fov", "time_s", "dusk"]
STATE = CAMERA + ["boat", "course_rad", "speed_m_s", "moored", "reflection", "tern"]


def check(cond, msg):
    if not cond:
        raise ValueError(msg)


def read(path, mode):
    d = json.loads(path.read_text(encoding="utf-8"))
    check(d["settings"]["mode"] == mode and not d["errors"], f"{path} 未通过 {d['errors']}")
    check(d["settings"]["renderer"] == "forward_plus", f"{path} 非 Forward+")
    return d


def changed(x, y, required=()):
    return sorted(k for k in set(required) | set(x) | set(y) if k not in x or k not in y or x[k] != y[k])


def copy_file(src, dest):
    dest.parent.mkdir(parents=True, exist_ok=True)
    if src.resolve() != dest.resolve():
        shutil.copyfile(src, dest)


def distribution(records):
    raw = sorted(us for entry in records for us in entry["frame_us"])
    n = len(raw)
    check(n and raw[0] > 0, "缺少有效帧耗时")
    total = sum(raw)
    count = sum(us > 16670 for us in raw)
    result = {
        "frames": n, "total_us": total, "fps": n * 1e6 / total,
        "mean_ms": total / n / 1000, "max_ms": raw[-1] / 1000,
        "over_16_67ms": count, "over_16_67ms_pct": count * 100 / n,
        "over_33ms": sum(us > 33333 for us in raw), "over_50ms": sum(us > 50000 for us in raw),
    }
    for p in (95, 99):
        result[f"p{p}_ms"] = raw[math.ceil(n * p / 100) - 1] / 1000
    for key in DRAW:
        result[key] = sum(entry[key] * len(entry["frame_us"]) for entry in records) / n
        check(result[key] > 0, "缺少真实绘制计数")
    return result


def timings(root, out, labels, vsync, cases=CASES, filename="frames.csv"):
    raw = {}
    for tag in labels:
        src = root / "test" / tag / "frames.json"
        data = read(src, "frames")
        check(set(data["results"]) == set(cases), f"{tag} 场景与测试组不符")
        settings = data["settings"]
        check(settings["vsync"] == vsync, f"{tag} 垂直同步设置与分组不符")
        check(settings["samples"] == 300 and settings["warmup"] == 90 and settings["sandbox"],
              f"{tag} 需要在沙盒预热 90 帧后采样 300 帧")
        check(settings["window_px"] == [1600, 900] and settings["fps_limit"] == 0,
              f"{tag} 需要 1600 × 900 且不额外限制帧率")
        raw[tag] = data
        copy_file(src, out / "test" / tag / "frames.json")
    reference = raw[labels[0]]
    result = {"settings": reference["settings"], "settings_differences": {}, "scenes": {}}
    for tag, data in raw.items():
        diffs = changed(data["settings"], reference["settings"])
        if diffs:
            result["settings_differences"][tag] = diffs
    before_tags = {labels[0]} if len(labels) == 2 else {tag for tag in labels if tag.startswith("a")}
    for scene in cases:
        runs, differences, draw_changes = {}, {}, {}
        baseline = reference["results"][scene]
        for tag, record in raw.items():
            entry = record["results"][scene]
            check(len(entry["frame_us"]) == record["settings"]["samples"], f"{tag} {scene} 帧数不完整")
            metrics = distribution([entry])
            for key in ("fps", "mean_ms", "p95_ms", "max_ms", "over_33ms", "over_50ms"):
                check(math.isclose(metrics[key], entry[key], rel_tol=1e-6), f"{tag} {scene} {key} 汇总与原始帧不符")
            runs[tag] = metrics
            fields = [k for k in DRAW if not math.isclose(entry[k], baseline[k], rel_tol=1e-9)]
            if fields:
                draw_changes[tag] = fields
            for phase in ("initial", "final"):
                delta = changed(baseline[phase], entry[phase], STATE)
                if delta:
                    differences.setdefault(tag, {})[phase] = delta
        groups = {}
        for name in ("before", "after"):
            items = [d["results"][scene] for tag, d in raw.items() if (tag in before_tags) == (name == "before")]
            groups[name] = distribution(items)
        result["scenes"][scene] = {
            **groups, "runs": runs, "state_differences": differences, "draw_differences": draw_changes,
            "delta_ms": groups["after"]["mean_ms"] - groups["before"]["mean_ms"],
            "delta_fps_pct": 100 * (groups["after"]["fps"] / groups["before"]["fps"] - 1),
        }
    with (out / filename).open("w", encoding="utf-8", newline="") as stream:
        rows = csv.writer(stream, lineterminator="\n")
        rows.writerow(["run", "version", "scene", "frame", "frame_us"])
        for tag, data in raw.items():
            version = "before" if tag in before_tags else "after"
            for scene in cases:
                for index, us in enumerate(data["results"][scene]["frame_us"], 1):
                    rows.writerow([tag, version, scene, index, us])
    result["csv"] = filename
    return result


def compare(root, after, out):
    before = root / "shots" / "before"
    if not before.is_dir() or not after.is_dir():
        return None
    from PIL import Image, ImageChops
    left, right = [read(folder / "shots.json", "shots") for folder in (before, after)]
    for name, directory in (("before", before), ("after", after)):
        copy_file(directory / "shots.json", out / "shots" / name / "shots.json")
    rows = {}
    for scene, name in VIEWS.items():
        for slot, light in (("day", "白天"), ("dusk", "黄昏")):
            key = f"{scene}_{slot}"
            x, y = left["results"][key], right["results"][key]
            check(x["dusk"] == y["dusk"] == (slot == "dusk"), f"{key} 昼暮标记错误")
            a, b = [dir_ / (key + ".png") for dir_ in (before, after)]
            with Image.open(a) as im1, Image.open(b) as im2:
                check(im1.size == im2.size == (1600, 900), f"{key} 截图尺寸错误")
                diff = ImageChops.difference(im1.convert("RGB"), im2.convert("RGB"))
                channels = diff.split()
                largest = ImageChops.lighter(channels[0], ImageChops.lighter(*channels[1:]))
                pixels = im1.width * im1.height
                count = pixels - largest.histogram()[0]
                mean = sum((i % 256) * v for i, v in enumerate(diff.histogram())) / (pixels * 3)
            for branch, path in (("before", a), ("after", b)):
                copy_file(path, out / "shots" / branch / path.name)
            rows[key] = {
                "title": name + " · " + light,
                "camera_differences": [k for k in CAMERA if k not in x or k not in y or x[k] != y[k]],
                "state_differences": changed(x, y, STATE),
                "different_pixels": count, "different_pct": 100 * count / pixels,
                "max_channel_error": largest.getextrema()[1], "mean_channel_error": mean,
                "black_pixels": [x.get("black_pixels"), y.get("black_pixels")],
            }
    worst_key = max(rows, key=lambda key: rows[key]["different_pixels"])
    return {
        "settings_differences": changed(left["settings"], right["settings"]),
        "rgb_equal": sum(not row["different_pixels"] for row in rows.values()),
        "camera_equal": sum(not row["camera_differences"] for row in rows.values()),
        "most_different": worst_key, "max_channel_error": max(r["max_channel_error"] for r in rows.values()),
        "state_equal": sum(not row["state_differences"] for row in rows.values()), "pairs": rows,
    }


def table(head, body):
    return ('<div class="scroll" tabindex="0"><table><thead><tr>' +
            "".join(f"<th>{h}</th>" for h in head) + "</tr></thead><tbody>" +
            "".join("<tr>" + "".join(f"<td>{v}</td>" for v in row) + "</tr>" for row in body) +
            "</tbody></table></div>")


def render_times(data, title, cases=CASES):
    s = data["settings"]
    info = f"{s['gpu']} · {s['driver']} · Godot {s['godot']} · {s['window_px'][0]} × {s['window_px'][1]} · 3D 缩放 {s['scale_3d']:.0%}"
    html = f"<section><h2>{title}</h2><p>{escape(info)} · 每轮先预热 {s['warmup']} 帧，再采样 {s['samples']} 帧。</p>"
    issues = data["settings_differences"]
    html += f"<strong>设备或画质设置有差异，请分别解读 {escape(str(issues))}</strong>" if issues else "<p>各轮设备、画质和采样设置一致。</p>"
    total, runs, deltas = [], [], []
    for scene, name in cases.items():
        d = data["scenes"][scene]
        changed_states = d["state_differences"]
        html += (f"<strong>{name} 起止状态有差异 {escape(str(changed_states))}</strong>"
                 if changed_states else f"<span>{name} · 各轮起止状态一致</span>")
        draws = "绘制计数有变化" if d["draw_differences"] else "绘制计数一致"
        deltas.append(f"{name} · 平均帧时 {d['delta_ms']:+.3f} ms · FPS {d['delta_fps_pct']:+.2f}% · {draws}")
        for group, label in (("before", "原版"), ("after", "改版")):
            m = d[group]
            total.append([f"{name} · {label}", m["frames"], f"{m['fps']:.2f}", f"{m['mean_ms']:.3f}",
                          f"{m['p95_ms']:.3f}", f"{m['p99_ms']:.3f}", f"{m['max_ms']:.3f}",
                          f"{m['over_16_67ms_pct']:.2f}% ({m['over_16_67ms']})",
                          f"{m['draw_calls']:,.1f}", f"{m['primitives']:,.0f}", f"{m['objects']:,.1f}"])
        for tag, m in d["runs"].items():
            runs.append([name, f'<a href="test/{tag}/frames.json">{tag.upper()} ↗</a>', f"{m['fps']:.2f}",
                         f"{m['mean_ms']:.3f}", f"{m['p95_ms']:.3f}", f"{m['p99_ms']:.3f}",
                         f"{m['over_16_67ms_pct']:.2f}%", f"{m['draw_calls']:,.1f}", f"{m['primitives']:,.0f}"])
    html += table(["场景", "帧数", "总 FPS", "均值 ms", "P95 ms", "P99 ms", "最长 ms", "＞16.67 ms", "绘制调用", "图元", "对象"], total)
    html += "<p>改版相对原版的变化<br>" + "<br>".join(deltas) + "</p>"
    html += f'<a href="{data["csv"]}" download>逐帧 CSV ↓</a>'
    html += "<details open><summary>各轮结果 · 点击轮次查看原始数据</summary>"
    html += table(["场景", "轮次", "FPS", "均值 ms", "P95 ms", "P99 ms", "＞16.67 ms", "绘制调用", "图元"], runs)
    return html + "</details></section>"


def render_shots(data):
    if data is None:
        return "<section><h2>昼暮截图</h2><p>未提供完整截图目录，未作图像对照。</p></section>"
    html = f"""<section><h2>昼暮截图</h2><p>共 28 对。机位与时刻一致 {data['camera_equal']} 对，RGB 完全相同 {data['rgb_equal']} 对。
    逐像素比较三个颜色通道，不比较透明度。最大差值以 0 到 255 的通道值计。</p>
    <p><a href="shots/before/shots.json">原版机位 ↗</a>　<a href="shots/after/shots.json">改版机位 ↗</a></p>"""
    if data["settings_differences"]:
        html += "<strong>截图设置不同 · " + escape("、".join(data["settings_differences"])) + "</strong>"
    worst = data["pairs"][data["most_different"]]
    if worst["different_pixels"]:
        html += (f'<p>差异像素最多的画面为 <a href="#{data["most_different"]}">{worst["title"]}</a>'
                 f'占该图的 {worst["different_pct"]:.4f}%。全组最大通道差值为 {data["max_channel_error"]}。</p>')
    for key, row in data["pairs"].items():
        cam = "机位和时刻一致" if not row["camera_differences"] else "差异项 " + "、".join(row["camera_differences"])
        html += f"""<article id="{key}"><h3>{row['title']}</h3><p>{escape(cam)} · RGB 不同 {row['different_pixels']:,} 像素
        ({row['different_pct']:.5f}%) · 最大差值 {row['max_channel_error']} · 平均绝对差值 {row['mean_channel_error']:.6f}</p><div class="pair">"""
        for label, text in (("before", "原版"), ("after", "改版")):
            link = f"shots/{label}/{key}.png"
            html += f'<a href="{link}" target="_blank"><img width="1600" height="900" loading="lazy" src="{link}" alt="{row["title"]} {text}">{text}原图 ↗</a>'
        html += "</div></article>"
    return html + "</section>"


PAGE = """<!doctype html><html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>漂流小镇 · 码头与穿浪复测</title>
<style>
:root{color-scheme:dark}body{margin:auto;max-width:1240px;padding:24px;background:#0c1e26;color:#e6f5f4;
font:15px/1.6 system-ui,sans-serif;font-variant-numeric:tabular-nums}
h1,h2,h3,p{margin:8px 0}p,summary{color:#aec7ce}a,span{color:#6ee2c9;margin-right:12px}
strong{display:block;color:#ffcb88}section,article{margin:24px 0;padding-top:10px;border-top:1px solid #314853}
.scroll{overflow:auto}table{width:100%;white-space:nowrap;border-collapse:collapse;text-align:right;font-size:14px;margin:12px 0}
td,th{padding:8px;border-bottom:1px solid #314853}th{background:#162e39}td:first-child,th:first-child{text-align:left}
tbody tr:nth-child(even){background:#112833}summary{cursor:pointer}img{width:100%;height:auto;border-radius:6px;display:block}
.pair{display:grid;grid-template-columns:1fr 1fr;gap:10px}.pair a{margin:0}
@media(max-width:690px){body{padding:12px}.pair{grid-template-columns:1fr}h1{font-size:22px}}
</style><main><h1>漂流小镇 · 码头与穿浪复测</h1>"""


def build(args):
    root, out = args.source.resolve(), args.out.resolve()
    check(out != root, "请提供单独的报告输出目录")
    after = args.after or root / "shots/after"
    if not after.is_absolute():
        after = root / after
    if args.after is not None:
        check(after.is_dir(), f"未找到 {after}")
    out.mkdir(parents=True, exist_ok=True)
    result = {"before": args.old, "after": args.new, "synced": timings(root, out, MAIN, 1)}
    if all((root / "test" / key / "frames.json").is_file() for key in FREE):
        result["uncapped"] = timings(root, out, FREE, 0, filename="frames_uncapped.csv")
    if all((root / "test" / key / "frames.json").is_file() for key in EXTRA):
        result["harbor"] = timings(root, out, EXTRA, 1, HARBOR, "frames_harbor.csv")
    result["screenshots"] = compare(root, after, out)
    html = PAGE + f"""<p>原版 {escape(args.old)}（A）与改版 {escape(args.new)}（B）按 A1、B1、B2、A2、B3、A3、A4、B4 交错采样。</p>
    <a href="summary.json">统计数据 ↗</a><a href="#shots">昼暮对照 ↓</a>
    <p>总 FPS 使用总帧数除以总耗时。P95 和 P99 取合并帧序列升序排列后的对应百分位，慢帧统计严格大于 16,670 微秒的帧。
    绘制调用、图元和对象均为每帧平均数。起止状态核对船位、航向、相机和采样时间等记录。</p>"""
    if (out / "boats" / "index.html").is_file():
        html += '<a href="boats/index.html">两船受浪对照 ↗</a>'
    html += render_times(result["synced"], "开启垂直同步 · 四轮合计")
    if "harbor" in result:
        html += render_times(result["harbor"], "码头补测 · 白天左右各转 72°，黄昏正视各一轮", HARBOR)
    if "uncapped" in result:
        html += render_times(result["uncapped"], "关闭垂直同步 · 单轮补充（U1 原版，V1 改版）")
    html += '<div id="shots">' + render_shots(result["screenshots"]) + '</div></main></html>'
    (out / "summary.json").write_text(json.dumps(result, ensure_ascii=False, indent=2, allow_nan=False), encoding="utf-8")
    (out / "index.html").write_text(html, encoding="utf-8")
    print(out / "index.html")
    for scene, values in result["synced"]["scenes"].items():
        print(scene, "fps", values["before"]["fps"], values["after"]["fps"], "state differences", values["state_differences"])
    shots = result["screenshots"]
    if shots:
        print("RGB equal",shots["rgb_equal"],"camera equal",shots["camera_equal"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("out", type=Path, help="输出目录，须与数据目录分开")
    parser.add_argument("--source", "--root", type=Path, default=HERE, help="包含 test 和 shots 的目录，默认为脚本所在目录")
    parser.add_argument("--old", default="64868ae", help="原版标识")
    parser.add_argument("--after", type=Path, help="改版截图目录，可使用相对于数据目录的路径，默认 shots/after")
    parser.add_argument("--new", default="", help="改版标识")
    try:
        build(parser.parse_args())
    except (ValueError, TypeError, OSError, KeyError) as exc:
        parser.error(str(exc))

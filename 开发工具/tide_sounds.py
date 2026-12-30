"""Create the offline seven-stem audition from the original game WAVs."""
from array import array
import base64
from io import BytesIO
import math
from pathlib import Path
import sys
import wave

ASSETS = Path(__file__).resolve().parent.parent / "assets"
titles={
 'swell':('远处涌浪','低沉的浪声先到，浪花退得更慢。'),
 'foam':('船首与板尾','水流推开时，细密的气泡在表面破裂。'),
 'wind':('海上阵风','不同频段的风声时近时远。'),
 'rain':('海上落雨','绵密的雨幕中，几滴较大的雨点落在甲板上。'),
 'thunder':('远雷','几次短促的裂响后，低沉的回声逐渐消散。'),
 'strain':('船木受力','船板弯曲时，木纤维发出几声短促的吱响。'),
 'line_strain':('鱼线绷紧','鱼线擦过导环，收紧时摩擦声逐渐变亮。')}


def card(i, k):
    name, desc = titles[k]
    filename = k + ".wav"
    content = (ASSETS / filename).read_bytes()
    with wave.open(BytesIO(content), "rb") as stream:
        if (stream.getnchannels(), stream.getsampwidth(), stream.getframerate()) != (1, 2, 24000):
            raise ValueError(f"{filename} 应为 24 kHz 单声道 16 位 PCM")
        samples = array("h", stream.readframes(stream.getnframes()))
        duration = len(samples) / stream.getframerate()
    if sys.byteorder != "little":
        samples.byteswap()
    if len(samples) < 288 or not any(samples):
        raise ValueError(f"{filename} 过短或无声音")
    width, extra = divmod(len(samples), 288)
    chunks = []
    start = 0
    for j in range(288):
        end = start + width + int(j < extra)
        chunks.append(max(map(abs, samples[start:end])) / 32768)
        start = end
    peak = 20 * math.log10(max(chunks))
    path = "".join(f"M{2*j+1} {32-value*46:.1f}v{max(1, round(value*92, 1))}"
                   for j, value in enumerate(chunks))
    src = base64.b64encode(content).decode("ascii")
    loop=f'<label><input type="checkbox" aria-label="循环播放{name}"> 循环</label>' if i<=4 else '<small>单次事件</small>'
    return f'''<article>
 <header><h3><b>0{i}</b> {name}</h3>{loop}</header>
 <p>{desc}</p>
 <div class="wave"><svg viewBox="0 0 576 64" preserveAspectRatio="none" aria-hidden="true">
 <path d="{path}" stroke="currentColor" stroke-width="1.16" /></svg>
 <div class="cursor"></div><input type="range" value="0" min="0" max="1000" aria-label="{name}播放进度"></div>
 <audio controls preload="metadata" aria-label="{name}" src="data:audio/wav;base64,{src}"></audio>
 <footer><span>{filename}</span><span>{duration:.2f} 秒 · 峰值 {peak:.1f} dBFS</span></footer>
</article>'''


def build_audio_page(output):
    page = '''<!doctype html><html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>漂流小镇 · 海上的声音</title><style>
:root{color-scheme:dark;--sea:#68dec3;--muted:#a1c3ca;--line:#285366}
*{box-sizing:border-box}body{margin:0;background:#071d2a radial-gradient(ellipse at top left,#12414c 0,transparent 54%);color:#f0fbfc;font:16px/1.55 system-ui,sans-serif}
main{max-width:1160px;margin:auto;padding:42px 30px}h1,h2,h3,p{margin:0}h1{font-weight:650;font-size:clamp(27px,4vw,42px);line-height:1.32;margin:10px 0}
p,small,label,footer{color:var(--muted)}.brand{color:var(--sea);letter-spacing:.2em;font-size:13px;font-weight:700}
.intro{max-width:760px}.group{display:flex;align-items:center;gap:14px;margin:38px 0 14px}
h2{font-size:20px}.rule{height:1px;background:var(--line);flex:1}
.group span{color:var(--muted);font-size:14px}section{display:grid;grid-template-columns:1fr 1fr;gap:14px}
article{background:#102e3be3;border:1px solid var(--line);padding:20px 22px;border-radius:14px;min-width:0}
article:has(audio:playing),article.active{border-color:var(--sea)}
header,footer{display:flex;justify-content:space-between;align-items:center;gap:7px}
h3{font-size:19px;font-weight:620}b{color:var(--sea);font:14px ui-monospace,monospace;vertical-align:2px;margin-right:9px}
article p{margin-top:6px;font-size:15px}footer{font-size:12px;font-variant-numeric:tabular-nums;flex-wrap:wrap;margin-top:10px}
small,label{font-size:13px}label{cursor:pointer}input{accent-color:var(--sea);vertical-align:-2px}
.wave{position:relative;width:100%;height:60px;margin:14px 0;color:#56aaa9;border-bottom:1px solid var(--line)}
.wave svg,.wave input,.cursor{position:absolute;inset:0}svg{width:100%;height:100%}
.wave input{margin:0;opacity:0;width:100%;height:100%;cursor:pointer}.wave:focus-within{outline:2px solid var(--sea)}
.cursor{width:0;background:#69e4c622;border-right:2px solid var(--sea);pointer-events:none}
audio{display:block;width:100%;height:39px}aside{padding:20px 0;color:var(--muted);font-size:14px;max-width:790px}
@media(max-width:765px){main{padding:24px 14px}section{grid-template-columns:1fr}article{padding:17px 15px}}
</style></head><body><main><div class="brand">MANA　/　漂流小镇</div>
<h1>海上的声音</h1><p class="intro">七段独立音效原声。点击播放后，可拖动波形定位。游戏会根据海况、船速和动作调节各层音量与位置，实际听感随场景变化。</p>
<div class="group"><h2>海面与天气</h2><div class="rule"></div><span>4 段可循环</span></div><section>'''
    cards = [card(i, k) for i, k in enumerate(titles, 1)]
    page += ''.join(cards[:4])+'''</section><div class="group"><h2>瞬间的声音</h2><div class="rule"></div><span>3 段事件声</span></div><section>'''+''.join(cards[4:])
    page += '''</section><aside>全部原声由程序合成，使用 24 kHz、16 位单声道 PCM。峰值为原文件的数字采样峰值。试听时一次播放一段，离线即可使用。</aside>
</main><script>
const tracks = Array.from(document.querySelectorAll('audio'));
tracks.forEach(a => {
 const card=a.closest('article'), slider=card.querySelector('input[type=range]'), loop=card.querySelector('input[type=checkbox]');
 if(loop) loop.onchange=()=>{a.loop=loop.checked};
 function update(){
  const value=a.duration ? a.currentTime / a.duration : 0;
  slider.value=Math.round(1000*value);
  slider.setAttribute('aria-valuetext',a.currentTime.toFixed(1)+' 秒');
  card.querySelector('.cursor').style.width=(100*value)+'%';
 }
 a.addEventListener('timeupdate',update);
 a.addEventListener('play',()=>{tracks.forEach(other=>{if(other!==a)other.pause()});card.classList.add('active')});
 a.addEventListener('pause',()=>card.classList.remove('active'));
 slider.oninput=()=>{if(a.duration)a.currentTime=a.duration*slider.value/1000;update()};
});
</script></body></html>'''
    output.write_text(page, encoding="utf-8")

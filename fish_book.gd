extends RefCounted
# Stable inventory IDs. The first six also occur in earlier v1 saves.
const KEYS=[
 "fish_silver","fish_parrot","fish_flying","fish_bonito","fish_amber","fish_pennant",
 "fish_goat","fish_puffer","fish_lion","fish_mahi","fish_ribbon","fish_lantern"
]
const NAMES=[
 "银鳞沙丁","青衣鹦嘴鱼","蓝翼飞鱼","条纹鲣","金背鰤","白帆蝶鱼",
 "绯纹羊鱼","星斑河鲀","红羽蓑鲉","绿金鲯鳅","银带鱼","霞光灯笼鱼"
]
const RARITY=["常见","少见","稀有"]
# Lower/upper total length (cm), condition factor, species rarity.
# Weight in grams = K * length_cm^3 / 100. K varies between individuals.
const SIZES=[
 [13.,29.,.91,0], [23.,62.,1.95,1], [19.,43.,.87,0],
 [36.,94.,1.51,0], [49.,119.,1.32,2], [10.,24.,2.24,1],
 [17.,43.,1.22,0], [15.,45.,2.46,1], [18.,44.,1.51,2],
 [53.,124.,.94,1], [52.,132.,.105,1], [9.,21.,1.2,2]
]
const TEMPO=[1.24,.93,1.29,1.05,.88,1.18,1.06,.83,.87,1.18,.96,1.22]
# Preference for a flashing lure over shrimp, and preference for chop.
const LURE=[.35,.23,.39,.86,.95,.16,.06,.47,.77,.69,.81,.2]
const SWELL=[.56,.27,.71,.94,.83,.13,.18,.05,.42,.66,.33,.08]
const WATERS=["近岸","外海","琥珀流","白帆礁","深水","礁区"]
const POOLS=[[0,1,6,7],[2,3,9],[4,3,9],[5,1,8],[10,11,9],[1,5,8,6]]
const HABITATS=["近岸","近岸 · 礁区","外海","外海 · 琥珀流","琥珀流","白帆礁 · 礁区",
 "近岸 · 礁区","近岸","白帆礁 · 礁区","外海 · 深水","深水","深水"]
const HINTS=[
 "起点附近的海面，留意成群闪动的细小银光。",
 "近岸和礁石边都有，试试白帆礁的浅色水面。",
 "把船驶出近海，在开阔水面找一掠而过的鱼影。",
 "外海和琥珀流都有，鱼群翻动时很活跃。",
 "按 4 前往琥珀流，在橙色浮标周围抛竿。",
 "按 5 前往白帆礁，看看青色浮标旁的礁水。",
 "在近岸的沙底上觅食，礁区边缘也能见到。",
 "喜欢避风的浅水，起点附近就有机会遇到。",
 "岩礁边缘是它藏身的地方，黄昏去白帆礁试试。",
 "沿外海游动，琥珀流和深水水面也有踪影。",
 "按 5 抵达白帆礁，再驶离浮标约百米进入深水。",
 "在白帆礁以外的深水寻找，黄昏更容易靠近水面。"
]
const NOTES=[
 "背上泛着青光，转身时一排墨点会从银色鳞片间浮现。",
 "两片喙状齿板能啃下礁上的藻。它会贴着礁边转弯。",
 "一对宽大的蓝色胸鳍像双翼，尾鳍下叶比上叶更长。",
 "腹侧的长纹和尾前两排小鳍，都是辨认它的好线索。",
 "金线从眼后一直牵到尾柄，冲刺前会突然调转方向。",
 "黑白相间的高身上方，第一道长鳍像风里拖着的帆。",
 "一对细长的颏须探进沙底，寻找躲在沙里的小虾。",
 "松松的圆肚皮上布满星点，小胸鳍像一对短桨。",
 "条纹延伸到扇形胸鳍，展开的长棘让轮廓格外醒目。",
 "蓝色背鳍从额头一路延伸到尾根，身侧泛着金绿色。",
 "身体像一条薄银带，细长背鳍一路起伏到针尖似的尾端。",
 "大眼睛适应暗水，腹侧一串发光器像夜航时的舷窗。"
]
var entries=[]
var pages={}

static func measure(i:int,rng:RandomNumberGenerator):
 var profile=SIZES[i]
 var growth=(rng.randf()+rng.randf())*.43
 if rng.randf()<.055:growth=rng.randf_range(.86,1.)
 var mm=roundi(10.*lerpf(profile[0],profile[1],growth))
 var grams=roundi(profile[2]*pow(mm*.1,3.)*.01*rng.randf_range(.89,1.12))
 return {"id":KEYS[i],"mm":mm,"grams":grams}

static func size_text(row:Dictionary):
 return "%.1f cm   ·   %.3f kg"%[row.mm*.1,row.grams*.001]

static func trophy(row:Dictionary):
 return row.mm>=SIZES[KEYS.find(row.id)][1]*9.2

func page(i:int):
 return pages.get(KEYS[i],{"all":[],"longest":{},"heaviest":{}})

func index_entry(row:Dictionary):
 var p=page(KEYS.find(row.id))
 row.length_record=not p.longest.is_empty() and row.mm>p.longest.mm
 row.weight_record=not p.heaviest.is_empty() and row.grams>p.heaviest.grams
 if p.longest.is_empty() or row.length_record:p.longest=row
 if p.heaviest.is_empty() or row.weight_record:p.heaviest=row
 p.all.append(row)
 pages[row.id]=p
 entries.append(row)

func land(bag:Dictionary,sample:Dictionary,place:String,point:Vector2,evening:bool):
 var row=sample.duplicate()
 var i=KEYS.find(row.id)
 var prior=bag.get(row.id,0)
 row.name=NAMES[i]
 row.rarity=RARITY[SIZES[i][3]]
 row.first=prior==0
 row.place=place
 row.east=roundi(point.x)
 row.south=roundi(point.y)
 row.time=Time.get_datetime_string_from_system(false,true)
 row.evening=evening
 bag[row.id]=mini(100000000,prior+1)
 index_entry(row)
 return row

func restore(rows,bag:Dictionary):
 entries.clear()
 pages.clear()
 if not rows is Array:return
 # A bad optional entry must not invalidate the rest of a v1 voyage.
 for raw in rows:
  if not raw is Dictionary or not raw.get("id") in KEYS:continue
  var i=KEYS.find(raw.id)
  if page(i).all.size()>=bag.get(raw.id,0):continue
  if not raw.get("first") is bool or not raw.get("evening") is bool:continue
  if not raw.get("rarity") in RARITY:continue
  var valid=true
  for key in ["place","time","name"]:
   if not raw.get(key) is String or raw[key].is_empty() or raw[key].length()>48:valid=false
  for key in ["mm","grams","east","south"]:
   var n=raw.get(key)
   if not (n is float or n is int) or not is_finite(n) or absf(n)>100000000. or floor(n)!=n:valid=false
  if not valid or raw.mm<1 or raw.mm>5000 or raw.grams<1:continue
  var row=raw.duplicate()
  for key in ["mm","grams","east","south"]:row[key]=int(row[key])
  index_entry(row)

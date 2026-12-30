extends Control
# World reticle and subtitles. The map and photos live under the player's camera.
const GOLD=Color("ffcd81")
const MILK=Color("fff9e9")
const ASH=Color("d4d7cc")
const DARK=Color("102128")
const SHADOW=Color("0c131ac1")
const SOFT=Color("0a141968")
const MINT=Color("a8f3ce")
var v
var font
var mid=Vector2.ZERO
var brush=SystemFont.new()
var selectable=[]
var fade
var fade2
func _ready():
 brush.font_names=PackedStringArray(["Noto Sans SC","DengXian","Microsoft YaHei UI"])
 fade=gradient(false)
 fade2=gradient(true)
func gradient(side):
 var fill=GradientTexture2D.new()
 fill.width=2 if not side else 256
 fill.height=256 if not side else 2
 var stops=Gradient.new()
 stops.offsets=PackedFloat32Array([0.,.26,.55,.81,1.])
 stops.colors=PackedColorArray([Color("05121700"),Color("0512171f"),Color("05121769"),Color("051217ac"),Color("051217df")])
 fill.fill_from=Vector2(1.,.0) if side else Vector2(.0,.0)
 fill.fill_to=Vector2(.0,.0) if side else Vector2(.0,1.)
 fill.gradient=stops
 return fill
func w(t,h=18,face=null):
 if not face:face=font
 return face.get_string_size(str(t),HORIZONTAL_ALIGNMENT_LEFT,-1,h).x
func text_at(p,t,h=18,c=MILK,align=.0,edge=0,face=null,angle=.0):
 if face==null:face=font
 var pt=Vector2(-w(t,h,face)*align,h*.354)
 draw_set_transform(p.round(),angle)
 if edge>0:
  draw_string_outline(face,pt+Vector2(0,1),t,HORIZONTAL_ALIGNMENT_LEFT,-1,h,edge,Color(SHADOW,c.a*.66))
 draw_string(face,pt,t,HORIZONTAL_ALIGNMENT_LEFT,-1,h,c)
 draw_set_transform(Vector2.ZERO)
func glyph(p,key,a=1.):
 var radius=14.75
 draw_circle(p,radius+1.57,Color(SHADOW,a*.6),true,-1,true)
 draw_circle(p,radius,Color(MILK,a*.932),true,-1,true)
 text_at(p,key,17,Color(DARK,a),.5)
func ring(p,r,color):
 draw_arc(p,r,0.,TAU,36,SHADOW,3.8,true)
 draw_arc(p,r,0.,TAU,36,color,1.6,true)
func _draw():
 if not v or not font or v.g.leaving:return
 mid=size*.5
 selectable=[]
 if v.panel==v.MAP:return
 if v.panel==v.GUIDE:
  v.guide.render(self)
  return
 if v.panel==v.BAG:
  backpack()
  return
 if v.panel==v.ALBUM:
  album()
  return
 if v.panel==v.HELP or v.panel==v.PAUSE:
  pause_menu()
  return
 if v.g.changing_seat or v.kit.lift>.03 and v.kit.style!=3:return
 if v.fishing.phase:
  fishing_prompt()
  return
 if v.hidden:return
 if v.g.surf.active:surfing(v.g.surf)
 elif v.camera_mode:finder()
 elif v.in_talk:
  var fade_in=smoothstep(.0,.151,v.spoken)
  var fade_out=1.-smoothstep(v.reading-.218,v.reading,v.spoken)
  var f=minf(fade_in,fade_out)
  draw_texture_rect(fade,Rect2(Vector2(0,size.y-178),Vector2(size.x,178)),false,Color(1.,1.,1.,f*.64))
  var y=size.y-88
  if v.speaker!="":text_at(Vector2(mid.x,y-36),v.speaker,18,Color(GOLD,f),.5,4)
  text_at(Vector2(mid.x,y),v.speech,26,Color(MILK,f),.5,5)
 elif not v.g.sitting:
  if v.nav.steering:
   course()
   if not v.nav.cruise and v.g.surf.sea.nearby(v.nav.point):
    text_at(Vector2(mid.x,55),"X  停船冲浪     ·     Tab  海图",18,MILK,.5,4)
   elif v.nav.target>=v.nav.FIRST_BREAK and v.nav.cruise:
    text_at(Vector2(mid.x,55),"到达后自动停船     ·     看向船边长板按 E 下水",18,MILK,.5,4)
   elif v.nav.tern:
    var command="E 靠泊" if v.action=="dock" else "X 离舵"
    text_at(Vector2(mid.x,55),"燕鸥号   %.1f 节   ·   %s   ·   Z 远近   ·   空格 领航"%[v.g.motion.velocity.length()*1.9438,command],18,MILK,.5,4)
   elif v.nav.target>=v.nav.FIRST_BREAK:
    text_at(Vector2(mid.x,55),"空格  领航至浪区     ·     Tab  海图",18,MILK,.5,4)
   elif v.moving<6. or v.nav.target>=3 or v.nav.cruise:
    text_at(Vector2(mid.x,55),"X  停船钓鱼     ·     Tab  海图",18,MILK,.5,4)
  elif v.nav.aboard_tern() and v.action!="surf":
   text_at(Vector2(mid.x,55),"E 靠泊   ·   G 拿竿" if v.action=="dock" else "E 掌舵   ·   G 拿竿   ·   空格 领航",18,MILK,.5,4)
  elif v.first>0. and v.g.pos.y>=-2.154 and v.remain<=0.:
   text_at(Vector2(mid.x,size.y-61),"G  拿竿     ·     N  图鉴     ·     B  背包     ·     Tab  寻找钓场和浪区     ·     Y  天气",19,MILK,.5,5)
  if v.action!="" and v.visible_hint:focus()
 if v.g.paused_motion and not v.g.surf.active and not v.camera_mode:
  text_at(Vector2(40,54),"海面已定格    P 继续",18,GOLD,.0,4)
 if v.remain>0.:
  # A weather or photo message must not displace a landing or recovery cue.
  text_at(Vector2(mid.x,54 if v.g.surf.active else size.y-60),v.moment,19,Color(MILK,clampf(v.remain*2.7,.0,1.)),.5,5)
 if v.flash>.0:draw_rect(Rect2(Vector2.ZERO,size),Color(.018,.021,.022,sin(v.flash*PI)*.92))
func focus():
 var cam=v.g.camera
 if cam.is_position_behind(v.anchor):return
 var p=cam.unproject_position(v.anchor)
 if p.x<26 or p.x>size.x-26 or p.y<19 or p.y>size.y+12:return
 var actor=v.action in ["sina","keeper","guest","pair"]
 var delta=Vector2(72,-43) if actor else Vector2(30,-24)
 if p.x>size.x-214:delta.x=-131.
 if p.y<89:delta.y=47.
 p.y=minf(size.y-67.,p.y)
 var a=smoothstep(.054,.192,v.action_time)
 var q=p+delta*Vector2(.66+.34*a,1.)
 if actor:
  draw_line(p+delta*.14,q-delta.normalized()*19.,Color(SHADOW,a*.61),2.6,true)
  draw_line(p+delta*.14,q-delta.normalized()*19.,Color(MILK,a*.76),1.,true)
 glyph(q,"E",a)
 text_at(q+Vector2(24,0),v.hint,19,Color(MILK,a),0.,5)
func course():
 var n=v.nav
 if v.action=="dock" and v.visible_hint:return
 if not n.tern and v.moving>1.3 and v.moving<5.96 and not n.cruise:
  var button=v.g.raft.to_global(Vector3(-.498,1.197,.933))
  if not v.g.camera.is_position_behind(button):
   var at=v.g.camera.unproject_position(button)+Vector2(12,-49)
   if Rect2(Vector2(81,71),size-Vector2(162,140)).has_point(at):
    var a=smoothstep(1.3,1.7,v.moving)*(1.-smoothstep(5.41,5.96,v.moving))
    draw_line(at+Vector2(-13,18),at+Vector2(-13,38),Color(MILK,a*.723),1.25,true)
    text_at(at-Vector2(7,0),"空格",17,Color(GOLD,a),1.,4)
    text_at(at+Vector2(6,0),"领航",19,Color(MILK,a),.0,4)
 var goal=n.waypoint(n.target)
 var world=n.world(goal+Vector2(0,-6.11),3.16)
 if n.target>=3:
  world=n.world(goal,2.)
  text_at(Vector2(mid.x,88),"%s    %d m"%[n.sea_name(n.target),roundi(n.dist(n.target))],20,GOLD,.5,5)
 var cam=v.g.camera
 var q=cam.unproject_position(world) if not cam.is_position_behind(world) else Vector2(-1,-1)
 if q.x>42 and q.x<size.x-42 and q.y>99 and q.y<size.y-49:
  var p=q+Vector2(0,-31)
  var path=PackedVector2Array([p+Vector2(0,-8),p+Vector2(7,0),p+Vector2(0,9),p+Vector2(-7,0),p+Vector2(0,-8)])
  draw_polyline(path,SHADOW,4.7,true)
  draw_polyline(path,GOLD if n.cruise else MILK,2.1,true)
  if n.target<3:text_at(p+Vector2(0,-24),str(roundi(n.dist(n.target)))+" m",16,MILK,.5,4)
 else:
  var a=angle_difference(n.course+v.g.yaw,n.angle(goal-n.point))
  var s=-1 if a>0 else 1
  var p=Vector2(42 if s<0 else size.x-42,mid.y)
  var path=PackedVector2Array([p+Vector2(-8*s,-8),p,p+Vector2(-8*s,8)])
  draw_polyline(path,SHADOW,4.6,true)
  draw_polyline(path,GOLD,2.4,true)
func finder():
 var box=Vector2(minf(size.x,size.y*16./9.),minf(size.y,size.x*9./16.))
 var pt=(size-box)*.5
 if pt.x>.01:
  draw_rect(Rect2(Vector2.ZERO,Vector2(pt.x,size.y)),DARK)
  draw_rect(Rect2(Vector2(size.x-pt.x,0),Vector2(pt.x,size.y)),DARK)
 if pt.y>.01:
  draw_rect(Rect2(Vector2.ZERO,Vector2(size.x,pt.y)),DARK)
  draw_rect(Rect2(Vector2(0,size.y-pt.y),Vector2(size.x,pt.y)),DARK)
 var ready=v.lens_ready or v.portrait or v.g.pod.visible_subject(v)
 var col=MINT if ready else MILK
 for x in [-1,1]:
  for y in [-1,1]:
   var p=mid+(box*.5-Vector2(56,48))*Vector2(x,y)
   var outline=PackedVector2Array([p-Vector2(0,39*y),p,p-Vector2(39*x,0)])
   draw_polyline(outline,SOFT,3.6,true)
   draw_polyline(outline,MILK,1.96,true)
   var f=mid+(Vector2(29,19) if ready else Vector2(41,28))*Vector2(x,y)
   var body=PackedVector2Array([f-Vector2(0,11*y),f,f-Vector2(11*x,0)])
   draw_polyline(body,SHADOW,4,true)
   draw_polyline(body,col,2,true)
 var a=pt+Vector2(94,box.y-89)
 var ix=roundi(12./tan(deg_to_rad(v.lens)*.5))
 text_at(a,"%02d mm    F 5.6"%ix,17,MILK,0.,4)
 text_at(pt+box-Vector2(100,89),"%03d"%[v.diary.serial+1],18,col,1.,4)
 if ready:draw_circle(mid+Vector2(0,37),3.5,col,true,-1,true)
func album():
 var book=v.diary
 if v.kit.lift<.1:return
 var a=v.kit.position_of(Vector2(.053,.932))
 var b=v.kit.position_of(Vector2(.95,.932))
 var turn=(b-a).angle()
 var scale_=clampi(roundi(a.distance_to(b)*.032),18,38)
 if book.film.is_empty():
  text_at(v.kit.position_of(Vector2(.493,.47)),"还没有拍过照",scale_,Color("514c43"),.5,0,brush,turn)
  text_at(v.kit.position_of(Vector2(.493,.578)),"Q   相机",19,Color("766b58"),.5,0,brush,turn)
  return
 var shot=book.film[v.photo_index]
 text_at(a,shot.text,scale_,Color("433c32"),.0,0,brush,turn)
 text_at(b,"%02d   /   %02d"%[v.photo_index+1,book.film.size()],int(scale_*.61),Color("5c5246"),1.,0,font,turn)
 if shot.file==book.gift:
  var p=v.kit.position_of(Vector2(.719,.936))
  draw_arc(p,20,.0,TAU,36,Color("a53a31cb"),1.8,true)
  text_at(p,"留",23,Color("a53a31db"),.5,0,brush,-.23)
func help_rows():
 var weather=["Y","切换天气    ·    %s    ·    风速 %.1f m/s"%[v.g.weather.label(),v.g.weather.wind.length()]]
 if v.g.surf.active:
  return [
   ["W","按住划水，站稳后加速出管"],
   ["S","减速，让卷起的浪追上来"],
   ["A    D","向左下切  /  向右爬壁，松开后顺势滑行"],
   ["先 D 再 A","爬高后回切，顺坡加速"],
   ["Shift","按住蓄力，压低身体贴浪掠水"],
   ["空格","起跳，在浪肩蓄力后跳得更高"],
   ["空中按住 E","抓板，落板前自动松手"],
   ["空中 A / D","转体，板头转回前方时松开方向键"],
   ["右键拖动","环顾四周，松开回正"],
   ["P    Q","定格  /  拍下冲浪照"],
   ["滚轮","定格时拉近或拉远镜头"],
   ["T    V","切换日落  /  稳定视角"],
   weather,
   ["R","回到船上"],
   ["M    F","静音  /  全屏"],
   ["F2","隐藏提示"],
  ]
 return [
  ["W A S D","步行  /  驾驶"],
  ["E","交互  /  掌舵  /  靠泊"],
  ["Tab","海图，点选航点"],
  ["空格","领航  /  坐下或起身"],
  ["Shift     X","加速  /  离舵后再按 X 下锚或起锚"],
  ["G    B    N","甲板钓鱼  /  背包  /  海洋图鉴"],
  ["4    5","琥珀流  /  白帆礁"],
  ["6    7","南湾长浪  /  外海巨浪，停船看向长板按 E"],
  ["Q    左键","相机  /  快门"],
  ["滚轮     右键","变焦  /  望远"],
  ["J    A D","相册  /  翻页"],
  ["T  L  Z","日落 / 灯光 / 跟船远近"],
  weather,
  ["C    V","蹲下  /  稳定视角"],
  ["I     P","远岛  /  定格"],
  ["M    F","静音  /  全屏"],
  ["R    F2","回到甲板  /  隐藏界面"],
 ]

func pause_menu():
 var helping=v.panel==v.HELP
 var span=899 if helping else 687
 draw_texture_rect(fade2,Rect2(Vector2.ZERO,Vector2(span,size.y)),false)
 var origin=Vector2(105,mid.y-(324 if helping else 157))
 text_at(origin,("海上冲浪" if v.g.surf.active else "驾驶与步行") if helping else "漂流小镇",41,MILK,.0,3)
 if helping:
  var list=help_rows()
  var spacing=minf(36.,540./(list.size()-1))
  for i in list.size():
   var p=origin+Vector2(0,76+i*spacing)
   text_at(p,list[i][0],18,GOLD,0.,3)
   text_at(p+Vector2(162,0),list[i][1],20,MILK,0.,3)
  text_at(origin+Vector2(0,673),"Esc     返回",18,ASH,.0,3)
 else:
  for i in 3:
   var p=origin+Vector2(.0,112+i*65)
   var area=Rect2(p-Vector2(19,26),Vector2(238,53))
   selectable.append(area)
   var active=v.pause_over==i
   if active:draw_line(p+Vector2(-18,-15),p+Vector2(-18,15),GOLD,3.2,true)
   text_at(p+Vector2(7 if active else 0,0),["继续","操作","离开游戏"][i],24,GOLD if active else MILK,.0,3)
func select_pause(pt):
 for j in selectable.size():
  if selectable[j].has_point(pt):
   v.pause_over=j
   accept_pause()
   return
func accept_pause():
 if v.pause_over==0:v.show(0)
 elif v.pause_over==1:v.show(v.HELP)
 else:v.g.leave_scene()

func fishing_prompt():
 var f=v.fishing
 var p=Vector2(mid.x,size.y-112.)
 var ink=MILK
 var title=""
 var note=f.zone_name(f.zone)+"     ·     右键 / Esc 收竿"
 var meter=-1.
 draw_texture_rect(fade,Rect2(0,size.y-238,size.x,238),false)
 match f.phase:
  f.AIM:
   ink=MINT if f.clear else Color("ffac79")
   title="松开抛竿" if f.charging else "鼠标瞄准，按住左键或 G 蓄力"
   if not f.clear:title="前方有遮挡，转向开阔水面"
   if f.message_time>0.:title=f.message
   title+="   %.1f m"%f.range_m
   if f.clear and f.school.near(f.landing):title+="   ·   鱼群附近"
   note="X 换饵  %s      Z 换竿  %s      "%[f.BAITS[f.bait],f.RODS[f.rod_type]]+note
   meter=f.charge
   var at=v.g.camera.unproject_position(f.rig.target.position)
   ring(at,13.+f.charge*5.,ink)
  f.FLIGHT:title="抛向"+f.zone_name(f.zone)+"    %.1f m"%f.range_m
  f.WAITING:
   title="鱼群就在附近" if f.near_school else "等浮漂沉下去"
   if f.delay-f.age<1.29:title="有鱼在试探了…"
   if f.message_time>0.:title=f.message
  f.BITE:
   title="咬钩了！   按住左键或 G 提竿"
   ink=GOLD
   meter=1.-f.age/f.window
   ring(v.g.camera.unproject_position(f.rig.bobber.position),26.+3.*sin(f.age*15.),ink)
  f.FIGHT:
   var fight=f.fight
   title="按住左键或 G 收线"
   ink=MINT
   if fight.slip>0.:
    title="线轮在打滑，稍微松一松"
    ink=Color("ffac79")
   elif fight.power>=.31 and (fight.surging or fight.warning):
    title="它要冲了，松开放线" if f.held else "先让它游一会儿"
    ink=GOLD
   elif f.held:title="稳住，继续收线"
   meter=fight.tension
   if meter>.78:ink=Color("ffac79")
   note="鱼线张力    ·    还有 %.1f m    ·    Esc 收竿"%fight.left
  f.LIFT:title="上来了！"
  f.SHOW:
   var row=f.result
   var flags=PackedStringArray([row.rarity,row.place,"第 %d 尾"%f.count(f.species)])
   if row.first:flags.append("初次发现")
   if row.length_record:flags.append("新长度纪录")
   if row.weight_record:flags.append("新重量纪录")
   if f.Book.trophy(row):flags.append("特大个体")
   text_at(Vector2(mid.x,63),row.name,36,MILK,.5,6)
   text_at(Vector2(mid.x,109),"   ·   ".join(flags),21,GOLD,.5,5)
   title=f.Book.size_text(row)
   note="鼠标转动    ·    Q / 左键拍照    ·    G 再来一竿    ·    N 图鉴    ·    Esc 收起"
   if v.remain>0.:note=v.moment
 text_at(p,title,26,ink,.5,5)
 if meter>=.0:
  var start=p+Vector2(-140,29)
  draw_line(start,start+Vector2(280,0),SHADOW,7.)
  draw_line(start,start+Vector2(280.*clampf(meter,.0,1.),0),ink,4.)
 text_at(p+Vector2(0,55),note,18,MILK,.5,4)
 if v.flash>.0:draw_rect(Rect2(Vector2.ZERO,size),Color(.018,.021,.022,sin(v.flash*PI)*.92))

func backpack():
 var f=v.fishing
 var ink=Color("213a42")
 var green=Color("3c7168")
 var red=Color("ad4737")
 var corner=mid-Vector2(435,318)
 var sheet=Rect2(corner,Vector2(870,636))
 draw_rect(Rect2(Vector2.ZERO,size),Color("071c247e"))
 draw_rect(Rect2(corner+Vector2(7,10),sheet.size),SHADOW)
 draw_rect(sheet,Color("f6ecd2"))
 draw_rect(sheet.grow(-13),green,false,1.4)
 draw_rect(sheet.grow(-17),green,false,.7)
 text_at(corner+Vector2(48,61),"背包  /  鱼获",32,ink)
 var total=0
 for i in f.KEYS.size():total+=f.count(i)
 text_at(corner+Vector2(822,63),"%d / %d 种     ·     共 %d 尾"%[f.collected(),f.KEYS.size(),total],20,green,1.)
 draw_line(corner+Vector2(47,98),corner+Vector2(822,98),green,1.4)
 for i in f.KEYS.size():
  var row=corner+Vector2(48+(i%2)*404,133+floori(i/2.)*61)
  var qty=f.count(i)
  text_at(row,"%02d"%(i+1),16,green)
  text_at(row+Vector2(36,0),f.NAMES[i] if qty else "未发现",21,ink if qty else green)
  text_at(row+Vector2(177,0),f.Book.HABITATS[i],16,green)
  text_at(row+Vector2(366,0),"× %d"%qty if qty else "—",19,red if qty else green,1.)
  draw_line(row+Vector2(0,29),row+Vector2(366,29),Color("4972664d"),1.)
 var line="当前水域   "+f.zone_name(f.zone_at(v.nav.point))
 if not v.diary.book.entries.is_empty():
  var latest=v.diary.book.entries.back()
  line+="      /      上一尾   "+latest.name+"   "+f.Book.size_text(latest)
 text_at(corner+Vector2(48,514),line,20,ink)
 text_at(corner+Vector2(48,572),"N 海洋图鉴    ·    Tab 海图    ·    4 / 5 钓场    ·    X 停船    ·    G 拿竿",18,green)
 text_at(corner+Vector2(822,572),"B  收起",18,red,1.)

# The upper line reflects the board's actual motion. The lower line is
# reserved for the next input, especially while descending or losing balance.
func surf_action(r,p):
 var title=""
 var ink=MINT
 var charging=r.phase==r.Phase.RIDING and r.height<=0. and r.charge>.02
 if r.height>0.:
  title="抓板" if r.grab>.12 else ("浪肩起跳" if r.lip_launch else "腾空")
  var degrees=roundi(absf(rad_to_deg(r.spin)))
  if degrees>=5:title+="    ·    转体 %d°"%degrees
  ink=GOLD
 elif r.action_time>0. and r.action_text!="":
  title=r.action_text
  if r.chain>1:title+="    ·    连续 %d 个动作"%r.chain
  ink=Color(MINT if r.chain>0 else GOLD,smoothstep(0.,.22,r.action_time))
 elif charging:
  title="贴浪掠水" if r.hand_drag>.15 else "蓄力"
  ink=GOLD if r.charge>=.95 else MILK
 if title!="":text_at(p-Vector2(0,53),title,24,ink,.5,5)
 if charging:
  var start=p-Vector2(104,24)
  draw_line(start,start+Vector2(208,0),SHADOW,7.)
  draw_line(start,start+Vector2(208.*clampf(r.charge,0.,1.),0),GOLD if r.charge>=.95 else MINT,4.)

func surfing(s):
 var r=s.run
 var p=Vector2(mid.x,size.y-55)
 if v.g.paused_motion:
  text_at(p,"右键拖动  环顾     滚轮  变焦     Q  拍照     P  继续",20,MILK,.5,5)
  return
 surf_action(r,p)
 if r.phase==r.Phase.PADDLING:
  var id=r.incoming_id()
  var next=s.spot.crest(id)
  var soon=s.spot.arrival(id,r.s)-r.clock<2.35
  var swell="大浪" if next.size>1. else ("缓浪" if next.size<.78 else "长浪")
  var tip=swell+("正抬起来" if soon else "在靠近")
  var stroke="继续划水" if s.held(KEY_W,KEY_UP)>0. else "按住 W 划水"
  if r.returning:tip="顺着回流划回浪区"
  elif r.recovery>0.:tip="稳住了，再接一道"
  text_at(p,tip+"     ·     "+stroke+"     ·     H  动作说明     ·     R  回船",19,GOLD if soon and not r.returning else MILK,.5,5)
 elif r.phase==r.Phase.FALLEN:
  if r.result_time>.52:text_at(p,"抓住长板了，马上可以继续划水",19,MILK,.5,5)
 elif r.height>0.:
  if r.vertical<0. and absf(angle_difference(r.spin,0.))>1.12:
   text_at(p,"A / D  把板头转回前方再松手",19,GOLD,.5,5)
  elif r.vertical<0.:
   text_at(p,"松开方向，稳稳落板",19,MILK,.5,5)
  else:
   text_at(p,"按住 E 抓板     ·     A / D 转体",19,MILK,.5,5)
 elif r.danger>.15:
  var hint="W  加速冲出浪管"
  if r.cross_wave+r.side_speed*.35>1.55:hint="A  顺坡下切"
  elif r.cross_wave+r.side_speed*.35< -3.65:hint="D  压回浪面"
  text_at(p,hint,21,GOLD,.5,5)
 elif r.rail>.62 and r.cut_ready:
  text_at(p,"A  回切加速     ·     空格  借浪起跳",19,MINT,.5,5)
 elif r.charge>.02:
  text_at(p,"D  爬上浪壁     ·     空格  起跳",19,MILK,.5,5)
 elif r.elapsed<4.8:
  var guide="A  下切    D  爬上浪壁     ·     W / S  加减速     ·     Shift  蓄力     ·     空格  起跳"
  text_at(p,guide,18,Color(MILK,minf(1.,4.8-r.elapsed)),.5,5)
 elif r.front.x>9.5 and r.elapsed<7.5 and s.held(KEY_W,KEY_UP)>0.:
  text_at(p,"松开 W 滑一会儿，让浪卷过头顶",19,MINT,.5,5)
 elif r.tube_time>.85 and r.tube_time<2.8:
  text_at(p,"W  顺着浪管冲出去",19,MINT,.5,5)

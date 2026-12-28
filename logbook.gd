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
   if v.moving<6. or v.nav.target>=3 or v.nav.cruise:
    text_at(Vector2(mid.x,55),"X  停船钓鱼     ·     Tab  海图",18,MILK,.5,4)
  elif v.first>0. and v.g.pos.y>=-2.154 and v.remain<=0.:
   text_at(Vector2(mid.x,size.y-61),"G  抛竿     ·     B  背包     ·     Tab  寻找外海钓场",19,MILK,.5,5)
  if v.action!="" and v.visible_hint:focus()
  if v.g.surf.hint_time>0. and not v.nav.steering and not v.remain>0.:
   var spot=Vector2(size.x-139,size.y-58)
   var opacity=minf(1.,v.g.surf.hint_time*1.8)
   glyph(spot,"Y",opacity)
   text_at(spot+Vector2(26,0),"南湾冲浪",19,Color(MILK,opacity),.0,4)
 if v.remain>0.:
  text_at(Vector2(mid.x,size.y-60),v.moment,19,Color(MILK,clampf(v.remain*2.7,.0,1.)),.5,5)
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
 if v.moving>1.3 and v.moving<5.96 and not n.cruise:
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
  text_at(Vector2(mid.x,88),"%s    %d m"%[n.SHOALS[n.target-3],roundi(n.dist(n.target))],20,GOLD,.5,5)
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
func pause_menu():
 var helping=v.panel==v.HELP
 var span=899 if helping else 687
 draw_texture_rect(fade2,Rect2(Vector2.ZERO,Vector2(span,size.y)),false)
 var origin=Vector2(105,mid.y-(324 if helping else 157))
 text_at(origin,("南湾冲浪" if v.g.surf.active else "驾驶与步行") if helping else "漂流小镇",41,MILK,.0,3)
 if helping:
  var list=[["W A S D","步行  /  驾驶"],["E","交互  /  掌舵  /  靠泊"],["Tab","海图，点选航点"],["空格","领航  /  坐下或起身"],["Shift     X","加速  /  离舵"],["G    B","甲板抛竿、提竿  /  背包"],["4    5","琥珀流  /  白帆礁"],["Q    左键","相机  /  快门"],["滚轮     右键","变焦  /  望远"],["J    A D","相册  /  翻页"],["T     L","切换日落  /  风灯"],["C    V","蹲下  /  稳定视角"],["I     P","远岛  /  定格"],["M    F","静音  /  全屏"],["R    F2","回到甲板  /  隐藏界面"]]
  if v.g.surf.active:
   list=[["空格","出发  /  起跳  /  再来一次"],["A    D","左右压板，穿过两面红旗"],["W    S","加速  /  减速"],["右键拖动","环顾四周，滑行时松开回正"],["P    Q","定格  /  拍下冲浪照"],["滚轮","定格时拉近或拉远镜头"],["T    V","切换日落  /  稳定视角"],["R    Y","回到船上  /  回到原处"],["M    F","静音  /  全屏"],["F2","隐藏提示"]]
  else:list.append(["Y","去南湾冲浪"])
  for i in list.size():
   var p=origin+Vector2(0,76+i*36)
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
 var hooked=f.phase==f.BITE
 var p=Vector2(mid.x,size.y-112)
 var col=GOLD if hooked else MILK
 draw_texture_rect(fade,Rect2(0,size.y-228,size.x,228),false)
 var t="咬钩了！   G  提竿" if hooked else "等浮漂下沉，再按 G 提竿"
 text_at(p,t,26,col,.5,4)
 text_at(p+Vector2(0,55),f.zone_name(f.zone)+"    /    Esc 收线",18,MILK,.5,3)
 if hooked:
  var left=1.-(f.age-f.delay)/f.WINDOW
  draw_line(p+Vector2(-125,29),p+Vector2(125,29),SHADOW,5.)
  draw_line(p+Vector2(-125,29),p+Vector2(-125+250*left,29),GOLD,4.)
  var at=v.g.camera.unproject_position(f.bobber.position)
  ring(at,26.+3.*sin(f.age*15.),GOLD)

func backpack():
 var f=v.fishing
 var ink=Color("213a42")
 var green=Color("3c7168")
 var red=Color("ad4737")
 var corner=mid-Vector2(384,274)
 var sheet=Rect2(corner,Vector2(768,548))
 draw_rect(Rect2(Vector2.ZERO,size),Color("071c247e"))
 draw_rect(Rect2(corner+Vector2(7,10),sheet.size),SHADOW)
 draw_rect(sheet,Color("f6ecd2"))
 draw_rect(sheet.grow(-13),green,false,1.4)
 draw_rect(sheet.grow(-17),green,false,.7)
 text_at(corner+Vector2(48,61),"背包  /  鱼获",32,ink)
 var total=0
 for i in f.KEYS.size():total+=f.count(i)
 text_at(corner+Vector2(717,63),"%d / %d 种     ·     共 %d 尾"%[f.collected(),f.KEYS.size(),total],20,green,1.)
 draw_line(corner+Vector2(47,98),corner+Vector2(721,98),green,1.4)
 var colors=["688990","2a9783","4784af","36516b","ce812c","a76359"]
 for i in f.KEYS.size():
  var row=corner+Vector2(48+(i%2)*347,154+floori(i/2.)*93)
  var qty=f.count(i)
  var known=qty>0
  var col=Color(colors[i]) if known else Color("bfbca7")
  var p=row+Vector2(36,0)
  var depth=[10,16,10,14,12,19][i]
  var shape=[Vector2(-21,0),Vector2(-35,-12),Vector2(-32,0),Vector2(-35,12),Vector2(-21,2),Vector2(-6,depth),Vector2(12,depth*.77),Vector2(28,0),Vector2(17,-depth*.77),Vector2(2,-depth),Vector2(-9,-depth*1.5),Vector2(-7,-depth)]
  for j in shape.size():shape[j]+=p
  draw_colored_polygon(shape,col)
  draw_circle(p+Vector2(15,-2),2.,Color("f6ecd2"))
  if known:
   for j in (i%3)+1:
    var off=Vector2(-6+j*6,0)
    draw_line(p+off+Vector2(3,-depth*.5),p+off+Vector2(-1,depth*.5),Color("f6ecd29a"),2.,true)
  text_at(row+Vector2(85,-12),f.NAMES[i] if known else "未发现",23,ink if known else green)
  text_at(row+Vector2(85,18),f.zone_name(floori(i/2.) if i<4 else i-2),17,green)
  text_at(row+Vector2(306,0),"× %d"%qty if known else "—",22,red if known else green,1.)
  draw_line(row+Vector2(0,44),row+Vector2(323,44),Color("4972664d"),1.)
 var goal="在近岸抛竿，收集两种小鱼。"
 if f.count(0) and f.count(1):goal="驶出近海，找找蓝翼飞鱼和条纹鲣。"
 if f.count(2) and f.count(3):
  if not f.count(4):goal="去琥珀流的橙色浮标旁，寻找金背鰤。"
  elif not f.count(5):goal="去白帆礁的青色浮标旁，寻找白帆蝶鱼。"
  elif f.collected()==6:goal="六种鱼都见过了。带着这页海的颜色回家吧。"
  else:goal="回到近岸，补齐小鱼的记录。"
 text_at(corner+Vector2(48,431),f.zone_name(v.nav.fishing_zone())+"   /   "+goal,21,ink)
 text_at(corner+Vector2(48,488),"Tab 海图    ·    4 / 5 钓场    ·    X 停船    ·    G 抛竿",18,green)
 text_at(corner+Vector2(720,488),"B  收起",18,red,1.)

func surf_emblem(p):
 draw_circle(p+Vector2(0,-5),12.,GOLD,true,-1,true)
 for j in 3:
  var line=PackedVector2Array()
  for i in range(-23,24):
   line.append(p+Vector2(i,j*6+2+2.47*sin(i*.245+j*.34)))
  draw_polyline(line,SHADOW,5.,true)
  draw_polyline(line,MILK,2.5,true)
func surf_card(s):
 var r=s.run
 var ready=r.phase==r.Phase.READY
 var fallen=r.phase==r.Phase.FALLEN
 var p=Vector2(82,mid.y-162.)
 draw_texture_rect(fade2,Rect2(0,0,824,size.y),false)
 surf_emblem(p+Vector2(24,-21))
 text_at(p+Vector2(66,-21),"M A N A    /    S O U T H   B R E A K",16,GOLD,.0,2)
 var title="南湾冲浪" if ready else ("落水了" if fallen else "滑到终点了")
 text_at(p+Vector2(0,54),title,54,MILK,.0,4)
 draw_line(p+Vector2(0,112),p+Vector2(64,112),GOLD,3.,true)
 if ready:
  text_at(p+Vector2(0,156),"沿浪滑行 220 米，穿过 6 组红旗。",24,MILK,.0,3)
  text_at(p+Vector2(0,200),"A / D  转向      W  加速      S  减速",20,MILK,.0,3)
  if s.best()>0:text_at(p+Vector2(0,242),"最高纪录   %d 分" % s.best(),19,GOLD,.0,3)
 else:
  text_at(p+Vector2(0,156),"%d 米     %d / 6 组     %d 分" % [floori(r.distance),r.passes,r.score()],26,MILK,.0,3)
  text_at(p+Vector2(0,206),("新纪录" if s.record else "最高纪录")+"   %d 分" % s.best(),21,GOLD,.0,3)
  if fallen:text_at(p+Vector2(0,248),"靠近白浪时按 A 往左切。" if r.fall_side>0. else "离浪太远时按 D 往右切。",20,MILK,.0,3)
 text_at(p+Vector2(0,311),"空格",23,GOLD,.0,3)
 text_at(p+Vector2(67,311),"出发" if ready else "再来一次",24,MILK,.0,4)
 text_at(p+Vector2(229,311),"R",23,GOLD,.0,3)
 text_at(p+Vector2(261,311),"回船",23,MILK,.0,3)
 text_at(Vector2(82,size.y-58),"H  操作说明       Y  回到原处",19,MILK,.0,3)
func surfing(s):
 var r=s.run
 if v.g.changing_seat:return
 if r.phase==r.Phase.READY or r.result_time>.75:
  surf_card(s)
  return
 if r.phase!=r.Phase.RIDING:return
 var start=Vector2(mid.x-174,59)
 draw_set_transform(Vector2(size.x,157),PI)
 draw_texture_rect(fade,Rect2(0,0,size.x,157),false,Color(1.,1.,1.,.61))
 draw_set_transform(Vector2.ZERO)
 draw_line(start,start+Vector2(348,0),SHADOW,5.,true)
 draw_line(start,start+Vector2(348,0),Color(MILK,.63),2.,true)
 draw_line(start,start+Vector2(348*r.distance/r.LENGTH,0),GOLD,3.,true)
 for i in r.GATES.size():
  var p=start+Vector2(348*r.GATES[i].x/r.LENGTH,0.)
  draw_circle(p,6.5,SHADOW,true,-1,true)
  draw_circle(p,4.6,MINT if r.flags & (1<<i) else (Color("d7674c") if i<r.next_gate else MILK),true,-1,true)
 var pin=start+Vector2(348*r.distance/r.LENGTH,0.)
 draw_colored_polygon(PackedVector2Array([pin+Vector2(-7,-16),pin+Vector2(7,-16),pin-Vector2(0,6)]),GOLD)
 text_at(start+Vector2(174,30),"%d  /  220 m" % floori(r.distance),20,MILK,.5,4)
 surf_emblem(Vector2(70,61))
 text_at(Vector2(111,60),"%d / 6" % r.passes,31,MILK,.0,4)
 text_at(Vector2(size.x-60,51),"%d 分" % r.score(),30,MILK,1.,4)
 text_at(Vector2(size.x-60,88),"%d km/h" % roundi(r.speed*3.6),19,MILK,1.,4)
 if v.g.paused_motion:
  text_at(Vector2(mid.x,size.y-111),"右键拖动  环顾     滚轮  变焦     Q  拍照     P  继续",23,MILK,.5,5)
  return
 if r.danger>.05:
  text_at(Vector2(mid.x,size.y*.73),"←   A   左转" if r.cross_wave>0 else "右转   D   →",29,GOLD,.5,5)
 elif r.message_left>0.:
  text_at(Vector2(mid.x,145),r.message,24,Color(MINT,minf(1.,r.message_left*2.7)),.5,5)
 if v.remain<=0.:
  var tips="A / D  转向      W / S  加减速      空格  起跳      Q  拍照      R  回船" if r.elapsed<7. else "空格  起跳      Q  拍照      R  回船"
  text_at(Vector2(mid.x,size.y-48),tips,19,MILK,.5,5)

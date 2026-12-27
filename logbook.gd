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
 if v.panel==v.ALBUM:
  album()
  return
 if v.panel==v.HELP or v.panel==v.PAUSE:
  pause_menu()
  return
 if v.g.changing_seat or v.kit.lift>.03 and v.kit.style!=3:return
 if v.hidden:return
 if v.camera_mode:finder()
 elif v.in_talk:
  var fade_in=smoothstep(.0,.151,v.spoken)
  var fade_out=1.-smoothstep(v.reading-.218,v.reading,v.spoken)
  var f=minf(fade_in,fade_out)
  draw_texture_rect(fade,Rect2(Vector2(0,size.y-178),Vector2(size.x,178)),false,Color(1.,1.,1.,f*.64))
  var y=size.y-88
  if v.speaker!="":text_at(Vector2(mid.x,y-36),v.speaker,18,Color(GOLD,f),.5,4)
  text_at(Vector2(mid.x,y),v.speech,26,Color(MILK,f),.5,5)
 elif not v.g.sitting:
  if v.nav.steering:course()
  if v.action!="" and v.visible_hint:focus()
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
 var world=n.world(n.BERTH[n.target]+Vector2(0,-6.11),3.16)
 var cam=v.g.camera
 var q=cam.unproject_position(world) if not cam.is_position_behind(world) else Vector2(-1,-1)
 if q.x>42 and q.x<size.x-42 and q.y>99 and q.y<size.y-49:
  var p=q+Vector2(0,-31)
  var path=PackedVector2Array([p+Vector2(0,-8),p+Vector2(7,0),p+Vector2(0,9),p+Vector2(-7,0),p+Vector2(0,-8)])
  draw_polyline(path,SHADOW,4.7,true)
  draw_polyline(path,GOLD if n.cruise else MILK,2.1,true)
  text_at(p+Vector2(0,-24),str(roundi(n.dist(n.target)))+" m",16,MILK,.5,4)
 else:
  var a=angle_difference(n.course+v.g.yaw,n.angle(n.BERTH[n.target]-n.point))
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
 text_at(origin,"驾驶与步行" if helping else "漂流小镇",41,MILK,.0,3)
 if helping:
  var list=[["W A S D","步行  /  驾驶"],["E","交互  /  掌舵  /  靠泊"],["Tab","海图，点选航点"],["空格","领航  /  坐下或起身"],["Shift     X","加速  /  离舵"],["Q    左键","相机  /  快门"],["滚轮     右键","变焦  /  望远"],["J    A D","相册  /  翻页"],["T     L","切换日落  /  风灯"],["C    V","蹲下  /  稳定视角"],["I     P","远岛  /  定格"],["M    F","静音  /  全屏"],["R    F2","回到甲板  /  隐藏界面"]]
  for i in list.size():
   var p=origin+Vector2(0,83+i*42)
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

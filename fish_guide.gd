extends Node
# The specimen lives in an isolated world. Only render while the guide is open.
const Model=preload("res://fish_model.gd")
const Book=preload("res://fish_book.gd")
const INK=Color("163b40")
const TEAL=Color("34726c")
const RUST=Color("b65034")
const PAPER=Color("f5edd7")
const FAINT=Color("33676438")
const SHEET=Vector2(1240,752)
var v
var tank:SubViewport
var model
var index=0
var history=0
var angle=.0
var dragging=false
var elapsed=.0
var corner=Vector2.ZERO

func build():
 tank=SubViewport.new()
 tank.size=Vector2i(1216,544)
 tank.transparent_bg=true
 tank.own_world_3d=true
 tank.render_target_update_mode=SubViewport.UPDATE_DISABLED
 tank.msaa_3d=Viewport.MSAA_2X
 add_child(tank)
 var world=WorldEnvironment.new()
 var env=Environment.new()
 env.background_mode=Environment.BG_COLOR
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("e3f7fa")
 env.ambient_light_energy=.66
 env.tonemap_mode=Environment.TONE_MAPPER_ACES
 world.environment=env
 tank.add_child(world)
 for j in 2:
  var light=DirectionalLight3D.new()
  light.rotation_degrees=Vector3(-35.,-29.,.0) if j==0 else Vector3(19.,149.,.0)
  light.light_color=Color("ffefcd") if j==0 else Color("a9d6ef")
  light.light_energy=1.56 if j==0 else .88
  tank.add_child(light)
 var cam=Camera3D.new()
 cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 cam.size=1.
 cam.position.z=2.
 tank.add_child(cam)
 cam.current=true
 model=Model.new()
 tank.add_child(model)

func open(i:int):
 if tank==null:build()
 tank.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 choose(i)
 tick(.0)

func close():
 dragging=false
 if tank:tank.render_target_update_mode=SubViewport.UPDATE_DISABLED

func choose(i:int):
 index=posmod(i,Book.KEYS.size())
 history=0
 angle=.0
 elapsed=.0
 model.select(index,v.fishing.count(index)==0)
 var bounds=model.specimen.mesh.get_aabb()
 var scale_=minf(1.86,.846/bounds.size.y)
 model.scale=Vector3.ONE*scale_
 model.position.y=-bounds.get_center().y*scale_

func tick(dt:float):
 elapsed+=dt
 model.rotation=Vector3(-.12+.05*cos(elapsed*.81),angle+.15*sin(elapsed*.62),.023*sin(elapsed))
 model.animate("Glide",dt,.59)

func step_page(dir:int):
 choose(index+dir)
 v.rustle(1)

func step_history(dir:int):
 var size=v.diary.book.page(index).all.size()
 if size>1:
  history=posmod(history+dir,size)
  v.rustle(0)

func key(code):
 match code:
  KEY_A,KEY_LEFT:step_page(-1)
  KEY_D,KEY_RIGHT:step_page(1)
  KEY_W,KEY_UP:step_history(1)
  KEY_S,KEY_DOWN:step_history(-1)

func row_rect(i):
 return Rect2(corner+Vector2(32,133+i*43),Vector2(318,41))

func photo_rect():
 return Rect2(corner+Vector2(438,121),Vector2(716,320))

func mouse(event):
 if event is InputEventMouseMotion:
  if dragging:angle=wrapf(angle+event.relative.x*.009,-PI,PI)
  return
 if event.button_index==MOUSE_BUTTON_LEFT:
  dragging=event.pressed and photo_rect().has_point(event.position)
  if event.pressed:
   for i in Book.KEYS.size():
    if row_rect(i).has_point(event.position):
     choose(i)
     v.rustle(1)
     return
 elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:step_page(-1)
 elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:step_page(1)

func coordinates(row):
 var east="东" if row.east>=0 else "西"
 var south="南" if row.south>=0 else "北"
 return "%s %d m    %s %d m"%[east,absi(row.east),south,absi(row.south)]

func label(h,x,y,caption,points=19,color=INK,align=.0):
 h.text_at(corner+Vector2(x,y),caption,points,color,align)

func rule(h,x,y,width):
 var a=corner+Vector2(x,y)
 h.draw_line(a,a+Vector2(width,0),FAINT,1.4,true)

func render(h):
 corner=h.mid-SHEET*.5
 var f=v.fishing
 var known=f.count(index)>0
 var page=v.diary.book.page(index)
 var count=page.all.size()
 h.draw_rect(Rect2(Vector2.ZERO,h.size),Color("05171ed1"))
 h.draw_rect(Rect2(corner+Vector2(9,11),SHEET),Color("03111499"))
 h.draw_rect(Rect2(corner,SHEET),PAPER)
 h.draw_rect(Rect2(corner,Vector2(382,SHEET.y)),Color("e6e2c9"))
 h.draw_rect(Rect2(corner,SHEET).grow(-14),TEAL,false,1.3)
 h.draw_line(corner+Vector2(382,15),corner+Vector2(382,737),FAINT,2.)
 label(h,46,61,"海洋图鉴",34)
 label(h,338,63,"%02d  /  %02d"%[f.collected(),Book.KEYS.size()],20,TEAL,1.)
 label(h,46,104,"已发现的鱼种",17,TEAL)
 label(h,338,104,"钓获次数",17,TEAL,1.)
 for i in Book.KEYS.size():
  var rect=row_rect(i)
  var selected=i==index
  var qty=f.count(i)
  var ink=PAPER if selected else (INK if qty else TEAL)
  if selected:h.draw_rect(rect,TEAL)
  elif rect.has_point(v.cursor):h.draw_rect(rect,FAINT)
  var y=rect.position.y-corner.y+20
  label(h,48,y,"%02d"%(i+1),16,ink)
  label(h,95,y,Book.NAMES[i] if qty else "未发现",20,ink)
  label(h,330,y,str(qty) if qty else "—",18,ink,1.)
 label(h,49,693,"A / D 或滚轮翻页",18,TEAL)
 label(h,428,63,Book.NAMES[index] if known else "未发现的鱼",33)
 label(h,1186,64,Book.HABITATS[index],21,TEAL,1.)
 rule(h,427,102,759)
 var frame=photo_rect()
 for j in 5:
  var y=frame.position.y+46.+j*58.
  h.draw_line(Vector2(frame.position.x-7,y),Vector2(frame.end.x+30,y),Color("34776a13"),1.)
 h.draw_texture_rect(tank.get_texture(),frame,false)
 if known:
  label(h,428,131,Book.RARITY[Book.SIZES[index][3]],19,RUST)
  label(h,1186,131,"共钓获 %d 尾"%f.count(index),18,TEAL,1.)
 label(h,1186,437,"按住左键转动鱼体",16,TEAL,1.)
 label(h,428,476,Book.NOTES[index] if known else Book.HINTS[index],20)
 rule(h,427,509,759)
 if count:
  var row=page.all[count-1-history]
  label(h,428,543,"最长   %.1f cm"%(page.longest.mm*.1),23,RUST)
  label(h,813,543,"最重   %.3f kg"%(page.heaviest.grams*.001),23,RUST)
  label(h,428,576,page.longest.place+"  ·  "+page.longest.time.left(10),17,TEAL)
  label(h,813,576,page.heaviest.place+"  ·  "+page.heaviest.time.left(10),17,TEAL)
  var mark="初次发现" if row.first else ("特大个体" if Book.trophy(row) else "个体记录")
  label(h,428,620,mark+"   %d / %d"%[count-history,count],18,TEAL)
  label(h,682,620,Book.size_text(row),21)
  label(h,1186,620,row.place+" · "+("黄昏" if row.evening else "白天"),18,INK,1.)
  label(h,428,654,row.time+"    ·    "+coordinates(row),17,TEAL)
  if count>1:label(h,1186,654,"W / S 翻看每一尾",17,TEAL,1.)
 elif known:
  label(h,428,555,"旧航海日志只记了尾数，下次钓到时开始测量。",20,TEAL)
  label(h,428,611,Book.HINTS[index],19,INK)
 else:
  label(h,428,555,"栖息地线索",21,RUST)
  label(h,428,600,"第一次钓获后，可以查看鱼体、习性和每一尾的尺寸。",19,TEAL)
 rule(h,427,680,759)
 label(h,428,707,"B  鱼获背包     ·     Tab  海图",18,TEAL)
 label(h,1186,707,"N / Esc  收起",18,INK,1.)

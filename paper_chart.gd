extends Control
# The chart is drawn in ink onto the surface of an actual folded sheet in the player's hands.
# All distances are derived from the same world data as the tiller and pilot.
const INK=Color("213a42")
const PALE=Color("648387")
const LAND=Color("d4bd86")
const ROSE=Color("ad3e2d")
const GREEN=Color("4a7165")
const COAST=Color("628d87")
const COLOR=Color("d9e3ce")
const CREAM=Color("f1e7c6")
const FAINT=Color("25434c30")
const ORIGIN=Vector2(865,504)
const RATIO=2.19
const SHEET=Vector2(1680,1032)
var v
var n
var serif=SystemFont.new()
var brush=SystemFont.new()
var number=SystemFont.new()
var hovered=-1
var rng=RandomNumberGenerator.new()
var stroke=0.
var flags=0
var wind=0.
var preview=false
func setup(host):
 v=host
 n=v.nav
 size=SHEET
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 serif.font_names=PackedStringArray(["Georgia","Times New Roman"])
 brush.font_names=PackedStringArray(["Bahnschrift","Noto Sans SC","Microsoft YaHei UI"])
 number.font_names=PackedStringArray(["Georgia","Times New Roman"])
func plot(p:Vector2):
 return ORIGIN+(p-n.CENTER)*RATIO
func legend(i):
 var p=plot(n.BERTH[i])
 var offset=[Vector2(216,-51),Vector2(195,13),Vector2(-216,-51)][i]
 var boat=plot(n.point)
 var direct=Geometry2D.get_closest_point_to_segment(p+offset,boat,p).distance_to(p+offset)
 if boat.distance_to(p+offset)<132. or direct<71.:
  offset=Vector2(0,83 if i!=0 else 81)
 return p+offset
func offshore():
 return n.point.distance_to(n.CENTER)>n.BAY_RADIUS
func fishing_row(i):
 if offshore():return Rect2(68,514+i*70,354,61)
 return Rect2(77,338+i*69,257,59)
func break_row(i):
 return fishing_row(n.GROUNDS.size()+i)
func port_row(i):
 return Rect2(68,257+i*85,354,75)
func pick(pt):
 for i in n.GROUNDS.size():
  if fishing_row(i).has_point(pt):return i+3
 for i in n.Break.NAMES.size():
  if break_row(i).has_point(pt):return n.FIRST_BREAK+i
 if offshore():
  for i in 3:
   if port_row(i).has_point(pt):return i
  return -1
 for i in 3:
  var q=plot(n.BERTH[i])
  if pt.distance_to(q)<70. or pt.distance_to(q+Vector2(0,-110))<88. or Rect2(legend(i)-Vector2(114,25),Vector2(228,92)).has_point(pt):return i
 return -1
func word(pt,text,h=25,col=INK,face=null,align=.5):
 if face==null:face=brush
 var string=str(text)
 var span=face.get_string_size(string,HORIZONTAL_ALIGNMENT_LEFT,-1,h)
 var p=pt+Vector2(-span.x*align,h*.322)
 if h>=30:draw_string_outline(face,p.round(),string,HORIZONTAL_ALIGNMENT_LEFT,-1,h,1,Color(col,col.a*.77))
 draw_string(face,p.round(),string,HORIZONTAL_ALIGNMENT_LEFT,-1,h,col)
func line(a,b,c=INK,width=1.6):
 draw_line(a,b,c,width,true)
func ink(pts,c=INK,w=2):
 draw_polyline(PackedVector2Array(pts),c,w,true)
func fill(pts,c=INK):
 draw_colored_polygon(PackedVector2Array(pts),c)
func wave(p,w,c=INK):
 var coords=[]
 for j in 35:
  var s=j/34.
  coords.append(p+Vector2(s*w,2.38*sin(s*TAU*3.48)))
 ink(coords,c,1.63)
func painterly_arc(center,rx,ry,a,b,color=ROSE,width=3.):
 var pts=[]
 for j in 75:
  var d=lerpf(a,b,float(j)/74.)
  var r=1.+.014*sin(d*7.)+.022*cos(d*3.1)
  pts.append(center+Vector2(cos(d)*rx*r,sin(d)*ry*r))
 ink(pts,color,width)
func compass(p,r):
 for i in range(72):
  var d=Vector2.from_angle(i*PI/36.)
  line(p+d*r*.852,p+d*r*(.996 if i%3==0 else .927),INK,1.24)
 for size_ in [.68,.714,.849,1.02]:
  draw_arc(p,r*size_,0.,TAU,97,INK,1.35,true)
 for j in range(16):
  var d=Vector2.from_angle(j*PI/8.)
  var normal=d.orthogonal()
  var length=r*(1.12 if j%4==0 else (.84 if j%2==0 else .58))
  var k=r*(.116 if j%4==0 else .082)
  var a=p+d*length
  var b=p+normal*k+d*k
  var c=p-normal*k+d*k
  fill([p,b,a],ROSE if j==12 else INK)
  fill([p,c,a],CREAM)
  ink([p,c,a,b,p],INK,1.38)
 draw_circle(p,r*.119,CREAM)
 draw_circle(p,r*.072,INK)
 for i in 4:
  word(p+Vector2.from_angle(-PI*.5+PI*.5*i)*r*1.352,["N","E","S","W"][i],24,ROSE if i==0 else INK,number)
func island(center,extent,angle,seedid):
 var poly=[]
 for j in 150:
  var t=TAU*j/150.
  var f=1.+.098*sin(t*4.+seedid)+.067*sin(t*7.+seedid)+.044*cos(t*16.)+.016*sin(t*35.)
  poly.append((Vector2.from_angle(t)*extent*f).rotated(angle))
 var location=plot(center)
 for i in [3,2,1,0]:
  var line=[]
  for pt in poly:line.append(location+pt*(1.+i*.165)+pt.normalized()*i*6.44)
  if i>0:
   fill(line,[Color.TRANSPARENT,Color("79afa471"),Color("88b8ab43"),Color("78a59929")][i])
   ink(line+[line[0]],Color("55847d95"),1.34)
  else:
   fill(line,LAND)
   ink(line+[line[0]],INK,2.33)
 for scale_ in [.81,.586,.35]:
  var curve=[]
  for pt in poly:curve.append(location+pt*scale_+Vector2(-.045*extent.x,.021*extent.y))
  ink(curve+[curve[0]],Color("7c785aad"),1.31)
 for i in range(18 if extent.x<66 else 57):
  var pos=location+(Vector2.from_angle(rng.randf()*TAU)*extent*rng.randf_range(.13,.75)).rotated(angle)
  line(pos,pos+Vector2(2.5,-3.56),Color("536a55c2"),1.5)
func engrave(p,i):
 draw_set_transform(p)
 var color=INK
 match i:
  0:
   # Gabled wharf, shoreline and timber piles
   for x in [-49,-27,18,41]:line(Vector2(x,-24),Vector2(x,-3),INK,4.)
   line(Vector2(-63,-14),Vector2(63,-14),INK,6.)
   for pos in [-28,26]:
    var gable=[Vector2(pos-24,-18),Vector2(pos-24,-47),Vector2(pos,-63),Vector2(pos+24,-47),Vector2(pos+24,-18)]
    fill(gable,CREAM)
    ink(gable+[gable[0]],INK,2.)
    ink([Vector2(pos-28,-45),Vector2(pos,-65),Vector2(pos+28,-45)],ROSE if pos<0 else INK,5.)
    draw_rect(Rect2(pos-12,-39,24,19),INK)
    line(Vector2(pos-9,-34),Vector2(pos+9,-34),CREAM,2.)
   ink([Vector2(-56,-16),Vector2(-59,-51),Vector2(-49,-79)],INK,4.)
   for k in range(5):
    var leaf=Vector2(-49,-79)
    var d=Vector2.from_angle(PI+k*.791)
    fill([leaf,leaf+d*17.-Vector2(0,6),leaf+d*32.+Vector2(0,6),leaf+d*16.],GREEN)
  1:
   var hull=[Vector2(-16,-4),Vector2(-10,-78),Vector2(9,-78),Vector2(18,-4)]
   fill(hull,CREAM)
   for j in 2:
    var h=-28.-j*33.
    var w=16-j*3
    fill([Vector2(-w,h),Vector2(w,h),Vector2(w-1,h-13),Vector2(-w+1,h-13)],ROSE)
   ink(hull+[hull[0]],INK,2.6)
   draw_rect(Rect2(-6,-18,9,15),INK)
   line(Vector2(-20,-79),Vector2(20,-79),INK,5.)
   draw_rect(Rect2(-12,-99,24,18),INK,false,2.)
   fill([Vector2(-17,-98),Vector2(0,-111),Vector2(17,-98)],ROSE)
   draw_circle(Vector2(0,-89),6,Color("d9962e"))
   for s in [-1,1]:
    for k in [-1,0,1]:line(Vector2(18*s,-89+k*3),Vector2(50*s,-89+k*8),INK,1.5)
   ink([Vector2(-53,-3),Vector2(-35,-3),Vector2(-26,-8),Vector2(-12,-4),Vector2(27,-5),Vector2(37,-11),Vector2(52,-4)])
  2:
   # A leaping porpoise on a woodcut wave.
   var dolphin=[Vector2(-58,-9),Vector2(-45,-31),Vector2(-35,-44),Vector2(-23,-53),Vector2(-24,-66),Vector2(-14,-63),Vector2(-6,-56),Vector2(18,-57),Vector2(36,-51),Vector2(49,-43),Vector2(58,-33),Vector2(67,-28),Vector2(66,-25),Vector2(51,-26),Vector2(38,-29),Vector2(19,-35),Vector2(6,-23),Vector2(-1,-23),Vector2(5,-36),Vector2(-12,-37),Vector2(-31,-31),Vector2(-44,-19),Vector2(-53,-8),Vector2(-42,-6),Vector2(-37,0),Vector2(-58,-3),Vector2(-72,-14),Vector2(-60,-12)]
   fill(dolphin,INK)
   ink([Vector2(-45,-23),Vector2(-21,-37),Vector2(6,-42),Vector2(39,-34)],CREAM,2.)
   draw_circle(Vector2(43,-40),1.9,CREAM)
   for j in 3:wave(Vector2(-51-j*4,-1+j*6),75+j*6,COAST)
 wave(Vector2(-70,4),54,INK)
 wave(Vector2(9,6),59,INK)
 draw_set_transform(Vector2.ZERO)
func _draw():
 if not v:return
 rng.seed=2817
 draw_rect(Rect2(Vector2.ZERO,SHEET),CREAM)
 var inner=Rect2(44,40,1592,952)
 draw_rect(inner,COLOR)
 draw_rect(inner,INK,false,2.2)
 draw_rect(inner.grow(8),INK,false,1.)
 for i in range(23):
  var x=48.+i*72
  line(Vector2(x,40),Vector2(x,991),FAINT,.75)
  for y in [40,992]:line(Vector2(x,y-7),Vector2(x,y+7),INK,1.46)
 for i in range(13):
  var y=78.+72*i
  line(Vector2(44,y),Vector2(1636,y),FAINT,.75)
  for x in [44,1636]:line(Vector2(x-8,y),Vector2(x+8,y),INK,1.46)
 for i in n.GROUNDS.size():
  var row=fishing_row(i)
  var selected=(hovered if hovered>=0 else n.target)==i+3
  draw_rect(row,CREAM)
  var ink_color=ROSE if selected else GREEN
  draw_rect(row,ink_color,false,2.)
  word(row.get_center(),"%d  %s  %d m"%[i+4,n.SHOALS[i],roundi(n.dist(i+3))],26 if offshore() else 22,ink_color)
 for i in n.Break.NAMES.size():
  var row=break_row(i)
  var slot=n.FIRST_BREAK+i
  var ink_color=ROSE if (hovered if hovered>=0 else n.target)==slot else INK
  draw_rect(row,CREAM)
  draw_rect(row,ink_color,false,2.)
  word(row.get_center(),"%d  %s  %d m"%[slot+1,n.sea_name(slot),roundi(n.dist(slot))],26 if offshore() else 22,ink_color)
  wave(row.get_center()+Vector2(-42,18),84,ink_color)
 if offshore():
  draw_offshore()
  return
 for j in range(71):
  var p=Vector2(rng.randf_range(92,1597),rng.randf_range(77,956))
  if (p.x<488 and p.y<625) or (p.x<433 and p.y>636) or (p.x>1240 and p.y>699):continue
  if p.distance_to(plot(n.BERTH[0]))<138 or p.distance_to(plot(n.BERTH[1]))<128 or p.distance_to(plot(n.BERTH[2]))<115:continue
  word(p,str(rng.randi_range(4,23)),17,Color("37545c89"),number)
 for j in range(3):
  var points=[]
  for k in range(115):
   var a=k*TAU/114.
   var r=minf(SHEET.x,SHEET.y)*.398*(1.+.025*j+.024*sin(a*7.+.5)+.013*sin(11.*a))
   points.append(ORIGIN+Vector2.from_angle(a)*r)
  ink(points,Color("548e843e"),1.18)
 island(n.ROCK,Vector2(97,48),.59,2.4)
 island(n.BERTH[0]+Vector2(-3,-34),Vector2(71,43),.026,1.4)
 island(Vector2(296,-215),Vector2(46,15),.8,1.)
 for j in range(7):
  var p=Vector2(1253+j*17,187-9*j+14*sin(j*9.))
  draw_circle(p,2.8,INK)
 var m=Vector2(103,104)
 word(m+Vector2(0,25),"M A N A",61,INK,serif,0.)
 word(m+Vector2(2,89),"S O U T H    P A C I F I C",23,INK,number,0.)
 line(m+Vector2(1,119),m+Vector2(332,119),INK,2.)
 line(m+Vector2(1,125),m+Vector2(332,125),INK,.87)
 word(m+Vector2(0,157),"HARBOUR   &   APPROACHES",21,INK,number,0.)
 word(Vector2(206,307),"钓场与浪区  /  空格领航",21,GREEN)
 var index=hovered if hovered>=0 else n.target
 var a=plot(n.point)
 var course=n.chart_path(index)
 var distance=0.
 var skip=26. if n.moored<0 else 8.
 for leg in range(1,course.size()):
  var start=plot(course[leg-1])
  var stop=plot(course[leg])
  if not inner.has_point(start):break
  if not inner.has_point(stop):
   # Clip the outbound bearing at the paper frame.
   var border=inner.grow(-6.)
   var dir=stop-start
   var fraction=1.
   for axis in 2:
    if absf(dir[axis])>.0001:
     var edge=border.end[axis] if dir[axis]>0. else border.position[axis]
     fraction=minf(fraction,(edge-start[axis])/dir[axis])
   stop=start+dir*maxf(0.,fraction)
   draw_circle(stop,6.,ROSE)
  var length=start.distance_to(stop)
  distance+=length/RATIO
  if length<.1:continue
  var heading=start.direction_to(stop)
  var end=length-(9. if leg==course.size()-1 else 0.)
  while skip<end:
   var p=start+heading*skip
   line(p,p+heading*minf(11.,end-skip),ROSE,2.77)
   skip+=18.
  skip-=length
 for i in 3:
  var p=plot(n.BERTH[i])
  var active=i==index
  if active:
   painterly_arc(p-Vector2(0,47),93,81,-.44,5.64,ROSE,3.8)
   painterly_arc(p-Vector2(1,45),91,86,.88,2.63,ROSE,1.4)
  engrave(p-Vector2(0,29),i)
  draw_circle(p,10,CREAM)
  draw_circle(p,7.5,ROSE if active else INK)
  draw_circle(p,3.,CREAM)
  var label=legend(i)
  word(label,n.NAMES[i],39,ROSE if active else INK,serif)
  if active:word(label+Vector2(0,40),("AT BERTH" if n.moored==i else (str(roundi(distance))+" m" if not course.is_empty() else "—")),24,ROSE,number)
 for i in n.Break.NAMES.size():
  var reef=n.Break.new(i)
  var tint=ROSE if index==n.FIRST_BREAK+i else COAST
  for j in 5:
   var pos=plot(reef.at(46.+j*19.,.0))
   if inner.grow(-32.).has_point(pos):
    wave(pos-Vector2(22,0),44,tint)
    wave(pos-Vector2(19,-7),38,tint)
  draw_circle(plot(n.waypoint(n.FIRST_BREAK+i)),6.,tint)
 if n.moored<0:
  var f=n.forward()
  var side=Vector2(-f.y,f.x)
  draw_circle(a,23,CREAM)
  draw_arc(a,24,.0,TAU,48,INK,1.57,true)
  fill([a+f*20,a-f*14+side*12,a-f*7,a-f*14-side*12],ROSE)
 compass(Vector2(241,768),100.)
 var ruler=Vector2(1283,928)
 for j in 5:draw_rect(Rect2(ruler+Vector2(44*j,0),Vector2(44,8)),INK,j%2==0)
 for i in [0,1,5]:word(ruler+Vector2(i*44,-18),str(20*i),18,INK,number)
 word(ruler+Vector2(253,3),"m",25,INK,number)
 var p=Vector2(1343,701)
 word(p,"M  /  04",28,INK,number)
 word(p+Vector2(0,41),"SOUNDINGS IN METRES",19,PALE,number)

func draw_offshore():
 var index=hovered if hovered>=0 else n.target
 var course=n.chart_path(index)
 var bounds=Rect2(-1350,-2500,2020,3200).expand(n.point)
 var scale_map=minf(1050./bounds.size.x,816./bounds.size.y)
 var offset=Vector2(1010,510)-bounds.get_center()*scale_map
 word(Vector2(240,150),"M A N A",54,INK,serif)
 word(Vector2(240,220),"港口   /   钓场   /   浪区",24)
 for i in 3:
  var y=port_row(i).get_center().y
  var col=ROSE if i==index else INK
  draw_rect(port_row(i),CREAM)
  word(Vector2(240,y),str(i+1)+"    "+n.NAMES[i]+"   "+n.HINTS[i],29,col)
 for reef in n.REEFS:
  draw_circle(offset+reef[0]*scale_map,maxf(3.,reef[1]*scale_map),LAND)
 for port in n.BERTH:draw_circle(offset+port*scale_map,5,INK)
 var distance=0.
 for j in range(1,course.size()):
  distance+=course[j-1].distance_to(course[j])
  draw_dashed_line(offset+course[j-1]*scale_map,offset+course[j]*scale_map,ROSE,3.,10.)
 for i in n.GROUNDS.size():
  var buoy=offset+n.GROUNDS[i]*scale_map
  draw_arc(buoy,maxf(11.,n.CAST_RADIUS*scale_map),0,TAU,32,GREEN,3.)
  draw_circle(buoy,6.,ROSE)
  word(buoy+Vector2(0,-38),str(i+4)+"  "+n.SHOALS[i],24,GREEN)
 for i in n.Break.NAMES.size():
  var reef=n.Break.new(i)
  var tint=ROSE if index==n.FIRST_BREAK+i else COAST
  var at=offset+reef.at(48.,0.)*scale_map
  for j in 3:wave(at+reef.line*21*j-Vector2(10.,.0),32.,tint)
 word(Vector2(240,809),("航程   %d m"%roundi(distance)) if course else "暂无航线",26,ROSE)
 var a=offset+n.point*scale_map
 var f=n.forward()
 var side=f.orthogonal()
 draw_circle(a,22,CREAM)
 fill([a+f*20,a-f*14+side*12,a-f*7,a-f*14-side*12],ROSE)
 compass(Vector2(240,898),52.)

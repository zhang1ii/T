extends SceneTree
# godot --headless --script 开发工具/ocean_lod_test.gd -- sandbox
# Frozen time. Moving the observer by two millimetres across an LOD cut
# must not move the lip by a visible fraction of a metre.
const Break=preload("res://surf_break.gd")
const Sea=preload("res://surf_sea.gd")

func _initialize():
 var sea:=Sea.new()
 sea.columns=Image.create(Break.SAMPLES,Break.NAMES.size(),false,Image.FORMAT_RGBAF)
 var ok:=compare(sea)
 ok=check_layout() and ok
 sea.free()
 quit(0 if ok else 1)

func along(span:Vector4,length:float,u:float)->float:
 var s:=span.x+Sea.INNER_RADIUS*sinh(lerpf(span.y,span.z,u))
 return lerpf(length*u,clampf(s,0.,length),span.w)

# Check the non-uniform sheet against water.gdshader. LOD 0 morphs onto
# LOD 1 before swapping meshes, so both must use the very same map.
func check_layout()->bool:
 var largest_near:=0.
 var largest_far:=0.
 var jump:=0.
 var misses:=0
 for length:float in Break.LENGTHS:
  var rows:=Sea.near_rows(length)
  var middle:=ceili(length/1.2)
  if rows>=ceili(length/.52) or rows<middle:misses+=1
  for p:float in [-24.,0.,length*.25,length*.5,length-.1,length+19.]:
   for distance:float in [0.,42.,56.,98.,126.,148.,160.]:
    var layout:=Sea.span(p,length,distance)
    var n:=rows if distance<56. else middle
    var last:=along(layout,length,0.)
    if absf(last)>.001:misses+=1
    for j in range(1,n+1):
     var s:=along(layout,length,float(j)/n)
     if s<=last:misses+=1
     if distance<42. and absf(s-p)<24.:largest_near=maxf(largest_near,s-last)
     largest_far=maxf(largest_far,s-last)
     last=s
    if absf(last-length)>.001:misses+=1
   var a:=Sea.span(p,length,55.999)
   var b:=Sea.span(p,length,56.001)
   var seen:=-1
   for j in rows+1:
    var target:=roundi(float(j)*middle/rows)
    if target>seen+1:misses+=1
    seen=target
    var u:=float(target)/middle
    jump=maxf(jump,absf(along(a,length,u)-along(b,length,u)))
   if seen!=middle or Sea.span(p,length,160.)!=Vector4.ZERO:misses+=1
 print("REEF LAYOUT near ",largest_near," m, far ",largest_far," m, mesh change ",jump," m, ",misses," gaps")
 return misses==0 and largest_near<.53 and largest_far<4. and jump<.001

# Project a filtered column onto the lip at k=4.125 as in barrel_section.
func lip(w:Color)->Vector2:
 var curl:=w.b
 var a:=1.63*curl
 var hub:=7.9-8.84*curl
 return Vector2(w.r+hub-sin(a)*5.85-.44*cos(a)*curl,w.g*(.58+.36*cos(a)-.15*curl-.53*w.a-.048*sin(a)*curl)-.065)

func compare(sea:Sea)->bool:
 var worst:=0.
 var count:=0
 for i in Break.NAMES.size():
  var reef:=Break.new(i)
  var dx:=reef.length/(Break.SAMPLES-1.)
  for level in 3:
   var stride:=1<<level
   var cutoff:float=[29.,68.,156.][level]
   for k in 4:
    # Both the fast middle and the slowing tail have steep closing curtains.
    var j:=(512 if k<2 else 992)+stride
    var s:=j*dx
    var t:=reef.arrival(5+k,s)+(.53 if k%2==0 else 1.68)
    sea.write_row(reef,Vector2(s,cutoff-.001),t)
    var left:=lip(sea.columns.get_pixel(j,i))
    sea.write_row(reef,Vector2(s,cutoff+.001),t)
    var right:=lip(sea.columns.get_pixel(j,i))
    worst=maxf(worst,left.distance_to(right))
    count+=1
 print("OCEAN LOD ",count," crossings, max lip change ",worst," m")
 return count==Break.NAMES.size()*12 and worst<.002

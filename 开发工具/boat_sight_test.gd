extends "res://开发工具/boat_camera_test.gd"
# godot --headless --script 开发工具/boat_sight_test.gd -- sandbox
# Optionally append fast or slow to run just one speed.
# Rebuild only the nearby ribbon triangles intersecting the eye-to-cabin beam.
# Use uploaded draw columns and the cap noise from water.gdshader. This
# measures geometry before any per-fragment clipping or transparency.
const Break=preload("res://surf_break.gd")
const Sea=preload("res://surf_sea.gd")
var sea:Sea
var layout:Vector4
var morph:Vector3
var lather:Image
var reef:Break
var plane:PlaneMesh
const MARKS=[Vector3(0.,4.02,-.46),Vector3(-1.14,.35,2.64),Vector3(1.14,.35,2.64),Vector3(0.,1.41,-3.39)]

func spray(uv:Vector2)->Vector2:
 var size:=lather.get_size()
 var p:=uv*Vector2(size)-Vector2(.5,.5)
 var x:=posmod(floori(p.x),size.x)
 var y:=posmod(floori(p.y),size.y)
 var x1:=(x+1)%size.x
 var y1:=(y+1)%size.y
 var f:=p-p.floor()
 var a:=lather.get_pixel(x,y).lerp(lather.get_pixel(x1,y),f.x)
 var b:=lather.get_pixel(x,y1).lerp(lather.get_pixel(x1,y1),f.x)
 var c:=a.lerp(b,f.y)
 return Vector2(c.r-.5,c.g-.5)

# Forward parameterisation from surf_profile.gdshaderinc, including the
# two sides of the lip. A vertical waterline alone cannot see this roof.
func section(k:float,w:Vector4)->Vector2:
 var hub:=lerpf(7.9,-.94,w.z)
 var p:=Vector2.ZERO
 if k<2.:
  p=Vector2(6.5*k-9.3,.425*k*k*k*.125)
 elif k<3.:
  p=Vector2(3.7,.425).bezier_interpolate(Vector2(5.68,.62),Vector2(lerpf(6.82,3.54,w.z),.88),Vector2(hub,.88),k-2.)
 elif k<5.25:
  var u:=minf(1.,minf(k-3.,5.25-k))
  var a:=u*w.z*1.63
  var cap:=clampf((k-4.)*4.,.0,1.)
  p=Vector2(hub,.58)+Vector2(-sin(a),cos(a))*Vector2(5.38+.94*cap,.30+.12*cap)
  p.y-=(.15*w.z+.53*w.w)*u*u*u
  p+=Vector2(-cos(a)*.44,-.048*sin(a))*sin(cap*PI)*w.z
 else:
  p=Vector2(hub,1.).bezier_interpolate(Vector2(hub+7.,1.),Vector2(12.5,0.),Vector2(26.,0.),(k-5.25)/2.75)
 return Vector2(w.x+p.x,w.y*p.y-.065)

# Match water.gdshader: first snap to the next coarser knots, then
# redistribute rows around the observer. Endpoints stay pinned.
func knot(u:float,count:float)->float:
 if morph.z<=0.:return u
 return lerpf(u,floorf(u*count+.5)/count,morph.z)

func row_distance(index:int)->float:
 var t:=knot(index/(plane.subdivide_depth+1.),morph.y)
 var s:=reef.length*t
 if layout.w==0.:return s
 var u:=lerpf(layout.y,layout.z,clampf(t,.0,1.))
 var x:=clampf(layout.x+Sea.INNER_RADIUS*sinh(u),.0,reef.length)
 return lerpf(s,x,layout.w)

func row_at(s:float)->int:
 var left:=0
 var right:=plane.subdivide_depth+1
 while left+1<right:
  var mid:=(left+right)>>1
  if row_distance(mid)<=s:left=mid
  else:right=mid
 return left

func row(index:int)->PackedVector3Array:
 var s:=row_distance(index)
 var width:=plane.subdivide_width+1
 var at:=s/reef.length*(Break.SAMPLES-1.)
 var i:=clampi(floori(at),0,Break.SAMPLES-2)
 var columns:=sea.columns
 var c:=columns.get_pixel(i,reef.index).lerp(columns.get_pixel(i+1,reef.index),at-i)
 var w:=Vector4(c.r,c.g,c.b,c.a)
 var vertices:=PackedVector3Array()
 for j in width+1:
  var k:=8.*knot(float(j)/width,morph.x)
  var p:=section(k,w)
  var cap:=(1.-smoothstep(.0,1.28,absf(k-4.125)))*smoothstep(.2,5.,w.y)
  if cap>0.:p+=cap*Vector2(.54,.81)*spray(Vector2(s*.23-g.clock*.29,k*.39-g.clock*.64))
  var point:=reef.at(s,p.x)
  # Near the player the Pacific grid has full spectral detail. Subtract
  # the physics face, then add the displaced ribbon and horizon drop.
  var base:float=g.surface_y(point)-reef.swell(point,g.clock)
  var drop:=point.distance_squared_to(sea.previous_center)*.000000079
  vertices.append(n.world(point,base+p.y-drop))
 return vertices

# x counts sightline crossings. Odd upward crossing counts in y or z
# mean the cabin or lens is in the water. A pair overhead is a dry tube.
func hits(eye:Vector3,cabin:Vector3)->Vector3i:
 var start:=reef.local(Vector2(cabin.x,cabin.z))
 var end:=reef.local(Vector2(eye.x,eye.z))
 if minf(start.y,end.y)>33. or maxf(start.y,end.y)< -17.:return Vector3i.ZERO
 var first:=row_at(minf(start.x,end.x))
 var last:=row_at(maxf(start.x,end.x))+1
 var a:=row(first)
 var top:=cabin+Vector3.UP*32.
 var sky:=eye+Vector3.UP*32.
 var result:=Vector3i.ZERO
 for j in range(first+1,last+1):
  var b:=row(j)
  for i in a.size()-1:
   # PlaneMesh's leading corner has the larger k and smaller s.
   if Geometry3D.segment_intersects_triangle(cabin,eye,a[i+1],a[i],b[i+1])!=null:result.x+=1
   if Geometry3D.segment_intersects_triangle(cabin,eye,a[i],b[i],b[i+1])!=null:result.x+=1
   if Geometry3D.segment_intersects_triangle(cabin,top,a[i+1],a[i],b[i+1])!=null:result.y+=1
   if Geometry3D.segment_intersects_triangle(cabin,top,a[i],b[i],b[i+1])!=null:result.y+=1
   if Geometry3D.segment_intersects_triangle(eye,sky,a[i+1],a[i],b[i+1])!=null:result.z+=1
   if Geometry3D.segment_intersects_triangle(eye,sky,a[i],b[i],b[i+1])!=null:result.z+=1
  a=b
 return result

func trace(reverse:bool,wide:bool,stable:bool,fps:int,slow:bool):
 var speed:float=8. if slow else n.TERN_BOOST
 var duration:=6 if slow else 4
 reef=sea.spots[1]
 var slot:=reef.index
 var dir:Vector2=-reef.side if reverse else reef.side
 place(true,reef.at(128.,.0)-dir*speed*2.,n.angle(dir),reef.arrival(7,128.)-2.)
 if wide:tap(KEY_Z)
 if stable:tap(KEY_V)
 var blocked:=0
 var streak:=0
 var longest:=0
 var covered:=0
 var wet_cabin:=0
 var wet_lens:=0
 var clipped:=0
 var swing:=.0
 var movement:=.0
 var previous:=camera.global_transform
 var label:="speed=%.2f reverse=%s wide=%s stable=%s fps=%d"%[speed,reverse,wide,stable,fps]
 for j in range(1,duration*fps+1):
  step(speed,1./fps)
  # Rendering pools a sheet per break type. Trace the active copy and
  # verify the shader's current row distribution against its CPU source.
  reef=sea.assigned[slot]
  if not reef or not sea.sheets[slot].visible:
   errors.append("missing rendered sheet "+label)
   return
  plane=sea.sheets[slot].mesh
  morph=sea.morphs[slot]
  layout=sea.spans[slot]
  var p:=reef.local(sea.previous_center)
  var distance:=Vector2(p.x-clampf(p.x,.0,reef.length),p.y).length()
  if not layout.is_equal_approx(Sea.span(p.x,reef.length,distance)):
   errors.append("stale shader row distribution "+label)
   return
  var eye:=camera.global_position
  var frame:Transform3D=g.site.tern.frame
  var hit:=hits(eye,frame*Vector3(0.,2.16,0.))
  if hit.x>0:
   blocked+=1
   streak+=1
   longest=maxi(longest,streak)
  else:streak=0
  if hit.y>=2:covered+=1
  if hit.y%2:wet_cabin+=1
  if hit.z%2:wet_lens+=1
  for mark in MARKS:
   if not camera.is_position_in_frustum(frame*mark):
    clipped+=1
    break
  var angle:=previous.basis.get_rotation_quaternion().angle_to(camera.global_basis.get_rotation_quaternion())
  swing=maxf(swing,rad_to_deg(angle))
  movement=maxf(movement,previous.origin.distance_to(eye))
  previous=camera.global_transform
  if j==roundi(fps*2.35):
   tap(KEY_P)
   for i in 5:g._process(1./30.)
   check(previous.is_equal_approx(camera.global_transform),"no paused drift "+label)
   tap(KEY_P)
 print("SIGHT ",label," roof=%d blocked=%d longest=%d wet cabin=%d lens=%d clipped=%d turn=%.2f° step=%.2fm"%[covered,blocked,longest,wet_cabin,wet_lens,clipped,swing,movement])
 # The cabin itself briefly crosses a sheet. Count those frames, too.
 check(covered>fps*.15,"reached folded tube "+label)
 var total:=(1.23 if reverse else .5) if slow else (.68 if reverse else .18)
 var continuous:=(.78 if reverse else .5) if slow else (.42 if reverse else .18)
 check(blocked<=ceili(fps*total),"total obstruction "+label)
 check(longest<=ceili(fps*continuous),"continuous obstruction "+label)
 check(wet_lens<=ceili(fps*(.25 if slow else .13)),"lens clears the fold "+label)
 check(clipped==0,"mast and deck in frame "+label)
 check(swing*fps<220. and movement*fps<76.,"continuous camera motion "+label)

func run():
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 n=g.nav
 camera=g.camera
 lather=g.tex("surf.png").get_image()
 sea=g.surf.sea
 var args:=OS.get_cmdline_user_args()
 var cases:=[false,true]
 if args.has("fast"):cases=[false]
 elif args.has("slow"):cases=[true]
 for slow in cases:
  for reverse in [false,true]:
   trace(reverse,false,false,60,slow)
   trace(reverse,true,true,30,slow)
   # The game caps the simulation step at 50 ms.
   trace(reverse,false,true,20,slow)
 if checks!=42*cases.size():errors.append("incomplete sightline checks")
 print("BOAT SIGHT ",checks," checks, ",errors.size()," failures ",errors)
 await g.leave_scene(0 if errors.is_empty() else 1)

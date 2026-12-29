extends RefCounted
# Sea coordinates in metres (east, south). The boat's bow follows local -Z.
const BERTH=[Vector2(5,-54),Vector2(102,-147),Vector2(-94,-116)]
const NAMES=["MANA","KORO","ONO"]
const HINTS=["码头","灯塔","浅滩"]
const CODES=["01","02","03"]
const OFFING=Vector2(0,7.23)
const TERN_SLIP=Vector2(-4.38,-3.52)
# Fishing grounds are sea waypoints, never berths or save locations.
const GROUNDS=[Vector2(490,76),Vector2(-592,-1190)]
const SHOALS=["琥珀流","白帆礁"]
const Break=preload("res://surf_break.gd")
const FIRST_BREAK=5
const DESTINATIONS=7
const CAST_RADIUS=65.
const BAY_RADIUS=185.
const RANGE=15.0
const CENTER=Vector2(0,-71)
const NORMAL_SPEED=13.0
const BOOST_SPEED=23.0
const TERN_BOOST=BOOST_SPEED*1.22
# Shoreline samples from skerries.glb, including a hull clearance.
const REEFS=[
 [Vector2(113.9,-225),21.5],[Vector2(132.5,-213.7),26.6],[Vector2(150.3,-201.1),27.1],[Vector2(168.2,-188.7),21.7],
 [Vector2(286,-227.6),9.4],[Vector2(291.3,-217.9),10.6],[Vector2(299.8,-211.4),11.3],[Vector2(307.3,-203.9),10.0],
 [Vector2(-436.5,-1324.7),64.8],[Vector2(-376.3,-1341.4),65.5],[Vector2(-317.4,-1361.9),51.8],[Vector2(-258.8,-1383.7),52.5],[Vector2(-198.7,-1400.6),55.3],[Vector2(-135.2,-1406.5),56.9],
 [Vector2(-1112.6,-2004.5),165.3],[Vector2(-959.4,-2054.1),195.3],[Vector2(-808.9,-2112.4),186.2],[Vector2(-658.5,-2170.6),177.0],[Vector2(-498.2,-2197.5),158.9],[Vector2(-344.3,-2244.9),134.2],
 [Vector2(-973.9,274.6),59.6],[Vector2(-970.5,359.5),69.3],[Vector2(-927,430),84.1],[Vector2(-890.3,502.9),78.2]]
func ahead_blocked():
 # Preview two seconds of manual travel before the hull touches shallow water.
 return speed>3. and not cruise and not clear_path(point,point+forward()*speed*2.)

func near_reef():
 for c in cells.get(cell(point),EMPTY_CELL):
  if c[2] and point.distance_to(c[0])<c[1]+85.:return true
 return false
const ROCK=Vector2(140.9,-208.97)
const START=Vector2.ZERO
var point=START
var course=0.
var steering=false
var cruise=false
var moored=-1
# Start at anchor so the deck is still here during the introduction.
var anchored=true
# At Mana both vessels are available. Elsewhere this identifies the travelling hull.
var tern=false
var target=0
var speed=0.
var turn=0.
var selected=0
var nearest=-1
var route=[]
var obstacles=[]
var approach=false
var boundary=false
var cooldown=0.
var position_light=Vector3.ZERO
var owns_tug=false
var family=false
var beach_cells={}
var shore_indexed=false
# The cell halo covers both the 85 m island visibility check and a high-speed
# helm preview. Long chart legs fall back to the complete obstacle list.
const CELL_SIZE=96.
const EMPTY_CELL=[]
const CLEARANCE=2.
# Leave 1 mm for rounding when the sweep ends exactly on a boundary.
const SKIN=.001
var cells={}
var detours=PackedVector2Array()
var chart_origin=Vector2.INF
var chart_target=-1
var chart_legs=[]
var replan_delay=0.
# Carry sub-ULP motion between ticks, including very slow offshore drift.
var residual=Vector2.ZERO
var last_point=Vector2.INF

func cell(p:Vector2)->Vector2i:
 return Vector2i((p/CELL_SIZE).floor())

func _init():
 for i in 3:
  var c=BERTH[i]+Vector2(0,-7.223)
  obstacles.append([c,[9.27,10.48,8.48][i]])
  if i==0:
   # Leave room for the raft to clear the moored pilot boat.
   obstacles.append([BERTH[0]+TERN_SLIP+Vector2(0,2.21),4.02])
   for item in [[-4.9,-11.6,8.52],[4.9,-11.6,8.52],[9.68,-9.104,6.11],[-20.,-33.8,19.7],[-2.8,-33.5,23.28],[14.,-33.1,19.561],[25.,-32.15,15.433]]:
    obstacles.append([BERTH[0]+Vector2(item[0],item[1]),item[2]])
  if i==1:obstacles.append([BERTH[i]+Vector2(7.85,-3.04),5.74])
  if i==2:obstacles.append([BERTH[i]+Vector2(5.62,-6.99),5.66])
 var land_count=obstacles.size()
 obstacles.append_array(REEFS)
 for i in obstacles.size():
  var c=obstacles[i]
  var circle=[c[0],c[1],i>=land_count]
  var radius=Vector2.ONE*(c[1]+CELL_SIZE)
  var lo=cell(c[0]-radius)
  var hi=cell(c[0]+radius)
  for x in range(lo.x,hi.x+1):
   for y in range(lo.y,hi.y+1):
    var key=Vector2i(x,y)
    if not cells.has(key):cells[key]=[]
    cells[key].append(circle)
 find_nearby()

func aboard_tern():
 return tern and moored<0

func forward()->Vector2:
 return Vector2(-sin(course),-cos(course))
func angle(dir:Vector2):
 return atan2(-dir.x,-dir.y)
func world(v:Vector2,height=0.)->Vector3:
 return Vector3(v.x,height,v.y)
func waypoint(i:int)->Vector2:
 if i<FIRST_BREAK:return BERTH[i] if i<3 else GROUNDS[i-3]
 var reef=Break.new(i-FIRST_BREAK)
 return reef.at(Break.ANCHORAGE.x,Break.ANCHORAGE.y)
func sea_name(i:int):
 return SHOALS[i-3] if i<FIRST_BREAK else Break.NAMES[i-FIRST_BREAK]
func dist(i:int):
 return point.distance_to(waypoint(i))
func fishing_zone():
 for i in GROUNDS.size():
  if point.distance_to(GROUNDS[i])<=CAST_RADIUS:return i+2
 return 1 if point.distance_to(CENTER)>BAY_RADIUS else 0
func find_nearby():
 var best=RANGE
 nearest=-1
 for i in 3:
  var d=dist(i)
  if d<best:
   nearest=i
   best=d
 if moored>=0:nearest=moored

func unmoor():
 anchored=false
 var m=moored
 if m>=0:
  residual=Vector2.ZERO
  point=BERTH[m]+OFFING
  course=PI
  if target!=m:course=angle(waypoint(target)+(Vector2(0,6) if target<3 else Vector2.ZERO)-point)
  moored=-1
  cooldown=1.27
 steering=true
 find_nearby()

func moor(i):
 if i==0:tern=false
 moored=i
 residual=Vector2.ZERO
 point=BERTH[i]
 course=0.
 stop()
 cooldown=0.
 find_nearby()

func stop(drop_anchor:=false):
 anchored=drop_anchor
 residual=Vector2.ZERO
 speed=0.
 turn=0.
 steering=false
 cancel_cruise()

func cancel_cruise():
 cruise=false
 route=[]
 approach=false

func valid(p:Vector2,extra=0.):
 if not p.is_finite():return false
 for c in cells.get(cell(p),EMPTY_CELL) if extra<=CELL_SIZE else obstacles:
  if p.distance_to(c[0])<c[1]+extra:return false
 return true

func clear_path(a:Vector2,b:Vector2,extra:=0.)->bool:
 if not a.is_finite() or not b.is_finite():return false
 var local=a.distance_to(b)+extra<=CELL_SIZE
 for c in cells.get(cell(a),EMPTY_CELL) if local else obstacles:
  var closest=Geometry2D.get_closest_point_to_segment(c[0],a,b)
  var radius:float=c[1]+extra
  # A boat departing just outside a reef may be inside the extra planning
  # margin. It may travel outwards but cannot head deeper into that margin.
  var distance:=closest.distance_to(c[0])
  if distance<c[1] or (distance<radius and closest!=a):return false
 return true

func chart_path(i):
 if i==moored:return []
 var origin=point if moored<0 else BERTH[moored]+OFFING
 var legs=route.duplicate() if cruise and target==i else path_between(origin,i)
 if legs.is_empty():return []
 if moored>=0:legs.push_front(origin)
 legs.push_front(point)
 if i<3:legs.append(BERTH[i])
 return legs

func plan():
 return path_between(point,target)

func path_between(origin:Vector2,destination:int):
 if origin!=chart_origin or destination!=chart_target:
  chart_origin=origin
  chart_target=destination
  chart_legs=search(origin,destination)
 # The navigator consumes waypoints. Never pop the cached map preview.
 return chart_legs.duplicate()

func search(origin:Vector2,destination:int):
 var goal=waypoint(destination)
 if destination<3:goal+=Vector2(0,5.34)
 if clear_path(origin,goal,CLEARANCE):return [goal]
 # Generate stationary detours only once. A* examines short plausible legs
 # first, avoiding the full visibility graph on each map redraw.
 if detours.is_empty():
  for c in obstacles:
   var rad=c[1]+CLEARANCE+maxf(2.4,c[1]*.134)
   for j in 10:
    var p=c[0]+Vector2.from_angle(j*TAU/10.)*rad
    if valid(p,CLEARANCE):detours.append(p)
 var nodes=PackedVector2Array([origin,goal])
 nodes.append_array(detours)
 var paths=PackedInt32Array()
 var score=PackedFloat64Array()
 var costs=PackedFloat64Array()
 var closed=PackedByteArray()
 for array in [paths,score,costs,closed]:array.resize(nodes.size())
 score.fill(INF)
 costs.fill(INF)
 costs[0]=0.
 score[0]=0.
 for j in nodes.size():
  var k=-1
  var best=INF
  for i in nodes.size():
   if not closed[i] and score[i]<best:
    k=i
    best=score[i]
  if k==-1:break
  if k==1:
   var path=[]
   while k!=0:
    path.push_front(nodes[k])
    k=paths[k]
   return path
  closed[k]=1
  for i in nodes.size():
   if closed[i]:continue
   var weight=costs[k]+nodes[i].distance_to(nodes[k])
   if weight>=costs[i]:continue
   var estimate=weight+nodes[i].distance_to(goal)
   if estimate>=score[1] or not clear_path(nodes[k],nodes[i],CLEARANCE):continue
   costs[i]=weight
   score[i]=estimate
   paths[i]=k
 return []

# Both helm and ocean forces sweep the same hull envelope. Resolve an initial
# overlap (legacy placements), then spend the remaining motion along the
# tangent. Sweep again before sliding, so a second rock cannot be crossed.
func displace(delta:Vector2)->Vector2:
 if moored>=0 or not delta.is_finite():return Vector2.ZERO
 var start:Vector2=point
 if point!=last_point:residual=Vector2.ZERO
 var motion:Vector2=delta+residual
 residual=Vector2.ZERO
 for iteration in 4:
  var nearby:Array=cells.get(cell(point),EMPTY_CELL) if motion.length()<=CELL_SIZE else obstacles
  var first:=1.
  var normal:=Vector2.ZERO
  var push:=0.
  var length2:=motion.length_squared()
  for c in nearby:
   var offset:Vector2=point-c[0]
   var radius:float=c[1]+SKIN
   var gap:=offset.length_squared()-radius*radius
   if gap<0.:
    # Resolve an overlap or a start in the 1 mm contact skin.
    normal=offset.normalized() if offset!=Vector2.ZERO else Vector2.DOWN
    push=radius-offset.length()
    first=0.
    break
   var inward:=-motion.dot(offset)
   if inward<=0. or gap>2.*inward*first:continue
   var disc:=inward*inward-gap*length2
   if disc<=0.:continue
   # First positive root, using a form stable even very near contact.
   var hit:=gap/(inward+sqrt(disc))
   if hit<=first:
    first=hit
    normal=(offset+motion*hit).normalized()
  if normal==Vector2.ZERO:
   var previous:Vector2=point
   point+=motion
   residual=motion-(point-previous)
   break
  boundary=true
  point+=motion*first+normal*(push+SKIN)
  motion*=1.-first
  motion-=normal*minf(.0,motion.dot(normal))
 last_point=point
 find_nearby()
 return point-start

func autopilot():
 if not steering:return false
 replan_delay=.0
 route=plan()
 cruise=not route.is_empty()
 approach=false
 return cruise

func tick(dt,gas=0.,rudder=0.,fast=false):
 boundary=false
 cooldown=maxf(0.,cooldown-dt)
 replan_delay=maxf(.0,replan_delay-dt)
 if not steering or dt<=0.:return
 if gas!=0. or rudder!=0.:cancel_cruise()
 var desired=(BOOST_SPEED if fast else NORMAL_SPEED)*gas if gas>=0 else 3.26*gas
 var helm=1.12*rudder
 if tern:
  desired=(TERN_BOOST if fast else 15.86)*gas if gas>=0 else 3.65*gas
  helm*=.81
 if cruise:
  var finish=route.size()==1
  var v=route[0]-point
  var d=v.length()
  if finish and (d<.93 or (target<3 and dist(target)<7.46 and point.y>BERTH[target].y+1.53)):
   approach=true
   speed=0.
   turn=0.
   return
  if not finish and d<1.38:
   route.pop_front()
   v=route[0]-point
   d=v.length()
  var error=angle_difference(course,angle(v))
  helm=clampf(2.87*error,-1.47,1.47)
  desired=minf(17.,maxf(1.37,d*1.35)) * (1.-smoothstep(.19,1.08,abs(error)))
  desired=minf(desired,sqrt(22.*d))
 turn=move_toward(turn,helm,dt*4.85)
 if cruise and abs(helm)<.11:turn=helm
 course=wrapf(course+dt*turn,-PI,PI)
 speed=move_toward(speed,desired,dt*(13.5 if abs(speed)>abs(desired) or desired*speed<0 else 6.2))
 if abs(speed)>.0001:
  var motion=forward()*dt*speed
  var moved=displace(motion)
  if boundary:
   if not cruise:
    speed*=minf(1.,moved.length()/motion.length())
   elif replan_delay<=0.:
    speed=0.
    route=plan()
    replan_delay=.6
    if route.is_empty():cancel_cruise()
 else:find_nearby()

# Board shop coordinates. North is inland here, matching the floor plan in shaper.py.
const STUDIO=Vector2(10.585,26.975)
const STUDIO_ANGLE=-.164
const STUDIO_FLOOR=.872
func studio_local(p:Vector2):
 return (Vector2(p.x,-p.y)-STUDIO).rotated(-STUDIO_ANGLE)
func studio_access(q:Vector2):
 if q.y< -1.992:return q.x>.371 and q.x<1.713
 if q.x< -2.302 or q.x>2.292 or q.y>1.349:return false
 if q.x>1.857 and q.y> -1.486:return false
 if q.x> -2.576 and q.x<.676 and q.y>-.546 and q.y<.625:return false
 if q.x< -1.576 and q.y>.66:return false
 if q.x< -1.813 and q.y< -1.27:return false
 if q.distance_squared_to(Vector2(-1.882,-.746))<.192:return false
 if q.x>1.847 and q.y< -1.642:return false
 return true
func studio_height(p:Vector2):
 var q=studio_local(p)
 if q.y< -4.084 or q.y>2.351 or absf(q.x)>2.734:return -9.
 if q.y>=-3.281:return STUDIO_FLOOR
 if q.x<.036 or q.x>1.979:return -9.
 var ramp=clampf((q.y+4.084)/.803,0.,1.)
 return lerpf(sand_at(p),STUDIO_FLOOR,ramp)
func walkable(p:Vector2,home=true):
 var x=p.x
 var y=-p.y
 if y<=2.154:
  if absf(x)>1.636 or y< -2.154:return false
  for rect in [Rect2(-1.95,-1.78,1.35,1.28),Rect2(-.927,-1.53,.61,.654),Rect2(.82,-2.24,1.13,1.23),Rect2(-1.887,1.566,.855,.699),Rect2(.01,1.59,2.,.98),Rect2(-1.104,.537,1.052,1.048)]:
   if rect.has_point(p):return false
  return true
 if moored<0 or not home:return false
 if y<3.86:return absf(x)<.491
 if moored==0 and y>22.147 and x>7.523 and x<13.97:
  var q=studio_local(p)
  if q.y> -4.042 and absf(q.x)<2.902:return studio_access(q)
  if q.y> -4.52 and q.y<= -4.042 and q.x>.276 and q.x<1.821:return true
 if y>[27.18,10.42,9.117][moored] or absf(x)>(20.13 if moored==0 and y>15.22 else [6.713,3.291,2.73][moored]):return false
 if y<4.19 and absf(absf(x)-1.21)<.34:return false
 match moored:
  0:
   if y<7.239:
    if absf(x)>1.361:return false
    if y<4.589 and absf(x)>.648:return false
   if y>16.211 or absf(x)>6.713:
    if x>=-.797 and x<=2.402 and y<=24.:return true
    if x>=4.76 and x<=6.09 and y<=18.34:return true
    if x<-.797 or (x<4.64 and y<23.99) or (x<6.713 and y<18.27):return false
    if y>26.339 or (x>6.238 and y>22.911):return false
    if y>25.841 and absf(x-4.1)<.792:return false
    if y>22.405 and 6.7<x and x<9.06:return false
    if absf(x-2.67)<.273 and y<24.26:return false
    if absf(x-7.23)<.203 and absf(y-18.733)<.25:return false
    if absf(x-8.223)<.823 and absf(y-18.96)<.663:return false
    if absf(x-14.56)<.671 and absf(y-21.64)<.728:return false
    if absf(x-17.)<1.014 and absf(y-21.4)<.518:return false
    var c=(Vector2(x,y)-Vector2(11.431,20.781)).rotated(1.719)
    if c.x>-.61 and c.x<.712 and absf(c.y)<2.75:return false
    if c.x>=.712 and c.x<1.74 and absf(c.y)<1.972:return false
    if x>19.12 and y>21.548:return false
    return sand_at(p)>-.179
   if y>=10.281 and x<-.203:return false
   if y>=10.276 and y<15.211 and x>1.814:return false
   if x>1.814 and x<4.481 and y>=15.211 and y<15.526:return false
   if x>5.04 and y>=15.211 and y<15.557:return false
   if y>7.262 and x< -4.18:return false
   if y>8.064 and y<8.994 and absf(x-4.608)<1.132:return false
   if p.distance_to(Vector2(2.47,-7.357))<.612:return false
   if p.distance_to(Vector2(3.393,-9.391))<.544:return false
   if y>8.467 and x>5.944:return false
   if y>9.104 and y<10.212 and (absf(x+.535)<.432 or absf(x+3.696)<.398):return false
   if y>9.651 and absf(x+.65)<.522:return false
  1:
   if p.distance_to(Vector2(.366,-8.723))<2.227:return false
   if absf(x-.366)<.86 and y>6.04:return false
   if y>6.137 and y<7.31 and x< -1.019:return false
   if x< -2.17 and y>7.023 and y<8.37:return false
   if x>1.92 and y>4.39 and y<6.774:return false
   if p.distance_to(Vector2(-1.445,-5.721))<.555:return false
  2:
   if family and absf(x-1.304)<.794 and absf(y-8.416)<.473:return false
   if absf(x-.16)<.534 and absf(y-7.31)<.711:return false
   if absf(x+.52)<.387 and absf(y-7.31)<.399:return false
   if absf(x+2.123)<.54 and absf(y-5.256)<.827:return false
   if absf(x)>2.012 and y>7.931:return false
 return true

# The top surface comes from the same GLB triangles the player sees. Index one-metre cells once.
func index_sand(mesh):
 beach_cells.clear()
 for i in mesh.get_surface_count():
  if mesh.surface_get_material(i).resource_name!="ReefSand":continue
  var arr=mesh.surface_get_arrays(i)
  var pts=arr[Mesh.ARRAY_VERTEX]
  var indices=arr[Mesh.ARRAY_INDEX]
  for j in range(0,indices.size(),3):
   var a=pts[indices[j]]
   var b=pts[indices[j+1]]
   var c=pts[indices[j+2]]
   var lo=a.min(b).min(c).floor()
   var hi=a.max(b).max(c).floor()
   if hi.x< -1. or lo.x>21. or lo.z> -14. or hi.z< -28.:continue
   var normal=(b-a).cross(c-a)
   if absf(normal.y)<.000001:continue
   var face=[Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z),normal/normal.y,a.dot(normal)/normal.y]
   for ix in range(int(lo.x),int(hi.x)+1):
    for iz in range(int(lo.z),int(hi.z)+1):
     var cell=Vector2i(ix,iz)
     if not beach_cells.has(cell):beach_cells[cell]=[]
     beach_cells[cell].append(face)
 shore_indexed=not beach_cells.is_empty()
func sand_at(p):
 if not shore_indexed:return .29
 var list=beach_cells.get(Vector2i(p.floor()),[])
 for f in list:
  var ab=(f[1]-f[0]).cross(p-f[0])
  var bc=(f[2]-f[1]).cross(p-f[1])
  var ca=(f[0]-f[2]).cross(p-f[2])
  if minf(ab,minf(bc,ca))>=-.00001 or maxf(ab,maxf(bc,ca))<=.00001:
   return f[4]-f[3].x*p.x-f[3].z*p.y
 return -1.9
func dock_height(p:Vector2):
 if moored!=0:return .0
 var y=-p.y
 if y<16.25 and p.x<6.714:return 0.
 if y>22.147 and p.x>7.523 and p.x<13.97:
  var cottage=studio_height(p)
  if cottage>-1.:return cottage
 if p.x<2.491 and y<24.:
  return maxf(0.,.037*(y-16.4))
 if p.x>4.531 and p.x<6.342 and y<18.24:
  return maxf(.0,.011+.1473*(y-16.399))
 return maxf(-.19,sand_at(p))


func on_sand(p:Vector2):
 if moored!=0 or p.y> -15.23:return false
 if p.x<2.491 and p.y>=-24.:return false
 if p.y< -22.147 and p.x>7.523 and p.x<13.97 and studio_height(p)>-.8:return false
 if p.x>4.531 and p.x<6.342 and p.y>=-18.24:return false
 return -p.y>16.21 or p.x>6.713
func shore_map():
 # Normalized world height from the collision surface for wave wash.
 var size=Vector2i(168,106)
 var img=Image.create(size.x,size.y,false,Image.FORMAT_R8)
 for x in size.x:
  for z in size.y:
   var p=Vector2(-1.,-27.)+Vector2(x+.5,z+.5)/Vector2(size)*Vector2(22.,13.)
   var h=clampf((sand_at(p)+1.)*.5,.0,1.)
   img.set_pixel(x,z,Color(h,h,h))
 return ImageTexture.create_from_image(img)

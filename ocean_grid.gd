extends RefCounted
# The centre resolves near wavelets. Farther out, partition the same ring
# triangles into sectors so Godot can reject water behind the camera.
const NEAR_STEP=.103
const SEGMENTS=384
const HORIZON=6200.
const SECTORS=16
const CORE_RADIUS=13.
const STRIP=8

# Omitting parts returns a single reference disk, used by ocean_grid_test.
static func build(parts=null)->ArrayMesh:
 assert(SEGMENTS%SECTORS==0)
 var vertices:=PackedVector3Array([Vector3.ZERO])
 var ids:=PackedInt32Array()
 # Group the inner fan into angular strips inside its one draw call.
 var strips:Array[PackedInt32Array]=[]
 if parts!=null:
  for i in SEGMENTS/STRIP:strips.append(PackedInt32Array())
 var previous:=0
 var count:=1
 var radius:=0.
 var ring:=0
 var radii:=PackedFloat64Array()
 while radius<HORIZON:
  ring+=1
  var step:=NEAR_STEP*exp(.033*maxi(0,ring-62)+.051*maxi(0,ring-216))
  radius=minf(HORIZON,radius+step)
  if not radii.is_empty():
   radii.append(radius)
   continue
  var next:=6 if ring==1 else mini(SEGMENTS,count*2 if (ring & (ring-1))==0 else count)
  var start:=vertices.size()
  for j in next:
   vertices.append(point(radius,j,next))
   var batch:=ids if strips.is_empty() else strips[j*strips.size()/next]
   var outer:=start+j
   var end:=start+(j+1)%next
   if ring==1:
    batch.append_array(PackedInt32Array([0,outer,end]))
    continue
   var k:=j*count/next
   var inner:=previous+k
   var other:=previous+(k+1)%count
   if next==count or j%2==0:
    batch.append_array(PackedInt32Array([inner,outer,end,inner,end,other]))
   else:
    batch.append_array(PackedInt32Array([other,outer,end]))
  previous=start
  count=next
  if parts!=null and count==SEGMENTS and radius>=CORE_RADIUS:radii.append(radius)
 if parts!=null:
  for strip in strips:ids.append_array(strip)
  for i in SECTORS:parts.append(sector(radii,i))
 return mesh(vertices,ids)

static func point(radius:float,j:int,n:int)->Vector3:
 var angle:=TAU*j/n
 return Vector3(radius*cos(angle),0.,radius*sin(angle))

static func sector(radii:PackedFloat64Array,index:int)->ArrayMesh:
 var width:=SEGMENTS/SECTORS
 var points:=PackedVector3Array()
 var ids:=PackedInt32Array()
 for r in radii.size():
  for j in width+1:
   # The last sector wraps to exactly the same sample as the first.
   points.append(point(radii[r],(index*width+j)%SEGMENTS,SEGMENTS))
 # Visit short angular strips to keep both edges of adjacent rings in
 # the post-transform vertex cache. Triangle winding and diagonals stay fixed.
 for start in range(0,width,STRIP):
  var stop:=mini(start+STRIP,width)
  for r in range(1,radii.size()):
   var base:=r*(width+1)
   for j in range(start,stop):
    var outer:=base+j
    var inner:=outer-width-1
    ids.append_array(PackedInt32Array([inner,outer,outer+1,inner,outer+1,inner+1]))
 return mesh(points,ids)

static func mesh(vertices:PackedVector3Array,ids:PackedInt32Array)->ArrayMesh:
 var surface:=[]
 surface.resize(Mesh.ARRAY_MAX)
 surface[Mesh.ARRAY_VERTEX]=vertices
 surface[Mesh.ARRAY_INDEX]=ids
 var result:=ArrayMesh.new()
 result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
 return result

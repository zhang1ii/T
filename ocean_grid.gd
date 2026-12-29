extends RefCounted
# Camera-local polar grid. Double the number of segments only while
# the inner rings can still resolve centimetric wavelets. Shared ring
# vertices keep every radial LOD watertight, including the last 6 km.
const NEAR_STEP=.103
const SEGMENTS=384
const HORIZON=6200.

static func build()->ArrayMesh:
 var vertices:=PackedVector3Array([Vector3.ZERO])
 var ids:=PackedInt32Array()
 var previous:=0
 var count:=1
 var radius:=0.
 var ring:=0
 while radius<HORIZON:
  ring+=1
  var step:=NEAR_STEP*exp(.033*maxi(0,ring-62)+.051*maxi(0,ring-216))
  radius=minf(HORIZON,radius+step)
  var next:=6 if ring==1 else mini(SEGMENTS,count*2 if (ring & (ring-1))==0 else count)
  var start:=vertices.size()
  for j in next:
   var angle:=TAU*j/next
   vertices.append(Vector3(radius*cos(angle),0.,radius*sin(angle)))
   var outer:=start+j
   var end:=start+(j+1)%next
   if ring==1:
    ids.append_array(PackedInt32Array([0,outer,end]))
    continue
   var k:=j*count/next
   var inner:=previous+k
   var other:=previous+(k+1)%count
   if next==count or j%2==0:
    ids.append_array(PackedInt32Array([inner,outer,end,inner,end,other]))
   else:
    ids.append_array(PackedInt32Array([other,outer,end]))
  previous=start
  count=next
 var surface:=[]
 surface.resize(Mesh.ARRAY_MAX)
 surface[Mesh.ARRAY_VERTEX]=vertices
 surface[Mesh.ARRAY_INDEX]=ids
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
 return mesh

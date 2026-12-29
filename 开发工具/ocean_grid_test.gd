extends SceneTree
# godot --headless --script 开发工具/ocean_grid_test.gd -- sandbox
const Grid=preload("res://ocean_grid.gd")
const Break=preload("res://surf_break.gd")
var checks:=0
var errors:=[]

func _initialize():
 if not OS.get_cmdline_user_args().has("sandbox"):
  quit(2)
  return
 call_deferred("run")

func check(ok:bool,label:String):
 checks+=1
 if not ok:errors.append(label)

# Match every rendered triangle against the single disk. A vertex on a
# boundary must match bit-for-bit and may appear in several sector buffers.
func grid(root_mesh:MeshInstance3D)->bool:
 var reference:=Grid.build().surface_get_arrays(0)
 var points:PackedVector3Array=reference[Mesh.ARRAY_VERTEX]
 var indices:PackedInt32Array=reference[Mesh.ARRAY_INDEX]
 var lookup:={}
 var remaining:={}
 for j in points.size():lookup[points[j]]=j
 for j in range(0,indices.size(),3):
  remaining[Vector3i(indices[j],indices[j+1],indices[j+2])]=true
 check(lookup.size()==points.size() and remaining.size()*3==indices.size(),"unique disk vertices and triangles")
 var source_count:=0
 var unmatched:=0
 var shifted:=0
 var bounds_ok:=true
 var material_ok:=true
 for part:MeshInstance3D in [root_mesh]+root_mesh.get_children():
  var arrays:=part.mesh.surface_get_arrays(0)
  var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
  var triangles:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
  var local:=PackedInt32Array()
  for p in vertices:
   var id:int=lookup.get(p,-1)
   if id<0:shifted+=1
   local.append(id)
  source_count+=vertices.size()
  for j in range(0,triangles.size(),3):
   var face:=Vector3i(local[triangles[j]],local[triangles[j+1]],local[triangles[j+2]])
   if not remaining.erase(face):unmatched+=1
  var box:=part.custom_aabb
  var mesh_box:=part.mesh.get_aabb()
  bounds_ok=bounds_ok and box.position.y<=-6. and box.end.y>=6. and box.grow(.001).encloses(mesh_box)
  material_ok=material_ok and part.material_override==root_mesh.material_override and part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  if part!=root_mesh and part.transform!=Transform3D.IDENTITY:bounds_ok=false
 print("Sectors ",root_mesh.get_child_count(),", ",source_count," vertices including seams, ",shifted," shifted, ",unmatched," unmatched, ",remaining.size()," missing faces")
 check(shifted==0 and unmatched==0 and remaining.is_empty(),"identical positions and oriented triangles")
 check(source_count<points.size()*1.06 and root_mesh.get_child_count()==Grid.SECTORS,"bounded sector seams")
 check(material_ok and bounds_ok,"shared material, transforms and displacement bounds")
 var reversed:=0
 var edges:={}
 for j in range(0,indices.size(),3):
  var a:=points[indices[j]]
  var b:=points[indices[j+1]]
  var c:=points[indices[j+2]]
  if (b-a).cross(c-a).y>=0.:reversed+=1
  for k in 3:
   var start:=indices[j+k]
   var end:=indices[j+(k+1)%3]
   var key:=Vector2i(mini(start,end),maxi(start,end))
   edges[key]=edges.get(key,0)+1
 var boundary:=0
 var gaps:=0
 for edge:Vector2i in edges:
  if edges[edge]==2:continue
  if edges[edge]!=1 or points[edge.x].length()<Grid.HORIZON-.01 or points[edge.y].length()<Grid.HORIZON-.01:gaps+=1
  boundary+=1
 print("Pacific ",points.size()," vertices, ",indices.size()/3," triangles, ",boundary," horizon edges, ",gaps," gaps")
 check(reversed==0 and gaps==0 and boundary==Grid.SEGMENTS,"winding and manifold")
 check(points.size()-edges.size()+indices.size()/3==1,"single disk")
 check(points.size()<385*385,"vertex budget")
 return true

func pool(g)->bool:
 var sea=g.surf.sea
 var slots=sea.sheets.duplicate()
 var profile=sea.profile
 for j in 512:
  var spot:=Break.new(j%2)
  spot.origin=Vector2(12288.+1700.*(j%32),-4096.-1700.*floorf(j/32.))
  g.ocean.add_spot(spot)
 var objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))
 var misses:=0
 for j in 512:
  var spot:Break=g.ocean.spots[2+j]
  var i:=spot.index
  var start:=spot.at(120.,-12.)
  g.clock+=3.
  sea.update(start)
  if sea.assigned[i]!=spot or not slots[i].visible or not sea.mist[i].visible or slots[i].mesh!=sea.lod[i][0]:misses+=1
  var mid:=spot.at(spot.length*.5,0.)
  if slots[i].position.distance_to(g.nav.world(mid))>.01:misses+=1
  sea.update(spot.at(120.,-148.))
  if slots[i].mesh!=sea.lod[i][1]:misses+=1
  sea.update(spot.at(120.,-310.))
  if slots[i].mesh!=sea.lod[i][2] or sea.mist[i].visible:misses+=1
  sea.update(spot.at(120.,-725.))
  if slots[i].visible:misses+=1
 var kept:=int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects
 print("512 passages, ",misses," bad LOD transitions, ",kept," additional objects including lazy crest caches")
 check(misses==0 and sea.profile==profile and sea.sheets==slots,"reuse sheets, spray and profile")
 var warm:=int(Performance.get_monitor(Performance.OBJECT_COUNT))
 for j in 512:
  var spot:Break=g.ocean.spots[2+j]
  g.clock+=5.
  sea.update(spot.at(120.,-12.))
  sea.update(spot.at(120.,-725.))
 var extra:=int(Performance.get_monitor(Performance.OBJECT_COUNT))-warm
 print("Second pass object delta ",extra)
 check(extra<32,"no growing set of resources per pass")
 return true

func run():
 var g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 check(g.diary.read_only,"isolated player")
 check(grid(g.ocean_mesh),"grid completed")
 check(pool(g),"pool completed")
 print("OCEAN GRID ",checks," checks, ",errors.size()," issues ",errors)
 await g.leave_scene(1 if errors else 0)

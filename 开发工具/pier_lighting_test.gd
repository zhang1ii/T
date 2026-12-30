extends SceneTree
# godot --headless --script 开发工具/pier_lighting_test.gd -- sandbox
const MIRROR=1<<8
const HEAD=1<<7
const ALL=0xffffffff
const EDITOR_LAYERS=(1<<20)-1
var g
var lamps=[]
var boxes={}
var reflected={}
var cases=0
var removed=0
var missed=0
var checks=0
var failed=0

func _initialize():
 if DisplayServer.get_name()!="headless" or not OS.get_cmdline_user_args().has("sandbox"):
  quit(2)
  return
 call_deferred("run")

func check(ok:bool,message:String):
 checks+=1
 if ok:return
 if failed<8:print("ISSUE ",message)
 failed+=1

# Independently bound the vertex offsets, including flags, fabric and leaves.
func padding(mesh:MeshInstance3D)->float:
 var reach:=.01
 var source:=mesh.mesh
 for i in source.get_surface_count():
  var m=mesh.get_active_material(i)
  if not m is ShaderMaterial or not m.shader:continue
  match m.shader.resource_path:
   "res://shore.gdshader":reach=maxf(.162,reach)
   "res://ornament.gdshader":
    if m.get_shader_parameter("leaves"):
     reach=maxf(reach,.126*pow(maxf(source.get_aabb().end.y-.331,0.),2.))
   "res://veranda.gdshader","res://veranda_decor.gdshader":
    if m.get_shader_parameter("kind")==5:
     for v:Vector2 in source.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV]:
      reach=maxf(reach,.073*absf(v.y))
   "res://salt.gdshader","res://salt_canvas.gdshader":
    if m.get_shader_parameter("surface")==4:
     for v:Vector2 in source.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV]:
      reach=maxf(reach,.172*absf(v.x))
   "res://tern.gdshader","res://tern_canvas.gdshader","res://tern_timber.gdshader","res://tern_timber_pair.gdshader","res://tern_hardware.gdshader":
    if m.get_shader_parameter("finish")==12:reach=maxf(reach,.116)
    if m.get_shader_parameter("sheer"):
     reach=maxf(reach,.052*pow(maxf(source.get_aabb().end.z-1.38,0.),2.))
 return reach

func collect(root_node:Node,mirror:bool):
 for m:MeshInstance3D in root_node.find_children("*","MeshInstance3D",true,false):
  if not m.mesh:continue
  boxes[m]=[m.mesh.get_aabb().grow(padding(m))]
  # The real reflection pass runs after lamp setup and is disabled headless.
  if mirror:
   m.set_layer_mask_value(9,true)
   reflected[m]=true

func verify():
 cases+=1
 # Animated surfaces and warm emissive details still follow the live scene.
 for key in ["Canvas","Signal"]:
  if not g.mats.has(key):continue
  var sail:ShaderMaterial=g.mats[key]
  check(sail.shader==preload("res://salt_canvas.gdshader"),"cloth "+key)
  check(is_equal_approx(sail.get_shader_parameter("clock"),g.clock),"cloth time "+key)
 var flag:ShaderMaterial=g.site.tern.pennant
 check(flag.shader==preload("res://tern_canvas.gdshader"),"pennant")
 check(is_equal_approx(flag.get_shader_parameter("clock"),g.clock),"pennant time")
 for mat in g.site.island.green:
  check(is_equal_approx(mat.get_shader_parameter("time"),g.clock),"foliage or fabric time")
 for mat in g.site.island.glazing:
  check(mat.get_shader_parameter("dusk")==float(g.evening),"lit glazing")
 for fixture in g.site.lamp_points:
  check(fixture.visible==g.evening,"fixture visibility")
 for key in ["Bulb","Led","Beacon"]:
  var power:float=g.site.mats[key].get_shader_parameter("emit_power")
  check((power>1.)==g.evening,"emissive material "+key)
 for m in boxes:
  var mask:int=m.layers
  check(bool(mask&MIRROR)==reflected.has(m),"mirror "+str(m.name))
  check(bool(mask&3&g.camera.cull_mask),"camera "+str(m.name))
  if mask&1:continue
  for light:OmniLight3D in lamps:
   if mask&light.light_cull_mask:continue
   removed+=1
   # Check every rejected pair at this pose. A point outside an AABB
   # has a positive gap along at least one of its three axes.
   var center:=light.global_position
   for local:AABB in boxes[m]:
    var box:AABB=m.global_transform*local
    var gap:Vector3=(center-box.get_center()).abs()-box.size*.5
    if gap.max(Vector3.ZERO).length()<=light.omni_range:
     if missed<4:print("ISSUE overlap ",m.get_path()," ",light.get_path()," pose ",cases)
     missed+=1
 check(g.body.head.layers==HEAD and not (g.camera.cull_mask&HEAD),"first person")
 for light:OmniLight3D in lamps:
  var mask:=light.light_cull_mask
  check(bool(mask&HEAD) and bool(mask&1),"player or moving object lost light")
  if mask!=ALL:check(not (mask&MIRROR),"reflection bit bypassed filter")

func run():
 seed(91277)
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 check(g.diary.read_only,"sandbox")
 var dock=g.site.piers[0]
 var island=g.site.island
 var raft=g.raft
 var vessel=g.site.tern.hull
 lamps=g.find_children("*","OmniLight3D",true,false)
 collect(dock,true)
 collect(raft,false)
 collect(vessel,true)
 for batch in island.get_children():
  if not batch is MultiMeshInstance3D:continue
  var instances=[]
  # Peak wind on a frond is (1 + .49 + .32) * .154 < .28 metres.
  var local:AABB=batch.multimesh.mesh.get_aabb().grow(.28)
  for record in island.sectors[String(batch.name)]:
   instances.append(record[0]*local)
  boxes[batch]=instances
  reflected[batch]=true
  batch.set_layer_mask_value(9,true)
 for part in [raft,vessel,g.site.vent,g.site.bell,g.site.people,g.body]:
  var pieces=part.find_children("*","MeshInstance3D",true,false)
  if part is MeshInstance3D:pieces.append(part)
  for piece in pieces:
   if piece!=g.body.head:check(bool(piece.layers&1),"moving part "+str(piece.name))
 g.nav.tern=false
 g.nav.moor(0)
 g.voyage.reset_position()
 for sky in [g.weather.Mode.CLEAR,g.weather.Mode.STORM]:
  g.weather.select(sky,true)
  for dusk in [true,false]:
   g.set_sun(dusk)
   for i in 10:
    for j in 11:g._process(1./60.)
    await process_frame
    verify()
 var tags:={}
 for m in boxes:check((m.layers&~EDITOR_LAYERS)==0,"receiver outside layer range")
 for light:OmniLight3D in lamps:
  if not dock.is_ancestor_of(light):
   check(light.light_cull_mask==ALL,"mobile or remote light changed")
   continue
  var mask:=light.light_cull_mask
  check((mask&~EDITOR_LAYERS)==0 and (mask&2)==0,"invalid fixed light mask")
  tags[mask]=true
 check(tags.size()>1 and tags.size()<dock.find_children("*","OmniLight3D",true,false).size(),"shared light slots not exercised")
 check(g.light.light_cull_mask==ALL and g.site.tern.spot.light_cull_mask==ALL,"sun or searchlight changed")
 check(removed>0,"no culling")
 check(missed==0,"discarded affected pairs")
 print("PIER LIGHTING ",boxes.size()," objects, ",lamps.size()," lamps, ",cases," poses, ",removed," skipped pairs, ",missed," overlaps, ",checks," checks, ",failed," failures")
 await g.leave_scene(0 if failed==0 else 1)

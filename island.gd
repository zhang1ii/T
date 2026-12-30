extends Node3D
# Grounded dressing. Mesh origins and Blender placement data are in metres.
const LIB=preload("res://assets/island/library.glb")
const PLAN=preload("res://assets/island/planting.gd")
const FOLIAGE=preload("res://foliage.gdshader")
const BLADE=preload("res://foliage_blade.gdshader")
const TRAY=preload("res://foliage_tray.gdshader")
const ROCK=preload("res://foliage_rock.gdshader")
const SOLID=preload("res://foliage_solid.gdshader")
const TERRAIN=preload("res://island_surface.gdshader")
const NAME=["Arum","Calathea","Fern","Shrub","Bloom","TreeLeaf"]
var cache={}
var green=[]
var catalog={}
var g
var sectors={}
var records=0
func texture_of(slot,channel):
 return g.tex("island/"+slot+"_"+channel+".jpg")
func pbr(mat,slot,tag=""):
 for k in ["color","normal","arm"]:
  mat.set_shader_parameter(tag+k+"_tex",texture_of(slot,k))
func library_material(key):
 if cache.has(key):return cache[key]
 var m=ShaderMaterial.new()
 var blade=key in ["Frond","LeafGold","SandGrass"]
 var living=key in NAME or blade
 var alpha=key in NAME or key=="Tray"
 var mode=0
 if key in ["Scarp","Crag"]:mode=3
 elif key=="Stone":mode=4
 elif key in ["Frond","LeafGold"]:mode=5
 elif key=="SandGrass":mode=6
 # Opaque fronds, masked leaves and static surfaces need different depth paths.
 if blade:m.shader=BLADE
 elif key=="Tray":m.shader=TRAY
 elif alpha:m.shader=FOLIAGE
 elif mode in [3,4]:m.shader=ROCK
 else:m.shader=SOLID
 if not blade:
  m.set_shader_parameter("diffuse_map",texture_of(key,"color"))
  m.set_shader_parameter("relief_map",texture_of(key,"normal"))
  m.set_shader_parameter("arm_map",texture_of(key,"arm"))
 if alpha:m.set_shader_parameter("cutout",texture_of(key,"cut"))
 if mode!=0:
  m.set_shader_parameter("kind",mode)
  m.set_shader_parameter("cells",g.tex("surf.png"))
 var dyes={"Frond":"759649","LeafGold":"ad7b39","SandGrass":"a9b15a","Tray":"b54c2c","Stone":"b6bfc1","Crag":"fff1d2","TreeLeaf":"efedca"}
 if key in dyes:m.set_shader_parameter("tint",Color(dyes[key]))
 if key in ["TreeLeaf","Shrub","Fern"]:m.set_shader_parameter("cutoff",.366)
 if living:
  m.set_shader_parameter("flex",.154 if mode==5 else (.056 if mode==6 else .017))
  green.append(m)
 cache[key]=m
 return m
func ground_material(key):
 if cache.has(key):return cache[key]
 var m=ShaderMaterial.new()
 m.shader=TERRAIN
 m.set_shader_parameter("cells",g.tex("surf.png"))
 var mode=["ReefSand","Peak","PalmWood","Thatch","GalleyRoof","PaintedTimber"].find(key)
 m.set_shader_parameter("kind",mode)
 match mode:
  0:
   pbr(m,"strand")
   pbr(m,"tideline","wet_")
   pbr(m,"yard","mix_")
  1:
   pbr(m,"basalt")
   pbr(m,"canopy","mix_")
  2:pbr(m,"husk")
  3:pbr(m,"reed")
  4:pbr(m,"iron")
  5:pbr(m,"paint")
 cache[key]=m
 return m
func accept(mesh):
 for i in mesh.get_surface_count():
  var src=mesh.surface_get_material(i)
  if src.resource_name not in ["Coco","DryHusk"]:mesh.surface_set_material(i,library_material(src.resource_name))
func ground_cover(key):
 return key.begins_with("Tuft") or key.begins_with("Bloom") or key.begins_with("Arum") or key.begins_with("Fern") or key.begins_with("Calathea")
func build(port):
 g=port.g
 var pack=LIB.instantiate()
 for child in pack.find_children("*","MeshInstance3D",true,false):
  catalog[child.name]=child.mesh.duplicate()
 pack.free()
 for k in ["PalmA","PalmB","PalmC","TuftA","TuftB","TuftC"]:catalog[k]=port.meshes[k].duplicate()
 for key in catalog:accept(catalog[key])
 for row in PLAN.PLACEMENTS:
  var label=row[0]
  if not catalog.has(label):
   push_error("No island mesh "+label)
   continue
  var x=row[1]
  var y=row[2]
  var t=Basis(Vector3.UP,row[4])*Basis(Vector3.FORWARD,row[10])*Basis(Vector3.RIGHT,row[9])
  t=t*Basis.from_scale(Vector3(row[5],row[7],row[6]))
  var place=Transform3D(t,Vector3(x,row[3],-y))
  var region=label
  # Cull low plants by patch instead of keeping the whole island in one batch.
  if ground_cover(label):
   region+="_"+str(floori(x/16.))+"_"+str(floori(y/16.))
  elif label.begins_with("Tree") or label.begins_with("Shrub") or label.begins_with("Palm") or label.begins_with("Stone"):
   region+="_"+str(floori((x+38.)/24.))+"_"+str(floori(y/31.))
  if not sectors.has(region):sectors[region]=[]
  sectors[region].append([place,row[8]])
 for region in sectors:
  var key=region.get_slice("_",0)
  var items=sectors[region]
  var mm=MultiMesh.new()
  mm.transform_format=MultiMesh.TRANSFORM_3D
  mm.use_colors=true
  mm.mesh=catalog[key]
  mm.instance_count=items.size()
  for i in items.size():
   var mult=items[i][1]
   mm.set_instance_transform(i,items[i][0])
   mm.set_instance_color(i,Color(mult,mult,mult))
  var batch=MultiMeshInstance3D.new()
  batch.name=region
  batch.multimesh=mm
  batch.extra_cull_margin=.57
  batch.lod_bias=.92
  if key.begins_with("Palm"):batch.lod_bias=2.1
  if ground_cover(key):
   batch.visibility_range_end=26.
   batch.visibility_range_end_margin=3.
   batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   batch.lod_bias=.65
  elif key in ["Conch","Crag"]:
   batch.visibility_range_end=49.
   batch.visibility_range_end_margin=3.0
   batch.lod_bias=.712
  if key.begins_with("Shrub") or key.begins_with("Tree"):batch.lod_bias=.45
  if key.begins_with("Stone"):batch.lod_bias=.66
  add_child(batch)
  records+=items.size()
func tick(t):
 for m in green:m.set_shader_parameter("time",t)

const BUILDING=preload("res://veranda.gdshader")
var glazing=[]
func architectural(key,src):
 var mode=-1
 if key in ["Shell","Lagoon","ShellBlue","Patrol","Cobalt","OldRed","DeepInk","SignCream","SignOchre","SignFlame","SignReef","DoorBlue","Enamel","ClayRed","Seafoam","Tobacco","Oyster","Pollen","Indigo","Pacific","ScuffedRed"]:mode=0
 elif key in ["RawPlank","Porch","Rafter","Blackwood","Rosewood","Wattle","Mahogany","Plank","Cane","WorkTop","Bleached","Hemp"]:mode=1
 elif key in ["Tin","TinDark","RustTin","LightTin","SlateTin","SandRoof"]:mode=2
 elif key in ["PortGlass","GlassT"]:mode=3
 elif key in ["HotCoral","BoardWax","Cedar","Kite","SunsetOrange","Bone","BoneInk","TorchRed","WaxWhite","Balloon","WetFloat","Trimming","OldWhite","LacquerRed","SurfBlue","Buff","Carbon","Slate","Flour","PaleSky","Sundisk","FabricOrange","Fibre","FabricBlue"]:mode=4
 elif key in ["SurfBlank","Linseed"]:mode=7
 elif key in ["Bunting","PalmFlag","Hammock","Curtain","SailStitch","Kite","DropCloth","Sewn"]:mode=5
 if mode<0:return null
 var m=ShaderMaterial.new()
 # Solid walls, timber and roofing never move or transmit light.
 match mode:
  0:m.shader=BUILDING
  1:m.shader=preload("res://veranda_timber.gdshader")
  2:m.shader=preload("res://veranda_iron.gdshader")
  _:m.shader=preload("res://veranda_decor.gdshader")
 pbr(m,"shingles" if mode==1 else ("iron" if mode==2 else "paint"))
 m.set_shader_parameter("grain",g.tex("timber_albedo.jpg"))
 m.set_shader_parameter("raw",texture_of("shingles","color"))
 m.set_shader_parameter("cells",g.tex("surf.png"))
 m.set_shader_parameter("pigment",src.albedo_color)
 m.set_shader_parameter("kind",mode)
 if mode==3:glazing.append(m)
 if mode==5:green.append(m)
 return m
func sundown(evening):
 for m in glazing:m.set_shader_parameter("dusk",float(evening))

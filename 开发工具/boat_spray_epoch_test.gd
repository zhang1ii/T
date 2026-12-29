extends "res://开发工具/boat_wake_test.gd"
# Run with --resolution 1600x900 --script 开发工具/boat_spray_epoch_test.gd -- sandbox /absolute/output
# No scene, save files, synthetic shaders, movie time overrides or CPU colour approximations.
# The regular and seven-day runs traverse the exact same path. Fixed decorative
# ripples and a flat spectrum isolate the production wake shader's timestamp math.
const Ocean=preload("res://ocean_swell.gd")
const SIZE=Vector2i(1600,900)
const P=Vector2(12288.,-12288.)
const DT=.02
const DAY7=604800.
const STRIDE=2
const NAMES=["before","at","after"]
var sea:=MeshInstance3D.new()
var ocean:=Ocean.new()
var outdir:=""
var frames:={}
var metrics:={}
var problems:Array[String]=[]
var dry:=false
var waited:=0.

func _process(dt):
 waited+=dt
 if waited>150.:
  push_error("Epoch readback timed out.")
  quit(1)
 return false

func tex(path):
 return load("res://assets/"+path)

func ensure(ok:bool,label:String):
 checks+=1
 if not ok:
  problems.append(label)
  print("FAIL ",label)

func setup_scene():
 root.add_child(wake)
 root.add_child(camera)
 root.add_child(sea)
 camera.current=true
 camera.environment=Environment.new()
 camera.environment.background_mode=Environment.BG_COLOR
 camera.environment.background_color=Color.BLACK
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 # These are difference measurements. Prevent previous on/off poses from
 # contributing to the current one through temporal accumulation.
 root.use_taa=false
 root.use_debanding=false
 sea_mat.shader=load("res://water.gdshader")
 ensure(not sea_mat.shader.get_shader_uniform_list().is_empty(),"water shader compiled")
 ensure(not Wake.SPRAY.get_shader_uniform_list().is_empty(),"spray shader compiled")
 wake.setup(self)
 motion.contacts.fill(1.)
 motion.contact=1.
 motion.impact=.42
 motion.side_hit=.29
 motion.water.wind=Vector2(3.,1.)
 nav.speed=19.
 nav.course=.0
 motion.velocity=nav.forward()*nav.speed
 motion.relative_velocity=motion.velocity
 var patch:=PlaneMesh.new()
 patch.size=Vector2(54.,96.)
 patch.subdivide_width=270
 patch.subdivide_depth=480
 sea.position=nav.world(P)
 sea.mesh=patch
 sea.material_override=sea_mat
 sea.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 sea_mat.set_shader_parameter("focus_map",tex("focusing.png"))
 sea_mat.set_shader_parameter("detail",tex("ripples.png"))
 sea_mat.set_shader_parameter("lather",tex("surf.png"))
 sea_mat.set_shader_parameter("dome",tex("morning.hdr"))
 sea_mat.set_shader_parameter("land",false)
 sea_mat.set_shader_parameter("sea_center",P)
 sea_mat.set_shader_parameter("hull_height",.414)
 sea_mat.set_shader_parameter("hull_inverse",Basis.IDENTITY)
 sea_mat.set_shader_parameter("bow",nav.forward())
 sea_mat.set_shader_parameter("clock",64.)
 ocean.bind_spectrum([sea_mat],P,64.)
 var flat:=PackedVector4Array()
 flat.resize(15)
 sea_mat.set_shader_parameter("waves",flat)

func simulate(center:float,j:int):
 clock=center+j*DT
 nav.point=P+motion.velocity*(j*DT)
 camera.position=nav.world(nav.point,3.)
 wake.tick(DT)
 sea_mat.set_shader_parameter("hull",nav.point)
 sea_mat.set_shader_parameter("wave_time",clock-Ocean.epoch_at(clock))

func shot(label:String)->Image:
 for k in 4:await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if not img or img.get_size()!=SIZE:
  problems.append("Invalid readback "+label)
  return null
 img.convert(Image.FORMAT_RGBA8)
 if not label.is_empty():
  ensure(img.save_png(outdir.path_join(label+".png"))==OK,"save "+label)
 return img

# A full pass minus an otherwise identical pass with only that signal off.
# Sample alternate rows and columns. Ignore <=2/255 rounding noise.
func measure(on:Image,off:Image)->Dictionary:
 var a:=on.get_data()
 var b:=off.get_data()
 var field:=PackedByteArray()
 field.resize(SIZE.x*SIZE.y/(STRIDE*STRIDE))
 var idx:=0
 var bright:=0
 var mass:=0
 var sx:=0
 var sy:=0
 for y in range(0,SIZE.y,STRIDE):
  for x in range(0,SIZE.x,STRIDE):
   var i:=4*(y*SIZE.x+x)
   var d:=maxi(absi(a[i]-b[i]),maxi(absi(a[i+1]-b[i+1]),absi(a[i+2]-b[i+2])))
   if d>2:
    field[idx]=d
    if d>16:bright+=1
    sx+=x*d
    sy+=y*d
    mass+=d
   idx+=1
 return {"mask":field,"bright_samples":bright,"energy":mass,"cx":float(sx)/maxi(mass,1),"cy":float(sy)/maxi(mass,1)}

func compare(a:Dictionary,b:Dictionary)->Dictionary:
 var left:PackedByteArray=a.mask
 var right:PackedByteArray=b.mask
 var error:=0
 for i in left.size():error+=absi(left[i]-right[i])
 return {"relative_l1":2.*error/maxi(1,a.energy+b.energy),
  "centroid_px":Vector2(a.cx,a.cy).distance_to(Vector2(b.cx,b.cy)),
  "energy_ratio":float(b.energy)/maxi(a.energy,1)}

func capture(kind:String,tag:String,j:int):
 var key:String=kind+"_"+tag+"_"+NAMES[j+1]
 var off:Image
 var on:Image
 if kind=="spray":
  sea.visible=false
  camera.size=8.
  camera.look_at_from_position(nav.world(P+Vector2(13.,4.),3.3),nav.world(P+Vector2(.0,1.7),.47))
  wake.spray.visible=false
  off=await shot("")
  wake.spray.visible=true
  on=await shot(key)
 else:
  # Keep the short bow V and ordinary foam identical in both passes.
  # Only the archived stern polyline is disabled for the baseline.
  wake.spray.visible=false
  sea.visible=true
  camera.size=24.
  var target:Vector3=nav.world(P+Vector2(0.,22.))
  camera.look_at_from_position(target+Vector3.UP*36.,target,Vector3.RIGHT)
  sea_mat.set_shader_parameter("wake_nodes",0)
  off=await shot("wake_no_history" if tag=="ref" and j==0 else "")
  sea_mat.set_shader_parameter("wake_nodes",wake.count)
  on=await shot(key)
 if on==null or off==null:return
 var data:=measure(on,off)
 frames[key]=data
 var desc:=data.duplicate()
 desc.erase("mask")
 desc["seconds"]=clock
 metrics[key]=desc
 print("CAPTURE ",key," ",JSON.stringify(desc))
 ensure(data.bright_samples>(100 if kind=="spray" else 1000),"nonempty "+key)

func verify(kind:String):
 for i in 3:
  var ref:String=kind+"_ref_"+NAMES[i]
  var late:String=kind+"_day7_"+NAMES[i]
  var m:=compare(frames[ref],frames[late])
  metrics[late+"_vs_ref"]=m
  print("PARITY ",late," ",JSON.stringify(m))
  ensure(m.relative_l1<.04 and m.centroid_px<1.5 and absf(m.energy_ratio-1.)<.025,"matched "+late)
  if i==0:continue
  var ref_step:=compare(frames[kind+"_ref_"+NAMES[i-1]],frames[ref])
  var late_step:=compare(frames[kind+"_day7_"+NAMES[i-1]],frames[late])
  metrics[ref+"_motion"]=ref_step
  metrics[late+"_motion"]=late_step
  print("MOTION ",late," ref ",JSON.stringify(ref_step)," day7 ",JSON.stringify(late_step))
  ensure(ref_step.relative_l1>.001 and late_step.relative_l1>.001,"fresh moving frames "+late)
  ensure(absf(late_step.relative_l1-ref_step.relative_l1)<.06 and absf(late_step.centroid_px-ref_step.centroid_px)<2.,"no anomalous motion "+late)

func run():
 var args:=OS.get_cmdline_user_args()
 dry=args.size()==3 and args[2]=="dryrun" and DisplayServer.get_name()=="headless"
 if args.size()!=(3 if dry else 2) or args[0]!="sandbox" or not args[1].is_absolute_path():
  push_error("Expected -- sandbox /absolute/output")
  done(2)
  return
 outdir=args[1]
 if not dry and (DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or root.size!=SIZE):
  push_error("Requires a 1600x900 Forward+ display")
  done(2)
  return
 if DirAccess.make_dir_recursive_absolute(outdir)!=OK:
  push_error("Cannot create output directory.")
  done(2)
  return
 setup_scene()
 if not dry:
  for k in 10:await RenderingServer.frame_post_draw
 for center in [64.,DAY7]:
  var tag:="ref" if center==64. else "day7"
  wake.clear()
  wake.rng.seed=3107
  for j in range(-140,2):
   simulate(center,j)
   if j< -1:continue
   ensure(wake.count==Wake.KNOTS and wake.pool.visible_instance_count==Wake.DROPS,"history full "+tag+" "+str(j))
   ensure(absf(wake.mist.get_shader_parameter("clock")-(clock-Ocean.epoch_at(clock)))<.00001,"spray clock "+tag+" "+str(j))
   if dry:continue
   await capture("spray",tag,j)
   await capture("wake",tag,j)
 if dry:
  print("DRY RUN ONLY, no GPU readback. ",checks," checks ",problems)
  done(1 if problems else 0)
  return
 ensure(frames.size()==12,"complete 12 frames")
 if frames.size()==12:
  verify("spray")
  verify("wake")
 var report:={"gpu":RenderingServer.get_video_adapter_name(),"driver":RenderingServer.get_current_rendering_driver_name(),
  "godot":Engine.get_version_info().string,"size":[SIZE.x,SIZE.y],"scale_3d":root.scaling_3d_scale,
  "taa":root.use_taa,"stride_px":STRIDE,"step_s":DT,"checks":checks,"failures":problems,
  "isolation":"Production shaders. Flat spectrum and fixed decorative ripple clock. No TAA. Paired off/on differences.",
  "metrics":metrics}
 var file:=FileAccess.open(outdir.path_join("spray_epoch.json"),FileAccess.WRITE)
 if file:
  file.store_string(JSON.stringify(report,"  "))
  file.close()
 else:problems.append("cannot write report")
 print("SPRAY EPOCH GPU ",checks," checks, ",problems.size()," failures ",problems)
 done(1 if problems else 0)

func done(code:int):
 if wake.spray.get_parent()==null:wake.spray.free()
 wake.free()
 camera.free()
 sea.free()
 quit(code)

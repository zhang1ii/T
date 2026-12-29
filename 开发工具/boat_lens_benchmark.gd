extends "res://开发工具/sea_benchmark.gd"
# Supplement to the real chase-camera measurements. Use the same pilot input
# and time window, but observe both boats from a single fixed world camera.
# godot --resolution 1600x900 --script 开发工具/boat_lens_benchmark.gd -- sandbox /absolute/output

func run() -> void:
 var args:=OS.get_cmdline_user_args()
 if args.size()!=2 or args[0]!="sandbox" or not args[1].is_absolute_path():
  push_error("Expected -- sandbox /absolute/output")
  quit(2)
  return
 output=args[1]
 if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or DirAccess.make_dir_recursive_absolute(output)!=OK:
  push_error("Requires a real Forward+ display and a writable directory")
  quit(2)
  return
 seed(91277)
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 nav=g.nav
 for j in 20:await RenderingServer.frame_post_draw
 if not g.diary.read_only or root.size!=SIZE or root.get_texture().get_size()!=Vector2(SIZE):
  push_error("Expected a sandbox and 1600x900 backing surface")
  quit(2)
  return
 var outer=g.surf.sea.spots[1]
 place(outer.at(128.,-60.),49.,true)
 sail(outer.side)
 var eye:Vector3=nav.world(outer.at(80.,-14.),26.)
 var aim:Vector3=nav.world(outer.at(128.,-14.),3.5)
 var observer:=Transform3D(Basis.looking_at(aim-eye,Vector3.UP),eye)
 var timing:=PackedInt64Array()
 var script:=PackedInt64Array()
 var draws:=.0
 var primitives:=.0
 var previous:=0
 var initial:Dictionary
 var final:Dictionary
 for i in WARMUP+SAMPLES:
  var start:=Time.get_ticks_usec()
  g._process(STEP)
  var submitted:=Time.get_ticks_usec()
  # Restore the normal lens before every simulation step. Neither ship
  # follows the measuring camera, and the steering code is unchanged.
  var lens:Transform3D=g.camera.global_transform
  var angle:float=g.camera.fov
  g.camera.global_transform=observer
  g.camera.fov=59.
  await RenderingServer.frame_post_draw
  var now:=Time.get_ticks_usec()
  if i==WARMUP-1:initial=state()
  if i>=WARMUP:
   timing.append(now-previous)
   script.append(submitted-start)
   draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
   primitives+=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
  previous=now
  if i==WARMUP+SAMPLES-1:
   final=state()
   var img:=root.get_texture().get_image()
   if not img or img.get_size()!=SIZE or img.save_png(output.path_join("final.png"))!=OK:
    errors.append("Failed to record final lens")
  g.camera.global_transform=lens
  g.camera.fov=angle
 if not nav.cruise or draws<=0 or primitives<=0 or root.size!=SIZE:errors.append("Interrupted fixed view")
 if initial.eye!=final.eye or initial.direction!=final.direction or initial.fov!=final.fov:errors.append("Camera moved")
 var report:={"initial":initial,"final":final,"draw_calls":draws/SAMPLES,"primitives":primitives/SAMPLES,
   "godot":Engine.get_version_info().string,"gpu":RenderingServer.get_video_adapter_name(),
   "renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),
   "scale_3d":root.scaling_3d_scale,"taa":root.use_taa,"ssao":g.env.ssao_enabled,"glow":g.env.glow_enabled,
   "vsync":DisplayServer.window_get_vsync_mode(),"window_px":[root.size.x,root.size.y],"warmup":WARMUP,
   "frame_us":Array(timing),"process_us":Array(script),"errors":errors}
 var file:=FileAccess.open(output.path_join("crossing.json"),FileAccess.WRITE)
 if file:
  file.store_string(JSON.stringify(report,"  "))
  file.close()
 else:errors.append("Cannot write measurements")
 print("FIXED LENS ",timing.size()," frames, ",errors.size()," errors ",errors)
 await g.leave_scene(0 if errors.is_empty() else 1)

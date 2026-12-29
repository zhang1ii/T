extends SceneTree
# godot --headless --script 开发工具/port_reflection_test.gd -- sandbox
var count=0
var errors=[]
func _initialize():
 if DisplayServer.get_name()!="headless" or not OS.get_cmdline_user_args().has("sandbox"):
  quit(2)
  return
 call_deferred("run")
func check(ok:bool,label:String):
 count+=1
 if not ok:errors.append(label)
func run():
 var g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 var r=g.reflection
 # Mock only the disabled target, testing scene update decisions on a headless display.
 r.target=SubViewport.new()
 r.target.size=Vector2i(576,324)
 r.add_child(r.target)
 r.env=Environment.new()
 r.mirror=Camera3D.new()
 r.target.add_child(r.mirror)
 g._process(.016)
 check(r.enabled and r.target.render_target_update_mode==SubViewport.UPDATE_ONCE,"start")
 check(g.site.tern.pennant!=null and is_equal_approx(g.site.tern.pennant.get_shader_parameter("clock"),g.clock),"pennant")
 r.target.render_target_update_mode=SubViewport.UPDATE_DISABLED
 r.tick()
 check(r.target.render_target_update_mode==SubViewport.UPDATE_DISABLED,"skip")
 g.camera.position+=Vector3(.001,0,0)
 r.tick()
 check(r.target.render_target_update_mode==SubViewport.UPDATE_ONCE,"camera")
 r.target.render_target_update_mode=SubViewport.UPDATE_DISABLED
 g.camera.fov+=.01
 r.tick()
 check(r.target.render_target_update_mode==SubViewport.UPDATE_ONCE,"lens")
 r.target.render_target_update_mode=SubViewport.UPDATE_DISABLED
 g.voyage.sunset()
 r.tick()
 check(r.target.render_target_update_mode==SubViewport.UPDATE_ONCE,"sunset")
 r.target.render_target_update_mode=SubViewport.UPDATE_DISABLED
 g.site.tern.toggle()
 r.tick()
 check(r.target.render_target_update_mode==SubViewport.UPDATE_ONCE,"headlight")
 r.target.render_target_update_mode=SubViewport.UPDATE_DISABLED
 g.site.pin_prints()
 r.tick()
 check(r.target.render_target_update_mode==SubViewport.UPDATE_ONCE,"photo")
 r.target.render_target_update_mode=SubViewport.UPDATE_DISABLED
 g.clock+=.1
 r.tick()
 check(r.target.render_target_update_mode==SubViewport.UPDATE_ONCE,"scene time")
 g.camera.position+=Vector3(750.,0,0)
 r.tick()
 check(not r.enabled and r.target.render_target_update_mode==SubViewport.UPDATE_DISABLED,"open water")
 g.camera.position-=Vector3(750.,0,0)
 r.tick()
 check(r.enabled and r.target.render_target_update_mode==SubViewport.UPDATE_ONCE,"back")
 for i in 99:g._process(.016)
 g.paused_motion=true
 var active=0
 for i in 500:
  r.target.render_target_update_mode=SubViewport.UPDATE_DISABLED
  g._process(.016)
  active+=int(r.target.render_target_update_mode==SubViewport.UPDATE_ONCE)
 print("paused 500 ticks, updates ",active)
 check(active==0,"identical frozen frames reuse the captured reflection")
 print("PORT REFLECTION ",count," checks, ",errors.size()," failures ",errors)
 g.queue_free()
 await process_frame
 quit(1 if errors else 0)

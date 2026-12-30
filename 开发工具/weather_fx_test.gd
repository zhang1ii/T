extends SceneTree
# godot --headless --script 开发工具/weather_fx_test.gd -- sandbox
# Verify weather rendering inputs without a save, audio or a graphics window.
const FX=preload("res://weather_fx.gd")
var weather:={"rain":0.,"wind":Vector2.ZERO,"flash":0.,"bolt_id":0,"bolt_position":Vector3.ZERO}
var camera:=Camera3D.new()
var clock:=0.
var evening:=false
var checks:=0
var errors:=[]

func _initialize()->void:
 call_deferred("run")

func tex(_key:String)->Texture2D:
 return PlaceholderTexture2D.new()

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:errors.append(label)

func uniforms(shader:Shader,names:Array)->bool:
 var actual:=[]
 for item in shader.get_shader_uniform_list():actual.append(item.name)
 for key in names:
  if key not in actual:return false
 return true

func run()->void:
 root.add_child(camera)
 var fx:=FX.new()
 root.add_child(fx)
 if not exercise(fx):errors.append("incomplete")
 fx.free()
 camera.free()
 print("WEATHER FX ",checks," checks, ",errors.size()," failures ",errors)
 quit(0 if errors.is_empty() else 1)

func exercise(fx:FX)->bool:
 check(uniforms(FX.RAIN,["seconds","advection","rain","wind","eye_velocity","dusk","flash"]),"rain shader")
 check(uniforms(FX.BOLT,["vapour","flash"]),"bolt shader")
 fx.setup(self)
 var pool:=fx.drops.multimesh
 var channel:=fx.bolt.multimesh
 fx.tick(0.)
 check(not fx.drops.visible and not fx.bolt.visible,"no fair-weather geometry")
 check(pool.visible_instance_count==0 and channel.visible_instance_count==0,"empty on startup")
 check(not fx.drops.get_layer_mask_value(9) and not fx.bolt.get_layer_mask_value(9),"avoid duplicate reflection draw")
 weather.wind=Vector2(-8.,16.)
 camera.position=Vector3(12288.,2.,-8192.)
 clock=127.96
 weather.rain=.25
 fx.tick(.02)
 check(pool.visible_instance_count==FX.DROPS/4 and fx.drops.visible,"drizzle shares the shower pool")
 check(fx.drops.global_position==camera.position,"shower reaches remote camera")
 check(fx.eye_velocity==Vector3.ZERO,"first exposure has no false motion")
 var from:=fx.advection
 for i in 4:
  clock+=.02
  camera.position.z+=.34
  fx.tick(.02)
 var drift:Vector2=(from+weather.wind*.62*.08).posmod(FX.WRAP)
 check(fx.advection.distance_to(drift)<.0001,"continuous signed wind across epoch")
 check(absf(fx.rain_mat.get_shader_parameter("seconds")-.04)<.0001,"short time after rollover")
 check(fx.eye_velocity.z>0. and fx.eye_velocity.length()<18.,"sensible moving exposure")
 var held:=fx.eye_velocity
 var paused:=fx.advection
 evening=true
 camera.rotation.y+=.35
 fx.tick(0.)
 check(fx.advection==paused and fx.eye_velocity==held,"freeze paths when looking around")
 check(fx.rain_mat.get_shader_parameter("dusk")==1.,"frozen lighting updates")
 var start:=clock
 for i in int(120.*FX.EPOCH):
  clock=start+(i+1)/120.
  fx.tick(1./120.)
 var expected:Vector2=(paused+weather.wind*.62*FX.EPOCH).posmod(FX.WRAP)
 check(fx.advection.distance_to(expected)<.0003,"submillimetre drift over a full epoch at 120 Hz")
 clock+=.016
 camera.position=Vector3(10.,4.,-8.)
 weather.rain=1.
 fx.tick(.016)
 check(fx.eye_velocity==Vector3.ZERO and pool.visible_instance_count==FX.DROPS,"teleport without streak or overflow")
 weather.bolt_position=Vector3(165.,0.,-544.)
 weather.bolt_id=7
 weather.flash=.91
 fx.tick(0.)
 check(fx.bolt.visible and fx.strands==FX.STRANDS and channel.visible_instance_count==fx.strands,"one fixed strike budget")
 var far_pulse:float=fx.bolt_mat.get_shader_parameter("flash")
 camera.position=weather.bolt_position+Vector3(0.,4.,250.)
 fx.tick(0.)
 var near_pulse:float=fx.bolt_mat.get_shader_parameter("flash")
 check(far_pulse>.45 and far_pulse<near_pulse and near_pulse<weather.flash,"rain softens a distant flash")
 var state:=fx.rng.state
 weather.flash=0.
 fx.tick(0.)
 check(not fx.bolt.visible and fx.drops.visible,"lightning dies before the shower")
 weather.flash=.45
 camera.position.x+=15.
 fx.tick(0.)
 check(fx.bolt.global_position==weather.bolt_position and state==fx.rng.state,"same return stroke anchored in the world")
 weather.bolt_id+=1
 weather.bolt_position.z-=17.
 fx.tick(0.)
 check(state!=fx.rng.state and fx.bolt.global_position==weather.bolt_position,"different channel for the next strike")
 for i in 64:
  weather.bolt_id+=1
  clock+=11.
  fx.tick(.033)
 check(fx.get_child_count()==2 and pool==fx.drops.multimesh and channel==fx.bolt.multimesh,"no per-strike nodes or new pools")
 weather.rain=0.
 weather.flash=0.
 fx.tick(.016)
 check(not fx.drops.visible and not fx.bolt.visible and pool.visible_instance_count==0,"weather clears")
 fx.detach()
 check(pool.visible_instance_count==0 and channel.visible_instance_count==0 and fx.g==null,"cleanup")
 return true

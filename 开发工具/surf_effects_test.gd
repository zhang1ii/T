extends SceneTree
# Test board spray without a camera or a GPU. The real reef, weather,
# board state and water material provide the data used by the shader.
const Effects=preload("res://surf_effects.gd")
const Ride=preload("res://surf_run.gd")
const Ocean=preload("res://ocean_swell.gd")

class Board extends Node3D:
 var tip:=Vector3.ZERO
 func trail_fingertip()->Vector3:return tip

var rig:=Board.new()
var run:=Ride.new()
var ocean:=Ocean.new()
var sea_mat:=ShaderMaterial.new()
var fx:=Effects.new()
var clock:=1.
var evening:=false
var checks:=0
var failures:=0

func tex(_name):return PlaceholderTexture2D.new()
func surface_y(p:Vector2)->float:return ocean.height(p,clock)
func _initialize():call_deferred("start")

func check(ok:bool,label:String):
 checks+=1
 if ok:return
 print("ISSUE ",label)
 failures+=1

func lean(direction:float)->float:
 fx.reset()
 run.bank=direction
 run.carve=absf(direction)
 for i in 12:fx.tick(1./30.)
 var average:=.0
 for i in fx.cursor:average+=fx.launches[i].r
 return average/maxi(1,fx.cursor)

func exercise()->bool:
 sea_mat.shader=load("res://water.gdshader")
 root.add_child(rig)
 root.add_child(fx)
 fx.setup(self,self)
 var p:=Vector2(944.,521.)
 run.enter(ocean.spots[0],p,clock)
 rig.position=Vector3(p.x,surface_y(p),p.y)
 fx.reset()
 fx.tick(.05)
 check(fx.mist.visible_instance_count==0 and fx.path[0].w==0.,"no rail spray paddling")
 run.phase=Ride.Phase.RIDING
 run.speed=18.
 var trim:=lean(.0)
 var trim_count:=fx.cursor
 var left:=lean(-1.)
 var samples:=fx.launches.slice(0,fx.cursor)
 check(fx.cursor>trim_count and fx.path[0].z>.5,"pressure increases foam and spray")
 var right:=lean(1.)
 check(left>trim+1. and right<trim-1. and fx.path[0].z<-.5,"plume thrown outside both turns")
 lean(-1.)
 check(samples==fx.launches.slice(0,fx.cursor),"reset reproduces the same launch sequence")
 ocean.weather.set_field(&"breeze",p,45.,Vector2(10.,.0),Vector2.ZERO)
 var crosswind:=lean(-1.)
 check(absf(crosswind-left-1.35)<.002,"local wind carries airborne spray")
 ocean.weather.remove(&"breeze")
 ocean.weather.set_field(&"current",p,45.,Vector2.ZERO,Vector2(0.,-15.))
 lean(-1.)
 var following:=fx.path[0].w
 ocean.weather.set_field(&"current",p,45.,Vector2.ZERO,Vector2(0.,15.))
 lean(-1.)
 check(following<fx.path[0].w*.5,"same board speed cuts less foam with a following current")
 ocean.weather.remove(&"current")
 for hz in [20,30,60,144]:
  fx.reset()
  for i in hz:fx.tick(1./hz)
  var expected:=fx.path[0].w*444.
  check(absf(fx.cursor-expected)<1.01,"steady spray per second at %d fps"%hz)
 run.hand_drag=1.
 rig.tip=rig.position+Vector3(.613,2.,.249)
 fx.tick(.05)
 check(fx.touch_left==.0,"hand above the wave leaves no trace")
 rig.tip.y=surface_y(Vector2(rig.tip.x,rig.tip.z))
 fx.tick(.05)
 var start_tip:=rig.tip
 rig.tip.z-=.5
 rig.tip.y=surface_y(Vector2(rig.tip.x,rig.tip.z))
 fx.tick(.05)
 check(fx.touch[0].w>.99 and fx.touch[1].z>.04 and sea_mat.get_shader_parameter("hand_wet"),"wet fingertip makes a fading track")
 check(Vector2(fx.touch[1].x,fx.touch[1].y)==Vector2(start_tip.x,start_tip.z),"tip track follows the hand in world space")
 var snapshot:=fx.touch.duplicate()
 var index:=fx.cursor
 var stamp:=fx.elapsed
 evening=true
 sea_mat.set_shader_parameter("climate",Vector4(1.,1.,1.,.62))
 fx.tick(.0)
 check(fx.touch==snapshot and fx.cursor==index and fx.elapsed==stamp and fx.dusk,"daylight changes on a frozen frame")
 check(fx.material.get_shader_parameter("climate")==sea_mat.get_shader_parameter("climate"),"storm light matches water even when frozen")
 run.height=.001
 for i in 8:fx.tick(.05)
 check(fx.cursor==index and fx.path[0].w==0. and fx.touch_left==.0 and not sea_mat.get_shader_parameter("hand_wet"),"air cuts both trails and emits nothing")
 for i in 12:fx.tick(.05)
 check(fx.mist.visible_instance_count==0,"last airborne droplets retire")
 run.hand_drag=.0
 run.height=.0
 run.compression=1.
 run.landing_quality=.9
 fx.splash(.9)
 fx.tick(.0)
 check(fx.cursor==0 and fx.impulse>.0,"impact waits for a moving frame")
 fx.tick(.01)
 var landing:=fx.cursor
 check(landing>75 and fx.impulse==.0,"landing impact resolves once")
 fx.tick(.01)
 check(fx.cursor-landing<8,"landing impulse does not repeat")
 run.release(true,1.)
 fx.reset()
 fx.splash(1.83)
 fx.tick(.01)
 check(fx.cursor>landing and fx.path[0].w==.0,"fall makes a broader burst without rail foam")
 for i in 8:
  fx.splash(2.)
  fx.tick(.05)
 check(fx.mist.visible_instance_count==fx.MAX_DROPS and fx.cursor<fx.MAX_DROPS,"fixed spray pool wraps")
 fx.reset()
 fx.elapsed=127.94
 fx.splash(1.)
 fx.tick(.04)
 fx.tick(.04)
 check(absf(fx.elapsed-fx.launches[0].a-.04)<.0001,"clock rebase preserves active drop ages")
 fx.reset()
 check(fx.mist.visible_instance_count==0 and fx.impulse==.0 and fx.touch[0]==Vector4.ZERO and fx.path[0].w==.0,"exit clears all effects")
 return true

func start():
 if not exercise():failures+=1
 fx.free()
 rig.free()
 print("SURF EFFECTS ",checks," checks ",failures," failures")
 quit(1 if failures else 0)

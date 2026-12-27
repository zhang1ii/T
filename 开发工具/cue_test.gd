extends SceneTree
var g
var v
func _initialize():call_deferred("test")
func wait_for(sec):
 await create_timer(sec).timeout
func stage(k,p):
 g.nav.moor(k)
 g.site.refresh()
 g.pos=p
 g.yaw=.0
 g.pitch=0.
func test():
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 v=g.voyage
 g.quiet=false
 var rec=AudioEffectRecord.new()
 AudioServer.add_bus_effect(0,rec)
 rec.set_recording_active(true)
 g.game_audio.play()
 v.cafe.play()
 v.motor.play()
 stage(0,Vector2(-2.01,-8.768))
 await wait_for(.62)
 v.talk("sina")
 print("Sina starts ",v.cue_number)
 await wait_for(.135)
 v.next_line()
 v.next_line()
 print("fast skip ",v.cue_number)
 await wait_for(.91)
 v.leave_talk(false)
 v.talk("sina")
 await wait_for(.96)
 v.leave_talk(false)
 g.site.ring_bell()
 await wait_for(1.59)
 stage(1,Vector2(-1.277,-4.236))
 await wait_for(.37)
 v.talk("keeper")
 print("keeper starts ",v.cue_number)
 await wait_for(1.03)
 v.leave_talk(false)
 v.show(1)
 await wait_for(.86)
 v.show(0)
 await wait_for(.91)
 v.quiet(true)
 print("muted ",g.game_audio.stream_paused and v.cafe.stream_paused and v.motor.stream_paused and not v.bark.playing)
 await wait_for(.32)
 rec.set_recording_active(false)
 var r=rec.get_recording()
 if r:r.save_to_wav(OS.get_cmdline_user_args()[-1].path_join("mix.wav"))
 if r:print("mix duration ",r.get_length())
 AudioServer.remove_bus_effect(0,0)
 g.leave_scene()

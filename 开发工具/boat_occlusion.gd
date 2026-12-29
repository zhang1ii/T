extends "res://开发工具/boat_views.gd"
# godot --resolution 1600x900 --script 开发工具/boat_occlusion.gd -- sandbox shots /absolute/output
# Inspect the high-risk frames found by boat_sight_test.gd, including
# those where the folded lip crosses the lens. Never move the camera.
const PICKS=[
 [160,168,174,176,179,182],
 [151,164,172,185,188,194,198,199],
 [253,260,262,265,268,270],
 [172,182,198,204,206,207,240,253,269,270],
]
func shot_count()->int:
 var total:=0
 for picks in PICKS:total+=picks.size()
 return total

func shots()->void:
 g.voyage.hud.visible=false
 var reef=g.surf.sea.spots[1]
 for index in 4:
  var speed:float=nav.TERN_BOOST if index<2 else 8.
  var dir:Vector2=reef.side if index%2==0 else -reef.side
  place(reef.at(128.,0.)-dir*speed*2.,reef.arrival(7,128.)-2.,true)
  nav.unmoor()
  nav.course=nav.angle(dir)
  g.motion.sync(nav,g.ocean,g.clock)
  g.voyage.helm_view()
  for tick in range(1,PICKS[index][-1]+1):
   nav.speed=speed
   g._process(STEP)
   await RenderingServer.frame_post_draw
   if tick in PICKS[index]:
    await capture("trace_%d_%03d"%[index,tick])

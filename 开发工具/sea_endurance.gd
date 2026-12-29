extends "res://开发工具/sea_benchmark.gd"
# godot --resolution 1600x900 --script 开发工具/sea_endurance.gd -- sandbox shots /absolute/output
# A continuous rendered voyage. Each drawn frame advances two physics steps.
# Readbacks and progress logging make this unsuitable for FPS comparisons.
const Break=preload("res://surf_break.gd")
const EXTRA=512
const SECONDS=780
const HZ=30
const LEG=1800.
const BUOYS=6
const DIRECTION=Vector2(.96,.28)

func shot_count()->int:
 return BUOYS+2

func capture(name:String):
 var img:=root.get_texture().get_image()
 if img==null or img.get_size()!=SIZE or img.save_png(output.path_join(name+".png"))!=OK:
  errors.append("Missing image "+name)
  return
 var sample:=state()
 sample.black_pixels=black_pixels(img)
 if sample.black_pixels>8:errors.append("Black pixels at "+name)
 results[name]=sample

func shots():
 g.voyage.hud.visible=false
 # Alternate the two real templates along the route. Place the rest far
 # away, indexed but invisible. No hull or camera teleports during the run.
 for i in EXTRA:
  var spot:=Break.new(i%2)
  var centre:=DIRECTION*(LEG*(i+1)) if i<BUOYS else Vector2(30000.+2300.*(i%32),21000.+1800.*floorf(i/32.))
  spot.origin=centre-spot.line*spot.length*.5
  g.ocean.add_spot(spot)
 place(Vector2.ZERO,1.,true)
 sail(DIRECTION)
 nav.route=[DIRECTION*15000.]
 var csv:=FileAccess.open(output.path_join("voyage.csv"),FileAccess.WRITE)
 if not csv:
  errors.append("Could not write voyage.csv")
  return
 csv.store_line("sim_s,elapsed_s,x,z,heave_m,pitch_rad,roll_rad,course_rad,visits,max_dy_m,objects,nodes,resources,static_bytes,video_bytes,texture_bytes,buffer_bytes")
 var visits:=0
 var started:=Time.get_ticks_usec()
 var max_dy:=.0
 var previous:float=g.motion.heave
 for frame in range(1,SECONDS*HZ+1):
  g._process(1./HZ)
  await RenderingServer.frame_post_draw
  var p:Vector2=nav.point
  if not p.is_finite() or not g.camera.global_transform.is_finite() or not g.site.tern.frame.is_finite() or not nav.cruise or nav.boundary:
   errors.append("Invalid voyage at frame %d"%frame)
   break
  max_dy=maxf(max_dy,absf(g.motion.heave-previous))
  previous=g.motion.heave
  if frame==HZ:capture("departure")
  if visits<BUOYS and p.dot(DIRECTION)>=(visits+1)*LEG:
   var current=g.ocean.spots[2+visits]
   if not g.surf.sea.assigned.has(current):errors.append("Missing wave %d"%visits)
   visits+=1
   capture("pass_%02d"%visits)
  if frame%(10*HZ)==0:
   var row=[frame/HZ,(Time.get_ticks_usec()-started)*.000001,p.x,p.y,g.motion.heave,g.motion.pitch,g.motion.roll,nav.course,visits,max_dy]
   for counter in [Performance.OBJECT_COUNT,Performance.OBJECT_NODE_COUNT,Performance.OBJECT_RESOURCE_COUNT,Performance.MEMORY_STATIC,
     Performance.RENDER_VIDEO_MEM_USED,Performance.RENDER_TEXTURE_MEM_USED,Performance.RENDER_BUFFER_MEM_USED]:
    row.append(roundi(Performance.get_monitor(counter)))
   csv.store_csv_line(PackedStringArray(row))
   csv.flush()
   if frame%(60*HZ)==0:print("VOYAGE ",row)
   max_dy=.0
 csv.close()
 if visits!=BUOYS or nav.point.length()<12000.:errors.append("Incomplete route")
 capture("arrival")
 print("VOYAGE END ",nav.point," distance ",nav.point.length()," visits ",visits," regions ",g.ocean.spots.size())

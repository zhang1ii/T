extends SceneTree
# godot --headless --script 开发工具/ocean_columns_test.gd -- sandbox
# The board's point sample is the independent source of truth. Rebuild the
# old ribbon from selected knots, then compare both RGBAF rows byte for byte.
const Sea=preload("res://surf_sea.gd")
const Break=preload("res://surf_break.gd")
var failures:=0
var count:=0

func reference(img:Image,reef:Break,p:Vector2,t:float,row:int):
 var last:=0
 var previous:=Color()
 var waiting:=-1
 var blend:=0.
 var sample:=Color()
 var dx:=reef.length/(Break.SAMPLES-1.)
 for i in Break.SAMPLES:
  var s:=dx*i
  var r:=Vector2(s-p.x,p.y).length()
  var stride:=1 if r<29. else (2 if r<68. else (4 if r<156. else 8))
  if i%stride!=0:continue
  var wave:=reef.sample(s,t)
  var far:=smoothstep(102.,263.,r)
  var fade:=1.-smoothstep(475.,690.,r)
  var value:=Color(wave.x,wave.y*fade*(1.-.73*far),wave.z*(1.-far),wave.w*(1.-far))
  if waiting>=0:
   var point:=sample.lerp(previous.lerp(value,.5),blend)
   fill(img,row,last,waiting,previous,point)
   last=waiting
   previous=point
   waiting=-1
  if stride<8 and i%(2*stride):
   if stride==1:blend=smoothstep(23.,29.,r)
   elif stride==2:blend=smoothstep(56.,68.,r)
   else:blend=smoothstep(132.,156.,r)
   if blend>0.:
    waiting=i
    sample=value
    continue
  fill(img,row,last,i,previous,value)
  last=i
  previous=value

func fill(img:Image,row:int,start:int,end:int,left:Color,right:Color):
 for i in range(start+1,end):
  img.set_pixel(i,row,left.lerp(right,float(i-start)/(end-start)))
 img.set_pixel(end,row,right)

func _initialize():
 var sea:=Sea.new()
 sea.columns=Image.create(Break.SAMPLES,2,false,Image.FORMAT_RGBAF)
 var expected:=Image.create(Break.SAMPLES,2,false,Image.FORMAT_RGBAF)
 # Rebind both rows to both shapes. Reusing the same shape with a new
 # propagation speed must invalidate travel times even at fixed time.
 for index:int in [0,1,0]:
  var reef:=Break.new(index)
  for j in 2:
   reef.speed+=j*.61
   for d:float in [0.,23.,29.,56.,68.,132.,156.,690.]:
    for offset:float in [-.001,0.,.001]:
     var row:=count%2
     var p:=Vector2(reef.length*(.1 if row else .92),d+offset)
     var t:=604800.125-count*1379.83
     reference(expected,reef,p,t,row)
     sea.write_row(reef,p,t,row)
     count+=1
     if sea.columns.get_data()!=expected.get_data():failures+=1
 sea.free()
 print("OCEAN COLUMNS ",count," rows, ",count*Break.SAMPLES," columns, ",failures," failures")
 quit(0 if failures==0 else 1)

extends SceneTree
# godot --headless --script 开发工具/ocean_fold_test.gd -- sandbox
const Break=preload("res://surf_break.gd")

func _initialize():
 quit(0 if compare() else 1)

func compare()->bool:
 # Independent forward parameterization of shoulder and back shared with surf_profile.
 var count:=0
 var error_new:=0.
 var max_new:=0.
 var max_deriv:=0.
 var away:=0.
 for i in 101:
  var curl:=float(i)*.01
  var w:=Vector4(0.,1.,curl,0.)
  var hub:=lerpf(7.9,-.94,curl)
  var p:=Vector2(3.7,.425)
  var q:=Vector2(hub,.88)
  var r:=Vector2(hub,1.)
  var z:=Vector2(26.,0.)
  var samples:PackedVector2Array=[]
  var back:PackedVector2Array=[]
  for j in 501:
   var point:=p.bezier_interpolate(Vector2(5.68,.62),Vector2(lerpf(6.82,3.54,curl),.88),q,j/500.)
   if samples.is_empty() or point.x>samples[-1].x:samples.append(point)
   back.append(r.bezier_interpolate(Vector2(hub+7.,1.),Vector2(12.5,0.),z,j/500.))
  var index:=1
  var index_b:=1
  var previous:=.36
  for j in range(1,471):
   var x:=3.7+j*.01
   while index<samples.size() and x>samples[index].x:index+=1
   while index_b<back.size() and x>back[index_b].x:index_b+=1
   var left:=samples[index-1] if index<samples.size() else back[index_b-1]
   var right:=samples[index] if index<samples.size() else back[index_b]
   var y:=remap(x,left.x,right.x,left.y,right.y)-.065
   var h:=Break.waterline(x,w)
   count+=1
   error_new+=pow(h-y,2.)
   max_new=maxf(max_new,absf(h-y))
   if x<samples[-1].x-.92 or x>samples[-1].x+.57:away=maxf(away,absf(h-y))
   max_deriv=maxf(max_deriv,absf(h-previous)/.01)
   previous=h
 # Errors are normalized to one metre of crest height. The narrow patch
 # across the fold is a continuous hull contact approximation by design.
 var rms:=sqrt(error_new/count)
 print("OCEAN FOLD ",count," samples, RMS ",rms,", max ",max_new,", away from fold ",away,", max slope ",max_deriv)
 return count==47470 and rms<.05 and max_new<.19 and away<.001 and max_deriv<.54

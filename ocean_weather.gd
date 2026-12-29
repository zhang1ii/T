extends RefCounted
# Optional local forcing for future moving weather. No simulated particles,
# lifetime timers, or per-frame scans over distant cells. Set and remove fields
# from the event owner as their centre, radius or strength changes.
const CELL=128.
class Field:
 var center:Vector2
 var radius:float
 var wind:Vector2
 var current:Vector2
 var spin:float
 var danger:float
 var bounds:Rect2i

var cells:={}
var fields:={}
var revision:=0

func remove(id:StringName):
 var field:Field=fields.get(id)
 if not field:return
 for x in range(field.bounds.position.x,field.bounds.end.x):
  for y in range(field.bounds.position.y,field.bounds.end.y):
   var cell:=Vector2i(x,y)
   cells[cell].erase(field)
   if cells[cell].is_empty():cells.erase(cell)
 fields.erase(id)
 revision+=1

func set_field(id:StringName,center:Vector2,radius:float,wind:Vector2,current:Vector2,spin:=0.,danger:=0.):
 if radius<=0.:
  remove(id)
  return
 var lo:=Vector2i(((center-Vector2.ONE*radius)/CELL).floor())
 var hi:=Vector2i(((center+Vector2.ONE*radius)/CELL).floor())+Vector2i.ONE
 var bounds:=Rect2i(lo,hi-lo)
 var field:Field=fields.get(id)
 if not field or field.bounds!=bounds:
  remove(id)
  field=Field.new()
  field.bounds=bounds
  fields[id]=field
  for x in range(lo.x,hi.x):
   for y in range(lo.y,hi.y):
    var cell:=Vector2i(x,y)
    if not cells.has(cell):cells[cell]=[]
    cells[cell].append(field)
 field.center=center
 field.radius=radius
 field.wind=wind
 field.current=current
 field.spin=spin
 field.danger=clampf(danger,0.,1.)
 revision+=1

# Spray needs only the extra horizontal wind, never a full ocean sample.
func wind_at(p:Vector2)->Vector2:
 var cell:=Vector2i((p/CELL).floor())
 var wind:=Vector2.ZERO
 if cells.has(cell):
  for f:Field in cells[cell]:
   wind+=f.wind*(1.-smoothstep(.0,1.,p.distance_to(f.center)/f.radius))
 return wind

func apply(p:Vector2,state):
 var cell:=Vector2i((p/CELL).floor())
 if not cells.has(cell):return
 for f:Field in cells[cell]:
  var q:Vector2=(p-f.center)/f.radius
  var r:=q.length()
  if r>=1.:continue
  var w:=1.-smoothstep(.0,1.,r)
  # Solid rotation near the eye keeps the centre finite and continuous.
  var eddy:=Vector2(-q.y,q.x)*(f.spin/maxf(.13,r))
  state.current+=(f.current+eddy)*w
  state.wind+=f.wind*w
  state.danger=maxf(state.danger,f.danger*w)

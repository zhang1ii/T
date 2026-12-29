extends SceneTree
const Fight=preload("res://fish_fight.gd")
var failures=[]
var count=0
func run(grams,span,tempo,dt,rest):
 var rng=RandomNumberGenerator.new()
 rng.seed=42
 var battle=Fight.new()
 battle.start({"grams":grams},span,tempo,rng)
 var t=.0
 while t<45.:
  t+=dt
  if battle.step(dt,not (rest and battle.surging)):return [t,battle.slips]
 return [99.,battle.slips]
func _initialize():
 for dt in [1./20.,1./30.,1./60.,1./120.]:
  for span in [3.,12.,22.]:
   for speed in [.83,1.,1.29]:
    var small=run(85,span,speed,dt,false)
    var big=run(5860,span,speed,dt,false)
    var rest=run(5860,span,speed,dt,true)
    count+=1
    if small[0]>=big[0] or small[1]!=0 or rest[1]!=0 or rest[0]>17. or big[0]>30. or rest[0]>=big[0]:
     failures.append([dt,span,speed,small,big,rest])
 print("FIGHT ",count," cases, ",failures.size()," issues ",failures.slice(0,4))
 print("12m • small, big, releasing ",run(85,12.,1.,.05,false),run(5860,12.,1.,.05,false),run(5860,12.,1.,.05,true))
 quit(failures.size())

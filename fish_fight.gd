extends RefCounted
# A run pulls against the drag. Releasing the reel briefly tires the fish.
# A slipping clutch costs metres, never the fish.
var rng:RandomNumberGenerator
var span:float
var left:float
var tension=.0
var power:float
var rhythm:float
var tired=.0
var surging=false
var warning=false
var until=.0
var slip=.0
var slips=0
var turns=0
var run_length=.0
var turn_sign=1.
var leverage=.0
var offshore=false

func start(sample:Dictionary,reach:float,tempo:float,random:RandomNumberGenerator,long_rod=false):
 offshore=long_rod
 rng=random
 span=reach
 left=reach
 power=clampf(.14+.215*log(1.+sample.grams/380.),.15,.99)
 rhythm=tempo
 until=.92+rng.randf_range(.0,.22)
 tension=.24
 turn_sign=-1. if rng.randf()<.5 else 1.

func step(dt:float,holding:bool):
 until-=dt
 slip=maxf(.0,slip-dt)
 if until<=0.:
  surging=not surging
  if surging:
   turns+=1
   turn_sign*=-1.
   run_length=(.65+.68*power)*rng.randf_range(.92,1.09)/rhythm
   until=run_length
  else:until=rng.randf_range(1.37,2.03)/rhythm
 warning=not surging and until<.34
 var strength=power*(1.-tired*.59)
 var pulling=holding and slip<=0.
 if surging:
  if pulling:
   tension+=dt*(.22+strength*.82)*(.82 if offshore else 1.)
   left-=dt*maxf(.0,.71-strength)
   tired+=dt*.038
  else:
   tension=move_toward(tension,.12,dt*1.63)
   left+=dt*(.25+.69*strength)
   tired+=dt*.17
   leverage=minf(.69,leverage+dt)
 else:
  tension=move_toward(tension,(.25+strength*.24 if pulling else .08),dt*(.71 if pulling else 1.5))
  if pulling:
   var speed=(1.12+span*.235)*(1.14-.52*strength)
   if offshore:speed*=lerpf(.8,1.19,power)
   left-=dt*speed*(1.+leverage*.74)
   leverage=maxf(.0,leverage-dt)
 if tension>=1.:
  slip=.9
  slips+=1
  left+=minf(span*.23,1.72)
  tension=.52
  tired+=.105
 tired=clampf(tired,.0,1.)
 left=clampf(left,.0,span)
 return left<=0.

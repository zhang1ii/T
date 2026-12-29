extends RefCounted
# A point break in sea coordinates. s follows the reef, u points out to sea.
# The break exists whether the player is on deck, ashore or on a board.
const NAMES=["南湾长浪","外海巨浪"]
const ORIGINS=[Vector2(-74,-68),Vector2(151,72)]
const DIRECTIONS=[Vector2(-.2,.979795897),Vector2(.92,.39191836)]
const LENGTHS=[352.,504.]
const HEIGHTS=[11.8,15.4]
const SPEEDS=[10.8,12.6]
const PERIODS=[5.75,6.25]
const ANCHORAGE=Vector2(48.,-12.5)
const SAMPLES=1025
const SHOAL=104.
const SLOWDOWN=.68

var index:int
var origin:Vector2
var line:Vector2
var side:Vector2
var length:float
var height:float
var speed:float
var period:float
var axes:Basis

# Each passing crest has a world-time identity. Keep a small ring of
# coefficients, so rendering the reef never has to advance a random stream.
class Crest:
 var id:int
 var start:float
 var size:float
 var bend:float
 func offset(s:float)->float:
  return start+.21*sin(.038*s+bend)

var crests:Array[Crest]=[]

func _init(i:int):
 index=i
 origin=ORIGINS[i]
 line=DIRECTIONS[i]
 side=Vector2(-line.y,line.x)
 length=LENGTHS[i]
 height=HEIGHTS[i]
 speed=SPEEDS[i]
 period=PERIODS[i]
 axes=Basis(Vector3(side.x,0.,side.y),Vector3.UP,-Vector3(line.x,0.,line.y))
 crests.resize(16)

func at(s:float,u:float)->Vector2:
 return origin+line*s+side*u

func local(p:Vector2)->Vector2:
 return Vector2((p-origin).dot(line),(p-origin).dot(side))

func near(p:Vector2)->bool:
 var q:=local(p)
 return q.x>18. and q.x<length-54. and q.y>=-21. and q.y<=2.

func crest(id:int)->Crest:
 var slot:=posmod(id,crests.size())
 var c:=crests[slot]
 if c and c.id==id:return c
 if not c:
  c=Crest.new()
  crests[slot]=c
 c.id=id
 # Several short shoulders gather into a set. A slower swell occasionally
 # coincides with its peak. Bounded arrival jitter keeps neighbours in order.
 var beat:=id*1.583+index*2.37+.87*sin(.581*id)
 var group:=.5+.5*cos(beat)
 var swell:=.5+.5*cos(.673*id+index)
 c.start=id*period+.54*sin(beat-.77)+.31*sin(id*2.63+.4*index)
 c.bend=id*1.16+index+.69*sin(beat)
 c.size=.665+.263*group+.061*sin(2.73*id)+.203*group*swell*swell
 return c

# On the shallow tail the swell slows before it dissolves. Integrate
# that delay, so the high point and the board share one travel time.
func travel(s:float)->float:
 var end:=maxf(0.,s-(length-SHOAL))
 return (s+.5*SLOWDOWN*end*end/SHOAL)/speed

func arrival(id:int,s:float)->float:
 return crest(id).offset(s)+travel(s)

# x is distance from the peak in normalized profile units (+ on the
# approaching shoulder), y size, z local peel speed in m/s, w crest id.
func front(s:float,t:float)->Vector4:
 var local_time:=t-travel(s)
 var id:=floori(local_time/period)
 var a:=crest(id)
 var b:=crest(id+1)
 var left:=a.offset(s)
 var right:=b.offset(s)
 if local_time<left:
  b=a
  right=left
  a=crest(id-1)
  left=a.offset(s)
 elif local_time>right:
  a=b
  left=right
  b=crest(id+2)
  right=b.offset(s)
 var fraction:=inverse_lerp(left,right,local_time)
 var c:=a if fraction<.5 else b
 var d:=-fraction if fraction<.5 else 1.-fraction
 # Reciprocal of d(arrival)/ds. The board can match this particular wave.
 var slow:=1.+SLOWDOWN*maxf(0.,s-(length-SHOAL))/SHOAL
 var velocity:=1./(slow/speed+.21*.038*cos(.038*s+c.bend))
 return Vector4(d*64.,c.size,velocity,c.id)

func sample(s:float,t:float)->Vector4:
 return section(s,t,front(s,t))

func section(s:float,t:float,f:Vector4)->Vector4:
 var d:=f.x
 var reef:=smoothstep(0.,34.,s)*smoothstep(0.,34.,length-s)
 # Both crests meet the same flat trough with zero slope, even where the
 # identity of the nearest crest changes. Rise first, then pitch and break.
 var pulse:=smoothstep(-31.,-7.,d)*(1.-smoothstep(4.,32.,d))
 var ridge:=(d*.151+.57*sin(.064*s-.58*t)+.24*sin(.185*s-.91*t))*smoothstep(0.,.32,pulse)
 var high:=height*f.y*reef*pulse*(.975+.055*sin(s*.086-.42*t)+.031*sin(s*.213+t*.58))
 var pitch:=(1.-smoothstep(1.,18.,d))*smoothstep(-26.,-13.,d)*smoothstep(2.,7.1,high)
 var plunge:=smoothstep(-1.,13.,-d)*pitch
 return Vector4(ridge,high,pitch,plunge)

# The rideable lower face of the folded sheet in surf_profile.gdshaderinc.
# Under the overhang we deliberately return the floor, never the roof.
static func floor_y(u:float,h:float)->float:
 var v:=clampf((u+9.3)/13.,0.,1.)
 return maxf(0.,h*.425*v*v*v-.065)

# A travelling packet arrives from offshore before the reef folds it.
# x elevation, y unattenuated height, z vertical speed, w exposure.
# Keep the envelope/phase identical to incoming_set in ocean_swell.gdshaderinc.
func incoming(q:Vector2,t:float)->Vector4:
 var cross_fade:=smoothstep(-86.,-8.,q.y)*(1.-smoothstep(58.,157.,q.y))
 var exposure:=cross_fade*smoothstep(-41.,29.,minf(q.x,length-q.x))
 if exposure<=0.:return Vector4.ZERO
 var omega:=TAU/period
 var phase:=(t+q.y/7.7-travel(q.x))*omega
 var beat:=phase*.258+index*2.37
 var scale:=exposure*height*.073
 var amp:=scale*(.83+.17*cos(beat))
 var form:=cos(phase)+.17*cos(2.*phase)
 var speed_y:=omega*(-amp*(sin(phase)+.34*sin(2.*phase))-.04386*scale*sin(beat)*form)
 return Vector4(amp*form,amp*form/exposure,speed_y,exposure)

static func waterline(u:float,w:Vector4)->float:
 if u<=3.7:return floor_y(u,w.y)
 if u>=26. or w.y<=.065:return 0.
 # Match the shoulder and the back Beziers in barrel_section(). The shoulder
 # stops being single-valued at its first horizontal turning point. A hull
 # cannot jump to the roof there: only blend over one contact patch around it.
 var hub:=7.9-8.84*w.z
 var b:=-2.52-9.84*w.z
 var c:=.78+w.z
 var end:=minf(1.,5.94/(-b+sqrt(maxf(0.,b*b-17.82*c))))
 var fold:=3.7+end*(5.94+end*(b+end*c))
 var lo:=maxf(3.7,fold-.91)
 var hi:=fold+.56
 var face:=.425
 var rise:=0.
 if u<hi:
  var dx:=minf(lo,u)-3.7
  var v:=dx/5.94
  for i in 3:
   v-=(v*(5.94+v*(b+v*c))-dx)/(5.94+v*(2.*b+3.*c*v))
  face+=v*(.585+v*(.195-.325*v))
  if u<=lo:return maxf(0.,w.y*face-.065)
  rise=(.585+v*(.39-.975*v))/(5.94+v*(2.*b+3.*c*v))
 var x:=maxf(hi,u)-hub
 var t:=x/(26.-hub)
 b=-4.5-3.*hub
 c=9.5+2.*hub
 for i in 3:
  t-=(t*(21.+t*(b+t*c))-x)/(21.+t*(2.*b+3.*c*t))
 var back:=1.-t*t*(3.-2.*t)
 if u>=hi:return maxf(0.,w.y*back-.065)
 var fall:=6.*t*(t-1.)/(21.+t*(2.*b+3.*c*t))
 var k:=(u-lo)/(hi-lo)
 var bridge:=lerpf(face,back,k*k*(3.-2.*k))+(hi-lo)*k*(1.-k)*(rise*(1.-k)-fall*k)
 return maxf(0.,w.y*bridge-.065)

func water_at(s:float,u:float,t:float)->float:
 var w:=sample(s,t)
 return waterline(u-w.x,w)

func swell(p:Vector2,t:float)->float:
 var q:=local(p)
 if q.x<=0. or q.x>=length or q.y< -19. or q.y>36.:return 0.
 return water_at(q.x,q.y,t)

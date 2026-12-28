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
 c=Crest.new()
 c.id=id
 # Several short shoulders gather into a set. A slower swell occasionally
 # coincides with its peak. Bounded arrival jitter keeps neighbours in order.
 var beat:=id*1.583+index*2.37+.87*sin(.581*id)
 var group:=.5+.5*cos(beat)
 var swell:=.5+.5*cos(.673*id+index)
 c.start=id*period+.54*sin(beat-.77)+.31*sin(id*2.63+.4*index)
 c.bend=id*1.16+index+.69*sin(beat)
 c.size=.665+.263*group+.061*sin(2.73*id)+.203*group*swell*swell
 crests[slot]=c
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

func sample(s:float,t:float,hull:Vector2=Vector2.INF)->Vector4:
 return section(s,t,front(s,t),hull)

func section(s:float,t:float,f:Vector4,hull:Vector2=Vector2.INF)->Vector4:
 var d:=f.x
 var reef:=smoothstep(0.,34.,s)*smoothstep(0.,34.,length-s)
 # Both crests meet the same flat trough with zero slope, even where the
 # identity of the nearest crest changes. Rise first, then pitch and break.
 var pulse:=smoothstep(-31.,-7.,d)*(1.-smoothstep(4.,32.,d))
 var ridge:=(d*.151+.57*sin(.064*s-.58*t)+.24*sin(.185*s-.91*t))*smoothstep(0.,.32,pulse)
 var high:=height*f.y*reef*pulse*(.975+.055*sin(s*.086-.42*t)+.031*sin(s*.213+t*.58))
 var pitch:=(1.-smoothstep(1.,18.,d))*smoothstep(-26.,-13.,d)*smoothstep(2.,7.1,high)
 var plunge:=smoothstep(-1.,13.,-d)*pitch
 # Leave a soft shoulder around the hull. The top of the sheet can
 # otherwise fold over the floating board even with the base flattened.
 if hull.is_finite():
  var clear:=smoothstep(6.,16.,Vector2(s-hull.x,-6.5-hull.y).length())
  pitch*=lerpf(.56,1.,clear)
  plunge*=clear
 return Vector4(ridge,high,pitch,plunge)

# The rideable lower face of the folded sheet in surf_profile.gdshaderinc.
# Under the overhang we deliberately return the floor, never the roof.
static func floor_y(u:float,h:float)->float:
 var v:=clampf((u+9.3)/13.,0.,1.)
 return maxf(0.,h*.425*v*v*v-.065)

func swell(p:Vector2,t:float,hull_fade:float=1.)->float:
 var q:=local(p)
 if q.x<=0. or q.x>=length or q.y< -19. or q.y>36.:return 0.
 var w:=sample(q.x,t)
 var u:=q.y-w.x
 var h:=w.y*hull_fade
 if u<=3.7:return floor_y(u,h)
 # Only the back of the breaker has a single, high waterline.
 return maxf(0.,h*lerpf(.425,.93,smoothstep(3.7,8.5,u))*(1.-smoothstep(8.5,26.,u))-.065)

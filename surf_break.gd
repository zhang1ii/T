extends RefCounted
# A point break in sea coordinates. s follows the reef, u points out to sea.
# The break exists whether the player is on deck, ashore or on a board.
const NAMES=["南湾长浪","外海巨浪"]
const ORIGINS=[Vector2(-74,-68),Vector2(151,72)]
const DIRECTIONS=[Vector2(-.2,.979795897),Vector2(.92,.39191836)]
const LENGTHS=[352.,504.]
const HEIGHTS=[11.8,15.4]
const SPEEDS=[10.8,12.6]
const SPACINGS=[102.,126.]
const ANCHORAGE=Vector2(48.,-12.5)
const SAMPLES=1025

var index:int
var origin:Vector2
var line:Vector2
var side:Vector2
var length:float
var height:float
var speed:float
var spacing:float
var axes:Basis

func _init(i:int):
 index=i
 origin=ORIGINS[i]
 line=DIRECTIONS[i]
 side=Vector2(-line.y,line.x)
 length=LENGTHS[i]
 height=HEIGHTS[i]
 speed=SPEEDS[i]
 spacing=SPACINGS[i]
 axes=Basis(Vector3(side.x,0.,side.y),Vector3.UP,-Vector3(line.x,0.,line.y))

func at(s:float,u:float)->Vector2:
 return origin+line*s+side*u

func local(p:Vector2)->Vector2:
 return Vector2((p-origin).dot(line),(p-origin).dot(side))

func near(p:Vector2)->bool:
 var q=local(p)
 return q.x>18. and q.x<length-54. and q.y>=-21. and q.y<=2.

func phase(s:float,t:float)->float:
 # One shoulder builds, pitches forward, then collapses into white water.
 return (fposmod(s-speed*t+spacing*.5+64.,spacing)-spacing*.5)*132./spacing

func sample(s:float,t:float)->Vector4:
 var d=phase(s,t)
 var reef=smoothstep(0.,36.,s)*smoothstep(0.,42.,length-s)
 var pulse=smoothstep(-65.,-15.,d)*(1.-smoothstep(17.,65.,d))
 var ridge=d*.132+.76*sin(.064*s-.58*t)+.28*sin(.185*s-.91*t)
 var high=height*reef*pulse*(.965+.065*sin(s*.086-.42*t)+.035*sin(s*.213+t*.58))
 var pitch=(1.-smoothstep(6.,34.,d))*smoothstep(-54.,-22.,d)*smoothstep(2.,7.,high)
 var plunge=smoothstep(-9.,16.,-d)*pitch
 return Vector4(ridge,high,pitch,plunge)

# The rideable lower face of the folded sheet in surf_profile.gdshaderinc.
# Under the overhang we deliberately return the floor, never the roof.
static func floor_y(u:float,h:float)->float:
 var v=clampf((u+9.3)/13.,0.,1.)
 return maxf(0.,h*.425*v*v*v-.065)

func swell(p:Vector2,t:float)->float:
 var q=local(p)
 if q.x<=0. or q.x>=length or q.y< -19. or q.y>36.:return 0.
 var w=sample(q.x,t)
 var u=q.y-w.x
 if u<=3.7:return floor_y(u,w.y)
 # Only the back of the breaker has a single, high waterline.
 return w.y*lerpf(.425,.93,smoothstep(3.7,8.5,u))*(1.-smoothstep(8.5,26.,u))

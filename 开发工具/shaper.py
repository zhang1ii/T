"""The open-sided shaping room. Positions are local metres from the floor of the white house."""
studio_x,studio_y,studio_ang,deck_z=10.585,26.975,-.164,.864
def in_room():
 frame('Studio',(studio_x,studio_y,deck_z),studio_ang)
in_room()
craft_rng=random.Random(8563)
craft_var=craft_rng.uniform
for k,t in {'Mahogany':'763325','SurfBlank':'e1bc7f','OldWhite':'ffe4b2','Linseed':'d19359','LacquerRed':'b9482b','SurfBlue':'14566a','Buff':'e2b874','Fibre':'ded0a6','FabricBlue':'2c525b','FabricOrange':'c65532','Carbon':'344347','Slate':'254440','Flour':'eee5c7','Nickel':'afbdb4','PaleSky':'6caaac','Sundisk':'f7ac45'}.items():mat(k,t)
# Step threshold and jambs, the high transom and the countersunk bolts of the hinged window.
for i in range(32):
 x=5.366*((i+.5)/32.-.5)
 box((x,0.,-.019),(.1642,4.496,.052),'Porch',.005,bright=craft_var(.831,1.176))
for x in [-2.341,-.231,.087,2.046]:
 board(x,-2.276,1.122,.13,.224,2.244,'Lagoon',.007)
 board(x,-2.401,1.11,.031,.023,2.173,'Oyster',.003)
 for h in [.146,2.123]:tube((x,-2.417,h),Y,.014,.017,'Brass',8)
for y in [-2.319,2.176]:
 board(0,y,2.261,5.344,.153,.149,'Lagoon' if y<0 else 'Blackwood')
for x in [-1.273,1.066]:
 board(x,-2.418,2.245,2.286,.044,.137,'Oyster')
 board(x,-2.42,2.354,2.369,.098,.061,'Lagoon')
board(1.066,-2.313,.013,1.879,.263,.035,'Rosewood')
board(1.066,-2.385,.032,1.869,.119,.012,'Brass',.002)
board(-1.264,-2.229,.874,2.321,.412,.097,'RawPlank')
board(-1.264,-2.391,.822,2.142,.081,.063,'Lagoon')
for t in range(4):
 x=-2.309+t*.684
 board(x,-2.162,.41,.068,.134,.81,'Oyster')
for x in [-2.311,-.253]:
 beam((x,-2.42,1.797),(x,-3.057,2.001),(.038,.034),'FrameBronze')
 tube((x,-2.424,1.798),X,.026,.072,'Brass')
# Window propped open under the eave. Woven blind rolls around a wooden headrail.
for j in range(7):
 board(-1.284,-2.45-j*.101,2.139-j*.0234,2.162,.114,.039,'Seafoam',.004)
for x in [-2.243,-.291]:
 beam((x,-2.424,2.118),(x,-3.113,1.964),(.065,.057),'Blackwood')
rod((-2.384,-3.119,1.977),(-.161,-3.119,1.977),.044,'Hemp')
for x in [-2.009,-1.621,-.878,-.517]:
 ring((x,-3.119,1.977),.045,.007,'Lagoon',X,15,5)
# A sliding door is stowed behind the inner wall at the right of the entrance.
for j in range(5):board(2.259+j*.067,-2.176,1.083,.062,.074,2.139,'Pacific')
board(2.178,-2.156,1.106,.084,.093,2.218,'Indigo')
for iz in [.969,1.28]:board(2.18,-2.067,iz,.031,.146,.039,'Brass')
rod((2.18,-1.993,.969),(2.18,-1.993,1.28),.018,'Brass')
# The shutter retracts completely to leave the view unobstructed.
board(1.044,-2.165,2.321,2.313,.045,.054,'Iron')
for xx in [.247,1.841]:
 tube((xx,-2.113,2.312),Y,.061,.061,'Blackwood')
 tube((xx,-2.065,2.312),Y,.022,.053,'Brass')
# Casing, interior walls and see-through side louvers.
for sign in [-1,1]:
 for j in range(3):
  board(sign*2.634,(j-1)*2.134,1.307,.087,.127,2.614,'RawPlank')
 for y in [-1.017,1.017]:board(sign*2.606,y,1.471,.113,.083,1.297,'Lagoon')
 for z in [.849,2.141]:board(sign*2.574,0,z,.214,2.121,.102,'Lagoon')
 board(sign*2.601,0,.168,.126,4.427,.305,'Indigo')
 board(sign*2.617,0,.383,.149,4.51,.059,'RawPlank')
 board(sign*2.54,0,2.559,.129,4.64,.188,'Rafter')
for j in range(7):
 x=-2.514+j*.838
 board(x,2.176,1.308,.094,.108,2.616,'Rosewood')
board(.0,2.156,.19,5.308,.132,.368,'Indigo')
# Structural collars and rafters below the corrugated metal roof.
for i in range(5):
 y=(i-2)*1.047
 for sign in [-1,1]:
  beam((sign*2.685,y,2.797),(.0,y,4.066),(.112,.148),'Rafter')
  if i%2==0:
   beam((sign*2.561,y,2.619),(sign*1.704,y,3.187),(.081,.096),'RawPlank')
   beam((sign*2.542,y,2.079),(sign*1.968,y,2.618),(.078,.093),'Oyster')
 if i%2==0:
  board(.0,y,2.602,5.349,.122,.152,'Blackwood')
  board(.0,y,3.31,.089,.129,1.401,'RawPlank')
for x in [-1.661,.0,1.661]:
 board(x,.0,3.993-.459*abs(x),.083,4.42,.087,'Rafter')
# Canvas on the floor with a flat-woven border and braided fringe.
for idx in range(29):
 yy=-1.674+idx*.098
 cloth=['FabricOrange','Fibre','FabricBlue','Fibre','FabricBlue'][min(idx,28-idx,4)]
 box((1.057,yy,.014),(1.159,.098,.013),cloth,.002,bright=craft_var(.851,1.126))
for k in [-1,1]:
 board(1.057+.538*k,-.302,.023,.049,2.84,.008,'Fibre',.001)
 for j in range(38):
  x=.5+j*.029
  rod((x,-.302+1.412*k,.018),(x+craft_var(-.019,.019),-.302+(1.42+craft_var(.042,.091))*k,.012),.007,'Fibre',5)
for j in range(9):
 yy=-1.382+j*.264
 for s in [-1,1]:
  for side in [-1,1]:
   p=(1.054,yy+.106*s,.023)
   q=(1.054+.194*side,yy,.023)
   beam(p,q,(.009,.028),'Fibre' if j%3 else 'FabricOrange',.001)
# Board-shaped geometry. Laminated stringers run from tip to tail. The lower surface has a curved rocker.
def longboard(pos,length,width,depth,finish,rotation):
 n=54
 pivot=V(pos)
 R=Euler(rotation,'XYZ').to_matrix()
 def surface(l,r,side):
  a=(l-.5)*length
  radius=width*.5*pow(sin(pi*(.039+.96*l)),.485)*(.939+.09*l)
  rise=.136*l**5+.062*(1.-l)**4
  thickness=(.363+.637*pow(sin(pi*l),.481))*(.5+.5*sqrt(max(.0,1.-r*r)))
  return pivot+R@V((a,radius*r,rise+side*depth*thickness*.5))
 colors=(['RawPlank','Cane','SurfBlank','SurfBlank','Cedar','SurfBlank','Linseed','SurfBlank','Cane','SurfBlank','SurfBlank','Cedar','SurfBlank','SurfBlank','Cane','RawPlank'] if not finish else ['BoardWax','SurfBlue','SurfBlue','SurfBlue','LacquerRed','BoardWax','BoardWax','Linseed','Linseed','BoardWax','BoardWax','LacquerRed','SurfBlue','SurfBlue','SurfBlue','BoardWax'])
 for i in range(n):
  a=i/n;b=(i+1)/n
  for side in [-1,1]:
   panel(surface(a,side,1),surface(a,side,-1),surface(b,side,-1),surface(b,side,1),'Rosewood',.2,.11)
   for j in range(16):
    l=-1.+j*.125;r=l+.125
    tag=colors[j]
    if finish and i in [8,9,11,45,46,47,50] and 1<=j<=14:tag='LacquerRed' if i<49 else 'Oyster'
    emit([surface(a,l,side),surface(b,l,side),surface(b,r,side),surface(a,r,side)],[(0,1,2,3)],tag,[[((1.+across)*.197,.146+1.315*along) for along,across in [(a,l),(b,l),(b,r),(a,r)]]],True)
 for h in [0.,1.]:
  for j in range(16):
   l=-1.+j*.125;r=l+.125
   panel(surface(h,l,-1),surface(h,l,1),surface(h,r,1),surface(h,r,-1),'RawPlank')
 if finish:
  at=surface(.685,0,1)
  tube(at+R@V((0,0,.01)),R@V(Z),.092,.007,'Pollen',32)
  ring(at+R@V((0,0,.016)),.078,.005,'Oyster',R@V(Z),32,6)
# Two padded trestles hold an unfinished blank in the light of the open seawall.
for xx in [-1.533,-.374]:
 for sy in [-1,1]:
  beam((xx,.05+sy*.287,.0),(xx,.05+sy*.126,.835),(.095,.106),'RawPlank')
  board(xx,.05+sy*.203,.396,.118,.123,.119,'Indigo')
  tube((xx,.05+sy*.271,.388),Y,.012,.02,'Brass',8)
 board(xx,.05,.289,.083,.46,.066,'RawPlank')
 board(xx,.05,.817,.126,.704,.113,'Lagoon')
 board(xx,.05,.892,.137,.593,.064,'RubberDark',.014)
 for s in [-1,1]:
  board(xx,.05+s*.327,.909,.145,.096,.134,'RubberDark',.016)
board(-.952,.05,.396,1.246,.112,.091,'RawPlank')
longboard((-.948,.05,.947),2.72,.577,.099,False,(0,0,.013))
# Hand plane on the partially shaped board.
box((-.666,-.056,1.014),(.21,.081,.044),'Carbon',.009,(0,0,-.192))
box((-.65,-.057,1.046),(.094,.069,.043),'Iron',.006,(0,-.39,-.192))
roundish((-.739,-.044,1.082),(.039,.035,.057),'Cedar',(.0,.32,0),12,8)
roundish((-.586,-.066,1.065),(.029,.029,.041),'Cedar',n=12,vn=8)
for j in range(29):
 x=craft_var(-2.218,.18)
 y=craft_rng.choice([-.44,.456])+craft_var(-.243,.244)
 r=craft_var(.012,.024)
 pts=[(x+r*cos(a*.73),y+r*sin(a*.73),.019+.00314*a) for a in range(14)]
 for a,b in zip(pts,pts[1:]):panel(a,b,(b[0]+.008,b[1]+.005,b[2]),(a[0]+.008,a[1]+.005,a[2]),'SurfBlank',.02,.04)

# Wall rack, section templates and a finished board, mounted high behind the bench.
for x in [-1.907,-.24]:
 board(x,2.032,1.934,.081,.107,.899,'Blackwood')
 board(x,1.878,1.618,.099,.399,.093,'RawPlank')
 beam((x,2.013,1.478),(x,1.729,1.606),(.067,.077),'Oyster')
 board(x,1.701,1.661,.109,.089,.147,'Cane')
longboard((-1.119,1.911,1.935),2.686,.576,.097,True,(pi*.5,-.076,0))
for s in [-1,1]:
 x=2.017*s
 board(x,1.979,.42,.911,.451,.769,'Indigo')
 for j in range(3):
  z=.182+.253*j
  board(x,1.729,z,.838,.048,.207,'Seafoam' if j==2 else 'Pacific')
  board(x,1.68,z,.267,.044,.035,'Brass')
for x in [-1.353,-.48,.46,1.321]:
 board(x,1.956,.439,.081,.348,.789,'Blackwood')
for z in [.117,.443]:board(.0,1.959,z,3.291,.408,.051,'Cane')
board(.0,1.909,.822,5.121,.577,.088,'WorkTop')
board(.0,1.636,.792,5.141,.053,.069,'RawPlank')
for x in [-.89,.952]:worlditem('Tray',x,1.941,.148,0.,.688)
worlditem('Lockbox',-.204,1.919,.476,.017,.683)
worlditem('Tools',-1.42,1.884,.866,.067,.873)
for i in range(4):
 x=-2.371+.163*i
 tube((x,1.914,.966),Z,.072,.191,['Kite','Pollen','Faded','OldRed'][i])
 for z in [.878,1.067]:tube((x,1.914,z),Z,.076,.013,'Zinc')
 tube((x,1.914,.948),Z,.073,.052,'Flour')
for x,y,k,r in [(-.863,1.981,'OldRed',.039),(-.914,1.826,'Pacific',.051),(-.763,1.896,'Bottle',.044),(.049,1.991,'OldRed',.034),(.133,1.946,'Pacific',.036)]:bottle(x,y,.866,k,r)
# Pins, templates, clamps and a carpenter's square next to a corkboard.
board(1.316,2.095,1.743,1.955,.084,1.313,'Cane')
for s in [-1,1]:
 board(1.316+.988*s,2.031,1.743,.074,.061,1.367,'Indigo')
 board(1.316,2.031,1.743+.656*s,1.971,.077,.074,'Indigo')
for i in range(4):
 x=.628+.44*i
 for j in range(3):
  tube((x+.05*j,2.021,1.169),Y,.012,.018,'Brass',10)
worlditem('Conch',-.378,1.864,.862,.459,1.363)
worlditem('Conch',.353,1.926,.857,-.907,.713)
for j in range(4):
 x=.94+j*.281
 board(x,1.642,.774,.042,.013,.067,'Rosewood')
 tube((x,1.632,.774),Y,.009,.013,'Brass',8)
for j in range(3):
 board(1.297+j*.016,1.859,.885+j*.046,.476,.351,.039,['Pollen','Seafoam','OldRed'][j])
for px in [1.844,1.953]:
 board(px,1.927,.922,.076,.075,.103,'Rafter')
 for j in range(6):
  dx=craft_var(-.029,.029)
  rod((px+dx,1.936,.917),(px+dx*2.311,1.933,craft_var(1.037,1.179)),.006,['Cedar','Pollen','Faded'][j%3],7)
cup(.646,1.816,.864,'Cup')
# Off-cut rack below the slatted window. Paddles and waist-high sideboard.
board(2.421,.0,.394,.337,2.36,.74,'Lagoon')
board(2.373,.0,.81,.528,2.479,.094,'RawPlank')
for j in range(4):
 yy=(j-1.5)*.566
 board(2.234,yy,.421,.083,.526,.591,'Pacific')
 board(2.183,yy,.698,.05,.139,.028,'FrameBronze')
# Pigments, a rag and brushes clustered by the light.
for i,(xx,yy,r,h) in enumerate([(2.459,-.947,.064,.188),(2.256,-.823,.059,.172),(2.374,-.621,.061,.157),(2.431,.643,.057,.146),(2.305,.848,.071,.203),(2.534,.948,.057,.136)]):
 col=['Flour','Pollen','OldRed','Seafoam','Carbon','OldRed'][i]
 tube((xx,yy,.857+h/2),Z,r,h,col,19)
 for z in [.864,.851+h]:tube((xx,yy,z),Z,r+.002,.011,'Zinc',18)
 tube((xx,yy,.857+h*.459),Z,r+.001,.053,'Flour',19)
 if i in (0,4):
  tube((xx,yy,.858+h),Z,r*.858,.007,'Blackwood',17)
  for j in range(5):
   a=V((xx,yy,.904))
   b=V((xx+craft_var(-.041,.039),yy+craft_var(-.072,.083),1.194+craft_var(-.076,.086)))
   rod(a,b,.006,'Cane',7);rod(b,b+(b-a)*.143,.009,'Rafter',7)
for i in range(3):box((2.303,-.031,.879+.044*i),(.287,.468,.043),['Oyster','Indigo','Wattle'][i],.018,(0.,0.,.062-i*.096))
# Sections of fin blanks at various stages of shaping beside the louver.
for i in range(5):
 x=-2.519+i*.135
 q=-.111+.142*i
 h=.807+.086*i
 board(x,1.128,.104,.083,.15,.197,'Indigo')
 beam((x,1.117,.089),(x-.141,1.23,h),(.086,.048),'Cane' if i%2 else 'RawPlank')
board(-2.282,1.108,.411,.78,.068,.071,'Indigo')
board(-2.247,1.114,.176,.814,.064,.067,'RawPlank')
# A pair of suspended enamel lamps with brass shade rings.
for x,y in [(-1.28,-.841),(1.322,1.303)]:
 board(x,y,3.228,.082,.791,.099,'Rafter')
 rod((x,y,3.235),(x,y,2.334),.011,'Black',9)
 sweep([(x,y,2.362),(x,y,2.264),(x,y,2.176),(x,y,2.034)],[.056,.058,.169,.217],'Lagoon',24)
 tube((x,y,2.041),Z,.202,.009,'Oyster',32)
 ring((x,y,2.035),.218,.014,'Brass',Z,30,7)
 roundish((x,y,2.012),(.073,.073,.086),'Bulb',n=16,vn=9)
# Suspended ventilator. Only blades and the lower cup turn.
tube((0.,0.,2.419),Z,.026,.354,'Blackwood')
tube((0.,0.,2.561),Z,.116,.11,'Lagoon')
tube((0.,0.,2.288),Z,.133,.107,'Lagoon')
ring((0.,0.,2.237),.137,.011,'Brass',Z,32,8)
frame('Ventilator')
tube((0.,0.,0.),Z,.156,.086,'Indigo',36)
tube((0.,0.,-.043),Z,.096,.033,'Brass',30)
for j in range(4):
 a=j*pi*.5
 d=V((cos(a),sin(a),0))
 box(d*.178,(.197,.067,.024),'Brass',.009,(0,0,a))
 box(d*.519,(.641,.132,.029),'RawPlank',.014,(.132,0,a))
 box(d*.792,(.039,.137,.033),'Indigo',.005,(.132,0,a))
 for r in [.227,.284]:tube(d*r-V(Z)*.018,Z,.009,.017,'Brass',9)
in_room()

# Small three-legged stool, turned seat and banding, next to the work stand.
sx,sy=-1.882,-.746
tube((sx,sy,.497),Z,.213,.069,'RawPlank',28)
tube((sx,sy,.533),Z,.193,.026,'Cane',30)
ring((sx,sy,.497),.205,.012,'Brass',Z,32,7)
ring((sx,sy,.211),.174,.013,'Iron',Z,32,6)
for i in range(3):
 t=i*tau/3.+.233
 a=(sx+.196*cos(t),sy+.196*sin(t),.012)
 b=(sx+.119*cos(t),sy+.119*sin(t),.482)
 rod(a,b,.027,'Blackwood',12)
 tube((b[0],b[1],.548),Z,.011,.006,'Brass',9)
rattan(-2.208,-1.69,.019,.212,.472)
for i in range(4):
 x=-2.211+.089*cos(i*2.39)
 y=-1.686+.089*sin(i*2.39)
 h=.83+craft_var(-.181,.239)
 end=V((x+(x+2.208)*.53,y+(y+1.69)*.549,h))
 rod((x,y,.387),end,.052,['Cane','FabricBlue','FabricOrange','Oyster'][i],18)
 tube(end,Z,.027,.013,'Blackwood',14)
 ring((x,y,.548),.057,.011,'Flour',Z,17,5)
worlditem('FernA',-2.143,-1.895,.049,.79,.611,1.16)


"""Shore cottages. Modular shutters and verandas, barrel gutters, hand-painted bows and thatch."""
for k,c in {'Thatch':'a77c51','Rafter':'523b2b','ReedDark':'805331','ReedLight':'cca66e','Wattle':'b79063','Blackwood':'48342e','PortGlass':'17363c','Curtain':'d6c6a9','AmberGlass':'e59158','ClayRed':'b24830','Seafoam':'79a098','Tobacco':'916444','Oyster':'e8d9b8','Pollen':'ce8d3e','Indigo':'244752','HotCoral':'c35439','BoardWax':'f5ddb3','Cedar':'944931','Bougainvillea':'be1f62','BloomShadow':'681726','Kite':'275766','Bunting':'eed4a7','PalmFlag':'c04d32','LagoonGlass':'327781','LampWarm':'fec379','Paper':'efd19e','ScuffedRed':'934234','SlateTin':'5c736e','LightTin':'b2b3a5','Vine':'456027','Cane':'976a3f','SunsetOrange':'db6d2d','Bone':'e5ca87','BoneInk':'d7ae7b','Pacific':'42706c','Rosewood':'612f20','SailStitch':'d4ae69','RawPlank':'977145','Hammock':'edd4a1'}.items():mat(k,c)
homer=random.Random(6523)
hu=homer.uniform
def worlditem(name,x,y,z,angle=0.,scale=1.,hue=1.,tx=0.,ty=0.):
 pt=global_pos+global_R@V((x,y,z))
 a=atan2(global_R[1][0],global_R[0][0])
 place(name,*pt,a+angle,scale,hue,tx,ty)
def panel(a,b,c,d,k,wx=1.,wy=1.,light=1.):
 emit([a,b,c,d],[(0,1,2,3)],k,[[(0,0),(wx,0),(wx,wy),(0,wy)]],False,light)
def vase(x,y,z,r,h,flag=0):
 sweep([(x,y,z+h*f) for f in [0,.071,.755,.837,.92,.986,1.]],[r*f for f in [.66,.74,.928,1.,1.,.972,.863]],'Pot' if flag%2 else 'Indigo',16)
 ring((x,y,z+h*.817),r*.963,.011,'Oyster',Z,20,5)
 tube((x,y,z+h*.955),Z,r*.861,.011,'Soil')
 worlditem(['FernA','CalatheaA','ArumB','FernC'][flag%4],x,y,z+h*.91,hu(-3,3),r*4.83,1.21,.16)
 for i in range(4):
  a=i*2.39
  worlditem(['Bloom2','Bloom3','Bloom4'][i%3],x+cos(a)*r*.458,y+sin(a)*r*.459,z+h*.927,a,r*hu(3.49,5.67),1.,hu(-.39,.49))
def planter(x,y,z,w):
 for s in [-1,1]:
  board(x,y+s*.124,z,w,.049,.186,'RawPlank',.004)
  board(x+s*w*.482,y,z,.04,.247,.184,'Oak',.006)
  board(x+s*w*.354,y,z,.042,.305,.217,'Iron',.003)
 board(x,y,z+.055,w-.02,.222,.019,'Soil',0)
 for j in range(int(w/.199)):
  xx=x-w*.469+j*.199
  worlditem('CalatheaD',xx,y,z+.058,hu(-3,3),hu(1.03,1.47))
  worlditem('Bloom'+str(1+j%4),xx,y+hu(-.063,.061),z+.061,hu(-3,3),hu(.766,1.146),1.04,hu(-.16,.45))
def ornament(x,y,z,r,trim='Oyster'):
 # A slatted sunburst around the ventilated attic opening.
 tube((x,y,z),Y,r,.058,'Blackwood',32)
 ring((x,y-.052,z),r,.034,trim,Y,32,8)
 ring((x,y-.094,z),r*.716,.012,'Pollen',Y,32,6)
 for j in range(-4,5):
  h=r*j/5.
  board(x,y-.064,z+h,sqrt(r*r-h*h)*1.747,.051,r*.098,trim,.004)
 for j in range(15):
  a=(j+.5)*pi/15.
  start=.067+r
  end=start+r*.43*(1 if j%2==0 else .533)
  beam((x+start*cos(a),y-.062,z+start*sin(a)),(x+end*cos(a),y-.062,z+end*sin(a)),(.036,.024),'Pollen',0)
def board_art(pos,height,width,roll,primary,second,design):
 # Thin laminated surfboards, with pin lines, bent tips and centred painted motifs.
 p=V(pos)
 R=M.Rotation(roll,3,'Y')
 def profile(t):
  return width*.5*math.sin(pi*t*.977+.05)**.488*(1.-t*.086)
 def pt(t,q,depth):
  return p+R@V((q*profile(t),.132*t**6+.037*(1.-t)**4+depth,height*t))
 n=32
 for i in range(n):
  a=i/n;b=(i+1)/n
  col=second if i in ([7,8,10,26,27,28] if design else [2,3,4,5,21,22,24]) else primary
  for s in [-1,1]:
   panel(pt(a,s,.037),pt(b,s,.037),pt(b,s,-.035),pt(a,s,-.035),'RawPlank',.1,.2)
   panel(pt(a,s*.938,-.036),pt(b,s*.938,-.036),pt(b,s,-.036),pt(a,s,-.036),second)
  panel(pt(a,-1,.037),pt(b,-1,.037),pt(b,1,.037),pt(a,1,.037),primary)
  panel(pt(a,-1,-.035),pt(b,-1,-.035),pt(b,1,-.035),pt(a,1,-.035),col)
  panel(pt(a,-.028,-.039),pt(b,-.028,-.039),pt(b,.028,-.039),pt(a,.028,-.039),'Cedar')
 for k in range(3):
  f=.45+k*.046
  panel(pt(f,0,-.043),pt(f+.071,.503,-.043),pt(f+.083,.513,-.043),pt(f+.016,0,-.043),second)
  panel(pt(f,0,-.043),pt(f+.071,-.503,-.043),pt(f+.083,-.513,-.043),pt(f+.016,0,-.043),second)
def plantation_window(x,y,z,w,h,trim,shutter=True):
 board(x,y,z,w+.117,.074,h+.137,'Blackwood',.007)
 board(x,y-.046,z,w,.036,h,'PortGlass',.003)
 for s in [-1,1]:
  board(x+w*.5*s,y-.079,z,.078,.099,h+.11,trim)
  board(x,y-.071,z+h*.5*s,w+.167,.123,.082,trim)
  board(x+w*.333*s,y-.089,z,.033,.039,h,'Oyster',.002)
  if shutter:
   # Raised frames and individual shutter slats, slightly proud of the wall.
   c=x+s*(w*.5+.26)
   board(c,y-.062,z,.377,.051,h+.043,'Blackwood')
   for k in [-1,1]:
    board(c+k*.166,y-.121,z,.046,.069,h+.056,trim,.004)
    board(c,y-.124,z+k*h*.488,.351,.062,.074,trim,.005)
   for j in range(11):
    box((c,y-.119,z+(j-5)*h*.079),(.281,.054,h*.077),trim,.002,(.36,0,0),bright=hu(.69,1.))
   for j in [-1,1]:board(c,y-.157,z+j*h*.34,.269,.012,.024,'Iron',.002)
 board(x,y-.149,z-h*.5-.046,w+.217,.283,.064,'RawPlank')
 board(x,y-.079,z,.046,.083,h,'Oyster',.003)
 board(x,y-.097,z+h*.091,w,.056,.043,'Oyster',.002)
 board(x,y-.123,z+h*.5+.061,w+.292,.255,.063,trim,.004)
def door(x,y,z,paint,trim):
 board(x,y,z+1.068,1.169,.087,2.136,'Blackwood')
 for j in range(7):
  box((x+(j-3)*.147,y-.047,z+1.009),(.143,.056,2.032),paint,.003,bright=hu(.71,1.03))
 for s in [-1,1]:
  board(x+s*.561,y-.097,z+1.039,.098,.142,2.13,trim,.004)
  board(x+s*.471,y-.092,z+1.019,.089,.056,2.02,paint,.003)
  board(x,y-.126,z+.124+(s+1)*.349,.97,.059,.089,paint,.003)
 board(x,y-.094,z+2.112,1.292,.136,.114,trim,.005)
 board(x,y-.091,z+1.474,.857,.039,.895,'PortGlass',.007)
 for s in [-1,1]:
  board(x+s*.412,y-.123,z+1.477,.044,.061,.936,'RawPlank',.003)
  board(x,y-.133,z+1.476+s*.459,.868,.055,.048,'RawPlank',.004)
  board(x+s*.136,y-.133,z+1.472,.018,.032,.875,trim,.003)
 board(x,y-.135,z+1.491,.791,.031,.023,trim,.002)
 board(x,y-.128,z+.054,1.06,.062,.083,'Brass',.005)
 board(x+.392,y-.145,z+.934,.061,.035,.152,'Blackwood')
 tube((x+.391,y-.188,z+.93),Y,.034,.085,'Brass')
 roundish((x+.391,y-.25,z+.929),(.048,.039,.055),'Brass')
 for h in [.297,1.69]:
  tube((x-.51,y-.135,z+h),Z,.021,.146,'Iron')
  board(x-.407,y-.134,z+h,.211,.017,.041,'Iron',.003)
def awning(x,y,z,w,depth,rise,k):
 # Lean-to roof falling toward the water, with exposed rafters and a rolled gutter.
 for i in range(round(w/.123)+1):
  xx=x-w*.5+i*w/round(w/.123)
  beam((xx,y,z),(xx,y-depth,z-rise),(.04,.035),k,.003)
 panel((x-w*.5,y,z),(x+w*.5,y,z),(x+w*.5,y-depth,z-rise),(x-w*.5,y-depth,z-rise),k,w*.52,depth*.72)
 board(x,y-depth,z-rise-.062,w+.089,.097,.142,'RawPlank')
 rod((x-.5*w,y-depth-.061,z-rise+.013),(x+.5*w,y-depth-.061,z-rise+.013),.041,'TinDark',12)
 for s in [-1,1]:
  beam((x+s*w*.499,y,z-.063),(x+s*w*.499,y-depth,z-rise-.063),(.121,.124),'Oyster')
 for i in range(9):
  xx=x+(i-4)*w*.121
  beam((xx,y,z-.081),(xx,y-depth,z-rise-.081),(.062,.085),'Spar')
def thatch(x,y,w,d,e,h):
 # Hipped pandanus roof, stacked overlapping bundles with ragged eaves.
 half=max(.19,(w-d)*.5)
 corners=[V((x+xx*w*.5,y+yy*d*.5,e)) for xx,yy in [(-1,-1),(1,-1),(1,1),(-1,1)]]
 top=[V((x+xx*half,y,e+h)) for xx in [-1,1,1,-1]]
 for i in range(4):
  a=corners[i];b=corners[(i+1)%4];ta=top[i];tb=top[(i+1)%4]
  normal=(b-a).cross(ta-a).normalized()
  beam(a,ta,(.136,.174),'Spar')
  beam(a,b,(.145,.17),'Blackwood')
  for j in range(9):
   t=j/9.
   x0=a.lerp(ta,t);x1=b.lerp(tb,t)
   x2=b.lerp(tb,(j+1)/9.);x3=a.lerp(ta,(j+1)/9.)
   depth=.129
   bot=normal*depth
   for k in range(2):
    if k==0:panel(x0,x1,x1+bot,x0+bot,'Thatch',.124,(x0-x1).length*.478)
    else:panel(x0+bot,x1+bot,x2+normal*.037,x3+normal*.037,'Thatch',.161,(x0-x1).length*.594,hu(.77,1.117))
  for j in range(int((a-b).length*27.)):
   p=a.lerp(b,hu(.0,1.))+normal*.079
   q=p.lerp(ta.lerp(tb,hu(.0,1.)),.086)
   e0=p+(p-q).normalized()*hu(.03,.233)-V(Z)*hu(.068,.246)
   vec=(b-a).normalized()*hu(.012,.036)
   panel(e0-vec*.77,e0+vec*.89,q+vec,q-vec,homer.choice(['ReedLight','ReedDark','Thatch']),.09,.21)
  sweep([a+normal*.178,ta+normal*.11],.083,'ReedDark',10)
 rod(top[0],top[1],.159,'ReedDark')
 for x0 in [x-half,x+half]:
  tube((x0,y,e+h+.171),Z,.068,.51,'Oak')
def railing(x,y,z,w,trim):
 for h in [.145,.802]:board(x,y,z+h,w,.089,.094,trim,.004)
 board(x,y,z+.871,w+.046,.147,.05,'RawPlank',.01)
 for i in range(round(w/.211)):
  board(x-w*.5+(i+.5)*w/round(w/.211),y,z+.476,.054,.047,.641,trim,.003)
def angle_brace(x,y,z,k):
 for s in [-1,1]:beam((x,y,z-.582),(x+s*.466,y,z-.084),(.082,.083),k,.004)
def balcony(x,y,z,w,h,trim,accent,deep=1.236):
 n=round(deep/.164)
 for i in range(n):
  board(x,y-deep*(i+.5)/n,z-.039,w+.283,deep/n-.006,.078,'Porch',.005)
 board(x,y-deep+.028,z-.122,w+.279,.079,.173,'Blackwood')
 for xx in [x-w*.474,x+.017*w,x+w*.443]:
  board(xx,y-deep+.12,z+h*.429-.099,.139,.129,h*1.032,trim)
  board(xx,y-deep+.12,z+.297,.164,.162,.597,accent)
  for t in [.634,h*.738,h*.818]:board(xx,y-deep+.12,z+t,.171,.171,.049,accent,.004)
  angle_brace(xx,y-deep+.12,z+h*.924,trim)
  board(xx,y-.3,z-.641,.206,.206,1.166,'Spar')
 for i in [-1,1]:
  board(x+w*i*.461,y-deep+.116,z-.782,.178,.174,1.407,'Spar')
 railing(x-.229*w,y-deep+.119,z,w*.496,trim)
 railing(x+.386*w,y-deep+.118,z,w*.112,trim)
 board(x,y-deep+.119,z+h*.922,w+.126,.159,.128,trim)
 for j in range(3):
  board(x+w*.187,y-deep-.079-j*.236,z-.114-j*.151,w*.314,.269,.138,'Porch',.005)
  board(x+w*.187,y-deep-.178-j*.236,z-.215-j*.151,w*.309,.036,.212,'RawPlank',.004)
 for t in [-1,1]:
  xs=x+w*(.187+t*.123)
  beam((xs,y-deep-.656,z-.487),(xs,y-deep+.094,z-.052),(.126,.158),'Blackwood')
  board(xs,y-deep-.563,z-.641,.121,.121,.523,'Spar')
  for j in range(3):tube((xs,y-deep-.091-.236*j,z-.043-j*.151),Z,.011,.006,'Iron',7)

def dwelling(index,x,y,a,w,d,h,skin,tin,trim,accent):
 frame('Village'+str(index),(x,y,0.),a)
 front=-d*.5
 z=.864
 upper=z+h
 # Posts, skirt and a floor raised above blowing sand.
 board(0,0,z-.084,w+.27,d+.227,.16,'Spar')
 for i in [-1,0,1]:
  for j in [-1,0,1]:board(w*i*.467,d*j*.457,z*.35,.217,.217,z*1.287,'Spar')
 for sign in [-1,1]:
  for i in range(3):
   board(sign*w*.474,0,z-.229-i*.167,.077,d,.126,'RawPlank',.004)
   board(0,front*sign,z-.229-i*.167,w,.077,.126,'RawPlank',.004)
  for sy in [-1,1]:board(sign*w*.5,sy*d*.5,z+h*.5,.151,.153,h+.092,trim)
 # Lap siding and shadow reveals. Window boards are set proud of the surface.
 count=round(h/.177)
 for j in range(count):
  height=z+(j+.5)*h/count
  color=accent if j<2 and index in [1,3,5] else skin
  for sign in [-1,1]:
   side_tone=hu(.788,1.012)
   facade_tone=hu(.827,1.021)
   if index==2 and j>=5 and j<12:
    for edge in [-1,1]:
     box((sign*w*.5,edge*(d*.25+.485),height),(.094,d*.5-.967,h/count-.001),color,.003,(0,sign*.044,0),bright=side_tone)
   else:box((sign*w*.5,0,height),(.094,d-.068,h/count-.001),color,.003,(0,sign*.044,0),bright=side_tone)
   if index==2 and sign==1 and j<13:
    # Shaping room. A broad doorway and an unglazed window frame the lagoon.
    for left,right in ([(-w*.5,.087),(2.046,w*.5)] if j<5 else [(-w*.5,-2.324),(-.231,.087),(2.046,w*.5)]):
     box(((left+right)*.5,front,height),(right-left,.093,h/count-.001),color,.003,(.035,0,0),bright=facade_tone)
   else:box((0,front*sign,height),(w-.073,.093,h/count-.001),color,.003,(sign*.035,0,0),bright=facade_tone)
 # Weatherproof jalousies, handles, and window overhangs.
 for s in [-1,1]:
  xw=s*(w*.5+.077)
  if index!=2:board(xw,0,z+1.436,.033,1.924,1.191,'PortGlass')
  for sy in [-1,0,1]:board(xw+s*.064,sy*.988,z+1.436,.124,.091,1.253,trim,.004)
  for j in range(10):
   box((xw+s*.048,0,z+.899+j*.118),(.064,1.941,.091),accent,.003,(0,s*.419,0),bright=hu(.69,1.013))
  board(xw+s*.092,0,z+.779,.242,2.139,.073,'RawPlank')
  board(xw+s*.142,0,z+2.129,.439,2.481,.082,trim)
  for dy in [-.93,.93]:
   beam((xw+s*.029,dy,z+1.836),(xw+s*.303,dy,z+2.112),(.061,.062),'Blackwood')
  # Downspout, collars and a kick-out above a cistern.
  xx=s*(w*.5+.107);yy=front+.342
  sweep([(xx,yy,.567),(xx,yy+.226,.683),(xx,yy+.271,.823),(xx,yy+.271,upper-.356),(xx+s*.322,yy+.271,upper-.138),(xx+s*.322,yy+.271,upper+.054)],.044,'TinDark',11)
  for hh in [.876,1.991,upper-.51]:tube((xx,yy+.271,hh),Z,.05,.058,'Iron')
  if index in [2,4,5]:
   board(xx+s*.107,.668,z+.539,.324,.351,.399,'Indigo' if index==2 else 'TinDark')
   for dh in [-1,1]:board(xx+s*.267,.668,z+.539+.178*dh,.051,.37,.025,'Iron')
   sweep([(xx+s*.136,.846,z+.53),(xx+s*.136,1.195,z+.53),(xx+s*.136,1.312,z+.662),(xx+s*.136,1.312,upper-.074)],.013,'Iron',7)
 deep=[1.28,1.44,.994,1.168,1.433,.964][index]
 if index!=2:
  plantation_window(-w*.207,front-.071,z+1.437,min(w*.311,1.727),1.212,accent,index!=3)
  door(w*.193,front-.073,z,accent,trim)
 else:
  for i in range(29):hu(0.,1.)
 balcony(0,front,z,w,2.444,trim,accent,deep)
 if index in [0,3]:
  thatch(.0,-deep*.23,w+1.314,d+deep*1.25,upper-.088,w*.379)
 else:
  rise=[1.56,1.671,1.46,1.61,1.957,1.317][index]
  for sy in [-1,1]:
   for i in range(13):
    width=w*(1-(i+.124)/13)
    board(0,front*sy,upper+(i+.36)*rise/13,width,.136,rise/13+.006,skin,.002)
   board(0,front*sy,upper-.033,w+.172,.193,.154,trim)
  roof(0.,0.,w+.937,d+.94,upper+.063,rise,tin,False)
  for s in [-1,1]:beam((s*w*.572,front-.169,upper-.037),(0,front-.169,upper+rise+.08),(.137,.186),trim,.005)
  ornament(.0,front-.088,upper+rise*.386,.293 if index==4 else .246,trim)
  if index==4:
   thatch(.0,front-deep*.382,w+.69,deep+1.05,z+2.282,1.091)
   planter(-1.32,front-deep-.036,z+.839,1.734)
  else:awning(.0,front+.18,z+2.593,w+.567,deep+.542,.423,tin)
 if index!=2:lamp(.071,front-.793,z+2.128)
 for dx in [-w*.478,.429*w]:
  py=front-deep+.328
  vase(dx+(.36 if dx<0 else -.42),py,z,.203,.276,index%4)
 if index in [2,4,5]:
  worlditem('Chair',-w*.312,front-.523,z,.274,.92)
  worlditem('Chair',-w*.096,front-.64,z,-.288,1.)
  table_x=-w*.196
  tube((table_x,front-.753,z+.299),Z,.038,.598,'Blackwood')
  tube((table_x,front-.753,z+.612),Z,.297,.044,'RawPlank',24)
  cup(table_x+.103,front-.736,z+.634,'Cup',.044)
  bottle(table_x-.127,front-.872,z+.634,'Bottle')
  worlditem('Bunch',table_x,front-.627,z+.641,-.619,.792)
 if index==2:
  board_art((-w*.422,front-deep-.286,.34),2.014,.496,-.173,'HotCoral','BoardWax',1)
  board_art((-w*.328,front-deep-.324,.34),1.764,.421,-.259,'Oyster','Indigo',0)
  board_art((-w*.207,front-deep-.361,.34),1.821,.47,-.142,'Kite','Pollen',1)
  planter(-.321,front-deep-.023,1.733,.727)
 if index==5:
  for i in range(2):
   worlditem('Tray',-.222+i*.52,front-.663,z,.131,.944)
 if index in [4,1]:
  # Loft vent, paired tie rods and visible tensioning hardware.
  for s in [-1,1]:
   beam((s*w*.429,front-.119,upper+.092),(s*w*.247,front-.119,upper+.571),(.069,.067),'Oyster')
   for j in range(3):tube((s*w*.427,front-.151,upper-.081+j*.091),Y,.024,.044,'Brass')
frame('Village')
for idx,args in enumerate([
 (-12.114,23.174,.218,5.756,4.59,2.92,'Pacific','SlateTin','Oyster','ClayRed'),
 (-19.08,27.53,-.281,5.981,5.531,3.396,'Pollen','RustTin','Oyster','Indigo'),
 (10.585,26.975,-.164,5.414,4.55,2.623,'Oyster','SlateTin','Oyster','Lagoon'),
 (17.588,27.12,.148,5.087,4.539,2.58,'ClayRed','LightTin','Oyster','Seafoam'),
 (.108,31.482,-.099,6.626,5.17,3.346,'Pacific','RustTin','Oyster','ClayRed'),
 (-5.691,25.994,-.112,5.04,5.72,2.826,'Seafoam','SlateTin','Oyster','Indigo')]):
 dwelling(idx,*args)
# Items waiting to dry on the sheltered side of the beach house.
frame('Village2',(10.585,26.975,.0),-.164)
for xx,yy in [(-2.87,.45),(-2.924,-1.69)]:
 board(xx,yy,1.511,.071,.074,2.31,'Spar')
board(-2.94,-.55,2.604,.117,2.35,.098,'Spar')
frame('Village')


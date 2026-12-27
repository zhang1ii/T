"""The quay is a working place. Signs, shade, the motor workshop and navigational marks."""
for tag,c in {'DeepInk':'143e43','SignCream':'e6c891','SignOchre':'d79740','SignFlame':'d65335','SignReef':'216563','SeaBlue':'2c6488','BottleGreen':'284d37','Blade':'736d5b','FrameBronze':'c78235','Mineral':'afbdb5','TorchRed':'c64324','WaxWhite':'ece1b8','Enamel':'26424b','Pith':'d8ad71','RubberDark':'252827','ChalkDust':'c1b89c','WorkTop':'734c2e','DropCloth':'bdb19a','Mesh':'ad9368','Balloon':'d64c32','Bleached':'d1b472','WetFloat':'9c3327','DoorBlue':'32626b','Warehouse':'404441','Parasol':'c64d2b','Hemp':'976e3f','Rudder':'4e7047','Trimming':'973128','Sewn':'f4e3b2','Prime':'f8cf77'}.items():mat(tag,c)
def pennants(a,b,number,sag,flags=True):
 a=V(a);b=V(b)
 def path(t):return a.lerp(b,t)-V(Z)*sag*4.*t*(1.-t)
 sweep([path(i/40.) for i in range(41)],.0072,'Black',7)
 colors=['PalmFlag','Bunting','Kite','Bunting','PalmFlag','SailStitch']
 for j in range(number):
  c=(j+.5)/number
  p=path(c)
  if not flags or j%3==2:
   sweep([p,p-V(Z)*.076],[.017,.024],'Black',9)
   roundish(p-V(Z)*.109,(.041,.041,.063),'Bulb',n=10,vn=7)
   continue
  h=hu(.33,.56)
  r=min(.41/number,.178/(b-a).length)
  vs=[];fs=[];uv=[]
  for i in range(5):
   t=i/4.
   q=V((.173*t**1.52,-.082*t+.074*sin(t*4.11),-t*h))
   for s in [-1,1]:
    vs.append(path(c+r*s*(1.-.978*t))+q)
   if i:
    k=i*2
    fs.append((k-2,k-1,k+1,k))
    uv.append([(0,1.25-t),(1,1.25-t),(1,1.-t),(0,1.-t)])
  emit(vs,fs,colors[j%6],uv,True)
def globe(x,y,z):
 sweep([(x,y,z),(x,y-.036,z+.076),(x,y-.143,z+.104),(x,y-.326,z+.118),(x,y-.389,z+.087),(x,y-.417,z+.036),(x,y-.418,z-.035)],.018,'Iron',9)
 sweep([(x,y-.421,z+.02),(x,y-.421,z-.031),(x,y-.421,z-.094),(x,y-.421,z-.132)],[.044,.067,.141,.184],'Enamel',24)
 ring((x,y-.421,z-.135),.184,.011,'Brass',Z,24,7)
 roundish((x,y-.421,z-.137),(.094,.094,.069),'Bulb',n=16,vn=8)
 tube((x,y-.421,z-.141),Z,.14,.012,'Bulb',20)
def life_buoy(x,y,z,R):
 # A cork ring, corded grab lines and four broad painted bands.
 p=V((x,y,z))
 for i in range(8):
  s=pi*(i-.5)/4.
  def at(t,r=R):
   return p+V((r*cos(t),0,r*sin(t)))
  sweep([at(s+j*pi/40.) for j in range(11)],R*.234,'WaxWhite' if i%2==0 else 'TorchRed',12,cap=False)
 for i in range(4):
  s=i*pi*.5
  def at(t,r):
   return p+V((r*cos(t),-.021,r*sin(t)))
  sweep([at(s+t*pi/32.,R*(1.189+.181*sin(pi*t/16.))) for t in range(17)],.011,'Rope',7)
  beam(at(s,R*.841)-V(Y)*R*.159,at(s,R*1.152)-V(Y)*R*.159,(.021,.031),'Line',0)
def louver_sign(x,y,z,w,h,body,trim):
 board(x,y,z,w+.077,.091,h+.077,'Blackwood')
 for j in range(5):
  box((x,y-.069,z+(j-2.)*h/5.),(w,.072,h/5.-.001),body,.003,bright=hu(.831,1.031))
 for s in [-1,1]:
  board(x,y-.107,z+s*(h*.5-.028),w-.044,.013,.024,trim,.001)
  board(x+(w*.5-.029)*s,y-.108,z,.024,.013,h-.043,trim,.001)
  for t in [-1,1]:
   tube((x+s*(w*.5-.096),y-.112,z+t*(h*.5-.097)),Y,.019,.018,'Brass',9)
def line_paint(points,r,k):sweep(points,r,k,7,cap=False)
def sail_mark(x,y,z,r):
 # Repeating carved sun and twin-sail emblem on a brass-rimmed shield.
 tube((x,y,z),Y,r,.055,'DeepInk',44)
 ring((x,y-.034,z),r,.023,'FrameBronze',Y,44,7)
 ring((x,y-.039,z),r*.866,.007,'SignCream',Y,44,6)
 tube((x+r*.434,y-.044,z+r*.337),Y,r*.18,.017,'SignOchre',24)
 def emblem(pts,tag,off):
  v=[(x+r*a,y-off,z+r*b) for a,b in pts]
  emit(v,[tuple(range(len(v)))],tag)
 emblem([(-.55,-.211),(.441,-.211),(.694,-.143),(.424,-.349),(-.398,-.349)],'SignFlame',.066)
 emblem([(-.663,-.131),(-.078,.62),(-.078,-.084)],'SignCream',.068)
 emblem([(.024,-.096),(.024,.544),(.438,-.096)],'SignCream',.068)
 for m in range(2):
  line_paint([(x+(i-6)*r*.078,y-.063,z-r*(.452+m*.105)+r*.039*sin(i*.871+m)) for i in range(13)],.007,'SignCream')
def propeller(x,y,z,r):
 hub=V((x,y,z))
 for k in range(3):
  a=k*tau/3.
  q=M.Rotation(a,3,'Y')
  vs=[];fs=[]
  for j in range(11):
   t=j/10.;w=r*(.112+.221*(sin(pi*t)**.562))
   c=hub+q@V((r*t*t*.216,0,r*(.035+t*.856)))
   for i in range(4):
    s=i/3.*2.-1.
    vs.append(c+q@V((w*s,-w*s*(.691-.492*t)-.18*w*(1.-s*s),-.287*r*s*s*t**3)))
    if i*j:
     n=j*4+i
     fs.append([n-5,n-4,n,n-1])
  emit(vs,fs,'Brass',sm=True)
 tube(hub,Y,.164*r,.527*r,'Brass')
 tube(hub-V(Y)*(.32*r),Y,.119*r,.174*r,'Iron',7)
def fender(x,y,z,r,tag):
 sweep([(x,y,z+d*r) for d in [0,.16,.41,1.3,1.75,2.,2.15,2.4]],[r*a for a in [.49,.75,.961,1.,.88,.621,.27,.15]],tag,19)
 for d in [.51,.786]:tube((x,y,z+d*r),Z,r*1.012,r*.187,'WaxWhite',18)
 ring((x,y,z+r*2.559),r*.204,r*.084,'Black',Y,12,6)
def rattan(x,y,z,r,h):
 sweep([(x,y,z),(x,y,z+h*.673),(x,y,z+h*.942),(x,y,z+h)],[r*.758,r,r*1.046,r*.913],'Cane',20)
 for i in range(13):
  f=(i+.5)/13.
  ring((x,y,z+f*h),r*(.778+.299*min(1.,f*1.39)),h*.042,'Hemp' if i%3==0 else 'Bleached',Z,17,5)
 tube((x,y,z+h),Z,.888*r,.012,'Blackwood',17)
 for j in range(12):
  d=V((cos(j*tau/12.),sin(j*tau/12.),0))
  sweep([V((x,y,z+h*f))+d*r*(.783+.311*min(1.,f*1.49)) for f in [0,.723,1.01]],.007,'Cane',5)
def canoe_paddle(p,h,a,tag):
 p=V(p)
 r=M.Rotation(a,3,'Y')
 c=lambda t:p+r@V((0,0,t*h))
 rod(c(.121),c(.971),.022,'Cedar',11)
 roundish(c(.974),(.069,.034,.033),'RawPlank',(0,a,0),12,7)
 vs=[]
 for t,w in [(0,.059),(.021,.071),(.146,.083),(.218,.063),(.284,.018)]:
  for s in [-1,1]:vs.append(c(t)+r@V((w*s,0,0)))
 emit(vs,[(0,1,3,2),(2,3,5,4),(4,5,7,6),(6,7,9,8)],[tag,tag,'Oyster',tag])
frame('Fittings')
louver_sign(-3.522,9.363,3.126,4.413,.694,'DeepInk','SignOchre')
sail_mark(-5.279,9.218,3.125,.299)
for x in [-4.753,-2.085]:globe(x,9.332,3.612)
for x in [-5.607,-1.433]:
 board(x,9.51,3.193,.104,.239,1.079,'Spar')
 for s in [-1,1]:tube((x,9.168,3.12+s*.137),Y,.021,.022,'Brass',9)
# Sunshade above an old window. Dressed bamboo slats, canvas straps, side hinges and a rain gutter.
for j in range(32):
 rod((-6.501,10.067,2.654-j*.013),(-3.761,10.067,2.654-j*.013),.0085,'Cane' if j%5 else 'Bleached',7)
for dx in [-.89,.0,.89]:
 board(-5.12+dx,10.058,2.457,.028,.017,.444,'Indigo',.001)
rod((-6.532,10.064,2.241),(-3.733,10.064,2.241),.027,'Blackwood')
for s in [-1,1]:
 beam((-5.12+s*1.341,10.731,2.239),(-5.12+s*1.341,10.064,2.639),(.044,.046),'Blackwood')
# Wrapped ledgers, swatches, hanging floats, a crate of fruit and pitchers.
for j in range(4):
 p=-6.099+j*.216
 fender(p,9.48,1.672+(j%3)*.153,.086,['TorchRed','SignOchre','Kite','WaxWhite'][j])
 rod((p,9.48,1.897+(j%3)*.153),(p,9.48,2.707),.009,'Rope',7)
worlditem('Tray',-4.961,9.633,.021,-.088,1.07)
rattan(-5.82,9.326,0,.259,.346)
rattan(-6.348,9.416,.0,.19,.278)
for x,y,z in [(-5.826,9.251,.336),(-5.94,9.439,.343),(-6.366,9.381,.278)]:
 worlditem('Bunch',x,y,z,hu(-3,3),1.27)
for j in range(5):
 x=-3.791+j*.296
 if j<2:
  worlditem('Tray',x+.134,13.421,2.364,hu(-.09,.15),.762)
 else:
  rattan(x+.128,13.44,2.364,.135,.221)
# Spare hardware goes in rows of drawer pulls.
for i in range(3):
 for j in range(3):
  x=-1.829+i*.298
  board(x,13.52,2.424+j*.125,.288,.308,.119,'Rafter',.005)
  board(x,13.362,2.424+j*.125,.221,.016,.081,'DeepInk',.003)
  board(x,13.347,2.424+j*.125,.087,.013,.025,'Brass',.002)
for j in range(6):
 x=-4.198+j*.217
 if j<3:bottle(x,13.288,.846,'BottleGreen',.034)
 if j>2:bottle(x+.873,13.279,1.321,'Mineral',.036)
for j in range(3):
 x=-.861-j*.154
 bottle(x,13.319,1.873,'BottleGreen' if j%2 else 'Bottle',.038)
board(-2.083,10.479,.953,3.311,.038,.025,'Blackwood')
board(-2.083,10.743,.117,3.347,.151,.208,'Blackwood')
for x in [-3.627,-.643]:board(x,10.654,.578,.096,.139,.862,'RawPlank')
# A pair of braces, hinge straps and salt-faded trim bring the central passage to human scale.
for y in [10.953,13.086,15.542]:
 board(-.457,y,1.466,.109,.13,2.937,'Pacific')
 for z in [.633,2.731]:board(-.451,y,z,.135,.182,.075,'Iron')
board(-.444,13.234,.986,.1,4.62,.077,'Oyster')
for y in [11.84,14.279]:
 board(-.459,y,1.751,.116,1.481,1.171,'PortGlass')
 for t in [-1.,0.,1.]:board(-.366,y+t*.731,1.752,.092,.073,1.217,'Oyster')
 for t in [-1.,0.,1.]:board(-.342,y,1.751+t*.581,.13,1.568,.066,'Oyster')
 for t in [-1.,1.]:board(-.366,y+t*.641,1.763,.085,.133,1.134,'Indigo')
 board(-.338,y,1.144,.351,1.64,.077,'RawPlank')
 board(-.312,y,2.413,.538,1.759,.089,'SlateTin')
for x in [-6.278,-.837]:
 beam((x,9.612,2.666),(x,8.877,2.925),(.066,.072),'RawPlank')
# Woven work mat below the counter, with stripes on the selvedges.
board(-2.108,9.881,.014,2.304,.935,.025,'Wattle')
for k in range(4):
 for s in [-1,1]:board(-2.108,9.881+s*(.401-k*.031),.028,2.265,.019,.004,'SignReef' if k%2 else 'SignFlame',0)
for k in range(49):board(-3.243+k*.047,9.881,.027,.011,.907,.003,'Bleached',0)

# In the shed the hanging chain, beam and cradles actually align with the boat's keel.
frame('Fittings',(0,-.913,0))
for y in [12.412,14.821]:
 board(4.337,y,.256,2.411,.178,.161,'RawPlank')
 for s in [-1,1]:
  beam((4.337+s*.827,y,.339),(4.337+s*.296,y,.461),(.176,.154),'Porch')
  box((4.337+s*.414,y,.439),(.293,.172,.051),'Blackwood',.005,(0,-s*.261,0))
  board(4.337+s*.767,y,.223,.139,.148,.427,'Blackwood')
board(4.337,13.583,.364,.194,3.126,.094,'Indigo')
for dy in [-1.122,1.003]:
 board(4.334,13.529+dy,2.967,4.23,.131,.239,'RawPlank')
 board(4.334,13.529+dy,2.914,4.296,.167,.041,'Iron')
board(4.337,13.612,2.855,.104,4.352,.183,'Iron')
board(4.337,13.612,2.734,.231,4.352,.048,'Iron')
for y in [12.392,14.628]:
 board(4.336,y,2.632,.354,.269,.182,'Pollen')
 tube((4.337,y,2.486),Y,.136,.099,'Iron')
 tube((4.337,y-.065,2.486),Y,.092,.057,'Pollen')
 rod((4.311,y,2.466),(4.311,y,1.919),.011,'Iron')
 rod((4.372,y,2.466),(4.372,y,1.921),.011,'Iron')
 tube((4.336,y,1.889),Y,.069,.074,'Iron')
 sweep([(4.33,y,1.884),(4.33,y,1.764),(4.403,y,1.708),(4.478,y,1.735),(4.485,y,1.814)],.017,'SignFlame',9)
for i in range(13):
 ring((4.551,12.328,2.622-i*.052),.033,.008,'Iron',X if i%2 else Y,10,5)
# Gable truss, spare spars and a weathered plank sign from the first repair shop.
for s in [-1,1]:
 beam((4.31+s*1.713,11.601,3.061),(4.31+s*.316,11.601,3.964),(.095,.12),'RawPlank')
for i in range(6):
 board(4.312,11.692,3.056+i*.159,4.571-.663*i,.079,.153,'Indigo')
louver_sign(4.312,11.328,3.095,3.29,.523,'SignCream','SignReef')
propeller(4.312,11.368,3.683,.281)
for x in [3.039,5.585]:globe(x,11.267,3.516)
for y in [12.261,13.826,15.224]:
 for x in [2.4,6.238]:
  board(x,y,1.39,.092,.105,2.774,'Spar')
  beam((x,y,1.996),(x+(.72 if x<4 else -.72),y,2.878),(.096,.126),'Rafter')
  board(x,y,2.037,.132,.148,.14,'Iron')
# Workbench, pegboard, saws, mallet, spanners and spare propellers.
board(4.329,15.372,.941,3.726,.721,.133,'RawPlank')
for x in [2.609,3.476,5.293,6.104]:board(x,15.211,.461,.12,.167,.892,'Indigo')
board(4.311,15.601,1.836,3.834,.139,1.346,'Indigo')
for z in [1.223,2.484]:board(4.321,15.505,z,3.899,.051,.081,'Oyster')
for x in [2.429,6.174]:board(x,15.491,1.854,.097,.167,1.324,'Oyster')
for j in range(6):
 x=2.634+j*.159
 ring((x,15.447,2.29),.037,.011,'Zinc',Y,12,6)
 board(x,15.421,2.107-j*.026,.028,.039,.333+j*.052,'Zinc')
 ring((x,15.425,1.933-j*.052),.052,.011,'Zinc',Y,12,5)
for j in range(4):
 x=3.724+j*.259
 board(x,15.431,1.965,.033,.036,.628,'Cane')
 board(x,15.436,2.224,.187,.077,.124,'Iron')
 board(x,15.439,1.751,.041,.045,.147,'TorchRed')
for j in range(3):
 x=4.903+j*.277
 tube((x,15.421,1.743),Z,.046,.404,'SignOchre')
 tube((x,15.425,2.101),Z,.017,.336,'Zinc')
 tube((x,15.41,1.517),Z,.031,.056,'Iron')
propeller(5.849,15.445,2.034,.292)
for x in [2.78,3.31,5.271,5.873]:
 for j in range(2):
  tube((x+j*.164,15.107,1.128),Z,.072,.227,pick(['OldRed','Pollen','Lagoon']))
  tube((x+j*.164,15.109,1.239),Z,.077,.024,'Zinc')
  tube((x+j*.164,15.107,1.104),Z,.073,.06,'Oyster')
worlditem('Tools',4.275,15.237,1.008,.07,1.13)
for y in [12.64,14.711]:
 for x in [2.465,6.159]:
  board(x,y,2.221,.356,.151,.072,'Iron')
for z in [2.276,2.348,2.411]:
 for x in [2.531,6.127]:rod((x,11.916,z),(x,15.394,z),.034,'Oyster' if z==2.348 else 'RawPlank')
# A rack of oars, ropes and a weathered lifebuoy on the outer wall.
for y in [12.884,14.096,15.351]:
 board(6.489,y,1.973,.141,.129,2.021,'RawPlank')
 beam((6.481,y,2.334),(6.88,y,2.94),(.084,.091),'Spar')
for y in [12.927,15.257]:
 for z in [1.329,1.641]:board(6.623,y,z,.316,.058,.081,'Iron')
for z in [1.389,1.71]:
 rod((6.718,12.56,z),(6.718,15.56,z),.034,'Pollen')
 box((6.712,15.229,z),(.066,.679,.191),'Oyster',.029)
 for dy in [15.019,15.467]:board(6.714,dy,z,.072,.058,.199,'SignFlame',.004)
# Route-facing tools, tied hawsers and drying canvas.
for y in [12.896,14.997]:
 for j in range(6):
  ring((2.129-j*.017,y,1.619+.027*sin(j)),.212+.022*j,.014,'Rope',X,30,7)
 board(2.147,y,1.889,.297,.076,.087,'Iron')
for y in [12.479,14.109,15.556]:
 board(2.124,y,1.598,.084,.093,2.921,'Rafter')
frame('Fittings',(6.63,13.241,0.),pi*.5)
life_buoy(0,0,2.361,.298)
frame('Fittings',(2.131,13.228,0.),-pi*.5)
life_buoy(0,0,1.821,.324)
frame('Fittings')
# Additional details in the landward passage, viewed on the walk back.
for x in [2.859,5.933]:
 board(x,14.944,1.326,.115,.304,2.387,'Pacific')
 beam((x,14.924,1.839),(x,15.516,2.543),(.071,.077),'Spar')
board(4.289,15.129,2.566,4.112,.719,.117,'LightTin')
for j in range(9):rod((2.322+j*.483,14.897,2.661),(2.322+j*.483,15.503,2.664),.016,'Galvanized',7)
for i in range(5):canoe_paddle((2.794+i*.295,15.187,.013),hu(1.71,2.155),hu(-.184,.114),['Pollen','Kite','HotCoral'][i%3])
for y,z in [(15.152,.0),(15.164,.357)]:worlditem('Lockbox',5.627,y,z,.08 if z==0. else -.144)
# A little shade at the centre of the passage and a rope of coloured pilot flags.
pennants((-.57,10.32,3.461),(2.21,11.096,3.371),7,.411)
pennants((2.295,10.688,3.619),(6.402,8.917,3.599),10,.184,False)
pennants((-.53,14.442,2.781),(2.213,14.505,2.814),7,.319,False)
# Ladder down to the sea, bow line, protection fenders and support knee braces.
for x in [-3.724,-3.15]:
 sweep([(x,7.351,.044),(x,7.227,.38),(x,7.109,.432),(x,6.982,.416),(x,6.744,.198),(x,6.711,-1.34)],.038,'Galvanized',13)
for i in range(5):rod((-3.75,6.712,-.061-i*.281),(-3.114,6.712,-.061-i*.281),.029,'Zinc',10)
for x in [-6.951,-4.74,-2.208,2.179,4.8,6.958]:
 tube((x,7.142,-.663),Z,.137,1.462,'Spar')
 for t in [-1,1]:
  if abs(x+t*.769)>7.:continue
  beam((x,7.129,-.764),(x+t*.769,7.129,-.125),(.119,.127),'Spar')
for x in [-5.973,-5.474,5.61,6.03]:
 col='Kite' if abs(x)<5.5 or x>5.99 else 'TorchRed'
 fender(x,6.612,-.254,.147,col)
 sweep([(x,6.612,.097),(x,6.796,.28),(x,7.137,.023)],.014,'Rope',7)
# Worn side cover, ladder steps and a low rail along the seaward end.
for s in [-1,1]:
 for j in range(3):
  x=s*(2.637+j*1.702)
  box((x,6.869,-.191),(1.691,.084,.287),'RawPlank',.004,bright=hu(.736,.982))
  for t in [-1,1]:tube((x+t*.69,6.817,-.167),Y,.023,.023,'Iron',7)
for k in range(3):
 x=-6.637+k*.176
 sweep([(x,7.72,.016),(x,7.582,.554),(x,7.433,1.128+k*.124)],.031,'RawPlank',8)
# Hanging skiff sail, patched with a stripe. The bottom and free edge move with the breeze.
def linen_line(a,b,hang):
 a=V(a);b=V(b)
 def path(t):return a.lerp(b,t)-V(Z)*.414*4.*t*(1.-t)
 sweep([path(i/36.) for i in range(37)],.009,'Rope',8)
 for low,high,drop,k in hang:
  vs=[];fs=[];uv=[];colors=[]
  for j in range(9):
   t=j/8
   for i in range(11):
    f=i/10
    q=path(low+(high-low)*f)
    q.z-=drop*t*(1.-.071*cos(f*6.28+.32)*t)
    q.y+=.057*sin(21.*f+2.58*t)+.079*sin(f*6.28)*t+.139*t*t
    q.x+=.112*t
    n=len(vs);vs.append(q)
    if i*j:
     fs.append([n-12,n-11,n,n-1])
     uv.append([(f-.1,1.125-t),(f,1.125-t),(f,1.-t),(f-.1,1.-t)])
     colors.append('PalmFlag' if k=='Bunting' and j in [2,7] else ('SailStitch' if k=='PalmFlag' and i in [3,6,9] else k))
  emit(vs,fs,colors,uv,True)
  for t in [low+.011,high-.014]:box(path(t),(.024,.043,.115),'RawPlank',.005,(.16,0,hu(-.22,.16)))
linen_line((-6.499,15.52,2.76),(-.572,15.682,2.789),[(.087,.231,.779,'PalmFlag'),(.279,.456,1.112,'Bunting'),(.48,.581,.633,'SailStitch'),(.638,.793,1.128,'PalmFlag')])
linen_line((14.073,24.015,2.987),(20.585,23.977,3.337),[(.041,.212,1.074,'Bunting'),(.29,.449,.743,'PalmFlag'),(.496,.649,.667,'SailStitch')])
for x,y,h in [(14.073,24.015,3.051),(20.585,23.977,3.442)]:
 timber(x,y,h,.048)
# Beach equipment under the palms: woven baskets, overturned tubs and coiled line.
frame('Fittings',(11.431,20.781,.351),-1.719)
for t in [-1.122,1.128]:
 for x in [-.237,.236]:
  rod((x,t-.047,.15),(x,t-.047,.846),.013,'Rope',9)
  rod((x,t+.047,.15),(x,t+.047,.846),.013,'Rope',9)
for i in range(5):
 y=(i-2)*.345
 sweep([(-.259,y,.731),(-.19,y,.584),(-.094,y,.536),(.0,y,.542),(.134,y,.593),(.238,y,.727)],.018,'Cane',8)
rod((-.071,-1.62,.858),(.063,1.471,.856),.024,'Pollen',9)
box((.032,1.317,.873),(.177,.592,.039),'Oyster',.018,(0,0,-.064))
for dy in [.982,1.079,1.423]:board(.044,dy,.898,.171,.039,.016,'Cedar',.002)
frame('Fittings')
rattan(8.621,18.783,.239,.167,.323)
rattan(8.172,18.387,.193,.208,.369)
for i in range(6):
 x=8.14+.128*sin(i*2.39)
 y=18.394+.118*cos(i*2.39)
 roundish((x,y,.558+(.113 if i==4 else .012)),(.076,.097,.095),'Coco' if i%3 else 'DryHusk',(hu(-1.,1.),hu(-1.,1.),hu(-1.,1.)),10,7)
winding(8.524,18.324,.282,4,.013)


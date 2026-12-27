shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://light.gdshaderinc"
uniform sampler2D detail : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D focus_map:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D lather : repeat_enable,filter_linear_mipmap_anisotropic;
uniform bool land=true;
uniform sampler2D port_view : source_color,repeat_disable,filter_linear;
uniform bool show_port=false;
uniform vec2 hull;
uniform vec2 sea_center;
uniform bool surfing=false;
// Start XZ, then unit vector down the line. Age, drift, board height, wake strength.
uniform vec4 surf_line;
uniform vec4 surf_state;
uniform vec2 board_bow;
uniform vec4 board_trail[14];
varying vec2 breaker;
uniform vec2 bow=vec2(0.,-1.);
uniform float throttle;
uniform vec2 launch;
uniform vec2 launch_bow=vec2(0.,-1.);
uniform float launch_power;
uniform vec2 pier[3];
uniform sampler2D tidebed : repeat_disable,filter_linear;
uniform int washes=0;
uniform vec4 rings[8];
uniform vec3 pod[3];
uniform vec4 raft_plane=vec4(0.,1.,0.,.414);
uniform float clock=0.0;
uniform vec4 waves[15];
uniform vec2 motion[15];
varying vec3 world_p;
varying vec3 swell;
varying float peaks;

void vertex(){
 vec2 q=VERTEX.xz;
 float range=length(q);
 vec3 shift=vec3(0.0);
 vec2 slope=vec2(0.);
 float crest=0.;
 for(int i=0;i<15;i++){
  vec4 w=waves[i];
  vec2 heading=w.xy;
  float k=w.z;
  float a=w.w*(1.-smoothstep(80.,290.,range*k));
  float theta=k*dot(q+sea_center,heading)+smoothstep(6.,35.,range)*1.61*sin(dot(q+sea_center,heading.yx*vec2(-.171,.183))+.21*clock+float(i))-motion[i].x*clock+motion[i].y;
  float h=a*sin(theta);
  float c=a*cos(theta);
  shift.xz+=.61*c*heading;
  shift.y+=h;
  slope+=k*c*heading;
  crest+=h*k;
 }
 VERTEX+=shift;
 breaker=vec2(0.);
 if(surfing){
  // Height and tangent of the moving break, matched by surf_run.gd.
  vec2 wp=VERTEX.xz+sea_center-surf_line.xy;
  vec2 path=surf_line.zw;
  vec2 side=vec2(-path.y,path.x);
  float s=dot(wp,path);
  float t=surf_state.x;
  float a=.087*s-.47*t;
  float b=.177*s+.21*t;
  float u=dot(wp,side)-surf_state.y-.72*sin(a)-.26*sin(b);
  float offset=u-4.43;
  float k=offset<0.?3.91:7.62;
  float peak=3.54+.43*sin(.105*s-.69*t)+.23*sin(.258*s-.42*t);
  float span=exp(-offset*offset/(k*k));
  float lip=peak*span;
  float trough=.24*exp(-.069*(u+3.35)*(u+3.35));
  float along_slope=span*(.04515*cos(.105*s-.69*t)+.05934*cos(.258*s-.42*t));
  float across_slope=-2.*offset*lip/(k*k)+.138*trough*(u+3.35);
  along_slope-=across_slope*(.06264*cos(a)+.04602*cos(b));
  float zone=(1.-smoothstep(46.,86.,range));
  VERTEX.y+=(lip-trough)*zone;
  slope+=(path*along_slope+side*across_slope)*zone;
  breaker=vec2(offset,zone*span);
 }else if(range<4.){
  float limit=raft_plane.w-dot(raft_plane.xz,VERTEX.xz)/raft_plane.y-.13;
  VERTEX.y=mix(min(VERTEX.y,limit),VERTEX.y,smoothstep(2.4,3.8,range));
 }
 VERTEX.y-=range*range*0.000000079;
 world_p=VERTEX+vec3(sea_center.x,0.,sea_center.y);
 swell=vec3(-slope.x,1.-.55*crest,-slope.y);
 peaks=crest;
}
float pow5f(float x){return x*x*x*x*x;}
vec2 wavelet(vec2 p,float t,vec2 flow){
 vec4 n=texture(detail,p-flow*t);
 vec4 m=texture(detail,p.yx*vec2(-1.27,1.27)-flow.yx*t*.87+vec2(.34,.26));
 return (n.rg-.5)+(m.ab-.5)*vec2(.58,-.58);
}
float boundary(vec2 p,vec2 halfsize){
 vec2 x=abs(p)-halfsize;
 return length(max(x,vec2(0.)))+min(max(x.x,x.y),0.);
}
vec2 along(vec2 p,vec2 dir){return vec2(dot(p,vec2(-dir.y,dir.x)),-dot(p,dir));}
float wake_fan(vec2 p,float speed){
 float aft=p.y-1.42;
 float w=abs(p.x)-1.83;
 float foot=(1.-smoothstep(-.4,.74,abs(abs(p.x)-.84)))*(1.-smoothstep(.0,7.,aft));
 float ripple=abs(w-.289*aft-.135*sin(.919*aft+clock*3.));
 float fan=(1.-smoothstep(.0,.68+.051*aft,ripple))*(1.-smoothstep(4.,24.,aft));
 return speed*(.88*fan+foot*1.21)*smoothstep(-2.,1.,aft);
}
void fragment(){
 vec2 xz=world_p.xz;
 vec3 v=normalize(CAMERA_POSITION_WORLD-world_p);
 float r=distance(CAMERA_POSITION_WORLD,world_p);
 float t=clock;
 vec2 p=xz+vec2(.51*cos(xz.y*.209+1.6),.54*sin(xz.x*.2-.2*t)) + vec2(.15*sin(xz.y*.41+t*.56),.096*cos(xz.x*.4-t*.66));
 vec2 a=wavelet(p/12.,t,vec2(.066,.037));
 vec2 b=wavelet(p/4.7,t,vec2(.107,-.048));
 vec2 c=wavelet(xz/1.49,t,vec2(-.112,.165));
 vec2 d=wavelet(xz/32.,t,vec2(.043,.027));
 vec2 local=along(xz-hull,bow);
 float edge=boundary(local,vec2(2.013,2.52));
 float wake=wake_fan(local,throttle);
 float board_shadow=0.;
 if(surfing && r<20.){
  vec2 board=along(xz-sea_center+sun.xz*.19,board_bow);
  board_shadow=(1.-smoothstep(.05,.51,boundary(board,vec2(.265,1.19))))*(1.-smoothstep(.0,1.3,surf_state.z));
  float fan=abs(abs(board.x)-.21-.225*board.y);
  wake+=.78*surf_state.w*smoothstep(-.22,.73,board.y)*(1.-smoothstep(.94,3.9,board.y))*(1.-smoothstep(.03,.49,fan));
  float froth=0.;
  for(int i=1;i<14;i++){
   vec2 seg=board_trail[i-1].xy-board_trail[i].xy;
   vec2 off=xz-board_trail[i].xy;
   float u=clamp(dot(off,seg)/max(.0001,dot(seg,seg)),0.,1.);
   float age=(float(i)-u)/14.;
   float width=.24+age*.91;
   float rail=length(off-u*seg);
   float intensity=mix(board_trail[i].w,board_trail[i-1].w,u);
   float streak=(1.-smoothstep(width*.38,width*1.56,rail))*(.67+.48*smoothstep(.07,.36,rail/width));
   froth=max(froth,intensity*streak*(1.-age)*.95);
  }
  wake+=froth;
 }
 for(int j=0;j<3;j++){
  vec2 q=xz-pier[j];
  if(j==0){
   edge=min(edge,boundary(q+vec2(.0,5.26),vec2(1.751,1.765)));
   edge=min(edge,boundary(q+vec2(.0,11.601),vec2(7.103,4.632)));
  }else{
   edge=min(edge,boundary(q+vec2(0.,j==2?6.466:7.23),j==2?vec2(3.13,2.96):vec2(3.71,3.74)));
  }
 }
 vec2 tg=along(xz-launch,launch_bow);
 float ship=boundary(tg,vec2(1.146-max(0.,-tg.y-1.52)*.3,3.417));
 edge=min(edge,ship);
 wake+=wake_fan(tg*1.29,launch_power);
 float shadow_fin=0.;
 if(r<61. && washes>0){
  for(int j=0;j<washes;j++){
   vec4 impact=rings[j];
   float dt=clamp(clock-impact.z,.0,2.95);
   float len=length(xz-impact.xy);
   float circle=1.-smoothstep(.0,.223+dt*.067,abs(len-dt*1.36));
   float patch=1.-smoothstep(.0,.38+dt*.99,len);
   wake+=(.67*circle+1.6*patch)*(1.-smoothstep(.0,2.87,dt))*impact.w;
  }
  for(int j=0;j<3;j++){
   vec3 dolphin=pod[j];
   shadow_fin+=dolphin.z*(1.-smoothstep(.0,1.08,length(xz-dolphin.xy)));
  }
 }
 float close=1.-smoothstep(0.,1.5,edge);
 float agitation=1.+close*.39;
 vec4 gust=texture(lather,p*.023-vec2(.016,.006)*t);
 float wind=.69+.56*gust.b;
 vec2 micro=wind*(a*.174+b*.108+c*.053+d*.209)*agitation;
 micro+=min(1.6,wake)*(a+b)*.41;
 vec3 n=normalize(swell+vec3(micro.x,0.,micro.y));
 float far_wave=smoothstep(23.,185.,r);
 n=normalize(mix(n,vec3(0.,1.,0.),.47*far_wave));
 float nv=clamp(dot(n,v),.001,1.);
 vec3 ref=reflect(-v,n);
 ref.y=max(.017,abs(ref.y)*.93);
 vec3 env=ambient_dome(normalize(ref),clamp(2.+log2(r)*.38,1.,6.));
 if(land){
  vec3 o=normalize(vec3(137.,17.,-211.)-world_p);
  float nearhill=(1.-smoothstep(.056,.196,length((ref.xz-o.xz))))*(1.-smoothstep(.015,.132,ref.y));
  env=mix(env,vec3(.075,.131,.126),nearhill*.74*(1.-smoothstep(185.,243.,r)));
 }
 float dock_glint=0.;
 if(show_port){
  // The virtual camera is mirrored across still water. Correct for wave height, then break its image into ripples.
  vec2 texcoord=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
  vec2 waveslope=(mat3(VIEW_MATRIX)*vec3(n.x,.0,n.z)).xy;
  float proximity=1.-smoothstep(27.,138.,r);
  float breakup=.051+.123*proximity;
  vec2 distort=waveslope*vec2(.362,1.)*breakup;
  distort.y+=breakup*dot(n.xz,v.xz)*.601;
  distort.y-=world_p.y*PROJECTION_MATRIX[1][1]/max(1.6,r);
  vec2 reflect_uv=texcoord+distort;
  vec4 reflected=texture(port_view,reflect_uv);
  float border=smoothstep(.0,.046,min(min(reflect_uv.x,1.-reflect_uv.x),min(reflect_uv.y,1.-reflect_uv.y)));
  dock_glint=clamp(reflected.a*border*proximity,0.,1.);
  vec3 port_color=reflected.rgb/max(.155,reflected.a);
  env=mix(env,port_color*vec3(.813,.904,.935),dock_glint*.748);
 }
 float facing=clamp(dot(n,sun),0.,1.);
 float fres=.026+.785*pow5f(1.-nv*.88);
 fres=mix(fres,.245,smoothstep(13.,83.,r)*.82);
 fres*=.75;
 fres=max(fres,dock_glint*(.324-.267*nv));
 
 vec2 bed=xz-v.xz*(2.45+world_p.y)/(v.y+.34)+micro*1.63;
 vec4 reef=texture(lather,bed*.021);
 float shallow=(.85*reef.b+.41*texture(lather,bed*.062).r+.13*reef.g);
 shallow=smoothstep(.15,1.28,shallow)*exp(-r*.027);
 vec3 deep=vec3(.002,.043,.090);
 vec3 teal=vec3(.008,.34,.28);
 vec3 water=mix(deep,teal,shallow);
 water*=.45+.68*facing+world_p.y*.26+peaks*.58;
 vec2 ray=bed*.186+micro*.173;
 float caustic=texture(focus_map,ray+.024*t).r*texture(focus_map,ray.yx*vec2(-.931,.931)+.022*t).r;
 water+=vec3(.149,.574,.399)*(caustic-.024)*shallow*shallow*2.7*(1.-dusk*.82);
 float forward=pow(max(0.,dot(v,-sun)),4.);
 float trans=clamp((.41+world_p.y)*.39+peaks*.94,0.,1.);
 water+=vec3(.004,.12,.099)*trans*(.21+1.93*forward);
 water*=mix(vec3(1.),vec3(.46,.395,.435),dusk);
 float shadow=smoothstep(.0,.6,boundary(along(xz-hull+sun.xz*.58,bow),vec2(2.01,2.50)));
 water*=mix(.63,1.,smoothstep(-.07,.59,edge));
 water*=1.-clamp(shadow_fin,0.,1.)*.53;
 water*=mix(.48+.52*shadow,.79+.21*shadow,dusk);
 env*=mix(.14,1.,smoothstep(-.05,.44,boundary(along(xz-hull+ref.xz*1.1,bow),vec2(2.,2.55))));
 vec3 col=mix(water,env,fres);
 // Narrow facet glints and a filtered glitter path at grazing angles
 vec3 h=normalize(sun+v);
 float nh=max(dot(n,h),.0);
 float rough=.056+.049*smoothstep(2.,75.,r)+.064*smoothstep(85.,640.,r);
 float a2=rough*rough;
 float f=1.+nh*nh*(a2-1.);
 float spec=a2/(3.14159*f*f);
 float f0=.022+.978*pow5f(1.-clamp(dot(sun,h),0.,1.));
 vec3 radiance=mix(vec3(5.5,5.25,4.89),vec3(2.5,1.32,.56),dusk);
 col+=radiance*min(10.,f0*spec/(4.*max(nv,.09)))*shadow*smoothstep(.0,.125,facing)*(1.-.756*dock_glint);
 vec4 f1=texture(lather,p*.39+vec2(.015,-.034)*t);
 vec4 f2=texture(lather,p*1.74+micro*.105-vec2(.046,.036)*t);
 float broken=f1.r*.51+f2.g*.29+f1.g*.225+f2.a*.13;
 float contact=exp(-max(0.,edge)*3.4)*(.95+.22*sin(6.5*edge-2.5*t+f1.r*5.));
 contact+=exp(-abs(edge-.22-f1.g*.17)*7.4)*smoothstep(.42,.91,f1.b)*.58;
 contact+=.914*wake;
 float whitecaps=smoothstep(.245,.62,peaks)*.61;
 if(surfing){
  float t_break=surf_state.x;
  float run=dot(xz-surf_line.xy,surf_line.zw);
  float rim=breaker.x;
  vec2 drift_uv=vec2(run*.148-t_break*.14,rim*.31+t_break*.65);
  vec4 mist=texture(lather,drift_uv+.071*micro);
  vec4 lace=texture(lather,vec2(run*.043, rim*.041+t_break*.113)+mist.gb*.018);
  float wash=clamp(broken-.56,0.,.6)+mist.b*.37+lace.g*.4;
  float line=rim+.43+.32*sin(run*1.64-1.4*t_break)+.17*sin(run*4.31+.6*t_break);
  float crown=1.-smoothstep(.0,1.24,abs(line)-.86*wash);
  float streaks=smoothstep(.56,.84,lace.r*.52+mist.r*.25+f1.b*.31);
  float tongue=smoothstep(.09,.83,breaker.y)*streaks*smoothstep(.4,1.,wash+.12*sin(run*4.+rim*.71-t_break));
  float edge_foam=clamp(crown*(.67+.39*wash)+tongue,0.,1.)*smoothstep(.04,.62,breaker.y);
  vec3 jade=mix(vec3(.006,.417,.36),vec3(.045,.165,.146),dusk);
  col=mix(col,jade*(.53+.54*facing+mist.r*.67),.53*breaker.y);
  col+=vec3(.017,.156,.12)*breaker.y*(1.-dusk*.77);
  col+=vec3(.13,.27,.26)*streaks*breaker.y;
  vec3 froth=mix(vec3(.89,1.,1.01),vec3(.94,.77,.52),dusk)*(.55+.52*wash+.17*facing);
  col=mix(col,froth,edge_foam);
  col*=1.-board_shadow*.5;
  whitecaps+=edge_foam*.61;
 }
 float foam=smoothstep(.957,1.087,broken+contact*.539+whitecaps);
 foam+= .085*smoothstep(.835,.976,broken+.43*contact+whitecaps);
 col=mix(col,mix(vec3(.7,.82,.83),vec3(.44,.368,.31),dusk)*(.51+.44*facing),clamp(foam*(.32+.68*shadow),0.,.94));
 if(land){
   float shore=length((xz-vec2(141.0,-209.0))*vec2(.92,1.16));
   float sand=(1.-smoothstep(27.,77.,shore+2.6*f1.b))*(.5+.49*f2.b);
   col+=sand*mix(vec3(.026,.255,.186),vec3(.055,.058,.042),dusk);
  }
  // Shade under the open wharf penetrates the turquoise water.
  vec2 lee=xz-pier[0]+sun.xz*.66;
  float apron=boundary(lee+vec2(.0,11.548),vec2(7.119,4.608));
  float slip=boundary(lee+vec2(.0,5.268),vec2(1.714,1.73));
  float underside=1.-smoothstep(-.26,1.174,min(apron,slip)+.167*(f2.g-.5));
  col*=mix(vec3(1.),vec3(.235,.417,.424),underside*(1.-dusk*.316));
  vec2 shore_cell=(xz-pier[0]+vec2(3.,33.))*vec2(.69,1.12);
  float near_atoll=length(shore_cell);
  float lagoon=1.-smoothstep(20.,34.,near_atoll+1.11*f1.b);
  col+=mix(vec3(.013,.161,.147),vec3(.039,.042,.024),dusk)*lagoon*(.5+.6*f2.g);
  vec2 sand_uv=(xz-pier[0]+vec2(1.,27.))/vec2(22.,13.);
  if(sand_uv.x>.0&&sand_uv.y>.0&&sand_uv.x<1.&&sand_uv.y<1.){
    float coastal_y=2.*texture(tidebed,sand_uv).r-.586;
    float depth=max(.0,world_p.y-coastal_y);
    float lip=(1.-smoothstep(.0,.162,depth+.099*(f2.b-.5)+.063*(f1.a-.5)));
    float breaking=1.-smoothstep(.019,.267,depth+.087*(f1.b-.5));
    float spray=clamp(lip*(.55+.47*f2.r)+.83*breaking*smoothstep(.47,.99,broken),.0,.97);
    float falloff=smoothstep(.0,.066,min(sand_uv.x,1.-sand_uv.x));
    float lace=1.-smoothstep(.0,.079,abs(depth-.22+.153*(f1.a-.5)+.087*sin(t*1.711-2.36*xz.x+f1.g)));
    spray=min(.97,spray+.341*lace*smoothstep(.269,.768,broken));
    col=mix(col,vec3(.318,.61,.471)*(1.-dusk*.56),falloff*breaking*.519);
    col=mix(col,vec3(.74,.867,.801)*(1.-dusk*.33),falloff*spray);
  }
  float haze=1.-exp(-r*.00131);
 vec3 mist=ambient_dome(normalize(vec3(-v.x,.028,-v.z)),5.);
 col=mix(col,.59*mist,haze*.96);
 ALBEDO=max(col,vec3(0.));
}

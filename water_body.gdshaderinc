render_mode unshaded, cull_disabled, fog_disabled;
#include "res://light.gdshaderinc"
#include "res://weather_sky.gdshaderinc"
#include "res://weather_ripples.gdshaderinc"
uniform vec4 climate=vec4(0.); // cloud, rain, storm, lightning
uniform sampler2D detail : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D focus_map:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D lather : repeat_enable,filter_linear_mipmap_anisotropic;
uniform bool land=true;
uniform sampler2D port_view : source_color,repeat_disable,filter_linear;
uniform bool show_port=false;
uniform vec2 hull;
uniform bool pilot_boat=false;
uniform vec2 sea_center;
uniform float reef_radius;
instance uniform vec4 reef_span=vec4(0.);
instance uniform vec3 reef_morph=vec3(0.); // coarser cell counts and approach weight
uniform bool surfing=false;
uniform vec2 surf_state; // height above the water, rail wake strength
uniform vec2 board_bow;
uniform vec4 board_trail[14]; // chart xz, signed rail pressure, foam
uniform bool hand_wet=false;
uniform vec4 hand_trail[6]; // chart xz, age, fingertip contact
// One shader source, two mesh layouts. The Pacific needs neither profile
// sampling nor the lip visibility test while the reef has no rain rings.
#ifdef REEF_SHEET
#include "res://surf_wave.gdshaderinc"
const bool rolled_wave=true;
#else
#include "res://surf_profile.gdshaderinc"
// Do not interpolate six known-zero channels over every Pacific triangle.
const vec4 breaker=vec4(0.);
const vec2 plunge=vec2(0.);
const bool rolled_wave=false;
#endif
uniform vec2 bow=vec2(0.,-1.);
uniform vec2 launch;
uniform vec2 launch_bow=vec2(0.,-1.);
uniform float launch_power;
uniform sampler2D tidebed : repeat_disable,filter_linear;
uniform int washes=0;
uniform vec4 rings[8];
uniform vec3 pod[3];
uniform mat3 hull_inverse;
uniform float hull_height;
uniform vec4 chase_lens;
uniform float clock=0.0;
#include "res://ocean_swell.gdshaderinc"
#include "res://boat_wake.gdshaderinc"
varying vec3 water_zone;
varying vec3 world_p;
varying vec3 swell;
varying float peaks;

uniform vec4 shoal;
uniform vec4 shoal_members[7];
uniform vec4 line_fish; // position, heading, length
uniform vec4 line_ring; // splash point, birth time, strength
float shoal_shadow(vec2 offset,float a,float size,float phase){
 vec2 forward=vec2(-cos(a),sin(a));
 vec2 p=vec2(dot(offset,forward),dot(offset,vec2(-forward.y,forward.x)))/size;
 p.y+=sin(phase+p.x*5.)*.073*smoothstep(-.1,.5,-p.x);
 float body=length((p-vec2(.087,0.))*vec2(2.18,7.72));
 float fan=max(abs(p.x+.427)*9.,abs(p.y)/(max(.0,-p.x-.273)*.63+.02));
 return 1.-smoothstep(.49,1.22,min(body,fan));
}

void vertex(){
 vec2 q=VERTEX.xz;
#ifdef REEF_SHEET
 vec3 face_normal=vec3(0.,1.,0.);
 vec2 side=MODEL_MATRIX[0].xz;
 vec2 line=-MODEL_MATRIX[2].xz;
 float s=reef_length*.5-VERTEX.z;
 float k=(VERTEX.x+1.)*4.;
 if(reef_morph.z>0.){
  vec2 point=vec2(k/8.,s/reef_length);
  vec2 target=floor(point*reef_morph.xy+.5)/reef_morph.xy;
  point=mix(point,target,reef_morph.z);
  k=point.x*8.;
  s=point.y*reef_length;
 }
 // Distribute samples in inverse hyperbolic distance from the player.
 // Both ends stay pinned. The fine mesh has at least 2 rows/m at the eye.
 if(reef_span.w>0.){
  float u=mix(reef_span.y,reef_span.z,clamp(s/reef_length,0.,1.));
  s=mix(s,clamp(reef_span.x+reef_radius*sinh(u),0.,reef_length),reef_span.w);
 }
 VERTEX.z=reef_length*.5-s;
 vec4 w=sea_column(s);
 vec2 p=barrel_section(k,w);
 vec2 tangent=barrel_section(k+.009,w)-barrel_section(k-.009,w);
 vec2 delta=(barrel_section(k,sea_column(s+.5))-barrel_section(k,sea_column(s-.5)));
 float cap=(1.-smoothstep(.0,1.28,abs(k-4.125)))*smoothstep(.2,5.,w.y);
 vec4 spray=textureLod(lather,vec2(s*.23-clock*.29,k*.39-clock*.64),.0);
 p+=cap*vec2(.54,.81)*(spray.rg-.5);
 q=MODEL_MATRIX[3].xz+side*p.x-line*VERTEX.z-sea_center;
 VERTEX.x=p.x;
 VERTEX.y=p.y;
 vec2 horizontal=-side*tangent.y+line*(tangent.y*delta.x-tangent.x*delta.y);
 face_normal=normalize(vec3(horizontal.x,tangent.x+.000001,horizontal.y));
 breaker=vec4(s,k,w.y,w.z);
 plunge=vec2(w.w,p.y);
#endif
 float range=length(q);
 vec2 slope;
 float crest;
 vec3 zone;
 float base_y=sea_field(q+sea_center,range,slope,crest,zone);
 water_zone=zone;
 // Keep the same wave and derivative calculations live in Metal's depth
 // and colour passes. Otherwise a different contraction can leave black
 // holes where a vertex misses its own depth. This is sub-micrometre.
 VERTEX.y+=base_y+1e-7*(slope.x+slope.y+crest);
 world_p=vec3(q.x+sea_center.x,VERTEX.y,q.y+sea_center.y);
#ifdef REEF_SHEET
 swell=face_normal-vec3(slope.x,0.,slope.y)*face_normal.y;
#else
 swell=vec3(-slope.x,1.,-slope.y);
#endif
 VERTEX.y-=range*range*0.000000079;
 world_p.y=VERTEX.y;
 wake_trace=stern_trace(world_p.xz);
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
 vec3 origin=vec3(hull.x,hull_height,hull.y);
 vec3 rel=world_p-origin;
 float edge=20.;
 float wet_side=0.;
 vec2 local=along(xz-hull,bow);
 if(dot(rel,rel)<100.){
  // Mask only water inside the tilted hull. The sampled height, the lip
  // overhead and the entire water surface outside the gunwale are intact.
  vec3 deck=hull_inverse*rel;
  float rail;
  if(pilot_boat){
   float width=min(1.166-.024*abs(deck.z-.18),min(3.32+deck.z,.58*(deck.z+2.65)+.57));
   width=min(width,1.06+.33*(deck.z+1.55));
   if(abs(deck.x)<width && deck.z<2.65 && deck.y>.674 && deck.y<2.72)discard;
   rail=max(abs(deck.x)-width,deck.z-2.65);
  }else{
   if(abs(deck.x)<2.018 && abs(deck.z)<2.564 && deck.y>-.056 && deck.y<2.24)discard;
   rail=boundary(deck.xz,vec2(2.013,2.52));
  }
  // A vertical projection leaves a rectangular foam stamp on steep
  // faces, even metres below an airborne boat. Measure the distance to
  // the actual waterline in the pitched and banked hull frame.
  float gap=abs(deck.y+(pilot_boat?.0:.414));
  edge=length(vec2(max(.0,abs(rail)-.06),max(.0,gap-.14)));
  wet_side=1.-smoothstep(.16,.94,gap);
  local=deck.xz;
 }
 if(rolled_wave && chase_lens.w>.5 && distance(CAMERA_POSITION_WORLD,chase_lens.xyz)<.03){
  // A concave lip can cross the sightline even when both camera and
  // wheelhouse clear the lower surface. Transmit light only along that
  // narrow segment. An exterior observer sees an unmodified breaker.
  vec3 arm=origin+vec3(0.,1.5,0.)-chase_lens.xyz;
  vec3 ray=world_p-chase_lens.xyz;
  float u=dot(ray,arm)/max(1.,dot(arm,arm));
  if(u>.0 && u<1.){
   float gap=length(ray-u*arm)/max(.15,u);
   float pass=(1.-smoothstep(2.6,5.4,gap))*(1.-smoothstep(.88,1.,u));
   float grain=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))+.2137*floor(clock*60.)));
   if(grain<pass*.92)discard;
  }
 }
 vec3 v=normalize(CAMERA_POSITION_WORLD-world_p);
 float r=distance(CAMERA_POSITION_WORLD,world_p);
 float t=clock;
 vec2 p=xz+vec2(.51*cos(xz.y*.209+1.6),.54*sin(xz.x*.2-.2*t)) + vec2(.15*sin(xz.y*.41+t*.56),.096*cos(xz.x*.4-t*.66));
 vec2 a=wavelet(p/12.,t,vec2(.066,.037));
 vec2 b=wavelet(p/4.7,t,vec2(.107,-.048));
 vec2 c=wavelet(xz/1.49,t,vec2(-.112,.165));
 vec2 d=wavelet(xz/32.,t,vec2(.043,.027));
 vec2 footprint=pilot_boat?vec2(1.11,2.69):vec2(2.013,2.52);
 float trail=boat_froth(local,a+b,d,wet_side);
 float wake=trail;
 float board_shadow=0.;
 if(surfing && r<20. && breaker.y<2.2){
  vec2 board=along(xz-board_trail[0].xy+sun.xz*.19,board_bow);
  board_shadow=(1.-smoothstep(.05,.51,boundary(board,vec2(.265,1.19))))*(1.-smoothstep(.0,1.3,surf_state.x));
  float fan=abs(abs(board.x)-.21-.225*board.y);
  wake+=.78*surf_state.y*smoothstep(-.22,.73,board.y)*(1.-smoothstep(.94,3.9,board.y))*(1.-smoothstep(.03,.49,fan));
  float froth=0.;
  for(int i=1;i<14;i++){
   // A takeoff breaks the track instead of painting foam under a jump.
   if(min(board_trail[i].w,board_trail[i-1].w)<=.0)continue;
   vec2 seg=board_trail[i-1].xy-board_trail[i].xy;
   vec2 off=xz-board_trail[i].xy;
   float u=clamp(dot(off,seg)/max(.0001,dot(seg,seg)),0.,1.);
   float age=(float(i)-u)/14.;
   float width=.24+age*.91;
   vec2 lateral=off-u*seg;
   float pressure=mix(board_trail[i].z,board_trail[i-1].z,u);
   vec2 normal=vec2(-seg.y,seg.x)*inversesqrt(.0001+dot(seg,seg));
   float rail=length(lateral-normal*(pressure*width*.64));
   float intensity=mix(board_trail[i].w,board_trail[i-1].w,u);
   float streak=(1.-smoothstep(width*.38,width*1.56,rail))*(.67+.48*smoothstep(.07,.36,rail/width));
   froth=max(froth,intensity*streak*(1.-age)*.95);
  }
  wake+=froth;
  // The thin pair of diverging ridges follows the moving water sheet.
  // Its roots are sampled at the fingertip, independent of board yaw.
  if(hand_wet && dot(board,board)<36.){
   // Use only the closest span. Drawing every end cap would leave
   // crossbars at each sample instead of two continuous ripples.
   float nearest=1.;
   vec2 mark=vec2(.0);
   for(int i=1;i<6;i++){
    vec4 tip=hand_trail[i-1];
    vec4 tail=hand_trail[i];
    if(min(tip.w,tail.w)<=.0)continue;
    vec2 seg=tip.xy-tail.xy;
    vec2 delta=xz-tail.xy;
    float u=clamp(dot(delta,seg)/max(.0001,dot(seg,seg)),.0,1.);
    vec2 offset=delta-seg*u;
    float dist2=dot(offset,offset);
    if(dist2<nearest){
     nearest=dist2;
     mark=mix(tail.zw,tip.zw,u);
    }
   }
   float radius=sqrt(nearest)+.021*c.x+.012*a.y;
   float width=.014+mark.x*.76;
   float ridge=1.-smoothstep(.004,.037+.08*mark.x,abs(radius-width));
   float trace=mark.y*(1.-smoothstep(.021,.215,mark.x))*ridge;
   wake+=trace*(1.11+.26*b.x+.19*c.y);
  }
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
 if(r<42. && shoal.z>0. && distance(xz,shoal.xy)<3.4){
  for(int j=0;j<7;j++){
   vec4 member=shoal_members[j];
   vec2 offset=xz-member.xy;
   float ds=dot(offset,offset);
   if(ds<.94){
    float start=shoal.w-float(j)*.129;
    float fish=shoal_shadow(offset+.022*a,member.z,member.w,t*10.+float(j));
    shadow_fin+=shoal.z*.77*fish;
    if(start>=0. && start<1.){
     float splash=1.-smoothstep(.01,.073,abs(sqrt(ds)-.07-.54*start));
     wake+=shoal.z*(splash*.91+fish*1.73)*(1.-smoothstep(.07,.98,start));
    }
   }
  }
 }
 if(r<36. && line_fish.w>0.){
  vec2 offset=xz-line_fish.xy+(a+b)*.019;
  if(dot(offset,offset)<3.5)shadow_fin+=.91*shoal_shadow(offset,line_fish.z,line_fish.w,t*13.);
 }
 if(r<36. && line_ring.w>0.){
  float age=clock-line_ring.z;
  if(age>=0. && age<1.96){
   float radius=length(xz-line_ring.xy)+.014*a.x;
   float ripple=abs(radius-.12-age*(.58+.36*line_ring.w));
   float crest=1.-smoothstep(.015,.078+age*.03,ripple);
   float foam_patch=1.-smoothstep(.0,.19+.38*age,radius);
   wake+=(crest*1.42+foam_patch*2.15)*(1.-smoothstep(.05,1.96,age))*line_ring.w;
  }
 }
 float close=1.-smoothstep(0.,1.5,edge);
 float agitation=1.+close*.39;
 vec4 gust=texture(lather,p*.023-vec2(.016,.006)*t);
 float wind=.69+.56*gust.b;
 wind*=1.+.25*climate.y+.23*climate.z;
 vec2 micro=wind*(a*.174+b*.108+c*.053+d*.209)*agitation;
 micro+=min(1.6,wake)*(a+b)*.41;
 float drop_glint=0.;
 if(climate.y>.001 && r<14. && !rolled_wave){
  vec3 hit=rain_ripples(xz,wave_time,r,climate.y);
  micro+=hit.xy;
  drop_glint=hit.z;
 }
 vec3 n=normalize(swell+vec3(micro.x,0.,micro.y));
 if(rolled_wave){
  vec2 flow=vec2(breaker.x*.087,breaker.y*.21);
  vec2 rolls=wavelet(flow,t,vec2(.047,.104))+.42*wavelet(flow*3.72,t,vec2(-.094,.514));
  vec3 ridge=-MODEL_MATRIX[2].xyz;
  vec3 ripple=rolls.x*ridge+rolls.y*cross(ridge,swell);
  n=normalize(mix(n,swell+.29*ripple,smoothstep(.0,1.7,plunge.y)));
  if(dot(n,v)<0.)n=-n;
 }
 float far_wave=smoothstep(23.,185.,r);
 n=normalize(mix(n,vec3(0.,1.,0.),.47*far_wave));
 float nv=clamp(dot(n,v),.001,1.);
 vec3 ref=reflect(-v,n);
 ref.y=max(.017,abs(ref.y)*.93);
 vec3 env=ambient_dome(normalize(ref),clamp(2.+log2(r)*.38,1.,6.));
 if(climate.x>0.)env=overcast_dome(env,ref.y,dusk,climate);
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

 // The shoal floor disappears gradually as the shelf drops away.
 float offshore=clamp(water_zone.x,0.,1.);
 vec2 bed=xz-v.xz*(2.45+world_p.y)/max(.14,v.y+.34)+micro*1.63;
 vec4 reef=texture(lather,bed*.021);
 float shallow=(.85*reef.b+.41*texture(lather,bed*.062).r+.13*reef.g);
 shallow=smoothstep(.15,1.28,shallow)*exp(-r*.027-1.86*offshore);
 vec3 deep=mix(vec3(.002,.043,.090),vec3(.001,.054,.155),offshore);
 deep=mix(deep,vec3(.003,.131,.176),water_zone.z*.54);
 vec3 teal=vec3(.008,.34,.28);
 vec3 water=mix(deep,teal,shallow);
 float scatter=clamp(world_p.y*.24+peaks*.64,-.32,.58);
 water*=.45+.68*facing+scatter;
 // Shadow in the trough under a rolling lip, with a brighter forward face.
 water*=1.-.29*water_zone.y;
 vec2 ray=bed*.186+micro*.173;
 float caustic=texture(focus_map,ray+.024*t).r*texture(focus_map,ray.yx*vec2(-.931,.931)+.022*t).r;
 water+=vec3(.149,.574,.399)*(caustic-.024)*shallow*shallow*2.7*(1.-dusk*.82);
 float forward=pow(max(0.,dot(v,-sun)),4.);
 float trans=clamp((.41+world_p.y)*.39+peaks*.94,0.,1.);
 water+=mix(vec3(.004,.12,.099),vec3(.003,.124,.155),offshore)*trans*(.21+1.93*forward);
 water+=vec3(.001,.109,.079)*smoothstep(.08,.28,peaks)*(.21+forward);
 water*=mix(vec3(1.),vec3(.46,.395,.435),dusk);
 float shadow=smoothstep(.0,.6,boundary(along(xz-hull+sun.xz*.58,bow),footprint));
 water*=mix(.63,1.,smoothstep(-.07,.59,edge));
 water*=1.-clamp(shadow_fin,0.,1.)*.53;
 water*=mix(.48+.52*shadow,.79+.21*shadow,dusk);
 env*=mix(.14,1.,smoothstep(-.05,.44,boundary(along(xz-hull+ref.xz*1.1,bow),footprint)));
 vec3 col=mix(water,env,fres);
 if(climate.x>0.){
  vec3 shade=vec3(.54,.68,.75)-vec3(.22,.235,.18)*climate.z;
  col*=mix(vec3(1.),shade,climate.x);
  col+=vec3(.16,.24,.37)*climate.w*(.35+.65*fres);
  col+=vec3(.068,.095,.12)*drop_glint;
  if(climate.w>.001)col+=climate.w*reflected_bolt(xz,ref,fres);
 }
 // Narrow facet glints and a filtered glitter path at grazing angles
 vec3 h=normalize(sun+v);
 float nh=max(dot(n,h),.0);
 float rough=.056+.049*smoothstep(2.,75.,r)+.064*smoothstep(85.,640.,r);
 float a2=rough*rough;
 float f=1.+nh*nh*(a2-1.);
 float spec=a2/(3.14159*f*f);
 float f0=.022+.978*pow5f(1.-clamp(dot(sun,h),0.,1.));
 vec3 radiance=mix(vec3(5.5,5.25,4.89),vec3(2.5,1.32,.56),dusk);
 vec3 glint=radiance*min(10.,f0*spec/(4.*max(nv,.09)))*shadow*smoothstep(.0,.125,facing)*(1.-.756*dock_glint);
 glint*=(1.-.94*climate.x)*(1.-.99*climate.y);
 col+=glint;
 vec4 f1=texture(lather,p*.39+vec2(.015,-.034)*t);
 vec4 f2=texture(lather,p*1.74+micro*.105-vec2(.046,.036)*t);
 float broken=f1.r*.51+f2.g*.29+f1.g*.225+f2.a*.13;
 float contact=exp(-max(0.,edge)*3.4)*(.95+.22*sin(6.5*edge-2.5*t+f1.r*5.));
 contact+=exp(-abs(edge-.22-f1.g*.17)*7.4)*smoothstep(.42,.91,f1.b)*.58;
 contact+=.914*(wake-trail);
 float whitecaps=smoothstep(.238,.51,peaks)*.62;
 whitecaps+=smoothstep(.115,.32,peaks)*offshore*(.082*climate.y+.145*climate.z);
 float spent=water_zone.y*(1.-smoothstep(.02,.76,plunge.y));
 float lace_noise=smoothstep(.31,.76,f1.b*.63+f2.r*.46+gust.g*.18-.1);
 contact+=spent*(.18+.94*lace_noise)*(.39+.84*gust.r);
 if(offshore>.0){
  float windrows=smoothstep(.13,.34,peaks)*smoothstep(.36,.76,broken);
  whitecaps+=offshore*.27*windrows;
 }
#ifdef REEF_SHEET
 col=barrel_color(col,env,glint,n,v,t,breaker,plunge,facing);
#endif
 col*=1.-board_shadow*.5;
 float foam=smoothstep(.957,1.087,broken+contact*.539+whitecaps);
 foam+= .085*smoothstep(.835,.976,broken+.43*contact+whitecaps);
 // Smoothly expose low-power wake history, including turns and run-down.
 if(trail>.001){
  float vent=smoothstep(.0,.48,trail);
  float bubbles=smoothstep(.54,.82,broken+.21*(gust.r-.5)+.17*(d.x+d.y)+.18*min(trail,1.));
  foam=max(foam,vent*(.075+.91*bubbles));
  col+=vec3(.007,.12,.105)*vent*(1.-.67*dusk);
 }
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
 if(climate.x>0.){
  haze=1.-exp(-r*(.00131+.00072*climate.x+.0033*climate.y+.0042*climate.z));
  mist=mix(mist,cloud_haze(dusk,climate)/.59,climate.x);
  col*=1.-.19*climate.x-.12*climate.z;
 }
 col=mix(col,.59*mist,haze*.96);
 ALBEDO=max(col,vec3(0.));
}

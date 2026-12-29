shader_type spatial;
render_mode cull_disabled;
uniform int species;
uniform int part;
uniform bool silhouette=false;

// UVs track longitudinal distance and flank height through each tail beat.
float spot(vec2 p,vec2 center,vec2 radii){
 return 1.-smoothstep(.74,1.,length((p-center)/radii));
}
float stripe(float d,float radius){
 return 1.-smoothstep(radius*.76,radius,abs(d));
}
void fragment(){
 if(!FRONT_FACING) NORMAL=-NORMAL;
 vec3 c=COLOR.rgb;
 float glint=0.;
 vec2 uv=UV;
 float x=uv.x;
 float y=uv.y*2.-1.;
 if(part==0){
  float flank=smoothstep(.17,.25,x)*(1.-smoothstep(.73,.85,x));
  vec2 tile=vec2(x*44.,y*6.);
  tile.x+=.5*mod(floor(tile.y),2.);
  vec2 cell=fract(tile)-.5;
  float rim=length(vec2(cell.x-.4,cell.y*.84));
  float scales=stripe(rim-.67,.077)*flank;
  float aa=1.-smoothstep(.16,.56,length(fwidth(tile)));
  c*=1.-aa*scales*.19;
  glint=flank*aa*(.4+.6*scales);
  float lateral=y-.1-.05*cos(10.*x);
  c+=vec3(.16,.19,.18)*stripe(lateral,.025)*flank;
  if(species==0){
   c=mix(c,vec3(.025,.19,.29),.44*stripe(lateral-.13,.17)*flank);
   float studs=spot(vec2(fract((x-.19)*16.),lateral),vec2(.5,.18),vec2(.123,.073));
   c=mix(c,vec3(.012,.051,.068),studs*flank);
   c+=vec3(.19,.14,.05)*stripe(lateral+.09,.053)*flank;
  }else if(species==1){
   vec2 stepper=vec2(x*22.,y*3.65);
   stepper.x+=.5*mod(floor(stepper.y),2.);
   float edge=length(fract(stepper)-vec2(.09,.5));
   c=mix(c,vec3(.57,.079,.18),.54*stripe(edge-.72,.107)*flank);
   c=mix(c,vec3(.028,.8,.57),.42*flank*stripe(y+.26,.23));
  }else if(species==2){
   c=mix(c,vec3(.02,.064,.17),stripe(lateral-.16,.19)*.65);
   c+=vec3(.24,.33,.31)*stripe(lateral+.13,.064);
  }else if(species==3){
   float bands=cos((y+.37+.066*cos(x*7.))*30.);
   c=mix(c,vec3(.018,.065,.099),.88*smoothstep(.18,.81,bands)*flank*(1.-smoothstep(-.21,.11,y)));
  }else if(species==4){
   c=mix(c,vec3(.89,.53,.045),.91*stripe(lateral,.13)*smoothstep(.15,.28,x));
   c=mix(c,vec3(.06,.09,.064),.85*stripe(x-.119-.064*y,.031)*smoothstep(-.1,.38,y));
  }else if(species==5){
   float bars=max(stripe(x-.155+.023*y,.055),stripe(x-.327+.075*y,.079));
   bars=max(bars,stripe(x-.557+.111*y,.084));
   c=mix(c,vec3(.013,.022,.032),bars);
   c=mix(c,vec3(1.,.59,.018),smoothstep(.653,.764,x));
  }else if(species==6){
   c=mix(c,vec3(.99,.63,.055),stripe(lateral-.013,.112));
   c=mix(c,vec3(.067,.017,.02),max(spot(uv,vec2(.42,.68),vec2(.051,.14)),spot(uv,vec2(.741,.6),vec2(.049,.28))));
  }else if(species==7){
   vec2 seed=vec2(x*14.,y*2.93);
   seed.x+=.44*floor(seed.y)+.17*sin(y*12.);
   float dotting=spot(fract(seed),vec2(.5),vec2(.253,.16));
   c=mix(c,vec3(.98,.85,.49),dotting*smoothstep(-.66,-.25,y));
   c=mix(c,vec3(.093,.079,.027),spot(uv,vec2(.32,.55),vec2(.077,.19)));
  }else if(species==8){
   float tiger=x*55.+1.78*sin(y*2.3+x*8.)+y*.6;
   c=mix(c,vec3(.98,.742,.43),smoothstep(.24,.65,sin(tiger)));
   c=mix(c,vec3(.19,.022,.014),smoothstep(.36,.76,cos(2.*tiger))*.81);
  }else if(species==9){
   vec2 seed=vec2(x*24.+.27*sin(y*13.),y*4.);
   seed.x+=.63*floor(seed.y);
   float freckle=spot(fract(seed),vec2(.5),vec2(.19,.135));
   c=mix(c,vec3(.019,.174,.318),freckle*flank);
   c+=vec3(.23,.15,.0)*stripe(y+.28,.32)*flank;
  }else if(species==10){
   c+=vec3(.19,.21,.29)*stripe(lateral,.1);
   c*=.94+.062*sin(x*167.+y*3.);
   glint=.98;
  }else if(species==11){
   c=mix(c,vec3(.058,.366,.473),.69*stripe(lateral-.1,.22)*flank);
   c+=vec3(.015,.034,.094)*stripe(y-.37,.29)*flank;
  }
  c+=.094*pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),2.)*vec3(.25,.96,.87);
 }else if(part==1){
  float thread=pow(abs(cos(uv.x*37.7)),8.);
  c*=.82+.22*thread;
  c+=vec3(.071,.084,.06)*smoothstep(.83,.99,uv.y);
  if(species==2){
   c=mix(c,vec3(.57,.84,.93),.96*smoothstep(.907,.98,uv.y));
   c=mix(c,vec3(.032,.086,.18),stripe(uv.y-.7,.098));
  }else if(species==1){
   c=mix(c,vec3(.97,.37,.25),.79*stripe(uv.y-.86,.106));
   c+=vec3(.02,.36,.31)*smoothstep(.91,.96,uv.y);
  }else if(species==6 || species==7 || species==8){
   float band=sin(uv.y*19.+uv.x*2.);
   c=mix(c,vec3(.98,.742,.43),.74*smoothstep(.83,.99,band));
   if(species==8)c=mix(c,vec3(.09,.017,.01),smoothstep(.45,.9,cos(uv.x*64.))*smoothstep(.0,.68,uv.y));
  }
 }
 ALBEDO=silhouette?vec3(.0):c;
 EMISSION=silhouette?vec3(.023,.077,.08):c*.052;
 if(species==11 && part==3 && !silhouette) EMISSION+=c*1.12;
 SPECULAR=silhouette?0.:.49;
 ROUGHNESS=part==3?.115:(part==1?.39:.32-.14*glint);
 METALLIC=part==0?.16:0.;
 CLEARCOAT=silhouette?0.:.33;
 CLEARCOAT_ROUGHNESS=.18;
 RIM=silhouette?0.:.23;
 RIM_TINT=.62;
}

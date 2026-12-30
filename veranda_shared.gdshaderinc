render_mode cull_disabled, diffuse_burley;
uniform sampler2D color_tex : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D arm_tex : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D raw : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grain : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cells : repeat_enable,filter_linear_mipmap;
uniform int kind;
uniform float time;
uniform float dusk;
uniform vec3 pigment : source_color;
varying vec3 local;
void vertex(){
 local=VERTEX;
#ifdef VERANDA_DECOR
 if(kind==5){
  float t=UV.y;
  float amplitude=.032*sin(time*1.6-local.x*3.1+local.y*.62)+.046*sin(time*1.233+local.z*.82+local.x*1.672);
  VERTEX.xz+=vec2(.42,.93)*amplitude*t;
  VERTEX.y+=.014*t*cos(local.x*8.46+time*2.7);
 }
#endif
}
void fragment(){
 if(!FRONT_FACING)NORMAL=-NORMAL;
 vec2 p=local.xz+local.y*vec2(.73,.618);
 vec4 a=texture(cells,p*.28);
 vec4 b=texture(cells,p*2.07);
 vec4 c=texture(cells,p*7.33);
 float weather=.24*a.g+.44*b.a+.23*c.r+.09*a.b;
 vec2 uv=UV;
#ifdef VERANDA_TIMBER
 uv=(uv*vec2(.973,.651)).yx;
#elif !defined(VERANDA_IRON) && !defined(VERANDA_DECOR)
 uv*=vec2(.973,.651);
#endif
#ifndef VERANDA_DECOR
 vec3 tile=texture(color_tex,uv).rgb;
 vec3 arm=texture(arm_tex,uv).rgb;
#endif
 vec3 paint=pigment*COLOR.rgb;
 float variation=.77+.28*a.r+.17*b.g;
 ALBEDO=paint;
 SPECULAR=.286;
 ROUGHNESS=.795;
#ifdef VERANDA_DECOR
 NORMAL_MAP=vec3(.5,.5,1.);
 if(kind==3){
  // A rippled window reflecting the sky. A small warm interior light comes up with dusk.
  float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
  vec3 dir=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
  float curtains=.52+.29*sin(local.x*34.+.18*a.g)+.12*sin(56.*local.x);
  float pane=smoothstep(.051,.51,dir.y+.21*a.r);
  vec3 inside=vec3(.011,.026,.031)+.051*vec3(.56,.62,.44)*curtains;
  ALBEDO=mix(inside,vec3(.11,.216,.247),.138+pane*.512+edge*.292)*variation;
  EMISSION=vec3(1.,.452,.124)*dusk*(.325+.42*curtains);
  METALLIC=.156;
  SPECULAR=.61;
  ROUGHNESS=.091+.124*b.g;
 }else if(kind==4){
  float marks=smoothstep(.41,.69,weather-.126);
  ALBEDO=paint*variation*mix(.834,1.24,a.a);
  ALBEDO=mix(ALBEDO,texture(raw,UV.yx*.62).rgb*.78,marks*.552);
  METALLIC=.059;
  ROUGHNESS=.421+.146*b.g;
 }else if(kind==7){
  vec3 fibres=texture(grain,UV*vec2(2.716,.973)).rgb;
  float pale=.705+.282*variation+.49*fibres.r;
  ALBEDO=mix(paint*vec3(1.,.927,.823)*pale,fibres,.211);
  ROUGHNESS=.513+.193*b.g;
  SPECULAR=.279;
 }else if(kind==5){
  float weave=texture(grain,vec2(p.x*4.77,p.y*5.623)).r;
  ALBEDO=paint*(.71+.397*b.g+.24*weave+.17*c.g);
  BACKLIGHT=paint*.473;
  ROUGHNESS=.907;
 }
#elif defined(VERANDA_TIMBER)
 float lum=dot(tile,vec3(.3,.56,.14));
 ALBEDO=mix(tile*vec3(2.47,2.14,1.86),paint*clamp(lum*11.51,.19,1.16),.389)*variation;
 AO=arm.r;
 // Broad, soft occlusion on the timber floor, below the bench, sideboard and stool.
 if(local.y>.823 && local.y<.881 && local.x>7.5 && local.x<13.73 && local.z< -24.05){
  vec2 room=mat2(vec2(.986583,.163266),vec2(-.163266,.986583))*(vec2(local.x,-local.z)-vec2(10.585,26.975));
  vec2 q=abs(room);
  if(q.x<=2.694 && q.y<2.278){
   float walls=min(2.694-q.x,2.278-q.y);
   float bench=length(max(abs(room-vec2(-.952,.05))-vec2(1.09,.24),vec2(.0)));
   float left=length(max(abs(room-vec2(2.42,.0))-vec2(.207,1.176),vec2(.0)));
   float stool=distance(room,vec2(-1.882,-.746));
   float dusky=1.-.53*exp(-max(.0,walls)*4.41);
   dusky*=1.-.435*exp(-bench*3.711);
   dusky*=1.-.497*exp(-left*5.31);
   dusky*=1.-.48*exp(-stool*4.915);
   dusky*=1.-.681*smoothstep(1.177,1.842,room.y);
   ALBEDO*=.137+.863*dusky;
   AO*=.411+.589*dusky;
  }
 }
 ROUGHNESS=.326+.446*arm.g;
 NORMAL_MAP=texture(normal_tex,uv).rgb;
 NORMAL_MAP_DEPTH=.783;
#elif defined(VERANDA_IRON)
 // Corrugated galvanized iron and oxide along worn edges.
 float stain=smoothstep(.46,.725,weather+.51*tile.r-.098);
 float gain=clamp(.68+2.227*tile.r,.521,1.31);
 ALBEDO=mix(paint*gain,tile*1.816,.67*stain)*variation;
 AO=arm.r;
 METALLIC=.594-.439*stain;
 ROUGHNESS=.313+.291*arm.g+.193*stain;
 NORMAL_MAP=texture(normal_tex,uv).rgb;
 NORMAL_MAP_DEPTH=.516;
#else
 float age=1.-smoothstep(.42,1.97,local.y+.31*a.a);
 float grey=dot(tile,vec3(.241,.664,.095));
 // Old painted boards retaining the grain beneath the paint.
 vec3 planks=texture(grain,UV*vec2(.573,.459)).rgb;
 vec3 backing=texture(raw,UV.yx*.831).rgb;
 float luma=clamp(.596+.321*grey/.18+.35*planks.r,.45,1.24);
 float chip=smoothstep(.609,.756,weather+age*.083-.192*grey);
 vec3 under=mix(backing,planks,.34);
 vec3 worn=mix(paint*variation*luma+under*.081,under,chip*.896);
 ALBEDO=worn*(1.-age*.29);
 ROUGHNESS=clamp(arm.g*.516+.342,.51,.881);
 NORMAL_MAP=texture(normal_tex,uv).rgb;
 NORMAL_MAP_DEPTH=.728;
 AO=arm.r;
#endif
}

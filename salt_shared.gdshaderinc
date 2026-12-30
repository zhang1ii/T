render_mode cull_disabled, diffuse_burley,specular_schlick_ggx;
uniform sampler2D grain : source_color,filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal,filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D oxide : source_color,filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D freckle : filter_linear_mipmap,repeat_enable;
uniform sampler2D strand : filter_linear_mipmap_anisotropic,repeat_enable;
uniform int surface=0;
uniform vec3 tint : source_color=vec3(1.);
uniform float patina=.2;
uniform float metal=0.;
uniform float shine=.65;
uniform float emit_power=0.;
uniform float clock=0.;
#ifdef SALT_CANVAS
// Keep the neutral tangent-space normal as a material input. Folding it
// to a literal changes the highlights on the two-sided signal flag.
uniform vec3 flat_normal=vec3(.5,.5,1.);
#endif
varying vec3 pos;
void vertex(){
 pos=VERTEX;
#ifdef SALT_CANVAS
 float w=UV.x;
 float v=UV.y;
 float a=8.2*w-5.6*clock+v*.71+sin(clock*1.63);
 float b=15.*w-8.6*clock-v*2.39;
 VERTEX.z+=w*(.085*sin(a)+.024*sin(b)+.055*cos(clock*2.1));
 VERTEX.y+=w*(.054*cos(a)+.092*sin(clock*1.82)+.026*cos(v*5.6+clock*3.1));
 VERTEX.x+=w*.047*sin(clock*2.+v+.8);
#endif
}
void fragment(){
 vec2 uv=UV;
 vec2 pp=pos.xz*.87+vec2(.807,.468)*pos.y;
 vec4 stain=texture(freckle,pp*.23);
 vec4 grit=texture(freckle,pp*1.65);
 vec3 base=tint;
 ROUGHNESS=shine;
 METALLIC=metal;
 SPECULAR=.36;
 if(!FRONT_FACING){NORMAL=-NORMAL;}
#ifdef SALT_TIMBER
 vec3 al=texture(grain,uv).rgb;
#ifdef WOOD_PAIR
 vec4 packed_wood=texture(arm,uv);
 vec2 ao=packed_wood.ba;
#else
 vec3 ao=texture(arm,uv).rgb;
#endif
 base=al*tint*COLOR.rgb;
 base*=.77+stain.b*.47;
 float damp=1.-smoothstep(.31,.43,stain.r*.6+grit.r*.12+grit.g*.09+.06);
 float wet=clamp(damp*.76+smoothstep(1.38,2.1,abs(pos.x))*.22+smoothstep(2.,2.55,abs(pos.z))*.29,0.,1.);
 base=mix(base,base*vec3(.44,.49,.54),wet);
 ROUGHNESS=clamp(ao.g*.8+.115-wet*.51,.17,.97);
 SPECULAR=.31+wet*.13;
#ifdef WOOD_PAIR
 NORMAL_MAP=vec3(packed_wood.rg,1.);
#else
 NORMAL_MAP=texture(relief,uv).rgb;
#endif
 NORMAL_MAP_DEPTH=surface==2?.59:.48;
 AO=ao.r;
 if(surface==2){
  float band=step(abs(pos.x-1.715),.042)+step(abs(pos.x+1.715),.042);
  float flake=smoothstep(.57,.74,.57*grit.b+.22*grit.a+.39*ao.r-.06);
  base=mix(base,vec3(.68,.65,.49),clamp(band*flake*.75,0.,1.));
 }
#elif defined(SALT_CORD)
 vec4 fibers=texture(strand,vec2(uv.x,-uv.y*.64));
 base*=.32+.81*fibers.r;
 base*=.62+.52*stain.r+.29*grit.g;
 NORMAL_MAP=vec3(fibers.gb,1.);
 NORMAL_MAP_DEPTH=.94;
 ROUGHNESS=.86;
#elif defined(SALT_CANVAS)
 NORMAL_MAP=flat_normal;
 float weave=texture(strand,uv*vec2(4.,2.)).a;
 vec3 face_normal=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
 NORMAL=face_normal*sign(dot(face_normal,VIEW));
 base*=.48+weave*.38+.29*stain.g;
 SPECULAR=.03;
 float seam=step(min(uv.y,1.-uv.y),.023)+step(uv.x,.017);
 base*=1.-.37*seam;
 EMISSION=base*.158;
 ROUGHNESS=.87;
 BACKLIGHT=base*.22;
#else
 vec3 rust=texture(oxide,pp*.91).rgb;
 float spot=grit.a*.31+stain.r*.52+grit.g*.28;
 float wear=smoothstep(.89-patina*.39,.95-patina*.31,spot);
 base*=.61+.56*grit.g+.25*stain.b;
 base=mix(base,rust*1.31,wear*min(patina*2.,1.));
 ROUGHNESS=clamp(shine+.34*(stain.a-.5)+wear*.28,.14,.97);
 METALLIC=metal*(1.-wear);
 if(patina>.0){
  NORMAL_MAP=texture(relief,pp*.84).rgb;
  NORMAL_MAP_DEPTH=patina*.42;
 }
 EMISSION=tint*emit_power;
#endif
 ALBEDO=max(base,vec3(.001));
}

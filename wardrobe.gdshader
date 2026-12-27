shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec3 pigment:source_color;
uniform sampler2D fleck:repeat_enable,filter_linear_mipmap;
uniform sampler2D weave:repeat_enable,filter_linear_mipmap;
uniform int kind=0;
uniform bool old=false;
instance uniform float chat=0.;
instance uniform float blink=0.;
varying vec3 local;
void vertex(){
 local=VERTEX;
 if(kind==1){
  float lip_y=old?-.007:-.002;
  vec3 center=vec3(.0,lip_y,.111);
  vec3 d=(local-center)*vec3(31.,57.,32.);
  float lips=max(0.,1.-dot(d,d));
  VERTEX.y-=lips*clamp(.3+(lip_y-local.y)*128.,0.,1.)*.0062*chat;
  vec3 e=vec3(abs(local.x)-.031,local.y-.065,local.z-(old?.086:.084))*vec3(43.,64.,37.);
  float wink=clamp(1.42-dot(e,e),.0,1.)*blink;
  VERTEX.y+=wink*clamp((.065-local.y)*1.53,-.01,.006);
  VERTEX.z+=.0023*wink;
 }
}
void fragment(){
 if(!FRONT_FACING)NORMAL=-NORMAL;
 vec2 p=local.xy+local.z*vec2(.73,.59);
 vec4 stain=texture(fleck,p*4.7);
 vec4 fine=texture(weave,p*5.9);
 vec3 c=pigment*COLOR.rgb;
 ROUGHNESS=.71;
 SPECULAR=.29;
 if(kind==1){
  c*=.93+.085*stain.g+.079*stain.r;
  ROUGHNESS=.475+.11*stain.a;
  SPECULAR=.31;
  BACKLIGHT=pigment*vec3(.51,.28,.18);
  RIM=.21;
  RIM_TINT=.9;
  EMISSION=c*.038;
 } else if (kind==2){
  c*=.86+.236*stain.r;
  ROUGHNESS=.55;
  RIM=.27;
 } else if(kind==3){
  SPECULAR=.54;
  ROUGHNESS=.176;
 } else if(kind==4){
  METALLIC=.702;
  ROUGHNESS=.287;
 } else if(kind==5){
  c*=.71+.28*stain.r+.26*stain.g+.13*fine.b;
  ROUGHNESS=.57;
 } else{
  c*=.618+.21*stain.r+.28*stain.g+.25*fine.a;
  ROUGHNESS=.806;
  RIM=.13;
 }
 ALBEDO=max(vec3(.001),c);
}

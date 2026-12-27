shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D grain:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D fleck:repeat_enable,filter_linear_mipmap;
uniform sampler2D detail:repeat_enable,filter_linear_mipmap;
uniform sampler2D iron:source_color,repeat_enable,filter_linear_mipmap;
uniform vec3 pigment:source_color;
uniform float time;
uniform int kind;
varying vec3 local;
void vertex(){
 local=VERTEX;
 if(kind==3){
  float t=min(1.,.049*max(0.,VERTEX.y-.682));
  float gust=sin(.61*time+VERTEX.x*.43+VERTEX.z*.13);
  VERTEX.x+=(.13*gust+.032*sin(1.63*time+VERTEX.z*2.7+VERTEX.x*.71))*t;
  VERTEX.y+=.074*sin(time*.95+VERTEX.x*.74)*t;
 }
}
void fragment(){
 if(!FRONT_FACING)NORMAL=-NORMAL;
 vec2 p=local.xz+local.y*vec2(.584,.773);
 vec4 a=texture(fleck,p*.271);
 vec4 d=texture(fleck,p*1.17);
 vec4 b=texture(fleck,p*6.719);
 float patch=(a.a+.5*d.r+.3*d.b)/1.8;
 vec3 c=pigment*COLOR.rgb;
 ROUGHNESS=.84;
 SPECULAR=.263;
 if(kind==1){
  vec3 worn=texture(grain,UV).rgb;
  float flake=smoothstep(.566,.741,patch*.729+d.r*.201+b.g*.184);
  c=mix(c*(.436+.476*d.r+.272*a.b+.147*b.a)+worn*.185,worn*.74,flake*.81);
  NORMAL_MAP=texture(detail,UV).rgb;
  NORMAL_MAP_DEPTH=.495;
 }else if(kind==2){
  float stain=smoothstep(.471,.663,patch*.782+b.a*.233+.063);
  vec3 rusty=texture(iron,p*.38).rgb;
  c=mix(c*(.515+.54*d.r+.33*b.g),rusty*.884,stain*.522);
  METALLIC=.48;
  ROUGHNESS=.511+.204*stain;
 }else if(kind==3){
  c*=.555+.38*a.r+.235*d.b+.17*b.g;
  c*=.692+.308*smoothstep(.25,7.,local.y);
  BACKLIGHT=c*.61;
  SPECULAR=.171;
  ROUGHNESS=.744;
 }else if(kind==4){
  float wet=1.-smoothstep(-.365,.044,local.y+.114*a.b-.062+.034*d.r);
  float sandgrit=texture(fleck,p*17.863).r;
  c*=.649+.311*a.g+.264*b.r+.202*sandgrit-.364*wet;
  c*=mix(vec3(1.),vec3(.837,.725,.593),wet);
  NORMAL_MAP=vec3(.5+.124*(sandgrit-.5),.5+.09*(b.a-.5),1.);
  NORMAL_MAP_DEPTH=.64;
  ROUGHNESS=.88-.501*wet;
 }else if(kind==5){
  c*=.32+.58*a.g+.316*d.b+.34*b.g;
  NORMAL_MAP=texture(detail,p*.529).rgb;
  NORMAL_MAP_DEPTH=.931;
 }else if(kind==6){
  if(patch*.71+d.a*.214+.189*b.g>.759)discard;
  c*=.57+.39*a.g+.219*b.b;
 }else{
  c*=.813+.481*a.g;
 }
 ALBEDO=max(vec3(.002),c);
}

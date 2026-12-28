shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D weave:repeat_enable,filter_linear_mipmap;
uniform sampler2D fleck:repeat_enable,filter_linear_mipmap;
uniform int finish=0;
varying vec3 local;
void vertex(){
 local=VERTEX;
}
void fragment(){
 if(!FRONT_FACING)NORMAL=-NORMAL;
 vec2 p=local.xy+local.z*vec2(.48,.927);
 vec4 stains=texture(fleck,p*4.7);
 vec4 fiber=texture(weave,p*6.3);
 vec3 c=COLOR.rgb;
 float grit=stains.g*.42+stains.r*.58;
 if(finish==1){
  c*=.94+.17*grit;
  BACKLIGHT=c*vec3(.72,.36,.22);
  ROUGHNESS=.39+stains.a*.12;
  SPECULAR=.38;
  EMISSION=c*.063;
 }else if(finish==2){
  ROUGHNESS=.19+.22*stains.b;
  SPECULAR=.49;
  CLEARCOAT=.5;
  CLEARCOAT_ROUGHNESS=.25;
  c*=.882+.23*grit;
 }else if(finish==3){
  SPECULAR=.73;
  ROUGHNESS=.13;
  METALLIC=.46;
 }else{
  c*=.696+.373*grit+fiber.r*.29;
  ROUGHNESS=.64+.17*grit;
  RIM=.25;
  RIM_TINT=.95;
  SPECULAR=.27;
 }
 ALBEDO=max(vec3(.002),c);
}

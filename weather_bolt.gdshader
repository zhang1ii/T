shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float flash;
uniform sampler2D vapour : repeat_enable, filter_linear_mipmap;
// Positive strength is a short filament. Negative strength is a soft
// cloud or contact bloom in the same batch, behind intervening geometry.
varying vec3 channel;

void vertex(){
 vec3 pos=MODELVIEW_MATRIX[3].xyz;
 float power=INSTANCE_CUSTOM.w;
 if(power<.0){
  pos.xy+=VERTEX.xy*INSTANCE_CUSTOM.xy;
  channel=vec3(power,0.,INSTANCE_CUSTOM.z);
 }else{
  // Expand a ray in camera space. Rounded ends bridge adjacent rays.
  vec3 segment=mat3(VIEW_MATRIX)*INSTANCE_CUSTOM.xyz;
  vec2 projected=segment.xy+pos.xy*segment.z/max(1.,-pos.z);
  float length_xy=max(.0001,length(projected));
  float width=max(.4,-pos.z*.0175)*(.53+.47*power);
  vec2 axis=projected/length_xy;
  pos+=segment*VERTEX.y;
  pos.xy+=(axis*VERTEX.y+vec2(-axis.y,axis.x)*VERTEX.x)*width;
  channel=vec3(power,length_xy/width,0.);
 }
 POSITION=PROJECTION_MATRIX*vec4(pos,1.);
}

void fragment(){
 vec2 p=2.*UV-1.;
 float strength=channel.x;
 vec3 glow=vec3(.46,.69,1.13);
 if(strength<.0){
  vec4 n=texture(vapour,UV*.51+vec2(channel.z,.103));
  float rim=max(.0,1.-dot(p,p));
  ALBEDO=glow*(.22+.94*n.g+.40*n.r);
  ALPHA=flash*(-strength)*rim*rim;
 }else{
  float tip=max(.0,abs(p.y)*(1.+channel.y)-channel.y);
  float r=length(vec2(p.x,tip));
  float aura=max(.0,1.-r);
  float core=1.-smoothstep(.034,.21,r);
  ALBEDO=glow*(.29*aura*aura)+vec3(5.3,5.9,6.8)*core;
  ALPHA=flash*strength;
 }
}

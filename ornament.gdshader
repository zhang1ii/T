shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color;
uniform bool leaves=false;
uniform bool cotton=false;
uniform sampler2D fleck : repeat_enable,filter_linear_mipmap;
uniform sampler2D fiber : repeat_enable,filter_linear_mipmap;
uniform float time=0.;
varying vec3 point;
void vertex(){
 point=VERTEX;
 if(leaves){
  float t=max(0.,VERTEX.y-.331);
  float wind=.041*sin(time*1.95+VERTEX.x*3.1)+.016*sin(time*4.68+VERTEX.z*2.7);
  VERTEX.x+=t*t*(wind-.069);
  VERTEX.z+=.34*t*t*wind;
 }
}
void fragment(){
 if(!FRONT_FACING) NORMAL=-NORMAL;
 vec2 p=point.xy+.68*point.z;
 vec4 stain=texture(fleck,p*.58);
 float fine=texture(fiber,p*4.1).a;
 ALBEDO=tint*COLOR.rgb*(.66+.35*stain.g+.25*stain.r+.17*fine);
 ROUGHNESS=.84;
 SPECULAR=.24;
 if(cotton) {
  ALBEDO*=.85+.22*fine;
  ROUGHNESS=.91;
 }
 if(leaves) {
  ALBEDO*=.76+.4*smoothstep(.33,1.,point.y);
  BACKLIGHT=ALBEDO*.67;
 }
}

shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D wool:repeat_enable,filter_linear_mipmap;
uniform sampler2D stains:repeat_enable,filter_linear_mipmap;
uniform vec3 dye:source_color;
uniform int finish=0;
uniform bool near_paper=false;
varying vec3 local;
void vertex(){
 local=VERTEX;
 POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
 if(near_paper){POSITION.z=mix(POSITION.z,POSITION.w,.61);}
}
void fragment(){
 if(!FRONT_FACING)NORMAL=-NORMAL;
 vec2 p=local.xy+local.z*vec2(.781,.543);
 vec4 d=texture(stains,p*8.);
 vec4 q=texture(wool,p*5.2);
 vec3 c=dye;
 float rough=.78;
 float shine=.25;
 if(finish==0){
   float tex=.63+.28*q.g+.3*d.r+.12*q.b;
   c*=tex;
   rough=.73+.1*q.b;
   RIM=.135;
 }else if(finish==1){
   float spots=smoothstep(.57,.74,texture(stains,31.*p).a);
   c*=.93+.09*d.g+.103*d.r-.067*spots;
   rough=.485+.106*d.b;
   BACKLIGHT=c*vec3(.562,.295,.171);
   EMISSION=c*.049;
   RIM=.14;
   RIM_TINT=.85;
 }else if(finish==2){
   c*=.6+.421*d.b+.313*d.g+.14*q.r;
   rough=.42+.258*q.g;
   shine=.34;
 }else if(finish==3){
   rough=.32;METALLIC=.72;shine=.6;
 }else if(finish==4){
   rough=.178;shine=.63;
 }
 ALBEDO=max(c,vec3(.003));
 SPECULAR=shine;
 ROUGHNESS=rough;
}

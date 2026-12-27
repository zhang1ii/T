shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D ink : source_color, filter_linear_mipmap;
uniform sampler2D tooth : filter_linear_mipmap,repeat_enable;
uniform float unfold=1.;
uniform float light=0.;
uniform int form=0;
uniform float curl=0.;
void vertex(){
 vec2 uv=UV;
 if(form==0){
  float arc=sin(uv.x*3.1415926);
  float creases=abs(fract(.5+2.*uv.x)-.5);
  VERTEX.z+=(.012+.059*(1.-unfold))*creases*2.-.016*arc-.009*abs(uv.y-.44);
  VERTEX.y+=.007*cos(uv.x*7.2+.65)+.0016*sin(uv.x*19.5);
  VERTEX.z+=.003*sin(5.1*uv.y+uv.x*7.)+.0071*abs(uv.y-.53);
 } else{
  VERTEX.z+=.008*uv.x*uv.x+.021*curl*(uv.y-.42)*(uv.y-.42);
 }
 POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
 POSITION.z=mix(POSITION.z,POSITION.w,.61);
}
void fragment(){
 vec4 age=texture(tooth,UV*.833+vec2(.6,.247));
 vec4 dust=texture(tooth,UV*4.12);
 vec4 paper=texture(tooth,UV*21.);
 vec2 q=abs(UV-vec2(.5,.5));
 float rim=max(q.x,q.y);
 float fleck=.943+age.g*.089+(paper.a-.5)*.045+(dust.b-.5)*.044;
 float border=smoothstep(.455,.51,rim+age.g*.013);
 vec3 c=texture(ink,UV).rgb;
 if(form==0){
  vec2 fold=fract(vec2(UV.x*4.,UV.y*2.));
  vec2 valley=min(fold,1.-fold);
  float d=min(valley.x*.58,valley.y);
  float crimp=.14*exp(-d*222.)+.117*exp(-d*69.);
  float pitch=step(.5,fract(2.*UV.x));
  float shade=(pitch-.5)*.073+.057*smoothstep(.0,.21,d);
  float highlight=.146*exp(-abs(d-.005)*139.);
  c*=1.+shade+highlight-crimp-(.091*UV.y);
  c=mix(c,c*vec3(.895,.697,.546),border*(.076+.62*age.b));
  c*=fleck*(1.025-.14*pow(length(q*1.42),2.));
  c+=vec3(.017,.016,.013)*paper.r;
  if(rim>.4994+paper.r*.00094)discard;
 } else{
  float framing=step(.031,UV.x)*step(UV.x,.969)*step(.047,UV.y)*step(UV.y,.875);
  vec2 picture=(UV-vec2(.031,.047))/vec2(.938,.828);
  vec3 print_c=texture(ink,picture).rgb;
  vec3 ivory=vec3(.933,.894,.794)*fleck;
  c=mix(ivory,print_c*.966+vec3(.009,.007,.006),framing);
  c+=vec3(.034,.031,.023)*pow(max(0.,cos(UV.x*4.11+UV.y*2.71+curl)),8.);
  if(form==2)c=ivory;
 }
 c*=mix(vec3(1.,.992,.966),vec3(.974,.765,.563),light*.48);
 ALBEDO=c;

}

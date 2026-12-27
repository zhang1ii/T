shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fleck:repeat_enable,filter_linear_mipmap;
uniform int part=0;
uniform vec3 pigment:source_color;
instance uniform vec4 beat=vec4(0.,0.,0.,0.);
varying vec3 local;
float ease_tail(float a) {return smoothstep(-.19,1.34,a);}
float displacement(float a){
 float reach=max(0.,a+.12);
 float stroke=beat.x-2.28*a;
 float arc=-beat.y*(a*a*.065+.086*reach*reach);
 return arc+ease_tail(a)*(.235*sin(stroke)+.036*sin(stroke*2.7))*beat.z;
}
void vertex(){
 local=VERTEX;
 float z=VERTEX.z;
 float lift=displacement(z);
 float slope=(displacement(z+.006)-lift)/.006;
 float norm=inversesqrt(1.+slope*slope);
 // Vertical tail strokes, with the flukes feathered into the stroke.
 VERTEX.y=lift+local.y*norm;
 VERTEX.z-=local.y*slope*norm;
 VERTEX.z-=ease_tail(z)*(.045*beat.y+.067*beat.z*abs(sin(beat.x-1.3)));
 NORMAL.yz=vec2(NORMAL.y+slope*NORMAL.z,NORMAL.z-slope*NORMAL.y)*norm;
 if(part==3){
  float flex=smoothstep(.22,.51,abs(local.x));
  VERTEX.y+=flex*(beat.w+.013*sin(beat.x-1.2));
 }
}
void fragment(){
 if(!FRONT_FACING) NORMAL=-NORMAL;
 vec3 c=pigment;
 vec2 p=local.zy+.53*local.x;
 vec4 stain=texture(fleck,p*.88);
 if(part==0){
  float r=length(local.xy+vec2(.0,.018));
  float n=local.y/max(.045,r);
  float mask=local.y+.053+.019*cos(local.z*5.)-.013*cos(local.z*7.9);
  mask+=.059*smoothstep(.75,1.1,-local.z);
  float f=smoothstep(-.058,.096,mask);
  float shoulder=smoothstep(-.017,.16,mask+.078*exp(-9.*(local.z+.49)*(local.z+.49)));
  vec3 slate=vec3(.039,.071,.104);
  vec3 steel=vec3(.119,.184,.211);
  vec3 belly=vec3(.53,.582,.55);
  vec3 flank=mix(belly,steel,f);
  c=mix(flank,slate,shoulder*(.6+.4*smoothstep(.0,.78,n)));
  c=mix(c,steel,.48*exp(-abs(mask-.015)*24.));
  float eye=length((local.zy+vec2(.851,.008))*vec2(.48,1.6));
  c=mix(c,vec3(.018,.04,.058),.79*(1.-smoothstep(.012,.065,eye)));
 }
 c*=.897+.122*stain.r+.118*stain.a;
 ALBEDO=c;
 ROUGHNESS=part==5?.111:(.154+.086*stain.r);
 SPECULAR=.56;
 CLEARCOAT=.34;
 CLEARCOAT_ROUGHNESS=.174;
 RIM=.17;
 RIM_TINT=.35;
}

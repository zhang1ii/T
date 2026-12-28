// One folded ribbon from the trough, up the wall, around the lip, down the back.
// This is real overhanging geometry. The Pacific grid remains below the ribbon.
uniform sampler2D wave_profile : filter_linear,repeat_disable;
instance uniform int break_index = -1;
instance uniform float reef_length = 1.;
vec4 sea_column(float s){
 vec2 dims=vec2(textureSize(wave_profile,0));
 return textureLod(wave_profile,(vec2((dims.x-1.)*s/reef_length,float(break_index))+.5)/dims,0.);
}
vec2 surf_bezier(vec2 a, vec2 b, vec2 c, vec2 d, float t){
 float h=1.-t;
 return a*h*h*h + b*3.*h*h*t + c*3.*h*t*t + d*t*t*t;
}
vec2 barrel_section(float k,vec4 w){
 float curl=w.z;
 float hub=mix(7.9,-.94,curl);
 vec2 p;
 if(k<2.){
  // Keep this lower cubic in sync with SurfBreak.floor_y.
  float u=.5*k;
  p=vec2(13.*u-9.3,.425*u*u*u);
 }else if(k<3.){
  p=surf_bezier(vec2(3.7,.425),vec2(5.68,.62),vec2(mix(6.82,3.54,curl),.88),vec2(hub,.88),k-2.);
 }else if(k<5.25){
  float u=clamp(min(k-3.,5.25-k),0.,1.);
  float a=u*curl*1.63;
  vec2 radial=vec2(-sin(a),cos(a));
  float cap=clamp((k-4.)*4.,0.,1.);
  p=vec2(hub,.58)+radial*vec2(5.38+.94*cap,.30+.12*cap);
  p.y-=(.15*curl+.53*w.w)*u*u*u;
  p+=vec2(-cos(a)*.44,-.048*sin(a))*sin(cap*3.14159265)*curl;
 }else{
  p=surf_bezier(vec2(hub,1.),vec2(hub+7.,1.),vec2(12.5,0.),vec2(26.,0.),(k-5.25)/2.75);
 }
 return vec2(w.x+p.x,w.y*p.y-.065);
}

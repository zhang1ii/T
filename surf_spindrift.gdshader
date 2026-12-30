shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled,depth_draw_never,shadows_disabled;
#include "res://surf_profile.gdshaderinc"
uniform sampler2D lather : filter_linear_mipmap, repeat_enable;
uniform sampler2D gust_map : filter_linear, repeat_disable;
uniform bool gusting=false;
uniform vec2 storm_wind=vec2(0.);
uniform float dusk;
uniform vec3 sun;
#include "res://ocean_swell.gdshaderinc"
varying vec3 noise_coords;
varying vec3 density;

void vertex(){
 // Stable samples in reef space. Use real seconds for the ballistic part
 // of the motion and normalized age for the fade at birth and death.
 vec4 rnd=INSTANCE_CUSTOM;
 float s=rnd.x*reef_length;
 vec4 w=sea_column(s);
 float seed=rnd.y;
 // An integer number of lifetimes per 128 s epoch keeps droplets
 // continuous when rebasing, even on voyages lasting several days.
 float rate=round((.76+.68*rnd.z)*128.)/128.;
 float t=fract(wave_time*rate+seed*43.1);
 float age=t/rate;
 float size=.0;
 float opacity=.0;
 float roll=(rnd.w-.5)*2.17+t*(seed-.5);
 vec2 p;
 vec2 stretch=vec2(1.);
 if(seed<.36){
  // Frayed jets falling from the lip.
  p=barrel_section(4.12+.29*(rnd.w-.5),w);
  p.x+=.83*(rnd.z-.5)*(1.+t)-age*(.64+1.2*rnd.w);
  p.y-=age*(.34+1.53*rnd.z);
  size=(.43+rnd.w*1.28)*(.85+.76*t);
  opacity=.79*w.z;
  stretch=vec2(.89,1.13+.8*t);
  roll*=.5;
 }else if(seed<.61){
  // A gust stretches the plume along and behind the crest.
  p=barrel_section(5.25+.65*(rnd.w-.5),w);
  p.x+=age*(2.37+2.8*rnd.z);
  p.y+=age*(3.6+2.14*rnd.w);
  size=(.98+rnd.z*2.14)*(.59+t);
  opacity=.27+.21*w.z;
 }else if(seed<.91){
  // Throw the impact cloud forward past the curtain. A low, dense sheet
  // of churn is visible through the gaps before the lip fully collapses.
  p=barrel_section(4.11,w);
  float impact=(1.-.42*smoothstep(.25,5.2,p.y))*smoothstep(.04,.56,w.w);
  p.x+=(rnd.z-.71)*(2.7+5.8*age)-.54;
  p.y=.115+age*(2.9+rnd.w*3.45);
  size=(1.53+rnd.z*2.17)*(.8+.72*t);
  opacity=impact*.98;
 }else{
  // Individual droplets travel farther than the curtains of water.
  p=barrel_section(4.08,w);
  p.x-=age*(1.4+3.5*rnd.w);
  p.y+=age*(1.1+4.7*rnd.z);
  size=.038+.082*rnd.w;
  opacity=.84*w.z;
  stretch.y=1.+abs(1.1+4.7*rnd.z-9.81*age)*.33;
  roll*=.42;
 }
 p.y-=4.905*age*age;
 s+=age*(.58+1.67*rnd.z);
 vec3 center=(MODEL_MATRIX*vec4(p.x,p.y,reef_length*.5-s,1.)).xyz;
 if(squall.w>0.)center.xz+=storm_wind*front_weight(center.xz)*age*age*.35;
 if(gusting){
  vec2 dims=vec2(textureSize(gust_map,0));
  vec2 uv=(vec2(rnd.x*(dims.x-1.),float(break_index))+.5)/dims;
  center.xz+=textureLod(gust_map,uv,0.).rg*age*age*.46;
 }
 float range=distance(CAMERA_POSITION_WORLD,center);
 opacity*=smoothstep(1.,6.,w.y)*(1.-smoothstep(97.,202.,range));
 opacity*=smoothstep(.0,.16,t)*(1.-smoothstep(.39,1.,t));
 // Reject invisible samples before evaluating the long swell. Limit the
 // apparent size of nearby billboards to keep the rider's view clear.
 if(opacity>.002)center.y+=sea_base_height(center.xz);
 vec3 ray=center-CAMERA_POSITION_WORLD;
 float dist=max(.001,length(ray));
 opacity*=smoothstep(.66,3.3,dist);
 // A low impact cloud can put a dozen overlapping quads in front of the
 // lens. Thin those layers without dropping individual jets or droplets.
 float clear=smoothstep(6.,26.,dist);
 if(seed<.36){
  opacity*=mix(.51,.93,clear);
 }else if(seed>=.61 && seed<.91){
  opacity*=mix(.32,.78,clear);
  size*=mix(.86,.97,clear);
 }
 vec2 offset=VERTEX.xy*min(size,.25*dist)*stretch;
 vec2 rotated=mat2(vec2(cos(roll),sin(roll)),vec2(-sin(roll),cos(roll)))*offset;
 if(opacity<.002)rotated=vec2(0.);
 vec3 pos=center+INV_VIEW_MATRIX[0].xyz*rotated.x+INV_VIEW_MATRIX[1].xyz*rotated.y;
 POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(pos,1.);
 noise_coords=vec3(rnd.zw+vec2(t*.045,t*.097),seed);
 density=vec3(opacity,.72+.29*rnd.z,smoothstep(.17,.96,dot(ray,sun)/dist));
}

void fragment(){
 vec2 p=UV*2.-1.;
 float radius=dot(p,p);
 float soft=1.-smoothstep(.13,1.,radius);
 float cloud=1.;
 float vapor=1.;
 if(noise_coords.z<.91){
  vec4 coarse=texture(lather,noise_coords.xy+UV*.175);
  vec4 fine=texture(lather,noise_coords.yx+UV*.57+coarse.rb*.047);
  vec4 fizz=texture(lather,noise_coords.xy+UV*1.76+fine.rb*.041);
  cloud=coarse.b*.55+fine.r*.47+fizz.g*.27;
  vapor=smoothstep(.24,.825,cloud-.34*radius);
 }
 vec3 tint=mix(vec3(1.17,1.47,1.68),vec3(1.41,.967,.66),dusk);
 float rim=density.z*(.19+.75*radius);
 vec3 sunlight=mix(vec3(1.73,1.61,1.45),vec3(1.92,1.34,.74),dusk);
 ALBEDO=density.y*(tint*(.69+.38*cloud)+rim*sunlight);
 ALPHA=density.x*soft*(.085+vapor*.98);
}

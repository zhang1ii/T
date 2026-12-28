#include "res://surf_profile.gdshaderinc"
varying vec4 breaker; // distance along the reef, profile coordinate, height, forward throw
varying vec2 plunge; // closing curtain, height above the underlying Pacific
// Animated, stretched ridges and strings of white water follow the sheet up
// and over, even where its normal is pointing straight down.
vec3 barrel_color(vec3 base,vec3 sky,vec3 glint,vec3 normal,vec3 eye,float t,vec4 face,vec2 spill,float lighting){
 float s=face.x;
 float k=face.y;
 float h=face.z;
 float curl=face.w;
 float throw_lip=smoothstep(2.8,4.1,k)*(1.-smoothstep(4.18,5.44,k));
 float outside=smoothstep(4.,4.25,k);
 float f=clamp(spill.y/max(h,.1),0.,1.);
 float foam_line=abs(4.12-k);
 vec2 stream=vec2(s-.67*t,k*6.5-t*3.74);
 vec4 scatter=texture(lather,stream*vec2(.103,.045));
 vec4 bands=texture(lather,stream*vec2(.285,.051)+scatter.rg*.19);
 vec4 grain=texture(lather,stream*vec2(1.23,.47)+bands.gb*.14);
 vec4 flake=texture(lather,stream*vec2(2.4,1.5)+grain.rb*.078);
 float turbulence=.35*scatter.r+.43*bands.g+.38*grain.r+.17*flake.g;
 float face_light=clamp(.48+.36*lighting+.46*f+.38*(scatter.g-.5),.12,1.35);
 float shallow=smoothstep(.09,.88,f);
 vec3 depth=mix(vec3(.003,.069,.129),vec3(.014,.336,.481),shallow);
 depth=mix(depth,vec3(.027,.36,.459),.38*bands.b);
 float above=smoothstep(2.,2.99,k)*(1.-outside);
 float pocket=clamp(curl*(1.-outside)*(.4+.72*above)*(1.-.63*throw_lip),0.,1.);
 depth*=face_light*(1.-.49*pocket)*mix(vec3(1.),vec3(.49,.41,.52),dusk);
 float rim=smoothstep(.59,.89,turbulence);
 vec3 inner=mix(vec3(.028,.425,.61),vec3(.32,.23,.161),dusk);
 depth+=inner*(.26*rim+.28*throw_lip)*(.3+.7*shallow);
 float fresnel=pow(1.-clamp(abs(dot(normal,eye)),0.,1.),3.);
 vec3 water=mix(depth,sky,(.046+.35*fresnel)*(.89-.65*pocket));
 water+=glint*(1.-.66*pocket);
 float rough=sin(s*1.42-t*3.2)*.047+sin(s*3.3+t*2.14)*.024;
 float crest=1.-smoothstep(.014,.272,foam_line+rough-.73*(turbulence-.54));
 float streaks=smoothstep(.726,1.04,turbulence)*smoothstep(1.3,3.93,k);
 float cap=smoothstep(.62,.96,turbulence)*smoothstep(.66,.91,f)*outside;
 float wash=smoothstep(.44,.92,turbulence+.05)*spill.x*smoothstep(2.4,3.98,k);
 float foam=clamp(crest*(.43+.67*bands.r)+streaks*.94+cap*.83+.52*wash,0.,1.);
 vec3 white=mix(vec3(.85,1.09,1.22),vec3(1.13,.798,.54),dusk)*(.48+.36*lighting+.45*turbulence);
 vec3 result=mix(water,white,foam);
 float weight=smoothstep(.0,.74,spill.y)*smoothstep(.05,1.1,h);
 return mix(base,result,weight);
}

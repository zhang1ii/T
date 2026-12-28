shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled,depth_draw_never,shadows_disabled;
#include "res://surf_profile.gdshaderinc"
uniform sampler2D lather : filter_linear_mipmap, repeat_enable;
uniform float clock;
uniform float dusk;
uniform vec2 hull;
varying vec4 noise_coords;
varying vec2 density;

void vertex(){
 // Stable random samples in reef space, not screen-space snow. Rebirth at
 // the lip, fall under gravity, then soften into mist just above the trough.
 vec4 rnd=INSTANCE_CUSTOM;
 float s=rnd.x*reef_length;
 vec4 w=sea_column(s);
 float seed=rnd.y;
 float t=fract(clock*(.76+.68*rnd.z)+seed*43.1);
 float size=.0;
 float opacity=.0;
 float roll=(rnd.w-.5)*2.17+t*(seed-.5);
 vec2 p;
 vec2 stretch=vec2(1.);
 if(seed<.43){
  // Fast jets and frayed white water hanging from the pitching lip.
  p=barrel_section(4.12+.29*(rnd.w-.5),w);
  p.x+=.93*(rnd.z-.5)*(1.+t)-t*(.67+.81*rnd.w);
  p.y-=t*(.74+1.82*rnd.z)+3.12*t*t;
  size=(.38+rnd.w*1.46)*(.84+.78*t);
  opacity=.73*w.z;
  stretch=vec2(.73,1.24+t);
  roll*=.29;
 }else if(seed<.70){
  // Backlit spray carried off the highest part of the ridge.
  p=barrel_section(5.25+.65*(rnd.w-.5),w);
  p.x+=t*(2.37+2.8*rnd.z);
  p.y+=t*(3.6+2.14*rnd.w)-4.13*t*t;
  size=(1.1+rnd.z*2.33)*(.59+t);
  opacity=.39;
 }else{
  // Impact cloud and spray kicked back into the hollow.
  p=barrel_section(4.11,w);
  float impact=smoothstep(.07,.66,w.w);
  p.x+=(rnd.z-.58)*(2.3+5.9*t);
  p.y=.035+t*(3.3+rnd.w*4.76)-5.3*t*t;
  size=(1.43+rnd.z*2.28)*(.72+.81*t);
  opacity=impact*.78;
 }
 vec3 center=(MODEL_MATRIX*vec4(p.x,p.y,reef_length*.5-s,1.)).xyz;
 float dist=distance(CAMERA_POSITION_WORLD,center);
 opacity*=smoothstep(1.,6.,w.y)*smoothstep(3.6,9.,distance(hull,center.xz));
 opacity*=smoothstep(1.,4.,dist)*(1.-smoothstep(97.,202.,dist));
 opacity*=smoothstep(.0,.16,t)*(1.-smoothstep(.39,1.,t));
 vec2 offset=VERTEX.xy*size*stretch;
 vec2 rotated=mat2(vec2(cos(roll),sin(roll)),vec2(-sin(roll),cos(roll)))*offset;
 if(opacity<.002)rotated=vec2(0.);
 vec3 pos=center+INV_VIEW_MATRIX[0].xyz*rotated.x+INV_VIEW_MATRIX[1].xyz*rotated.y;
 POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(pos,1.);
 noise_coords=vec4(rnd.zw+vec2(t*.045,t*.097),t,seed);
 density=vec2(opacity,.75+.29*rnd.z);
}
void fragment(){
 vec2 p=UV*2.-1.;
 vec4 coarse=texture(lather,noise_coords.xy+UV*.19);
 vec4 fine=texture(lather,noise_coords.yx+UV*.67+coarse.rb*.094);
 vec4 fizz=texture(lather,noise_coords.xy+UV*1.76+fine.gb*.053);
 float cloud=coarse.g*.57+fine.r*.51+fizz.a*.22;
 float vapor=smoothstep(.25,.83,cloud-.42*dot(p,p));
 float soft=1.-smoothstep(.17,1.,dot(p,p));
 vec3 tint=mix(vec3(1.29,1.64,1.98),vec3(1.51,1.05,.74),dusk);
 ALBEDO=tint*density.y*(.72+.39*cloud);
 ALPHA=density.x*soft*(.09+vapor*1.28);
}

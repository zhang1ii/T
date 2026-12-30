shader_type sky;
#include "res://light.gdshaderinc"
#include "res://weather_sky.gdshaderinc"

// The material stays bound. Updating the three texels avoids dirtying the
// 256px sky radiance map on every gust. No TIME means a photograph freezes
// both cloud layers and the light reflected from the lightning channel.
uniform sampler2D sky_state : hint_default_black,filter_nearest,repeat_disable;
uniform sampler2D sky_noise : filter_linear_mipmap,repeat_enable;

vec3 weather_view(vec3 dir,vec3 clear_color,vec4 climate){
 float cover=climate.x;
 float rain=climate.y;
 float storm=climate.z;
 vec2 drift=textureLod(sky_state,vec2(5./6.,.5),.0).xy/4096.;
 // Intersect a spherical cloud deck. Its finite horizon keeps the far
 // layers from collapsing into horizontal bands at grazing angles.
 float up=max(dir.y,.0);
 vec2 deck=dir.xz*(2.016/(sqrt(up*up+.032256)+up));
 vec2 upper=deck*.076-drift+vec2(.13,.77);
 vec4 high=texture(sky_noise,upper);
 vec2 shear=(high.rb-.5)*.082;
 vec2 lower=deck*.182-3.*drift+shear;
 vec4 scud=texture(sky_noise,lower);
 vec4 fringe=texture(sky_noise,lower.yx*vec2(-2.,2.)+.11*(scud.br-.5));
 // Read the same two decks a short distance toward the sun. An exposed
 // shoulder catches light while a high bank shadows the underside.
 vec2 toward=sun.xz*.026;
 vec4 lit=texture(sky_noise,lower+toward);
 float height=.57*high.r+.28*high.b+.15*scud.b;
 float mass=.51*scud.r+.26*scud.b+.18*fringe.b+.05*scud.g;
 float thick=smoothstep(.30,.79,.59*height+.41*mass+.067*rain);
 float underside=smoothstep(.32,.76,mass+.095*(height-.5));
 float edge=clamp((mass-dot(lit.rb,vec2(.64,.36)))*2.7,.0,1.);
 float facing=max(.0,dot(sun,dir));
 float glint=facing*facing;
 vec3 veil=cloud_haze(dusk,climate);
 vec3 bright=veil*vec3(1.29,1.23,1.17);
 vec3 shade=veil*mix(vec3(.38,.46,.56),vec3(.18,.26,.37),storm);
 vec3 bank=mix(bright,shade,.72*thick+.28*underside);
 vec3 rim=mix(vec3(.73,.84,.96),vec3(1.,.62,.31),dusk);
 bank+=rim*(.067+.55*glint*glint)*(.23+.77*edge)*(1.-.87*storm)*(1.-.83*thick);
 bank*=1.+.22*(fringe.r-.5)+.067*(fringe.g-.5);
 // Dense low clouds descend into the mist. At grazing angles the sky
 // converges to the same veil as the sea and the distant islands.
 float visible=smoothstep(.005,.185,up*(.89+.22*height));
 bank=mix(veil,bank,visible);
 float opacity=clamp(cover*(.47+.72*thick)+rain*.45+storm*.42,.0,1.);
 vec3 sky_color=mix(clear_color,bank,opacity);
 if(climate.w>.0){
  vec3 bolt=textureLod(sky_state,vec2(.5,.5),.0).xyz;
  // The visible branches end 0.294 ranges above the sea. Illuminate
  // their surroundings with a broad pulse modulated by cloud thickness.
  vec3 gap=dir-normalize(vec3(bolt.x,.294,bolt.z));
  gap.y*=1.35;
  float halo=exp(-dot(gap,gap)*20.);
  sky_color+=vec3(.19,.30,.47)*climate.w*halo*(1.19-.74*thick+.26*edge);
 }
 return sky_color;
}

void sky(){
 vec3 d=EYEDIR;
 d.y=max(0.0,d.y);
 vec3 col=ambient_dome(normalize(d),0.18);
 float disk=max(dot(sun,d),0.);
 col+=dusk*vec3(6.,3.55,1.28)*pow(disk,5200.);
 if(!AT_CUBEMAP_PASS){
  vec4 climate=textureLod(sky_state,vec2(1./6.,.5),.0);
  if(climate.x>.0)col=weather_view(EYEDIR,col,climate);
 }
 COLOR=col;
}

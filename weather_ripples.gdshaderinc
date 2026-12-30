uniform vec3 bolt_point=vec3(0.);

// Compare the existing reflected ray with the vertical plane through
// the strike. The waves break the core and the surrounding blue haze
// into glints. Rays pointing away from (or beyond) the strike miss it.
vec3 reflected_bolt(vec2 surface,vec3 reflected,float fresnel){
 vec2 delta=bolt_point.xz-surface;
 vec2 axis=delta*inversesqrt(max(.01,dot(delta,delta)));
 float miss=dot(reflected.xz,vec2(-axis.y,axis.x));
 float facing=smoothstep(.74,.94,dot(reflected.xz,axis));
 float height=1.-smoothstep(.23,.39,reflected.y);
 float beam=exp(-1100.*miss*miss)+.19*exp(-80.*miss*miss);
 return vec3(1.14,1.54,2.08)*beam*facing*height*(.11+.84*fresnel);
}

// Fragment detail for the nearby, open sea only. The caller skips this
// entirely in dry weather. xy is a slope, z is the glint of a new impact.
vec3 rain_ripples(vec2 world,float t,float distance_m,float amount){
 vec2 grid=world*1.94;
 vec3 id=fract((floor(grid).xyx+.31)*vec3(.1031,.1137,.1379));
 id+=dot(id,id.yzx+19.19);
 vec3 seed=fract((id.xxy+id.yzz)*id.zyx);
 // The sea rebases wave_time every 128 seconds. Keep both the age and
 // the jitter of a still-active impact continuous across that boundary.
 float trips=round(145.+78.*seed.x);
 float cycle=t*(trips/128.)+seed.y;
 float age=fract(cycle)*1.55;
 float fade=smoothstep(.0,.053,age)*(1.-smoothstep(.22,1.,age));
 fade*=smoothstep(.88*seed.z,.88*seed.z+.12,amount)*(1.-smoothstep(5.5,14.,distance_m));
 // Change the landing point only while the cell is quiescent. Its largest
 // ring plus both slopes fits inside the cell even at maximum jitter.
 float index_in_epoch=floor(cycle)-trips*step(trips,cycle);
 vec2 jitter=fract(seed.yx+index_in_epoch*vec2(.75488,.56984))-.5;
 vec2 delta=fract(grid)-.5-.45*jitter;
 float radius=length(delta);
 float offset=radius-.212*age;
 float crest=1.-smoothstep(.005,.032,abs(offset-.015));
 float trough=1.-smoothstep(.005,.032,abs(offset+.015));
 vec2 slope=delta/max(radius,.021)*(.088*crest-.064*trough);
 float impact=(1.-smoothstep(.016,.064,radius))*(1.-smoothstep(.05,.33,age));
 return vec3(slope,.29*crest+impact)*fade;
}

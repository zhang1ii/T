// Linear radiance. The sky, sea reflection and distant spray share the same
// rain veil, even when the reflected view has no room for a cloud lookup.
// haze_profile = cloud cover, rainfall, storm strength, lightning pulse.
vec3 cloud_haze(float dusk_amount, vec4 haze_profile){
 vec3 bright=mix(vec3(.42,.55,.69),vec3(.53,.37,.29),dusk_amount);
 vec3 shower=mix(vec3(.24,.322,.405),vec3(.297,.225,.211),dusk_amount);
 vec3 squall_tint=mix(vec3(.122,.175,.237),vec3(.148,.139,.172),dusk_amount);
 return mix(mix(bright,shower,haze_profile.y),squall_tint,haze_profile.z)
       +vec3(.048,.065,.105)*haze_profile.w;
}

vec3 overcast_dome(vec3 clear_color,float altitude,float dusk_amount,vec4 haze_profile){
 vec3 horizon=cloud_haze(dusk_amount,haze_profile);
 vec3 ceiling=horizon*mix(vec3(.61,.67,.74),vec3(.32,.405,.52),haze_profile.z);
 vec3 radiance=mix(horizon,ceiling,smoothstep(.0,.56,altitude));
 float opaqueness=clamp(.68*haze_profile.x+.24*haze_profile.y+.08*haze_profile.z,.0,1.);
 return mix(clear_color,radiance,opaqueness);
}

shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;
uniform sampler2D speckle : repeat_enable,filter_linear_mipmap;
uniform float clock;
uniform float dusk;
uniform vec4 climate=vec4(.0);
varying vec3 drop;

void vertex(){
 float age=max(.0,clock-INSTANCE_CUSTOM.w);
 float life=length(MODEL_MATRIX[1].xyz);
 float progress=age/max(.001,life);
 vec3 velocity=INSTANCE_CUSTOM.xyz;
 vec3 center=MODEL_MATRIX[3].xyz+age*(velocity-vec3(.0,4.905*age,.0));
 float alpha=length(MODEL_MATRIX[2].xyz);
 float cloud=1.-smoothstep(.4,.78,alpha);
 // Fine spray forms streaks in the direction of travel. Slower puffs
 // broaden, lose contrast and dissolve before they can obscure the lens.
 vec2 v=(mat3(VIEW_MATRIX)*(velocity-vec3(.0,9.81*age,.0))).xy;
 vec2 axis=v*inversesqrt(.04+dot(v,v));
 float size=length(MODEL_MATRIX[0].xyz)*(.91+(.26+.83*cloud)*min(progress,1.));
 float streak=(1.-.42*cloud)*min(1.37,length(v)*.21);
 vec2 quad=VERTEX.xy*(.67+.18*cloud)+axis*dot(axis,VERTEX.xy)*streak;
 float fade=(1.-smoothstep(.34,1.,progress))*smoothstep(-.009,.015,age);
 fade*=smoothstep(.5,1.56,distance(CAMERA_POSITION_WORLD,center));
 vec4 pos=VIEW_MATRIX*vec4(center,1.);
 pos.xy+=quad*size*step(.001,fade);
 POSITION=PROJECTION_MATRIX*pos;
 drop=vec3(fract(float(INSTANCE_ID)*.618034),fade*alpha,cloud);
}

void fragment(){
 vec2 p=UV*2.-1.;
 vec4 noise=texture(speckle,UV*.088+drop.xx);
 vec4 flecks=texture(speckle,UV*.37+vec2(.0,drop.x));
 float mask=max(0.,1.-dot(p,p));
 float mist=smoothstep(.34,.79,noise.g*.69+flecks.r*.69-.23*length(p));
 ALBEDO=mix(vec3(1.19,1.42,1.49),vec3(1.26,.919,.691),dusk);
 ALBEDO*=vec3(1.)-vec3(.28,.225,.16)*climate.x-vec3(.22,.18,.16)*climate.z;
 ALBEDO+=vec3(.31,.42,.67)*climate.w;
 ALPHA=(.075+mist)*mask*drop.y*(1.-.31*drop.z);
}

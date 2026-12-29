shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform sampler2D speckle : repeat_enable,filter_linear_mipmap;
uniform float clock;
uniform float dusk;
varying vec2 drop;

void vertex(){
 // Immutable launch data. A change of course cannot drag an airborne drop.
 float age=clamp(clock-INSTANCE_CUSTOM.w,.0,.83);
 vec3 v=INSTANCE_CUSTOM.xyz;
 float life=clamp(.204*v.y+.04,.18,.82);
 vec3 center=MODEL_MATRIX[3].xyz+age*(v-vec3(.0,4.905*age,.0));
 float opacity=(1.-smoothstep(.57*life,life,age))*smoothstep(.0,.038,age);
 opacity*=smoothstep(.68,1.88,distance(CAMERA_POSITION_WORLD,center));
 vec4 pos=VIEW_MATRIX*vec4(center,1.);
 vec2 speed=(mat3(VIEW_MATRIX)*(v-vec3(.0,9.81*age,.0))).xy;
 float size=length(MODEL_MATRIX[0].xyz);
 vec2 axis=speed*inversesqrt(.01+dot(speed,speed));
 vec2 streak=axis*clamp(length(speed)*.044,.0,.73)*dot(axis,VERTEX.xy);
 pos.xy+=(VERTEX.xy+streak)*size*step(.001,opacity);
 POSITION=PROJECTION_MATRIX*pos;
 drop=vec2(fract(float(INSTANCE_ID)*.618034),opacity);
}

void fragment(){
 vec2 p=UV*2.-1.;
 vec4 n=texture(speckle,drop.xx+UV*.159);
 float mask=max(0.,1.-dot(p,p));
 float flecks=smoothstep(.2,.87,.54*n.g+.63*n.r);
 ALBEDO=mix(vec3(1.19,1.48,1.72),vec3(1.39,.92,.59),dusk);
 ALPHA=drop.y*mask*(.21+.76*flecks);
}

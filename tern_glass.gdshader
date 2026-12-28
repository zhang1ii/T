shader_type spatial;
render_mode specular_schlick_ggx, cull_back;
uniform sampler2D salt : repeat_enable, filter_linear_mipmap;
varying vec3 local;
void vertex(){
 local=VERTEX;
}
void fragment(){
 vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
 float sky=smoothstep(-.12,.32,ray.y);
 float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
 vec2 uv=vec2(local.x+local.z,local.y);
 float dust=texture(salt,uv*vec2(3.5,.8)).r;
 float edge=1.-smoothstep(0.,.092,min(local.y-1.6,2.28-local.y));
 vec3 tint=mix(vec3(.023,.099,.125),vec3(.19,.36,.43),sky);
 ALBEDO=tint;
 EMISSION=tint*(.12+.16*rim);
 ROUGHNESS=.095+.09*dust;
 METALLIC=.07;
 SPECULAR=.57;
 ALPHA=clamp(.17+.43*rim+.135*sky+.16*edge+.09*dust,.2,.88);
}

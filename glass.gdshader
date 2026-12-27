shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
uniform float power=0.;
void fragment(){
 float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
 ROUGHNESS=.153;
 METALLIC=.28;
 SPECULAR=.95;
 vec3 hot=vec3(1.,.345,.041);
 ALBEDO=mix(vec3(.107,.114,.106),hot,power*.57);
 EMISSION=hot*power*(.81+1.32*rim);
 ALPHA=.268+.6*rim+.17*power;
}

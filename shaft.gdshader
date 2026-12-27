shader_type spatial;
render_mode unshaded,blend_add,cull_front,depth_draw_never,shadows_disabled;
void fragment(){
 float distance_fade=pow(clamp(UV.y,0.,1.),2.2);
 float rim=smoothstep(.03,.46,abs(dot(normalize(NORMAL),normalize(VIEW))));
 ALBEDO=vec3(1.,.714,.318);
 ALPHA=.122*distance_fade*rim;
}

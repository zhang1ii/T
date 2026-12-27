shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;
uniform sampler2D speckle : repeat_enable,filter_linear_mipmap;
void fragment(){
 vec2 p=UV*2.-1.;
 vec4 noise=texture(speckle,UV*.088);
 vec4 flecks=texture(speckle,UV*.37);
 float mask=max(0.,1.-dot(p,p));
 float mist=smoothstep(.36,.81,noise.g*.77+flecks.r*.57-.19*length(p));
 ALBEDO=COLOR.rgb;
 ALPHA=(.13+.94*mist)*mask*COLOR.a;
}

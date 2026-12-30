shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Geometric fronds and grass have no cutout, relief map or metal texture.
// Keep the same two-sided response, vertex motion and transmitted light.
uniform sampler2D cells : repeat_enable,filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.);
uniform float time;
uniform float flex=.0;
uniform int kind;
varying vec2 world_xz;
varying vec2 blade_xz;

void vertex(){
 vec3 world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 world_xz=world_p.xz;
 blade_xz=VERTEX.xz;
 float gust=sin(.887*time+.384*world_p.x-.181*world_p.z)+.49*cos(.618*time-.364*world_p.x-.581*world_p.z);
 float w=kind==5 ? clamp(length(VERTEX.xz)*.34,.0,1.) : clamp(VERTEX.y*5.,0.,1.);
 float wind=gust+.32*sin(2.12*time-world_p.x*3.67+world_p.z*2.821);
 VERTEX.xz+=w*w*vec2(wind,wind*.635)*flex;
 VERTEX.y+=flex*w*(.64*gust+.33*cos(1.71*time+world_p.z*2.01+world_p.x*.732));
}
void fragment(){
 if(!FRONT_FACING)NORMAL=-NORMAL;
 vec3 rgb=tint*COLOR.rgb;
 float worldlight=.945+.078*sin(world_xz.x*.826+world_xz.y*.346);
 float mid=1.-abs(UV.x*2.-1.);
 vec4 a=texture(cells,vec2(UV.x*.147,UV.y*.38)+world_xz*.169);
 float blade=pow(max(.0,mid),8.);
 float vein=.78+.15*a.g+.15*sin(UV.x*23.)+.12*a.r+.12*blade;
 float gradient=kind==6?.381+.59*(1.-UV.y):.58+.46*smoothstep(.03,2.1,length(blade_xz));
 rgb*=gradient*vein*worldlight;
 rgb*=mix(vec3(.64,.83,.58),vec3(1.122,1.061,.61),smoothstep(.19,.89,a.r));
 rgb+=vec3(.039,.042,.013)*blade;
 vec3 up=mat3(VIEW_MATRIX)*vec3(.0,1.,.0);
 NORMAL=normalize(NORMAL+.48*up);
 ROUGHNESS=.687;
 SPECULAR=.2;
 BACKLIGHT=rgb*.84;
 ALBEDO=max(vec3(.002),rgb);
}

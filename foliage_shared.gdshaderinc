render_mode cull_disabled, diffuse_burley;
uniform sampler2D diffuse_map : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief_map : hint_normal, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D arm_map : repeat_enable,filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.);
#ifdef BLADE_CUTOUT
uniform sampler2D cutout : hint_default_white, repeat_enable,filter_linear_mipmap_anisotropic;
uniform float cutoff=.41;
#endif
#ifdef LEAF
uniform float time;
uniform float flex=.0;
varying vec2 world_xz;
varying float plant_height;
#endif
#ifdef ROCK
uniform sampler2D cells : repeat_enable,filter_linear_mipmap;
uniform int kind;
varying vec3 world_p;
varying float breeze;
#endif

#ifdef LEAF
void vertex(){
 plant_height=VERTEX.y;
 world_xz=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
 float gust=sin(.887*time+.384*world_xz.x-.181*world_xz.y)+.49*cos(.618*time-.364*world_xz.x-.581*world_xz.y);
 float w=clamp(VERTEX.y*2.,0.,1.);
 float wind=gust+.32*sin(2.12*time-world_xz.x*3.67+world_xz.y*2.821);
 VERTEX.xz+=w*w*vec2(wind,wind*.635)*flex;
 VERTEX.y+=flex*w*(.64*gust+.33*cos(1.71*time+world_xz.y*2.01+world_xz.x*.732));
}
#endif
#ifdef ROCK
// The dry line has always used time=0 for nonliving surfaces.
void vertex(){
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 breeze=sin(.384*world_p.x-.181*world_p.z)+.49*cos(-.364*world_p.x-.581*world_p.z);
}
#endif
void fragment(){
 if(!FRONT_FACING)NORMAL=-NORMAL;
#ifdef BLADE_CUTOUT
 float dist=length(VERTEX);
 float mask=texture(cutout,UV).r;
 if(mask<cutoff-.105*smoothstep(13.,47.,dist))discard;
#endif
 vec3 rgb=tint*COLOR.rgb;
 rgb*=texture(diffuse_map,UV).rgb;
 vec3 arm=texture(arm_map,UV).rgb;
 NORMAL_MAP=texture(relief_map,UV).rgb;
 NORMAL_MAP_DEPTH=.77;
 AO=arm.r;
#ifdef LEAF
 float worldlight=.945+.078*sin(world_xz.x*.826+world_xz.y*.346);
 float base=smoothstep(.0,.32,plant_height);
 rgb*=worldlight*mix(.506,1.21,base);
 rgb*=vec3(1.075,1.035,.836);
 vec3 up=mat3(VIEW_MATRIX)*vec3(.0,1.,.0);
 NORMAL=normalize(NORMAL+up*.322);
 BACKLIGHT=rgb*.68;
 SPECULAR=.214;
 ROUGHNESS=clamp(arm.g*.78+.185,.51,.844);
#else
 SPECULAR=.28;
 ROUGHNESS=clamp(arm.g*.78+.185,.24,.99);
#ifdef ROCK
 vec4 a=texture(cells,world_p.xz*.447+vec2(.17,.61)*world_p.y);
 float dry=smoothstep(-.123,.43,world_p.y+.213*a.r-.153+.022*breeze);
 rgb*=mix(vec3(.381,.512,.377),vec3(1.),dry);
 if(kind==4){
  AO=1.;
  ROUGHNESS=.858;
 }
 rgb*=.68+.46*a.g;
 float grey=dot(rgb,vec3(.297,.593,.11));
 rgb=mix(rgb,vec3(grey*.83,grey*.925,grey),.41);
 ROUGHNESS=mix(.207,ROUGHNESS,dry);
 NORMAL_MAP_DEPTH=.986;
#else
 METALLIC=arm.b;
#endif
#endif
 ALBEDO=max(vec3(.002),rgb);
}

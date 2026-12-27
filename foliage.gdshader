shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D diffuse_map : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief_map : hint_normal, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D arm_map : repeat_enable,filter_linear_mipmap;
uniform sampler2D cutout : hint_default_white, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cells : repeat_enable,filter_linear_mipmap;
uniform float time;
uniform int kind;
uniform bool leaves;
uniform bool opacity;
uniform vec3 tint : source_color = vec3(1.);
uniform float flex=.0;
uniform float cutoff=.41;
varying vec3 world_p;
varying vec3 local_p;
varying float breeze;
void vertex(){
 local_p=VERTEX;
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float gust=sin(.887*time+.384*world_p.x-.181*world_p.z)+.49*cos(.618*time-.364*world_p.x-.581*world_p.z);
 breeze=gust;
 if(leaves){
  float w=clamp(VERTEX.y*2.,0.,1.);
  if(kind==5){w=clamp(length(VERTEX.xz)*.34,.0,1.);}
  if(kind==6){w=clamp(VERTEX.y*5.,0.,1.);}
  float wind=gust+.32*sin(2.12*time-world_p.x*3.67+world_p.z*2.821);
  VERTEX.xz+=w*w*vec2(wind,wind*.635)*flex;
  VERTEX.y+=flex*w*(.64*gust+.33*cos(1.71*time+world_p.z*2.01+world_p.x*.732));
 }
}
void fragment(){
 if(!FRONT_FACING)NORMAL=-NORMAL;
 float dist=length(VERTEX);
 if(opacity){
  float mask=texture(cutout,UV).r;
  if(mask<cutoff-.105*smoothstep(13.,47.,dist))discard;
 }
 vec3 rgb=tint*COLOR.rgb;
 float worldlight=.945+.078*sin(world_p.x*.826+world_p.z*.346);
 ROUGHNESS=.78;
 SPECULAR=.28;
 if(kind==5||kind==6){
  float young=kind==6?1.:.57;
  float mid=1.-abs(UV.x*2.-1.);
  vec4 a=texture(cells,vec2(UV.x*.147,UV.y*.38)+world_p.xz*.169);
  float blade=pow(max(.0,mid),8.);
  float vein=.78+.15*a.g+.15*sin(UV.x*23.)+.12*a.r+.12*blade;
  float gradient=kind==6?.381+.59*(1.-UV.y):.58+.46*smoothstep(.03,2.1,length(local_p.xz));
  rgb*=gradient*vein*worldlight;
  rgb*=mix(vec3(.64,.83,.58),vec3(1.122,1.061,.61),smoothstep(.19,.89,a.r));
  rgb+=vec3(.039,.042,.013)*blade;
  vec3 up=mat3(VIEW_MATRIX)*vec3(.0,1.,.0);
  NORMAL=normalize(NORMAL+.48*up);
  ROUGHNESS=.687;
  SPECULAR=.2;
  BACKLIGHT=rgb*.84;
 }else{
  vec3 al=texture(diffuse_map,UV).rgb;
  vec3 arm=texture(arm_map,UV).rgb;
  rgb*=al;
  NORMAL_MAP=texture(relief_map,UV).rgb;
  NORMAL_MAP_DEPTH=.77;
  ROUGHNESS=clamp(arm.g*.78+.185,.24,.99);
  AO=arm.r;
  METALLIC=arm.b;
  if(leaves){
   float base=smoothstep(.0,.32,local_p.y);
   rgb*=worldlight*mix(.506,1.21,base);
   rgb*=vec3(1.075,1.035,.836);
   vec3 up=mat3(VIEW_MATRIX)*vec3(.0,1.,.0);
   NORMAL=normalize(NORMAL+up*.322);
   BACKLIGHT=rgb*.68;
   SPECULAR=.214;
   METALLIC=.0;
   ROUGHNESS=clamp(ROUGHNESS,.51,.844);
  }else if(kind==3||kind==4){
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
   METALLIC=.0;
   NORMAL_MAP_DEPTH=.986;
  }
 }
 ALBEDO=max(vec3(.002),rgb);
}

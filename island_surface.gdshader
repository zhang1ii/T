shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D color_tex : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D arm_tex : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D mix_color_tex : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D mix_normal_tex : hint_normal, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D mix_arm_tex : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wet_color_tex : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wet_normal_tex : hint_normal, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wet_arm_tex : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cells : repeat_enable,filter_linear_mipmap;
uniform int kind;
uniform vec3 pigment : source_color=vec3(1.);
varying vec3 local;
varying vec3 slope;
void vertex(){local=VERTEX; slope=NORMAL;}
float mask2(vec2 xy,vec2 size){return length(max(abs(xy)-size,vec2(0.)));}
void fragment(){
 // A submerged camera renders the planar reflection. Never reflect the underside of the beach.
 if(CAMERA_POSITION_WORLD.y<-.01 && kind<2 && local.y<-.407)discard;
 if(!FRONT_FACING)NORMAL=-NORMAL;
 vec2 p=local.xz;
 vec2 tilt=p+vec2(.42,.64)*local.y;
 vec4 a=texture(cells,tilt*.149);
 vec4 b=texture(cells,tilt*.423);
 float shade=.697+.311*a.r+.247*b.b;
 SPECULAR=.245;
 ROUGHNESS=.84;
 if(kind==0){
  // Pale coral sand, a dark wrack line and a grass verge. xy here is shoreline coordinates.
  vec2 ground=vec2(p.x,-p.y);
  vec2 uv=UV*vec2(.878,.878);
  vec2 hair=mat2(vec2(.716,-.651),vec2(.651,.716))*uv*1.713+vec2(.33,.31);
  vec3 sand=texture(color_tex,uv).rgb;
  vec3 sandarm=texture(arm_tex,uv).rgb;
  vec3 drydetail=texture(normal_tex,uv).rgb;
  vec3 fine=texture(wet_color_tex,hair).rgb;
  vec3 finerm=texture(wet_arm_tex,hair).rgb;
  vec3 relief=texture(wet_normal_tex,hair).rgb;
  float dry=smoothstep(-.414,.108,local.y+.097*(b.g-.5)+.086*(a.g-.5));
  float grass=1.-smoothstep(.0,1.34,mask2(ground-vec2(3.43,20.36),vec2(.49,2.77)));
  grass=max(grass,1.-smoothstep(.0,1.64,mask2(ground-vec2(-2.893,21.14),vec2(1.37,5.25))));
  grass=max(grass,smoothstep(23.16,25.8,ground.y)*(smoothstep(5.89,7.26,ground.x)));
  grass=max(grass,smoothstep(25.57,27.977,ground.y));
  grass=max(grass,smoothstep(17.91,21.775,ground.x)*smoothstep(19.2,21.84,ground.y));
  grass=max(grass,1.-smoothstep(.0,1.02,abs(length(ground-vec2(14.55,21.636))-.09)));
  grass=max(grass,1.-smoothstep(.0,1.2,abs(length(ground-vec2(8.105,18.963))-.11)));
  grass=max(grass,smoothstep(.22,.62,local.y)*(1.-smoothstep(-10.,-5.,ground.x)));
  grass=smoothstep(.28,.778,grass+.65*(b.b-.5)+.57*(a.g-.5)+.26*(sandarm.g-.7))*dry;
  vec2 patch=p*.32+vec2(.059,.041)*(a.rg-.5);
  vec3 leaf=texture(mix_color_tex,patch).rgb*vec3(.476,.779,.416);
  vec3 leafarm=texture(mix_arm_tex,patch).rgb;
  vec3 leafn=texture(mix_normal_tex,patch).rgb;
  float band=smoothstep(.33,.76,.51*b.g+.47*a.b+.079);
  float grain=clamp(.19+.34*band+.244*dry,.0,.82);
  vec3 yellow=sand*vec3(4.09,4.35,4.83)+vec3(.082,.069,.061);
  vec3 smooth_color=fine*vec3(3.97,4.127,4.663);
  vec3 al=mix(smooth_color,yellow,grain)*mix(vec3(.423,.439,.439),vec3(1.),dry);
  ALBEDO=mix(al,leaf*1.25,grass)*shade;
  AO=mix(mix(finerm.r,sandarm.r,grain),leafarm.r,grass);
  NORMAL_MAP=mix(mix(relief,drydetail,grain),leafn,grass);
  NORMAL_MAP_DEPTH=mix(.78,1.25,grass);
  ROUGHNESS=mix(.18+.19*finerm.g,.317+.658*sandarm.g,dry)+.04*grass;
  SPECULAR=mix(.393,.188,dry);
 }else if(kind==1){
  vec3 n=normalize(slope);
  vec3 w=pow(abs(n),vec3(4.));
  w/=max(.001,w.x+w.y+w.z);
  vec2 u=(local.zy+local.x*vec2(.1,.04))*.195;
  vec2 v=(local.xy+local.z*vec2(.171,.034))*.195;
  vec3 stone=texture(color_tex,u).rgb*w.x+texture(color_tex,v).rgb*w.z+texture(color_tex,p*.174).rgb*w.y;
  vec3 lichen=texture(mix_color_tex,tilt*.098).rgb;
  float side=smoothstep(.22,.686,n.y+.563*(a.a-.47)+.295*(b.r-.5)-.099*smoothstep(4.,15.,local.y));
  vec3 forest=mix(lichen*vec3(.276,.736,.469),vec3(.021,.071,.023),.42);
  vec3 bare=mix(stone,vec3(dot(stone,vec3(.212,.651,.137))),.74)*vec3(.77,.882,1.13);
  ALBEDO=mix(bare,forest,side)*shade;
  NORMAL_MAP=mix(texture(normal_tex,v).rgb,texture(mix_normal_tex,tilt*.139).rgb,side);
  AO=mix(texture(arm_tex,v).r,texture(mix_arm_tex,tilt*.139).r,side);
  NORMAL_MAP_DEPTH=.75;
  ROUGHNESS=.924;
 }else{
  vec2 uv=UV;
  if(kind==2){uv*=vec2(.61,.592);}
  vec3 al=texture(color_tex,uv).rgb;
  vec3 orm=texture(arm_tex,uv).rgb;
  NORMAL_MAP=texture(normal_tex,uv).rgb;
  NORMAL_MAP_DEPTH=.917;
  AO=orm.r;
  ROUGHNESS=clamp(.177+orm.g*.772,.26,1.);
  if(kind==2){
   float base=smoothstep(.272,1.052,local.y+.258*(b.a-.44));
   al*=mix(vec3(.211,.224,.141),vec3(.735,.607,.483),base);
   al*=.939+.117*cos(49.*local.y+b.g*.733+a.b*1.533);
  }
  if(kind==3)al*=vec3(1.13,1.,.75);
  if(kind==4){al=mix(al,pigment,.593);METALLIC=.432;}
  ALBEDO=al*shade*COLOR.rgb;
 }
}

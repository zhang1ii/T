render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D oxide : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D fleck : repeat_enable, filter_linear_mipmap;
uniform vec3 pigment : source_color;
uniform int finish;
uniform float clock;
uniform bool sheer;
varying vec3 p;
varying vec3 axis;

void vertex(){
#ifdef TERN_CANVAS
 if(finish==12){
  float t=clamp((.45-VERTEX.z)/.864,0.,1.);
  float phase=t*9.-clock*4.1;
  VERTEX.x+=t*(.087*sin(phase)+.028*sin(phase*2.1));
  VERTEX.y+=t*(.043*cos(phase)-.067);
  NORMAL=normalize(vec3(NORMAL.x,NORMAL.y,NORMAL.z+NORMAL.x*t*(.783*cos(phase)+.529*cos(phase*2.1))));
 }
#endif
 // Lift the cap rail and pulpit toward the stem, keeping the deck level.
 if(sheer){
  float rise=max(VERTEX.z-1.38,0.);
  VERTEX.y+=.052*rise*rise*smoothstep(.76,.89,VERTEX.y);
 }
 p=VERTEX;
 axis=NORMAL;
}

// Fade caulking at distance instead of letting narrow seams flicker.
float seam(float u,float width){
 float pixel=max(fwidth(u),0.0001);
 return (1.-smoothstep(width,width+pixel*.65,abs(fract(u+.5)-.5)))*(1.-smoothstep(.12,.5,pixel));
}
void fragment(){
 vec3 n=abs(axis);
 vec2 face=n.y>max(n.x,n.z)?p.xz:(n.x>n.z?p.zy:p.xy);
 vec2 uv=face*vec2(.55,.85);
 vec2 q=p.xz+vec2(.73,.49)*p.y;
 vec4 a=texture(fleck,q*.43);
 vec4 b=texture(fleck,q*2.13);
 vec4 c=texture(fleck,q*9.5);
 float dirt=.44*a.r+.36*b.g+.2*c.r;
 vec3 base=pigment*(.49+.67*dirt+.22*c.b);
 float rough=.39+.28*b.a;
 float bump=.018;
 SPECULAR=.42;
#ifdef TERN_TIMBER
 // Deck planks run fore and aft. Offset the grain at each joint.
 float board=floor(p.x/.129+.5);
 if(finish==1) uv=vec2(p.z*.48+board*.269,p.x*.96+board*.135);
#ifdef WOOD_PAIR
 vec4 packed_wood=texture(wood_arm,uv);
 vec2 arm=packed_wood.ba;
#else
 vec3 arm=texture(wood_arm,uv).rgb;
#endif
 vec3 oak=texture(grain,uv).rgb;
 base=oak*vec3(1.21,.86,.59)*(.68+.52*a.g);
 if(finish==1){
  base*=1.-.78*seam(p.x/.129+.5,.022);
  base*=1.-.51*seam((p.z+mod(board,3.)*.65)/2.08,.002);
  base*=.62+.38*smoothstep(.0,.19,max(abs(p.x)-.77,abs(p.z-.23)-.98));
 }
 rough=clamp(arm.g*.76+.03,.23,.8);
 AO=arm.r;
#ifdef WOOD_PAIR
 vec2 ridges=packed_wood.rg-.5;
#else
 vec2 ridges=texture(wood_n,uv).rg-.5;
#endif
 NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*cross(axis,vec3(ridges.x,ridges.y,ridges.y))*.47);
#elif defined(TERN_HARDWARE)
 if(finish==3){
  vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
  float sky=smoothstep(-.09,.19,ray.y+.025*b.r);
  float fres=pow(1.-max(dot(NORMAL,VIEW),0.),3.);
  float glint=smoothstep(.43,.79,texture(fleck,ray.xy*1.23+ray.z*.43).r);
  base=mix(vec3(.009,.034,.047),vec3(.074,.227,.255),sky);
  base+=vec3(.038,.064,.069)*glint*(.35+sky);
  base*=.45+.55*smoothstep(1.58,2.24,p.y);
  EMISSION=base*(.27+fres);
  METALLIC=.35;
  SPECULAR=.91;
  rough=.105+.12*b.g;
  bump=.001;
 }else if(finish==4){
  float patina=smoothstep(.51,.78,dirt);
  base=mix(base,vec3(.054,.19,.157),patina*.8);
  METALLIC=.78-.48*patina;
  rough=.22+.31*dirt;
 }else if(finish==10 || finish==11){
  vec2 center=finish==10?vec2(.384,-2.205):vec2(0.,2.17);
  vec2 r=p.xz-center;
  float twist=atan(r.y,r.x)*(finish==10?64.:45.)+p.y*172.;
  float fade=1.-smoothstep(1.6,4.5,length(fwidth(r))*330.);
  base=vec3(.48,.31,.145)*(.94+.34*fade*sin(twist)+.36*(c.b-.5));
  rough=.86;
  bump=.16;
 }else{
  base*=.68+.39*c.r;
  rough=.88;
  bump=.045;
 }
#elif defined(TERN_CANVAS)
 float weave=texture(fleck,face*12.).a;
 base*=.72+.52*weave;
 BACKLIGHT=base*.4;
 rough=.94;
 bump=.09;
#else
 float nick=smoothstep(.61,.79,.4*a.b+.34*b.r+.26*c.g);
 vec3 rust=texture(oxide,q*.66).rgb;
 float edge=0.;
 if(finish==6 || finish==7){
  vec3 boards=texture(grain,face*vec2(.46,.84)).rgb;
  base*=.77+min(boards.r, .58)*.92;
  float runoff=texture(fleck,vec2(face.x*3.9,face.y*.46)).g;
  base*=1.-.33*smoothstep(.58,.86,runoff)*smoothstep(.36,.64,a.g);
 }
 if(finish==6){
  // Painted strakes, abrasion beneath the rubbing strip and wet boot stripe.
  float line=seam((p.y-.11)/.137,.018);
  edge=max(line,1.-smoothstep(.0,.043,abs(.655-p.y)));
  float wet=1.-smoothstep(.095,.245,p.y+.07*a.r);
  base*=1.-.39*line;
  base*=.74+.26*smoothstep(.0,.115,.67-p.y);
  base*=1.-.44*wet;
  rough-=.27*wet;
 }else if(finish==7){
  float joint=seam((p.y-.89)/.119,.016);
  base*=1.-.28*joint;
  base*=.56+.44*smoothstep(.0,.142,min(p.y-.81,1.56-p.y));
  edge=joint*.45;
 }else if(finish==8){
  edge=1.-smoothstep(.0,.066,2.533-p.y);
  base*=.73+.27*a.r;
 }
 float worn=clamp(.69*nick+.64*edge*smoothstep(.34,.68,dirt),0.,.86);
 base=mix(base,rust*1.24,worn);
 rough+=worn*.22;
#endif
 vec3 micro=vec3(c.r-.5,b.b-.5,c.g-.5);
 NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*cross(axis,micro)*bump);
 ALBEDO=base;
 ROUGHNESS=clamp(rough,.09,.94);
}

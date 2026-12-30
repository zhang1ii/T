shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
#include "res://light.gdshaderinc"
#include "res://weather_sky.gdshaderinc"
uniform vec4 climate=vec4(.0);
uniform sampler2D fleck:repeat_enable,filter_linear_mipmap;
uniform int kind=0;
varying vec3 world_p;
varying vec3 up;
void vertex(){
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 up=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 vec3 n=normalize(up);
 vec3 ray=world_p-CAMERA_POSITION_WORLD;
 float r=length(ray);
 vec2 p=world_p.xz+world_p.y*vec2(.19,.62);
 vec4 rock=texture(fleck,p*.029);
 vec4 grain=texture(fleck,p*.095);
 float variance=rock.b*.65+.35*grain.g;
 float green=smoothstep(.15,.69,n.y-.22+variance*.68);
 float lit=clamp(dot(n,sun)*.73+.27,.0,1.);
 vec3 cliff=mix(vec3(.07,.061,.05),vec3(.31,.255,.18),rock.r);
 vec3 grass=mix(vec3(.023,.054,.013),vec3(.16,.27,.055),variance);
 vec3 surf=mix(cliff,grass,green);
 if(kind==0){
  surf=mix(vec3(.681,.537,.34),surf,smoothstep(.78,2.1,world_p.y-.49*grain.b));
  surf*=.77+.38*grain.g;
 }else if(kind==1){
  surf=mix(vec3(.032,.062,.015),vec3(.116,.17,.029),variance)*COLOR.r;
 }else if(kind==2){
  surf=vec3(.034,.026,.014);
 }else if(kind==3){
  surf=vec3(.116,.19,.042)*COLOR.r;
  lit=abs(dot(n,sun));
 }else{surf=cliff*COLOR.r;}
 vec3 result=surf*(vec3(.26,.35,.46)*(.76+.22*n.y)+vec3(1.11,1.,.89)*lit);
 vec3 sunset=surf*(vec3(.145,.147,.175)+vec3(1.,.44,.15)*lit*.72);
 result=mix(result,sunset,dusk);
 vec3 mist=ambient_dome(normalize(vec3(ray.x,.039*r,ray.z)),4.3);
 vec3 haze=mix(vec3(.107,.252,.389),vec3(.22,.139,.109),dusk);
 float ridges=clamp(smoothstep(530.,930.,r),0.,1.);
 result=mix(result,mix(vec3(.018,.049,.067),vec3(.063,.042,.044),dusk)*(.45+lit*1.72)+vec3(.31,.28,.227)*pow(lit,2.)*(1.-dusk*.56),ridges);
 float fade=1.-exp(-r*.00099);
 result=mix(result,haze,fade);
 result=mix(result,mist*.71,(1.-exp(-r*.00049))*(1.0-.29*clamp(world_p.y/(r*.12),0.,1.)));
 float sea_spray=exp(-max(world_p.y,0.)*.29)*smoothstep(200.,420.,r);
 result+=sea_spray*mist*.085;
 // These islands use custom aerial perspective and bypass engine fog.
 // Apply the same extra extinction as the adjoining open water.
 if(climate.x>.0){
  float density=.00072*climate.x+.0033*climate.y+.0042*climate.z;
  vec3 shadow=mix(vec3(.64,.723,.82),vec3(.35,.42,.57),climate.z);
  result*=mix(vec3(1.),shadow,climate.x)+vec3(.31,.47,.75)*climate.w;
  result=mix(result,cloud_haze(dusk,climate),1.-exp(-r*density));
 }
 ALBEDO=result;
}

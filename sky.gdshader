shader_type sky;
#include "res://light.gdshaderinc"
void sky(){
 vec3 d=EYEDIR;
 d.y=max(0.0,d.y);
 vec3 col=ambient_dome(normalize(d),0.18);
 float disk=max(dot(sun,d),0.);
 col+=dusk*vec3(6.,3.55,1.28)*pow(disk,5200.);
 COLOR=col;
}

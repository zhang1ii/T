uniform sampler2D dome : source_color,filter_linear_mipmap,repeat_enable;
uniform vec3 sun = vec3(0.1,0.5,-0.86);
uniform float dusk=0.0;
uniform float angle=0.5;
uniform float exposure=1.5;
vec3 ambient_dome(vec3 dir,float lod){
 float y=clamp(dir.y,-0.99999,0.99999);
 vec2 p=vec2(atan(dir.x,-dir.z)*0.15915494+angle,0.50-asin(y)*0.31830988);
 vec3 c=textureLod(dome,p,lod).rgb*exposure;
 vec3 horizon=mix(vec3(0.39,0.607,0.849),vec3(.52,.327,.20),dusk);
 c*=mix(vec3(.84,1.04,1.09),vec3(1.02,.91,.86),dusk);
 float rim=exp(-max(0.,dir.y)*31.);
 float alignment=max(dot(sun,dir),0.);
 c=mix(c,horizon*(.74+.28*alignment),rim*.62);
 c+=vec3(.18,.108,.038)*dusk*pow(alignment,17.);
 return min(c,vec3(32.));
}

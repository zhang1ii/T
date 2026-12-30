shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// One pool, three nested volumes. Offset and eye are reduced in world space
// before projection. Turning the camera never rotates the shower with it.
uniform vec2 advection;
uniform vec2 wind;
uniform vec3 eye_velocity;
uniform float seconds;
uniform float rain;
uniform float flash;
uniform float dusk;
varying float opacity;

void vertex(){
 vec4 seed=INSTANCE_CUSTOM;
 bool near_lens=(INSTANCE_ID%16)==0;
 bool close_drop=(INSTANCE_ID%4)==0;
 float span=near_lens?10.:(close_drop?20.:60.);
 // The number of trips through the volume in 128 seconds is integral.
 // The epoch can therefore wrap during a photograph or a long crossing.
 float trips=round((7.4+4.6*seed.w)*128./span);
 float fall=trips*span/128.;
 vec3 move=vec3(advection.x,-seconds*fall,advection.y);
 vec3 origin=mod(CAMERA_POSITION_WORLD,vec3(span));
 vec3 delta=(fract(seed.xyz+(move-origin)/span+.5)-.5)*span;
 float range=length(delta);
 float fade=close_drop?
  smoothstep(1.15,2.6,range)*(1.-smoothstep(7.3,9.9,range)):
  smoothstep(6.,10.,range)*(1.-smoothstep(20.,29.8,range));
 if(near_lens)fade=smoothstep(.76,1.7,range)*(1.-smoothstep(3.25,4.88,range));
 vec3 center=mat3(VIEW_MATRIX)*delta;
 float depth=-center.z;
 opacity=fade*smoothstep(.8,1.9,depth)*(.38+.62*seed.w)*(.58+.42*rain);
 opacity*=near_lens?.26:(close_drop?.51:.34);
 // Cap both projected width and length so a nearby drop cannot wipe out
 // the horizon on a long lens. Keep a readable subpixel core at distance.
 if(opacity>.0001){
  vec3 velocity=vec3(wind.x,-fall,wind.y)-eye_velocity*.52;
  vec3 view_speed=mat3(VIEW_MATRIX)*velocity;
  vec2 along=view_speed.xy+center.xy*view_speed.z/depth;
  float speed=max(.001,length(along));
  vec2 axis=along/speed;
  float pixel=2.*depth/(PROJECTION_MATRIX[1][1]*VIEWPORT_SIZE.y);
  float variation=fract(13.71*seed.y+31.6*seed.x);
  float width=(near_lens?2.35:(close_drop?1.88:1.53))*pixel+.003*seed.w;
  float exposure=(.015+.013*seed.w)*(.83+.17*rain)*(.75+.55*variation);
  float cap=(near_lens?11.:20.)+17.*variation;
  float streak=clamp(speed*exposure,2.*width,pixel*cap);
  center.xy+=axis*VERTEX.y*streak+vec2(-axis.y,axis.x)*VERTEX.x*width;
  POSITION=PROJECTION_MATRIX*vec4(center,1.);
 }else{
  POSITION=vec4(0.,0.,0.,1.);
 }
}

void fragment(){
 vec2 p=2.*UV-1.;
 float line=1.-smoothstep(.08,1.,abs(p.x));
 float tail=(1.-p.y*p.y)*(1.-.23*p.y);
 ALBEDO=mix(vec3(.80,.98,1.19),vec3(.80,.75,.75),dusk)+flash*vec3(.72,.84,1.08);
 ALPHA=opacity*line*tail;
}

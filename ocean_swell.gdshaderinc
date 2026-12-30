// Shared by the Pacific, its folded sheets and windborne spray.
// Only visual ripples may fade with distance. All phases use chart space.
uniform vec2 pier[3];
uniform vec4 shelf;
uniform vec2 bay;
uniform vec4 coral;
uniform vec4 waves[15];
uniform vec2 motion[15];
uniform vec2 wave_origin;
uniform float wave_time;
uniform vec4 squall=vec4(0.);
float front_weight(vec2 p){
 return 1.-smoothstep(.08,1.,distance(p,squall.xy)*squall.z);
}
uniform int set_count=0;
uniform vec4 reef_axis[2]; // origin.xy, line.xy
uniform vec4 reef_data[2]; // length, height, speed, period
uniform vec4 reef_phase; // xy fractional cycles at the local epoch, zw slow envelope phase

vec3 sea_coast(vec2 p){
 float port=min(distance(p,pier[0]),min(distance(p,pier[1]),distance(p,pier[2])));
 return vec3(smoothstep(shelf.x,shelf.y,port),smoothstep(shelf.z,shelf.w,distance(p,bay)),
             1.-smoothstep(coral.z,coral.w,distance(p,coral.xy)));
}

// Broad fronts propagate up the bank. The phase, period and slowdown at
// the shallow end are shared with SurfBreak.incoming and SurfBreak.travel.
vec4 incoming_set(vec2 p,int i,out float set_weight){
 vec4 reef=reef_data[i];
 vec2 line=reef_axis[i].zw;
 vec2 side=vec2(-line.y,line.x);
 vec2 d=p-reef_axis[i].xy;
 float s=dot(d,line);
 float u=dot(d,side);
 set_weight=smoothstep(-86.,-8.,u)*(1.-smoothstep(58.,157.,u))*smoothstep(-41.,29.,min(s,reef.x-s));
 if(set_weight<=0.)return vec4(0.);
 float end=max(0.,s-(reef.x-104.));
 float travel=(s+.34*end*end/104.)/reef.z;
 float phase=((wave_time+u/7.7-travel)/reef.w+reef_phase[i])*6.283185307;
 float beat=.258*phase+reef_phase[i+2];
 float scale=set_weight*reef.y*.073;
 float amp=scale*(.83+.17*cos(beat));
 float form=cos(phase)+.17*cos(2.*phase);
 float dy=-(6.283185307/reef.w)*(amp*(sin(phase)+.34*sin(2.*phase))+.04386*scale*sin(beat)*form);
 vec2 slope=dy*(side/7.7-line*((1.+.68*end/104.)/reef.z));
 // A band of surface wash lags behind each breaking front, spreading
 // towards the shallows and dissipating before the following set arrives.
 float age=fract((wave_time-travel-.35+min(u+5.,0.)/6.)/reef.w+reef_phase[i]);
 float wash=set_weight*smoothstep(-40.,-9.,u)*(1.-smoothstep(-4.,5.,u));
 wash*=smoothstep(0.,.16,age)*(1.-smoothstep(.23,.91,age));
 return vec4(amp*form,slope,wash);
}

// Constant indices keep both spectra in the uniform cache. Preserve
// the phase and summation order used by probes, sheets and spray.
void add_band(int i,vec2 p,float range,float weight,inout float y,inout vec2 slope,inout float crest){
 vec4 w=waves[i];
 float fade=i<3?smoothstep(26.,88.,range*w.z):smoothstep(49.,119.,range*w.z);
 float amp=w.w*(weight*(1.-fade));
 float phase=w.z*dot(p-wave_origin,w.xy)-motion[i].x*wave_time+motion[i].y;
 float h=amp*sin(phase);
 y+=h+w.z*(h*h-.5*amp*amp);
 slope+=w.xy*(amp*w.z*cos(phase)*(1.+2.*w.z*h));
 crest+=h*w.z;
}

float sea_field(vec2 p,float range,out vec2 slope,out float crest,out vec3 water_zone){
 vec3 z=sea_coast(p);
 float energy=z.x*(.078+.922*z.y)*(1.-.62*z.z);
 float chop=.68+.32*z.x;
 if(squall.w>0.){
  float local=front_weight(p)*squall.w;
  energy*=1.+.52*local;
  chop*=1.+.29*local*(.36+.64*z.x);
 }
 float y=0.;
 slope=vec2(0.);
 crest=0.;
 water_zone=vec3(energy,0.,z.z);
 add_band(0,p,range,energy,y,slope,crest);
 add_band(1,p,range,energy,y,slope,crest);
 add_band(2,p,range,energy,y,slope,crest);
 add_band(3,p,range,chop,y,slope,crest);
 add_band(4,p,range,chop,y,slope,crest);
 add_band(5,p,range,chop,y,slope,crest);
 // Wavelengths descend. Each group is skipped only when all three
 // bands have fully faded at this vertex.
 if(range*waves[6].z<119.){
  add_band(6,p,range,chop,y,slope,crest);
  add_band(7,p,range,chop,y,slope,crest);
  add_band(8,p,range,chop,y,slope,crest);
 }
 if(range*waves[9].z<119.){
  add_band(9,p,range,chop,y,slope,crest);
  add_band(10,p,range,chop,y,slope,crest);
  add_band(11,p,range,chop,y,slope,crest);
 }
 if(range*waves[12].z<119.){
  add_band(12,p,range,chop,y,slope,crest);
  add_band(13,p,range,chop,y,slope,crest);
  add_band(14,p,range,chop,y,slope,crest);
 }
 // A fold is returned to the pool at 690 m. The incoming packet can
 // reach 163 m beyond either end, so fade it before that hand-off.
 float visible=1.-smoothstep(380.,520.,range);
 for(int i=0;i<set_count && visible>0.;i++){
  float set_weight;
  vec4 packet=incoming_set(p,i,set_weight)*visible;
  set_weight*=visible;
  y+=packet.x;
  slope+=packet.yz;
  crest+=packet.x*.13;
  water_zone.x=max(water_zone.x,.87*set_weight);
  water_zone.y+=packet.w;
 }
 return y;
}

float sea_base_height(vec2 p){
 vec2 slope;
 float crest;
 vec3 zone;
 return sea_field(p,0.,slope,crest,zone);
}

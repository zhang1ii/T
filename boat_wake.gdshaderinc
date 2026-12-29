// Each archived knot stores world XZ, birth time and through-water power.
// Restrict the polyline search to vertices in its swept bounds. Screen-sized
// fragments only shape the short V at the hull and roughen interpolated foam.
uniform vec4 wake_load; // signed speed, slam, turn, signed side hit
uniform int wake_nodes=0;
uniform float wake_life;
uniform vec4 wake_tip;
uniform vec4 wake_track[12];
uniform vec4 wake_extent;
varying vec3 wake_trace; // distance to track, age, water contact

vec3 stern_trace(vec2 p){
 if(wake_nodes==0 || any(greaterThan(abs(p-wake_extent.xy),wake_extent.zw)))return vec3(16.,0.,0.);
 vec4 newer=wake_tip;
 float best=225.;
 vec2 knot=vec2(0.);
 for(int i=0;i<wake_nodes;i++){
  vec4 older=wake_track[i];
  vec2 line=older.xy-newer.xy;
  vec2 q=p-newer.xy;
  float u=clamp(dot(q,line)/max(.0001,dot(line,line)),0.,1.);
  vec2 d=q-u*line;
  float d2=dot(d,d);
  if(d2<=best){
   best=d2;
   knot=mix(newer.zw,older.zw,u);
  }
  newer=older;
 }
 return vec3(sqrt(best),max(.0,wave_time-knot.x),knot.y);
}

float boat_froth(vec2 local,vec2 chop,vec2 swell,float wet_side){
 float activity=dot(wake_load,wake_load);
 if(wake_nodes==0 && activity<.0001)return .0;
 float foam=0.;
 if(wake_trace.z>.0){
  // Advection breaks the fan into separate scallops. The inner churn
  // spreads and loses contrast before the faster outer ridges dissipate.
  float age=wake_trace.y;
  float energy=wake_trace.z;
  float rim=(pilot_boat?2.03:2.87)+age*(1.04+3.21*energy);
  float r=wake_trace.x+(.33+.52*age)*(swell.x+chop.y*.64);
  float fan=(1.-smoothstep(.0,.55+.74*age,abs(r-rim)))*smoothstep(.0,.14,age);
  float churn=1.-smoothstep(.05,.81+1.29*age,r);
  float rails=1.-smoothstep(.0,.64+age,abs(r-.77-.88*age));
  float crest=smoothstep(.22,.88,.54+.51*chop.x+.63*swell.y);
  float life=1.-smoothstep(.0,wake_life,age);
  foam=energy*life*(fan*(.37+.69*crest)+.75*churn*life+.39*rails);
 }
 if(wet_side>.0 && activity>.0001){
  float side=sign(local.x);
  float beam=pilot_boat?1.1:2.;
  float aft=(pilot_boat?3.14:2.51)+(wake_load.x<0.?-local.y:local.y);
  float span=pilot_boat?beam*smoothstep(-.56,1.91,aft):beam*(.23+.77*smoothstep(-.53,.29,aft));
  float x=abs(local.x)+chop.y*.26;
  float reach=max(.0,aft);
  float v=1.-smoothstep(.0,.54+.058*reach,abs(x-span-.191*reach));
  float rail=1.-smoothstep(.05,.76,abs(x-span));
  float pressure=abs(wake_load.x)+side*wake_load.z;
  float spread=1.-smoothstep(.0,1.43,abs(x-beam-.32));
  float splash=spread*(wake_load.y+max(.0,side*wake_load.w));
  foam+=wet_side*(pressure*(.94*v+.43*rail)+1.32*splash)*smoothstep(-.61,.04,aft)*(1.-smoothstep(5.36,8.,aft));
 }
 // A wake projected onto the trough must not repeat on the overhanging lip.
 return foam*(1.-smoothstep(1.95,2.62,breaker.y)*(1.-smoothstep(5.25,6.1,breaker.y)));
}

#include "res://surf_profile.gdshaderinc"
varying vec4 breaker; // distance along the reef, profile coordinate, height, forward throw
varying vec2 plunge; // closing curtain, height above the underlying Pacific

vec3 barrel_color(vec3 base,vec3 sky,vec3 glint,vec3 normal,vec3 eye,float t,vec4 face,vec2 spill,float lighting){
 float s=face.x;
 float k=face.y;
 float h=face.z;
 float curl=face.w;
 float f=clamp(spill.y/max(h,.1),0.,1.);
 float outside=smoothstep(4.,4.25,k);
 float lip=smoothstep(2.91,3.98,k)*(1.-smoothstep(4.21,4.91,k))*curl;
 // Approximate arc length along the fold. A unit of k spans about 7 m
 // on the face but more than twice that where the sheet spills over.
 float arc=(k-4.125)*7.+9.*(smoothstep(3.37,4.88,k)-.5);
 vec4 eddy=texture(lather,vec2(s-.73*t,arc+1.23*t)*vec2(.013,.009));
 // The breaking front travels along the reef. Shear the streams in that
 // direction and let broad eddies tear them into shorter, finer filaments.
 vec2 flow=vec2(s+.29*arc,arc);
 vec4 bands=texture(lather,(flow-vec2(.72,-2.04)*t)*vec2(.094,.044)+eddy.rb*.062);
 vec4 grain=texture(lather,(flow-vec2(1.18,-2.21)*t)*vec2(.34,.17)+bands.rb*.081);
 vec4 flake=texture(lather,(flow-vec2(.82,-2.65)*t)*vec2(.89,.69)+grain.rb*.102);
 float turbulence=.27*bands.r+.28*grain.b+.24*flake.r+.13*bands.g+.08*eddy.b;

 // The thick foot absorbs light. The roof occludes the hollow but its thin
 // leading edge transmits sunlight even as it plunges back into the sea.
 float pocket=curl*(1.-outside)*(.27+.73*smoothstep(.83,2.13,k))*(1.-.9*lip);
 float thin=max(lip*(.21+.79*smoothstep(.08,.56,f)),.58*smoothstep(.51,1.,f)*(1.-.84*pocket));
 thin=clamp(thin*(.94+.74*(eddy.r-.5)+.34*(bands.b-.5)),.0,1.);
 float back=max(.0,-dot(eye,sun));
 float light_path=(.38+.67*back*back+.46*max(.0,-dot(normal,sun)))*thin;
 float depth=smoothstep(.05,.71,f+.23*(eddy.r-.5));
 vec3 body=mix(vec3(.001,.032,.112),vec3(.004,.187,.494),depth);
 body=mix(body,vec3(.009,.395,.512),thin*.73);
 body*=mix(vec3(1.),vec3(.53,.46,.58),dusk)*(.64+.34*lighting+.46*(bands.b-.5));
 body*=1.-.57*pocket;
 vec3 transmitted=mix(vec3(.019,.346,.295),vec3(.36,.197,.097),dusk);
 body+=transmitted*light_path*(.44+.62*eddy.r+.38*bands.r);
 float fres=1.-clamp(abs(dot(normal,eye)),0.,1.);
 vec3 water=mix(body,sky/(1.+.26*sky),(.036+.32*fres*fres*fres)*(1.-.72*pocket));
 water+=glint/(1.+.48*glint)*(1.-.82*pocket);

 // Torn ribbons peel off the rim, then spread into the lower face as the
 // curtain closes. Small, unbroken shoulders keep their clear surface.
 float line=abs(4.12-k+.28*(eddy.b-.5)+.19*(bands.r-.5));
 float rim=1.-smoothstep(.02,.235,line-.72*(turbulence-.48));
 float streaks=smoothstep(.551,.71,turbulence)*smoothstep(.83,3.4,k);
 float cap=smoothstep(.449,.686,turbulence)*smoothstep(.62,.98,f)*outside;
 float wash=smoothstep(.442,.68,turbulence)*spill.x*smoothstep(.78,3.77,k);
 wash*=.67+.33*smoothstep(.39,.86,f);
 float foam=rim*(.44+.64*flake.b)+.96*streaks+.79*cap+.78*wash;
 foam=clamp(foam*(.18+.82*curl),0.,1.);
 vec3 white=mix(vec3(.79,1.01,1.15),vec3(1.12,.757,.47),dusk);
 white*=(.53+.32*lighting+.39*flake.g+.18*light_path)*(1.-.35*pocket);
 float weight=smoothstep(.0,.84,spill.y)*smoothstep(.15,2.15,h);
 return mix(base,mix(water,white,foam),weight);
}

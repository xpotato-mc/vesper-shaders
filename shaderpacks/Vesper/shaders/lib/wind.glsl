// Deform in player space, driven by a world-anchored phase shared by both passes.
in vec4 mc_Entity;
in vec2 mc_midTexCoord;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;
uniform float rainStrength;

uniform vec3 vesperAmbienceWind;
uniform vec4 vesperAnchor0, vesperTilt0;
uniform vec4 vesperAnchor1, vesperTilt1;
uniform vec4 vesperAnchor2, vesperTilt2;
uniform vec4 vesperAnchor3, vesperTilt3;
uniform vec4 vesperAnchor4, vesperTilt4;
uniform vec4 vesperAnchor5, vesperTilt5;
uniform vec4 vesperAnchor6, vesperTilt6;
uniform vec4 vesperAnchor7, vesperTilt7;

bool moveLine(inout vec3 pos,vec4 anchor,vec2 tilt){
    vec3 r=pos-anchor.xyz;
    if(anchor.w<.5 || max(abs(r.x),abs(r.z))>.39 || r.y>.002 || r.y< -anchor.w-.002)return false;
    float c=cos(tilt.y),s=sin(tilt.y);
    r.yz=mat2(c,-s,s,c)*r.yz;
    c=cos(tilt.x);s=sin(tilt.x);
    r.xy=mat2(c,s,-s,c)*r.xy;
    pos=anchor.xyz+r;
    return true;
}
vec3 hanging(vec3 p){
    if(moveLine(p,vesperAnchor0,vesperTilt0.xy))return p;
    if(moveLine(p,vesperAnchor1,vesperTilt1.xy))return p;
    if(moveLine(p,vesperAnchor2,vesperTilt2.xy))return p;
    if(moveLine(p,vesperAnchor3,vesperTilt3.xy))return p;
    if(moveLine(p,vesperAnchor4,vesperTilt4.xy))return p;
    if(moveLine(p,vesperAnchor5,vesperTilt5.xy))return p;
    if(moveLine(p,vesperAnchor6,vesperTilt6.xy))return p;
    if(moveLine(p,vesperAnchor7,vesperTilt7.xy))return p;
    return p;
}
// Metres. Keep time independent of changing wind speed to avoid phase jumps.
vec2 plantWind(vec3 w,float t,vec2 flow,bool leaves) {
    float speed=length(flow);
    vec2 downwind=flow/max(speed,.1);
    vec2 crosswind=vec2(-downwind.y,downwind.x);
    float bend=speed/(speed+6.);
    float wave=sin(dot(w.xz,vec2(.42,.23))-t*1.85);
    float ripple=sin(w.z*.87+w.y*.44-t*3.1);
    float flutter=sin(dot(w,vec3(1.7,1.2,-.9))-t*5.4);
    float swing=.68*wave+.32*ripple;
    float lateral=cos(w.x*.83-t*2.4);
    if(leaves) {
        swing=.42*wave+.29*ripple+.29*flutter;
        lateral=.55*lateral+.45*flutter;
    }
    return bend*(leaves ? .083 : .185)*
        (downwind*(.86+.81*swing)+crosswind*(.29*lateral));
}

vec3 sway(vec3 pos) {
    int id=int(mc_Entity.x);
    if(id==10010 || id==10011 || id==10013)return hanging(pos);
    if (id<10001 || id>10004) return pos;
    float tip=gl_MultiTexCoord0.y<mc_midTexCoord.y ? 1.0 : 0.0;
    float weight=id==10004 ? .32 : id==10003 ? .5+.5*tip : id==10002 ? .5*tip : tip;
    vec3 w=pos+cameraPosition;
    float t=frameTimeCounter;
    float gust=sin(dot(w.xz,vec2(.42,.23))-t*1.85)+.37*sin(w.z*.87+w.y*.44-t*3.1);
    vec2 base=vec2(gust,.28*gust+.25*cos(w.x*.83-t*2.4))*weight*(.048+.057*rainStrength);
    vec2 flow=vesperAmbienceWind.xy;
    vec2 linked=plantWind(w,t,flow,id==10004)*(id==10004 ? 1. : weight);
    pos.xz+=mix(base,linked,vesperAmbienceWind.z);
    return pos;
}

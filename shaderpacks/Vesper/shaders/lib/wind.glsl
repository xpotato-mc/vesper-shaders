// Deform in player space, driven by a world-anchored phase shared by both passes.
in vec4 mc_Entity;
in vec2 mc_midTexCoord;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;
uniform float rainStrength;

vec3 sway(vec3 pos) {
    int id=int(mc_Entity.x);
    if (id<10001 || id>10004) return pos;
    float tip=gl_MultiTexCoord0.y<mc_midTexCoord.y ? 1.0 : 0.0;
    float weight=id==10004 ? .32 : id==10003 ? .5+.5*tip : id==10002 ? .5*tip : tip;
    vec3 w=pos+cameraPosition;
    float t=frameTimeCounter;
    float gust=sin(dot(w.xz,vec2(.42,.23))-t*1.85)+.37*sin(w.z*.87+w.y*.44-t*3.1);
    pos.xz+=vec2(gust,.28*gust+.25*cos(w.x*.83-t*2.4))*weight*(.048+.057*rainStrength);
    return pos;
}

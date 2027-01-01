#ifndef VESPER_WATER_GLSL
#define VESPER_WATER_GLSL

// Effective attenuation in display RGB. Wider paths lose reds first.
// The opaque scene is supplied separately from the foam and reflected sky.
vec3 vesperTransmission(float path){
    return exp(-vec3(.205,.088,.062)*clamp(path,0.,96.));
}
vec3 vesperThrough(vec3 bottom,vec3 scatter,float path){
    vec3 transmission=vesperTransmission(path);
    return bottom*transmission+scatter*(1.-transmission);
}

// Unpolarized reflectance for a ray leaving water. Integrate over a
// small angular interval to soften subpixel transitions at the critical angle.
float waterInternal(float cosine){
    float c=clamp(cosine,0.,1.);
    float eta=1.333;
    float k=1.-eta*eta*(1.-c*c);
    if(k<=0.)return 1.;
    float t=sqrt(k);
    vec2 a=vec2(eta*c,c);
    vec2 b=vec2(t,eta*t);
    vec2 r=(a-b)/(a+b);
    return dot(r,r)*.5;
}
float filteredInternal(float cosine,float width){
    return .5*waterInternal(cosine)+.25*(waterInternal(cosine-width)+waterInternal(cosine+width));
}

// Short waves perturb only the normal.
vec3 vesperWaveBands(vec2 worldXZ, float time, vec3 gain) {
    vec3 phase = vec3(dot(worldXZ, vec2(1.47, 0.73)),
                      dot(worldXZ, vec2(-2.25, 3.14)),
                      dot(worldXZ, vec2(5.36, 4.71))) - time * vec3(1.52, 2.43, 3.39);
    vec3 slope = cos(phase)*gain;
    vec2 tilt = vec2(dot(slope, vec3(0.034, -0.017, 0.012)),
                     dot(slope, vec3(0.017,  0.024, 0.011)));
    return normalize(vec3(-tilt.x, 1.0, -tilt.y));
}

vec3 vesperWave(vec2 worldXZ, float time) {
    return vesperWaveBands(worldXZ,time,vec3(1.));
}

// A grazing pixel can span a substantial fraction of a wavelength.
// Suppress the short trains first, before they steer the reflection ray.
// Use the geometric incidence so the waves do not modulate their own gain.
vec3 vesperSurfaceWave(vec2 xz, float time, float incidence, float footprint) {
    vec3 gain = mix(vec3(.24,.07,.02),vec3(1.),
                    smoothstep(vec3(.015,.045,.075),vec3(.24,.32,.40),vec3(incidence)));
    vec3 phaseSpan = footprint*vec3(1.642,3.863,7.136);
    gain *= 1.-smoothstep(vec3(.65),vec3(3.14),phaseSpan);
    return vesperWaveBands(xz,time,gain);
}

vec3 swellPhase(vec2 p,float t){
    return vec3(dot(p,vec2(.161,.094)),dot(p,vec2(.295,-.217)),
                dot(p,vec2(-.42,.62)))-t*vec3(1.35,1.90,2.71);
}
vec3 swellGain(vec3 wind,float rain){
    float speed=length(wind.xy);
    vec2 axis=wind.xy/max(speed,.1);
    vec3 along=vec3(dot(axis,vec2(.86,.51)),dot(axis,vec2(.81,-.59)),
                    dot(axis,vec2(-.56,.83)));
    float gust=speed/(speed+5.);
    return mix(vec3(.78),vec3(.32)+gust*(1.+along*.72),clamp(wind.z,0.,1.))*(1.+.55*rain);
}
// Shared corners move together. Anchor integer bottoms and the camera.
float swellOffset(vec3 pos,vec3 camera,float t,vec3 wind,float rain){
    float h=fract(pos.y+fract(camera.y));
    float mask=smoothstep(.73,.87,h)*(1.-smoothstep(.92,.985,h));
    mask*=smoothstep(1.4,6.,length(pos))*(1.-smoothstep(80.,160.,length(pos)));
    if(mask<=0.)return 0.;
    vec3 phase=swellPhase(pos.xz+camera.xz,t);
    vec3 waves=sin(phase+.29*sin(phase.yzx))*swellGain(wind,rain);
    return -.082*mask*tanh(dot(waves,vec3(.73,.32,.11)));
}
float vesperWhitecap(vec2 p,float t,vec3 wind,float rain,float span){
    float storm=max(rain,wind.z*smoothstep(3.,12.,length(wind.xy)));
    if(storm<=.02 || span>=.75)return 0.;
    vec3 phase=swellPhase(p,t);
    vec3 crest=-sin(phase+.29*sin(phase.yzx));
    float ridge=dot(crest,vec3(.56,.31,.13));
    float detail=sin(dot(p,vec2(3.4,2.1))-t*3.9)*sin(phase.z*3.);
    ridge+=.10*detail*(1.-smoothstep(.08,.4,span));
    return .72*storm*smoothstep(.92-.32*storm,1.02-.13*storm,ridge)*(1.-smoothstep(.2,.75,span));
}
float vesperGlitter(vec3 ray,vec3 sun,float rain,float eclipse){
    float d=1.-clamp(dot(ray,sun),0.,1.);
    float mask=smoothstep(.002,.09,sun.y)*(1.-rain)*(1.-eclipse);
    return mask*smoothstep(.00002,.00012,d)*(2.4*exp2(-850.*d)+.28*exp2(-135.*d));
}

// Fixed world directions keep crests stationary under wind changes.
// Fade unresolved bands by projected pixel size, including distant swell.
vec2 vesperSwell(vec2 p,float t,float incidence,float span,vec3 wind,float rain) {
    vec3 phase=swellPhase(p,t);
    vec3 resolved=1.-smoothstep(vec3(.55),vec3(2.8),span*vec3(.186,.366,.749));
    vec3 slopes=cos(phase+.29*sin(phase.yzx))*resolved*swellGain(wind,rain);
    vec2 tilt=vec2(dot(slopes,vec3(.019,.012,-.007)),dot(slopes,vec3(.011,-.009,.010)));
    return tilt*(.08+.92*smoothstep(.01,.32,incidence));
}

// Standing, intersecting ripples in the impact zone. No net drift along
// either world axis. Remove the finer band before the coarse one.
float vesperChurn(vec2 p,float t,float span){
    vec3 r=vec3(dot(p,vec2(4.3,3.7)),dot(p,vec2(-5.1,2.3)),dot(p,vec2(2.6,-7.4)));
    vec3 phase=r+1.2*sin(r.yzx+vec3(.7,1.1,.9)*t);
    float coarse=dot(cos(phase),sin(t*vec3(3.2,4.1,3.7)))*.115;
    float fine=sin(phase.x*2.4+phase.z)*cos(phase.y*2.8)*sin(6.2*t);
    return .55+(coarse+.16*fine*(1.-smoothstep(.035,.13,span)))*(1.-smoothstep(.12,.38,span));
}

// Gravity transports broken filaments down the world Y axis. Do not use
// the camera-facing normal for the horizontal coordinate (back face flips).
float vesperFoam(vec3 p,float t,float span) {
    float u=p.x+p.z;
    float v=p.y+3.7*t;
    float phase=6.1*u+.72*sin(2.1*v+u)+.36*sin(3.7*p.y+11.8*t);
    float body=sin(phase)+.56*cos(11.4*u-1.7*v);
    float fine=sin(29.*u+.83*sin(4.3*v)+phase)*cos(5.2*v-u);
    body+=.62*fine*(1.-smoothstep(.025,.10,span));
    return mix(.23+.65*smoothstep(-1.4,1.45,body),.55,smoothstep(.08,.34,span));
}

// Approximate distant sky radiance. Surface materials supply their own Fresnel weight.
vec3 vesperReflection(vec3 eyeToSurface, vec3 normal, vec3 sun, float rain) {
    vec3 ray = reflect(eyeToSurface, normal);
    float day = smoothstep(-0.15, 0.13, sun.y);
    float sunset = exp2(-52.0 * sun.y * sun.y);
    float alignment = clamp(dot(ray, sun), 0.0, 1.0);
    float horizon = pow(1.0 - clamp(ray.y, 0.0, 1.0), 3.0);
    vec3 sky = mix(vec3(0.19, 0.46, 0.77), vec3(0.77, 0.86, 0.93), horizon);
    sky = mix(vec3(0.018, 0.037, 0.083), sky, day);
    sky += vec3(0.57, 0.26, 0.10) * sunset * alignment * horizon;
    sky = mix(sky, vec3(0.46, 0.51, 0.58) * (0.13 + 0.87 * day), rain);
    float disk = 2.6 * pow(alignment, 950.0) + 0.42 * pow(alignment, 48.0);
    vec3 sunlight = mix(vec3(1.0, 0.54, 0.25), vec3(1.0, 0.98, 0.91), smoothstep(0.0, 0.4, sun.y));
    return sky + sunlight * disk * smoothstep(0.0, 0.06, sun.y) * (1.0 - rain);
}
#endif

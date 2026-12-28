// Standalone fantasy sky. All animation follows the world clock.
#define VESPER_STORM
#define VESPER_COMET
#define VESPER_CORONA
#define VESPER_NEBULA

float vesperMist(vec2 p) {
    vec2 f = fract(p);
    f = f*f*(3.-2.*f);
    vec2 cell = floor(p);
    vec4 n = dot(cell,vec2(1.,57.))+vec4(0.,1.,57.,58.);
    vec4 h = fract(sin(n)*4375.23);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

vec3 vesperNebula(vec3 d) {
    vec3 center = vec3(0.,-.6,.8);
    float facing = dot(d,center);
    if (facing<.81) return vec3(0);
    vec2 p = vec2(d.x,dot(d,vec3(0.,.8,.6)));
    p = mat2(.86,.51,-.51,.86)*p;
    vec2 uv = 6.*p+13.;
    float n = 0.;
    for(int i=0;i<5;i++) {
        n += (vesperMist(uv)-.5)*exp2(-.82*float(i));
        uv = mat2(1.7,1.3,-1.3,1.7)*uv+5.;
    }
    float lane = p.y+.10*sin(9.*p.x)+.21*n;
    float rim = exp2(-200.*lane*lane);
    float body = exp2(-12.*p.x*p.x-40.*lane*lane);
    float veil = smoothstep(.81,.94,facing)*body*(.42+.58*rim)*(.1+smoothstep(-.43,.54,n));
    return mix(vec3(.075,.26,.39),vec3(.45,.09,.24),smoothstep(-.21,.19,p.x+n*.22))*veil;
}

// Two tails, a diffuse coma and a compact nucleus. The head moves each night.
vec3 vesperComet(vec3 ray, int day, int ticks, float pixel) {
    float phase = float(day%64-19)+float(ticks-18000)/24000.;
    if (abs(phase)>=2.45) return vec3(0);
    vec3 core = normalize(vec3(-1.,.57+.11*phase,.24*phase));
    float facing = dot(core,ray);
    if (facing<.58) return vec3(0);
    vec3 axis = normalize(cross(core,vec3(0,1,0))+.51*(vec3(0,1,0)-core*core.y));
    float x = dot(ray,axis);
    float y = dot(ray,cross(core,axis));
    float r = length(ray-core);
    float a = max(.0018,1.1*pixel);
    vec3 light = vec3(.68,1.,.9)*(1.55*exp2(-r*r/(a*a))+.44*exp2(-105.*r)+.105*exp2(-30.*r));
    float t = max(x,0.);
    float dust = (y-.32*t*t)/(.005+.125*t);
    float ion = (y+.03*t+.004*sin(30.*t)*t)/(.002+.017*t);
    float fibers = .76+.14*cos(10.*dust+8.*t)+.1*sin(25.*dust-6.*t);
    light += smoothstep(-.005,.014,x)*(1.-smoothstep(.47,.74,t))*
        (vec3(.62,.41,.21)*fibers*exp2(-dust*dust-5.4*t)
        +vec3(.22,.57,.94)*exp2(-ion*ion-4.6*t));
    return light*(1.-smoothstep(1.,2.45,abs(phase)));
}

// Each pixel visits just two angular sectors, independent of trail count.
vec3 vesperStorm(vec3 ray, float pixel, int ticks) {
    float power = 1.-smoothstep(460.,1750.,abs(float(ticks-18000)));
    if (power<=0.) return vec3(0);
    vec3 r = vesperRadiant(ticks);
    if (dot(ray,r)<.42) return vec3(0);
    vec3 u = normalize(cross(r,vec3(0,1,0)));
    vec2 p = vec2(dot(ray,u),dot(ray,cross(r,u)));
    if(dot(p,p)<.0064) return vec3(0);
    float theta = atan(p.y,p.x)/(2.*vesperPi)+.5;
    vec3 result = vec3(0);
    for(int i=0;i<2;++i) {
        int sector = int(floor(fract(theta+.025*float(i))*20.));
        int clockTick = ticks+sector*13+i*21;
        vec3 h = vesperStarRandom(uvec3(sector,clockTick/40,clockTick/40*37+i+sector*97));
        float age = float(clockTick%40)-floor(12.*h.x);
        if(age<=0. || age>=28.) continue;
        float az = ((float(sector)+.22+.56*h.y)/20.-.025*float(i)-.5)*2.*vesperPi;
        vec2 dir = vec2(cos(az),sin(az));
        float x = dot(p,dir)-(.115+.34*h.z+.11*float(i));
        if(x<0.) continue;
        float w = max(.00023,pixel*(.45+.42*h.x));
        float y = dot(p,vec2(-dir.y,dir.x))/w;
        float lag = min(.30,age*(.012+.006*h.z))-x;
        float trail = exp2(-y*y-14.*max(0.,lag))*smoothstep(-w,0.,lag);
        result += mix(vec3(.46,.77,1.3),vec3(1.2,.82,.46),fract(h.y*17.+h.z*11.))*trail*
            smoothstep(0.,3.,age)*(1.-smoothstep(16.,28.,age));
    }
    return power*result;
}

// High curtains sweep across the zenith, with no azimuth seam.
vec3 vesperGreatAurora(vec3 ray, int ticks) {
    float t = float(ticks-18000)*.0016;
    vec3 light = vec3(0);
    for(int i=0;i<3;++i) {
        float j = float(i);
        vec2 p = ray.xz/(.42+ray.y);
        float x = p.x+.052*sin(4.*p.y+t+j)+.014*sin(12.*p.y-2.*t);
        float z = p.y+.39-.44*j+.20*sin(4.*x+t+j)+.033*sin(17.*x-2.*t);
        float beam = x+.028*sin(13.*x+2.*t)+.006*sin(31.*x-t);
        float curtain = .43+.15*sin(43.*beam+3.*t)+.13*sin(93.*beam-4.*t)+.11*sin(283.*beam+t);
        curtain += .17*pow(.5+.5*cos(397.*beam+2.*t),4.);
        vec3 tint = mix(vec3(.04,.84,.53),vec3(.44,.09,.84),smoothstep(0.,1.,j));
        if(i==2) tint=vec3(.95,.14,.31);
        light += tint*curtain*exp2(-z*z*(z<0. ? 24. : 760.))*(.5+.21*cos(5.*x+j+t));
    }
    return light*smoothstep(.02,.36,ray.y);
}

// The standalone sky uses world ticks, including when the day cycle is frozen.
#define VESPER_STAR_DENSITY 250 // [50 100 150 200 250 300 350 400]
#define VESPER_BURST 4 // [0 2 4 6]
#define VESPER_VENUS
#define VESPER_TWINKLE
#define VESPER_GALAXY 1.0 // [0.0 0.5 1.0 1.5 2.0]
#define VESPER_METEORS
#define VESPER_SHOWERS
#define VESPER_FIREBALLS
#define VESPER_AURORA 1 // [0 1 2]
// Shared by direct sky and reflected rays. Iris samples raw temperature
// at the player's block, so biome boundaries are discrete even while walking.
uniform float vesperAuroraTemperature;

float vesperGalaxy(vec3 d) {
    float lat = dot(d, normalize(vec3(.48,-.64,.60)));
    float core = pow(max(0.,dot(d,vec3(-.8,-.6,0))), 6.);
    float clouds = sin(31.*d.x + 4.*sin(13.*d.z)) * sin(42.*d.y + 3.*d.x);
    float lane = lat + .033*sin(12.*d.x + 5.*d.z) + .018*clouds;
    float dust = exp2(-950.*lane*lane) * (.48 + .24*clouds);
    return VESPER_GALAXY * (.42*exp2(-24.*lat*lat) +
        (.55 + 1.4*core + .21*clouds)*exp2(-106.*lat*lat)) * (1.-dust);
}

// Inclined circular inner orbit. Relative distance controls the apparent phase.
vec3 vesperVenusVector(vec3 sun, int day, int ticks) {
    float a = 2.*vesperPi*(float(day%48)+float(ticks)/24000.)/48. + 1.57;
    vec3 tangent = normalize(cross(sun,abs(sun.z)<.99 ? vec3(0,0,1) : vec3(0,1,0)));
    return sun + .723*(cos(a)*sun + sin(a)*(.9982*tangent + .06*cross(tangent,sun)));
}

vec3 vesperVenus(vec3 ray, vec3 sun, float pixel, int day, int ticks) {
    vec3 v = vesperVenusVector(sun,day,ticks);
    vec3 dir = normalize(v);
    float separation = length(dir-sun);
    float visibility = smoothstep(.07,.26,separation)*smoothstep(.015,.13,dir.y);
    float dist = length(ray-dir);
    float width = max(.00014,.82*pixel);
    if (dist > max(9.*width,.00031/length(v))) return vec3(0);
    float r = dist/width;
    vec3 light = normalize(sun-v);
    // Magnified disc at narrow fields of view, point spread at ordinary FOV.
    vec3 p = (ray-dir)*length(v)/.00027;
    float z = sqrt(max(0.,1.-dot(p,p)));
    float disc = (1.-smoothstep(.82,1.12,length(p)))*smoothstep(-.09,.09,dot(p-z*dir,light));
    float point = exp2(-r*r) * (.72-.28*dot(dir,light));
    return vec3(1.9,1.79,1.58)*visibility*
        (mix(disc,point,smoothstep(.00006,.00025,pixel*length(v)))+.052*exp2(-.1*r*r));
}

float vesperActivity(int day, float biomeTemp) {
#if VESPER_AURORA == 2
    return 1.;
#elif VESPER_AURORA == 1
    float cold = 1.-smoothstep(.12,.55,biomeTemp);
    float activity = vesperStarRandom(uvec3(day,7,31)).x;
    return day%32==9 ? .95 : cold*smoothstep(.56,.92,activity);
#else
    return 0.;
#endif
}

// Upright curtains: folds vary the distance to the luminous bottom edge.
// The horizontal bearing, not the intersection with a horizontal plane,
// controls the rays so each pleat stays aligned from the base to its tip.
vec3 vesperSheet(vec2 bearing, float slope, float t, float layer,
                 float base, vec3 low, vec3 high) {
    float x = dot(bearing,vec2(1.35,.29)) + .19*layer;
    float fold = sin(4.*x + t + 1.8*layer + .62*sin(8.*x-t));
    float wave = sin(12.*x + 1.6*fold - 2.*t + layer);
    float depth = .5+.5*cos(6.*x + .74*wave + t);
    float foot = base*(1.+.20*fold+.075*wave);
    float h = (slope-foot)/(base*(.53+.46*depth));
    float u = x+.053*fold+.018*wave+.009*sin(19.*x+2.*t);
    float strands = .5+.27*sin(69.*u+3.*t)+.23*sin(137.*u-4.*t);
    float rim = exp2(-h*h*140.);
    float body = exp2(-h*h*(h<0. ? 78. : 2.6));
    float veil = exp2(-h*h*(h<0. ? 14. : 1.05));
    float glow = .22*rim + .16*veil + .64*body*(.58+.72*strands);
    vec3 tint = mix(low,high,smoothstep(.02,.95,h));
    return tint*glow*(.46+.47*depth+.07*wave);
}

vec3 vesperCurtain(vec3 ray, int day, int ticks, float biomeTemp) {
    float power = vesperActivity(day,biomeTemp);
    if (power<=0. || ray.z>=-.04 || ray.y<=.04) return vec3(0);
    float t = float(ticks-18000)*(12.*vesperPi/24000.);
    float r = length(ray.xz);
    vec3 light = vesperSheet(ray.xz/r,ray.y/r,t,0.,.59,
                             vec3(.06,.75,.46),vec3(.43,.12,.49));
    return light*power*.91*smoothstep(.04,.52,-ray.z)*smoothstep(.12,.37,ray.y);
}

vec3 vesperRadiant(int ticks) {
    float a = (float(ticks)-18000.)*(2.*vesperPi/24000.);
    return normalize(vec3(sin(a),cos(a),-.52));
}

#include "/lib/wonders.glsl"

// At most one active trail in a slot. Its endpoints stay inside that slot.
vec3 vesperTrail(vec3 ray, float pixel, int day, int ticks, int span, uint stream) {
    // Mix the time slot into altitude too, otherwise a whole shower starts on one ring.
    uint slot = uint(ticks/span);
    vec3 h = vesperStarRandom(uvec3(uint(day),slot,stream+37u*slot));
    bool fire = stream==3u;
    float age = fire ? float(ticks-18000) : float(ticks%span) - floor(h.x*float(span-30));
    if (age < 0. || age >= (fire ? 64. : 19.)) return vec3(0);
    float az = h.y*2.*vesperPi;
    float y = .32+.65*h.z;
    vec3 start = vec3(cos(az)*sqrt(1.-y*y),y,sin(az)*sqrt(1.-y*y));
    vec3 side = vec3(-sin(az),0,cos(az));
    vec3 travel = normalize(cross(side,start) + (h.x-.5)*3.*side);
    if (stream==2u) {
        vec3 radiant = vesperRadiant(ticks);
        vec3 away = start*dot(radiant,start)-radiant;
        if (dot(away,away)<.0001) return vec3(0);
        travel = normalize(away);
    }
    if (fire) {
        start = vec3(0.,.6,-.8);
        travel = normalize(vec3(.85,-.4,-.3));
    }
    float along = dot(ray,travel);
    if (dot(ray,start)<.93 || along<0.) return vec3(0);
    float head = min(age*(.016+.01*h.z),.25);
    float w = max(.00025,.62*pixel);
    float across = dot(ray,cross(start,travel))/w;
    if (fire) {
        float crossAngle = across*w;
        if (abs(crossAngle) > .065+8.*w || along > .31+6.*w) return vec3(0);
        // Keep knots fixed in sky coordinates while gaps open and the wake drifts.
        float ash = smoothstep(12.,49.,age);
        float knots = .5+.29*sin(143.*along)+.21*sin(331.*along+1.);
        float fade = 1.-smoothstep(13.,30.+34.*knots,age);
        float drift = .004*ash*(sin(64.*along)+.4*sin(177.*along));
        float lateral = (crossAngle-drift)/(w+.001*ash);
        float tail = exp2(-.23*lateral*lateral - 5.*max(0.,head-along));
        float lag = (head-along)/w;
        float axial = lag * (lag < 0. ? .75 : .135);
        float flare = exp2(-.34*across*across-axial*axial);
        vec3 result = smoothstep(0.,2.,age)*fade*(
            vec3(1.,.45,.18)*tail*smoothstep(-1.5,0.,lag)*mix(1.,.08+knots,ash)
            + vec3(1.8,1.55,1.15)*flare*(1.-smoothstep(10.,16.,age)));
        // Two bright daughter trails and smaller sparks break off the moving head.
        if (age>5. && age<31. && along>.075) {
            for (int i=0;i<8;++i) {
                float j = float(i);
                float birth = 5.+mod(j*2.,5.);
                float t = age-birth;
                float life = i<2 ? 22. : 8.+mod(j*7.,6.);
                if (t<=0. || t>=life) continue;
                float origin = birth*(.016+.01*h.z);
                float speed = i<2 ? .012-.002*j : .004+.004*fract(.61*j);
                float slope = (i%2==0 ? 1. : -1.)*(.21+.10*j);
                float distanceRun = speed*min(t,10.);
                float dx = along-origin;
                float width = max(.00038,w*(i<2 ? .83 : .58));
                float transverse = (crossAngle-slope*dx)/width;
                float behind = (distanceRun-dx)/width;
                float brightness = smoothstep(0.,2.,t)*(1.-smoothstep(life*.35,life,t));
                float spark = exp2(-.68*transverse*transverse - max(0.,behind)*(i<2 ? .055 : .35));
                result += mix(vec3(1.45,.83,.41),vec3(1.,.36,.1),j/8.)*
                    brightness*spark*smoothstep(-1.4,.2,behind)*smoothstep(0.,.006,dx);
            }
        }
        return result;
    }
    float intensity = exp2(-across*across - 24.*max(0.,head-along)) *
        (1.-smoothstep(head,head+w,along))*smoothstep(0.,2.,age)*(1.-smoothstep(10.,19.,age));
    return mix(vec3(.58,.82,1.),vec3(1.,.85,.62),h.y)*intensity;
}

// Short clusters interleaved with the existing widely scattered meteors.
vec3 vesperBurst(vec3 ray, float pixel, int day, int ticks, int span) {
    int slot = ticks/span;
    int localTick = ticks%span;
    vec3 seed = vesperStarRandom(uvec3(day,slot,493));
    float t = float(localTick)-floor(seed.x*float(span-36));
    if (t<0. || t>=34.) return vec3(0);
    vec3 r = vesperRadiant(ticks-int(t));
    if (dot(ray,r)<.60) return vec3(0);
    vec3 u = normalize(cross(r,vec3(0,1,0)));
    vec3 v = cross(r,u);
    vec3 sum = vec3(0);
    for(int i=0;i<VESPER_BURST;++i) {
        vec3 h = vesperStarRandom(uvec3(day+19*i,slot+7*i,93+i+37*slot));
        float age = t-floor(12.*h.y);
        if (age<=0. || age>=22.) continue;
        float az = seed.y*6.283185+float(i)*2.4+.65*h.x;
        vec3 axis = cos(az)*u+sin(az)*v;
        float along = dot(ray,axis)-(.105+.33*h.z);
        float w = max(.00022,pixel*(.4+.34*h.x));
        if (along<0. || along>.25+2.*w) continue;
        float across = dot(ray,cross(r,axis))/w;
        float head = min(.25,age*(.012+.009*h.z));
        float light = exp2(-across*across-18.*max(0.,head-along))*
            (1.-smoothstep(head,head+w,along))*smoothstep(0.,3.,age)*(1.-smoothstep(12.,22.,age));
        sum += mix(vec3(.54,.8,1.2),vec3(1.2,.83,.51),h.x)*light;
    }
    return sum;
}

vec3 vesperEvents(vec3 ray, vec3 sun, float pixel, int day, int ticks, float darkness) {
    vec3 light = vec3(0);
#ifdef VESPER_VENUS
    light += vesperVenus(ray,sun,pixel,day,ticks)*(1.-smoothstep(-.04,.09,sun.y));
#endif
#ifdef VESPER_METEORS
    if (darkness>.001) light += darkness*vesperTrail(ray,pixel,day,ticks,1200,1u);
#endif
    if (darkness>.001) {
#ifdef VESPER_SHOWERS
#ifdef VESPER_STORM
        if(day%64==37) light += darkness*vesperStorm(ray,pixel,ticks);
#endif
        int phase = day%16;
        if (phase>=4 && phase<=6) {
            light += darkness*vesperTrail(ray,pixel,day,ticks,phase==5 ? 100 : 300,2u);
#if VESPER_BURST > 0
            light += darkness*vesperBurst(ray,pixel,day,ticks,phase==5 ? 150 : 450);
#endif
        }
#endif
#ifdef VESPER_COMET
        light += darkness*vesperComet(ray,day,ticks,pixel);
#endif
#ifdef VESPER_FIREBALLS
        if (day%40==13) light += darkness*vesperTrail(ray,pixel,day,ticks,24000,3u);
#endif
#if VESPER_AURORA > 0
        vec3 curtain = darkness*vesperCurtain(ray,day,ticks,vesperAuroraTemperature);
#ifdef VESPER_CORONA
        if(day%64==25) curtain += darkness*vesperGreatAurora(ray,ticks);
#endif
#ifdef VESPER_WATER_RAY
        // Compensate for blending emission in display RGB at low Fresnel weights.
        curtain *= mix(1.,3.5,smoothstep(.12,.55,ray.y));
#endif
        light += curtain;
#endif
    }
    return light;
}

// The standalone sky uses world ticks, including when the day cycle is frozen.
#define VESPER_VENUS
#define VESPER_TWINKLE
#define VESPER_GALAXY 1.0 // [0.0 0.5 1.0 1.5 2.0]
#define VESPER_METEORS
#define VESPER_SHOWERS
#define VESPER_FIREBALLS
#define VESPER_AURORA 1 // [0 1 2]
uniform float temperature;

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

// An inclined sheet above the northern horizon. Sample folded curtains at
// three heights; no volume march. Use integer cycles per day at the wrap.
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

vec3 vesperCurtain(vec3 ray, int day, int ticks, float biomeTemp) {
    float power = vesperActivity(day,biomeTemp);
    if (power<=0. || ray.z>=-.04 || ray.y<=.04) return vec3(0);
    float t = float(ticks)*(2.*vesperPi/24000.);
    vec2 uv = ray.xz/max(.08,ray.y);
    vec3 light = vec3(0);
    for(int i=0;i<3;++i) {
        float h = .25*float(i);
        vec2 p = uv*(1.+h);
        float x = p.x+.18*sin(2.3*p.x+11.*t)+.04*sin(6.*p.x-19.*t);
        float ribbon = p.y+1.55+.4*sin(1.7*x+7.*t)+.13*sin(4.*x-9.*t);
        float rays = .7+.18*sin(39.*x+23.*t)+.12*sin(81.*x-41.*t);
        vec3 tint = mix(vec3(.045,.5,.28),vec3(.32,.055,.22),2.*h);
        light += tint*rays*exp2(-ribbon*ribbon*(25.-38.*h))*(1.-h);
    }
    return light*power*.69*smoothstep(.04,.52,-ray.z)*smoothstep(.12,.37,ray.y);
}

vec3 vesperRadiant(int ticks) {
    float a = (float(ticks)-18000.)*(2.*vesperPi/24000.);
    return normalize(vec3(sin(a),cos(a),-.52));
}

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
        float fade = 1.-smoothstep(13.,64.,age);
        float tail = exp2(-.23*across*across - 5.*max(0.,head-along));
        float flare = exp2(-.065*(across*across+pow(abs(head-along)/w,2.)));
        return smoothstep(0.,2.,age)*fade*(vec3(1.,.45,.18)*tail*(1.-smoothstep(head,head+3.*w,along))
            + vec3(2.,1.85,1.45)*flare*(1.-smoothstep(10.,16.,age)));
    }
    float intensity = exp2(-across*across - 24.*max(0.,head-along)) *
        (1.-smoothstep(head,head+w,along))*smoothstep(0.,2.,age)*(1.-smoothstep(10.,19.,age));
    return mix(vec3(.58,.82,1.),vec3(1.,.85,.62),h.y)*intensity;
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
        int phase = day%16;
        if (phase>=4 && phase<=6)
            light += darkness*vesperTrail(ray,pixel,day,ticks,phase==5 ? 100 : 300,2u);
#endif
#ifdef VESPER_FIREBALLS
        if (day%40==13) light += darkness*vesperTrail(ray,pixel,day,ticks,24000,3u);
#endif
#if VESPER_AURORA > 0
        vec3 curtain = darkness*vesperCurtain(ray,day,ticks,temperature);
#ifdef VESPER_WATER_RAY
        // Compensate for blending emission in display RGB at low Fresnel weights.
        curtain *= mix(1.,3.5,smoothstep(.12,.55,ray.y));
#endif
        light += curtain;
#endif
    }
    return light;
}

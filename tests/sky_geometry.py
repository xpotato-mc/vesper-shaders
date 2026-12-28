"""Exercise the actual GLSL ephemeris and projection in Mesa, with no client."""
from ctypes import c_float, c_int, c_uint, c_void_p, create_string_buffer
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_sky import context, gl, linked, sources

vertex = '#version 330 compatibility\nvoid main() { gl_Position = gl_Vertex; }'
fragment = sources(2, 2)[1].split('void main()')[0] + """
void main() {
    float a = gl_FragCoord.x * (2.0 * vesperPi / 128.0);
    vec3 sun = vec3(cos(a), sin(a), 0.0);
    vec3 noon = vec3(0,1,0);
    vec3 moon = vesperMoon(noon, 4, 6000);
    vec3 dark = vesperMoon(-noon, 40, 18000);
    float partial = vesperSolarCoverage(noon, normalize(vec3(vesperSunRadius,1,0)));
    bool rotation = length(vesperToStars(sun)*sun-noon) < 0.00001;
    bool solar = vesperSolarCoverage(noon, moon) > 0.999 &&
                 vesperSolarCoverage(noon, vesperMoon(noon,12,6000)) == 0.0 &&
                 partial > 0.3 && partial < 0.6;
    bool lunar = length(dark-noon) + vesperMoonRadius < 0.012 &&
                 length(vesperMoon(-noon,0,18000)-noon) > 0.021 + vesperMoonRadius;
    bool cycle = length(vesperMoon(sun,72,0)-vesperMoon(sun,0,0)) < 0.00001 &&
                 length(vesperMoon(sun,71,23999)-vesperMoon(sun,0,0)) < 0.0001;
    vec3 v = normalize(vesperVenusVector(sun,int(gl_FragCoord.x),12000));
    bool venus = dot(v,sun) > .689 && length(vesperVenusVector(sun,48,0)
        -vesperVenusVector(sun,0,0)) < .00001;
    vec3 north = vec3(0.,.6,-.8);
    bool aurora = vesperActivity(9,1.) > .9 && vesperActivity(8,1.) == 0.
        && length(vesperCurtain(north,9,18000,1.)) > .01
        && length(vesperCurtain(-north,9,18000,1.)) == 0.;
    bool fire = length(vesperTrail(north,.002,13,18009,24000,3u)) > .01
        && length(vesperTrail(north,.002,13,18065,24000,3u)) == 0.;
    // Sample a daughter away from the main axis and the first burst meteor.
    vec3 track = normalize(vec3(.85,-.4,-.3));
    float dx = .069;
    float pos = 5.*(.016+.01*vesperStarRandom(uvec3(13,0,3)).z)+dx;
    vec3 split = north*sqrt(1.-pos*pos-.21*.21*dx*dx)+track*pos+cross(north,track)*.21*dx;
    fire = fire && length(vesperTrail(split,.002,13,18011,24000,3u))>.15
        && length(vesperTrail(split,.002,13,18031,24000,3u))<.001;
    vec3 seed = vesperStarRandom(uvec3(5,120,493));
    vec3 bh = vesperStarRandom(uvec3(5,120,93+37*120));
    int first = 18000+int(seed.x*114.);
    vec3 rad = vesperRadiant(first);
    vec3 right = normalize(cross(rad,vec3(0,1,0)));
    float angle = seed.y*6.283185+.65*bh.x;
    float bpos = .105+.33*bh.z+6.*(.012+.009*bh.z);
    vec3 bray = rad*sqrt(1.-bpos*bpos)+bpos*(cos(angle)*right+sin(angle)*cross(rad,right));
    bool burst = length(vesperBurst(bray,.002,5,first+int(12.*bh.y)+6,150))>.15
        && length(vesperBurst(bray,.002,5,first+35,150))==0.;
    bool shower = burst && abs(length(vesperRadiant(int(gl_FragCoord.x)*160))-1.) < .00001;
    // At midnight the bright galactic core must be above the eastern horizon.
    bool galaxy = vesperGalaxy(vesperToStars(-noon)*vec3(.8,.6,0)) >
                  vesperGalaxy(vesperToStars(-noon)*vec3(-.8,-.6,0));
    // Sample two actual shower heads from different altitude bands.
    bool trails = true;
    for(int slot=175;slot<=176;++slot) {
        vec3 hash = vesperStarRandom(uvec3(5,slot,2+37*slot));
        float y = .32+.65*hash.z;
        float az = hash.y*2.*vesperPi;
        vec3 origin = vec3(cos(az)*sqrt(1.-y*y),y,sin(az)*sqrt(1.-y*y));
        int tick = slot*100+int(hash.x*70.)+3;
        vec3 r = vesperRadiant(tick);
        vec3 axis = normalize(dot(r,origin)*origin-r);
        float offset = 3.*(.016+.01*hash.z);
        vec3 head = origin*sqrt(1.-offset*offset)+axis*offset;
        trails = trails && (slot==175 ? y>.8 : y<.6)
             && length(vesperTrail(head,.002,5,tick,100,2u))>.1;
    }
    vec3 nucleus = normalize(vec3(-1.,.57,0.));
    bool comet = length(vesperComet(nucleus,19,18000,.002))>1.
        && length(vesperComet(nucleus,83,18000,.002))>1.
        && length(vesperComet(nucleus,22,18000,.002))==0.;
    vec3 cloud = vec3(0.,-.6,.8);
    bool nebula = length(vesperNebula(cloud))>.001 && length(vesperNebula(-cloud))==0.;
    bool corona = length(vesperGreatAurora(noon,18000))>.001
        && length(vesperGreatAurora(vec3(1.,0.,0.),18000))==0.;
    // At least one of the first 20 sectors must have a bright head at peak.
    vec3 pole = vesperRadiant(18000);
    vec3 ex = normalize(cross(pole,vec3(0,1,0)));
    bool storm = false;
    for(int i=0;i<20;i++) {
        int stamp = 18000+i*13;
        vec3 h = vesperStarRandom(uvec3(i,stamp/40,stamp/40*37+i*97));
        float age = float(stamp%40)-floor(12.*h.x);
        if(age<4. || age>16.) continue;
        float az = ((float(i)+.22+.56*h.y)/20.-.5)*2.*vesperPi;
        float x = .115+.34*h.z+min(.30,age*(.012+.006*h.z));
        vec3 head = pole*sqrt(1.-x*x)+x*(ex*cos(az)+cross(pole,ex)*sin(az));
        storm = storm || (length(vesperStorm(head,.002,18000))>.1
            && length(vesperStorm(head,.002,15000))==0.);
    }
    skyColor = vec4(rotation && venus && galaxy && nebula, solar && aurora && corona,
        lunar && fire && comet, cycle && shower && trails && storm);
}
"""

with context(128, 1), linked(vertex, fragment) as program:
    gl('UseProgram', None, c_uint)(program)
    gl('Rectf', None, c_float, c_float, c_float, c_float)(-1, -1, 1, 1)
    data = create_string_buffer(128 * 4)
    gl('ReadPixels', None, c_int, c_int, c_int, c_int, c_uint, c_uint, c_void_p)(
        0, 0, 128, 1, 0x1908, 0x1401, data)
    for i, value in enumerate(data.raw):
        if value != 255:
            raise AssertionError((i // 4, ('rotation/Venus/galaxy/nebula', 'solar/aurora/corona', 'lunar/fireball/comet', 'wrap/radiant/trails/storm')[i % 4]))
    gl('UseProgram', None, c_uint)(0)
    print('Sky geometry, Venus, aurora, fireball, radiant and cycles passed for 128 directions')

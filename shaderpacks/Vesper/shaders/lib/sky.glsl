#ifndef VESPER_SKY_GLSL
#define VESPER_SKY_GLSL

// Fragment library. Unit directions in world space (+Y up), output in display RGB.
// Radii are angular chord lengths. Using length(a-b) keeps small separations
// accurate even on drivers where acos(dot(a,b)) rounds to zero.
const float vesperSunRadius = 0.00465;
#define VESPER_MOON_SCALE 4.0 // [1.0 2.0 3.0 4.0 5.0 6.0 8.0]
const float vesperMoonRadius = 0.00488;
const float vesperPi = 3.14159265;

float vesperSolarCoverage(vec3 worldSun, vec3 worldMoon) {
    // Area of the intersection of two small apparent discs, in solar radii.
    float d = length(worldSun - worldMoon) / vesperSunRadius;
    float r = vesperMoonRadius / vesperSunRadius;
    if (d >= 1.0 + r) return 0.0;
    if (d <= abs(1.0 - r)) return min(1.0, r * r);
    float a = (d * d + 1.0 - r * r) / (2.0 * d);
    float b = (d - a) / r;
    float area = acos(clamp(a, -1.0, 1.0)) + r * r * acos(clamp(b, -1.0, 1.0))
               - d * sqrt(max(0.0, 1.0 - a * a));
    return clamp(area / vesperPi, 0.0, 1.0);
}

vec3 vesperMoon(vec3 worldSun, int worldDay, int worldTime) {
    // Stylized eight-day cycle with a continuously drifting line of nodes.
    // Day 0 at 18000 is full, day 4 at 6000 is new. Keep days bounded
    // before converting to float so long-lived worlds retain tick precision.
    float day = float(worldDay % 72) + float(worldTime) / 24000.0;
    float phase = (day - 0.75) * (vesperPi / 4.0);
    phase += (vesperPi / 8.0) * (1.0 - cos(phase)) / 1.92387953;
    float node = (day - 4.25) * (2.0 * vesperPi / 72.0);
    float latitude = 0.0898 * sin(phase + node);
    vec3 pole = abs(worldSun.z) < 0.999 ? vec3(0,0,1) : vec3(0,1,0);
    vec3 east = normalize(cross(pole, worldSun));
    vec3 normal = cross(worldSun, east);
    return (-cos(phase) * worldSun + sin(phase) * east) * cos(latitude)
         + normal * sin(latitude);
}

// Hash integer sky cells, never pixels or frame counters. The 3-D grid
// avoids a seam in longitude and does not concentrate points at the poles.
vec3 vesperStarRandom(uvec3 cell) {
    cell = cell * 1664525u + 1013904223u;
    cell ^= cell.yzx * 2246822519u;
    cell ^= cell >> 16u;
    cell *= 3266489917u;
    cell ^= cell.zxy >> 13u;
    return vec3(cell >> 8u) * (1.0 / 16777216.0);
}

#include "/lib/night.glsl"

vec3 vesperStars(vec3 direction, float pixel, float altitude, int ticks) {
    float density = vesperGalaxy(direction);
    vec3 color = density * vec3(0.057, 0.051, 0.067);
#ifdef VESPER_NEBULA
    color += vesperNebula(direction);
#endif
#ifdef VESPER_WATER_RAY
    // Lift diffuse emission only where Fresnel would hide it. Keep the
    // horizon unchanged and roll off bright cores without shifting hue.
    float lift = smoothstep(.08, .52, altitude);
    float peak = max(color.r, max(color.g, color.b));
    color *= 1. + 5. * lift / (1. + 5. * peak);
#endif
    for (int i = 0; i < VESPER_STAR_LAYERS; ++i) {
        float layer = float(i);
        float frequency = (26.0 + 9.0 * layer) * sqrt(.01 * float(VESPER_STAR_DENSITY));
        // Rotate the grid to keep shell sampling gaps off the polar axes.
        vec3 axis = normalize(vec3(.37,.81,.46));
        vec3 dir = .6*direction+.8*cross(axis,direction)+.4*axis*dot(axis,direction);
        vec3 p = dir * frequency + vec3(32.31, 43.61, 58.17) + 71.0 * layer;
        vec3 h = vesperStarRandom(uvec3(floor(p)));
        vec3 offset = fract(p) - (0.27 + 0.46 * h);
        // Keep only stars on a thin shell. Project onto the tangent plane.
        float depth = dot(offset, dir);
        if (abs(depth) > 0.105) continue;
        vec3 tangent = offset - depth * dir;
        float magnitude = fract(dot(h, vec3(51.9, 13.2, 47.1)));
        float radius = min(.07 * sqrt(.01 * float(VESPER_STAR_DENSITY)), frequency * max(0.000042, pixel * 0.57));
        float radial = dot(tangent, tangent) / (radius * radius);
        float intensity = (0.13 + 0.86 * pow(magnitude, 5.0)) * exp2(-radial);
        intensity *= (1.0 - smoothstep(0.085, 0.105, abs(depth))) / (1.0 + 0.72 * layer);
        vec3 tint = mix(vec3(1.0, 0.80, 0.63), vec3(0.70, 0.84, 1.0), h.z);
#ifdef VESPER_TWINKLE
        float hz = 650. + floor(1800.*h.y);
        intensity *= 1. + mix(.20,.042,smoothstep(.05,.85,altitude)) *
                     sin(2.*vesperPi*(hz*(float(ticks)/24000.)+h.x));
#endif
        color += tint * intensity * (0.86 + 0.87 * density);
    }
    return color;
}

// Stable, moon-local terrain. Project the offset onto the spherical surface
// so a basin seen near the limb looks compressed along the radial axis.
float vesperImpact(vec2 delta, float radius, vec2 p, vec2 light, float footprint, float seed) {
    float lod = smoothstep(0.65, 2.8, radius / footprint);
    if (lod <= 0. || dot(delta,delta) > 2.25*radius*radius) return 0.;
    float z = sqrt(max(.045, 1.-dot(p,p)));
    vec2 u = (delta + p * (dot(p,delta)/(z*(1.+z)))) / radius;
    float r = length(u);
    vec2 dir = u / max(.001,r);
    // Uneven, broken ejecta and a shallow central uplift in large impacts.
    float rough = sin(dot(dir,vec2(8.,5.))+seed) * cos(11.*dir.y-seed);
    r *= 1. + .07*rough;
    float width = min(.32, .45*footprint/radius);
    float floorMask = 1.-smoothstep(.43-width,.94+width,r);
    float wall = smoothstep(.26-width,.64,r)*(1.-smoothstep(.68,1.+width,r));
    float apron = smoothstep(.69-width,.96,r)*(1.-smoothstep(.97,1.32+width,r));
    float peak = smoothstep(.036,.08,radius)*(1.-smoothstep(.02,.27+width,r));
    float slope = dot(dir,light);
    return lod*(-.127*floorMask + .085*peak
              + (.13*apron-.31*wall)*slope
              + .052*apron*(.65+.55*rough));
}

float vesperRegolith(vec2 p) {
    ivec2 cell = ivec2(floor(p))+ivec2(512);
    vec2 f = fract(p);
    f = f*f*(3.-2.*f);
    vec2 a = vesperStarRandom(uvec3(cell,37)).xy;
    vec2 b = vesperStarRandom(uvec3(cell+ivec2(1,0),37)).xy;
    vec2 c = vesperStarRandom(uvec3(cell+ivec2(0,1),37)).xy;
    vec2 d = vesperStarRandom(uvec3(cell+ivec2(1,1),37)).xy;
    return mix(mix(a.x,b.x,f.x),mix(c.x,d.x,f.x),f.y)-.5;
}

float vesperLunarAlbedo(vec2 p, vec2 light, float footprint) {
    vec2 q = p + .055*sin(12.*p.yx + 2.*sin(p*7.));
    vec2 grain = vec2(vesperRegolith(p*14.),vesperRegolith(p*36.))*2.5;
    if (footprint<.025) grain.y += 2.2*vesperRegolith(p*118.)*(1.-smoothstep(.007,.025,footprint));
    q += .023*grain;
    float seas = min(length((q-vec2(-.38,.18))*vec2(1.1,.77)),
                     length((q-vec2(.31,.26))*vec2(.90,1.34)));
    seas = min(seas, length((q-vec2(-.69,-.09))*vec2(1.9,2.4)));
    float base = .89 - .236*(1.-smoothstep(.22,.39,seas));
    base += .035*(grain.x+grain.y)*(1.-smoothstep(.025,.086,footprint));
    if (footprint >= .15) return base;
    float relief = vesperImpact(p-vec2(-.10,-.59),.089,p,light,footprint,1.7)
                 + vesperImpact(p-vec2(.48,-.19),.066,p,light,footprint,4.1)
                 + vesperImpact(p-vec2(-.56,.53),.072,p,light,footprint,3.3);
    // Each impact fits within its cell. Fade sub-pixel populations out.
    float scale = 4.3;
    for(int i=0;i<3;i++) {
        if (.28/scale <= .65*footprint) break;
        vec2 cell = (p + .022*sin(12.*p.yx+float(i)))*scale + vec2(7.32,8.63)*float(i+1);
        vec3 h = vesperStarRandom(uvec3(ivec2(floor(cell))+ivec2(64), i+19));
        if (h.z < .42) { scale *= 2.65; continue; }
        float weight = (h.z-.42)/.58;
        float size = .052 + .18*weight*weight;
        vec2 delta = (fract(cell)-.5-(.98-2.98*size)*(h.xy-.5))/scale;
        float radius = size/scale;
        relief += .67*vesperImpact(delta,radius,p,light,footprint,h.x*6.28);
        scale *= 2.65;
    }
    return clamp(base+relief,.32,1.);
}

// Approximate the extra optical path through a curved atmosphere. Coefficients
// are calibrated for display RGB, the native colour space of the sky pass.
vec3 solarTransmission(float elevation){
    float h=clamp(elevation,0.,1.);
    float air=max(0.,inversesqrt(h*h+.0016)-1.);
    return exp(-vec3(.012,.054,.128)*air);
}
// Keep the horizon fog far from the sun. Near the disc use the actual
// horizon, so a setting sun can pass through it instead of fading at 5 deg.
float solarVisibility(vec3 ray,vec3 sun,float rain){
    float base=smoothstep(.035,.085,ray.y);
    float opening=(1.-smoothstep(.012,.21,length(ray-sun)))*(1.-smoothstep(.0,.55,rain));
    float disc=1.-smoothstep(.005,.009,length(ray-sun));
    float low=mix(smoothstep(-.001,.022,ray.y),smoothstep(-.001,.002,ray.y),disc);
    return mix(base,low,opening*smoothstep(-.02,.0,sun.y));
}

// Differential refraction compresses the apparent vertical radius near
// the horizon. Leave conjunctions circular for the geometric eclipse mask.
float apparentSolarDistance(vec3 ray,vec3 sun,vec3 moon){
    float low=1.-smoothstep(.0,.085,abs(sun.y));
    float scale=1.-.17*low*smoothstep(.018,.06,length(sun-moon));
    vec3 delta=ray-sun;
    delta.y/=scale;
    return length(delta);
}

vec3 vesperDiscs(vec3 sky, vec3 ray, vec3 sun, vec3 moon, vec3 lunarEast, float displayRadius,
                 vec3 lunarNorth, float edge) {
    float ds = apparentSolarDistance(ray,sun,moon);
    float dm = length(ray - moon);
    float sunlight = 1.0 - smoothstep(vesperSunRadius - edge, vesperSunRadius + edge, ds);
    float moonMask = 1.0 - smoothstep(displayRadius - edge, displayRadius + edge, dm);
    float limb = sqrt(max(0.0, 1.0 - (ds * ds) / (vesperSunRadius * vesperSunRadius)));
    vec3 solarColor=vec3(1.95,1.91,1.84)*solarTransmission(ray.y)+sky*.32;
    // The centre remains brighter and slightly cooler than the limb.
    solarColor*=mix(vec3(.78,.71,.62),vec3(1.),limb);
    // Mask the Sun geometrically before adding back light from the Moon.
    // Subtracting masks avoids a spurious annulus at exact alignment.
    vec3 result = mix(sky, solarColor, max(0.0, sunlight - moonMask));
    if (moonMask > 0.0) {
        vec3 tangent = (ray - dot(ray, moon) * moon) / displayRadius;
        float z = sqrt(max(0.0, 1.0 - dot(tangent, tangent)));
        vec3 normal = tangent - moon * z;
        float mu = dot(normal, sun);
        float phase = smoothstep(-0.04, 0.04, mu) * (0.67 + 0.33 * sqrt(max(mu, 0.0)));
        float shadowDistance = length(ray + sun);
        float clear = smoothstep(0.012, 0.021, shadowDistance);
        vec3 reflected = mix(vec3(0.29, 0.084, 0.036), vec3(0.91, 0.93, 1.0), clear);
        vec2 uv = vec2(dot(tangent, lunarEast), dot(tangent, lunarNorth));
        // Rotate sunlight into the local east/north tangent plane.
        vec2 incident = vec2(dot(sun,lunarEast),dot(sun,lunarNorth));
        vec2 light = incident - uv * (dot(incident,uv)/(1.+z) - dot(moon,sun));
        float footprint = edge * sqrt(float(VESPER_SKY_SAMPLES)) / (.58*displayRadius);
        vec3 rock = reflected * phase * vesperLunarAlbedo(uv,light,footprint);
        float night = 1.0 - smoothstep(-0.17, 0.10, sun.y);
        // Earthshine at night. In daylight the unlit disc blends into the atmosphere.
        result += moonMask * (rock + night * vec3(0.041, 0.042, 0.048)
                            - sky * max(night, phase) * 0.93);
    }
    return result;
}

// Celestia integration seam. Call this overload with physical directions
// and a world-to-celestial rotation to bypass all fallback orbital motion.
vec3 vesperSkyTimed(vec3 worldRay, vec3 worldSun, vec3 worldMoon,
                       mat3 worldToStars, float rainStrength, int dayIndex, int ticks) {
    vec3 ray = normalize(worldRay);
#ifdef VESPER_WATER_RAY
    // Secondary rays can diverge within one pixel quad.
    vec3 dx = normalize(cross(abs(ray.y)<.98 ? vec3(0,1,0) : vec3(1,0,0),ray))*.002;
    vec3 dy = cross(ray,dx);
#else
    vec3 dx = dFdx(ray), dy = dFdy(ray);
#endif
    float pixel = max(0.000001, max(length(dx), length(dy)));
    vec3 sun = normalize(worldSun), moon = normalize(worldMoon);
    float cover = vesperSolarCoverage(sun, moon);
    // Preserve eclipse geometry close to conjunction.
    float displayRadius = vesperMoonRadius * mix(1.0, VESPER_MOON_SCALE, smoothstep(0.10, 0.42, length(sun - moon)));
    float daylight = smoothstep(-0.17, 0.12, sun.y);
    float clearDay = daylight * sqrt(max(0.0, 1.0 - cover));
    float horizon = exp2(-5.3 * max(0.0, ray.y));
    float twilight = exp2(-55.0 * sun.y * sun.y) * (1.0 - cover);
    float ds = length(ray - sun), dm = length(ray - moon);
    float towardsSun = max(0.0, dot(ray, sun));
    float visible = smoothstep(-0.006, 0.035, ray.y);
    vec3 night = mix(vec3(0.017, 0.035, 0.081), vec3(0.073, 0.115, 0.181), horizon);
    vec3 day = mix(vec3(0.136, 0.386, 0.683), vec3(0.792, 0.874, 0.955), horizon);
    vec3 sky = mix(night, day, clearDay);
    sky = mix(sky, vec3(1.0, 0.463, 0.182), twilight * horizon * (0.16 + 0.79 * towardsSun));
    vec3 direct=solarTransmission(sun.y);
    float above=smoothstep(-.025,.04,sun.y);
    float solarEnergy=clearDay*above;
    // Warm, directional aerial haze. Keep the halo below the disc intensity.
    sky+=vec3(.28,.25,.22)*direct*solarEnergy*exp2(-7.5*ds);
    sky += vec3(0.45, 0.52, 0.63) * smoothstep(0.94, 1.0, cover)
         * exp2(-100.0 * ds) * smoothstep(displayRadius, displayRadius + pixel, dm);
    // A compact aureole and broader scattering around the physical solar disc.
    float r=ds/vesperSunRadius;
    float mie=1./(1.+.014*r*r);
    float core=1./(1.+.55*r*r);
    sky+=direct*solarEnergy*(.38*core+.19*mie*sqrt(mie));
    float rain = clamp(rainStrength, 0.0, 1.0);
    float starlight = (1.0 - smoothstep(0.0, 0.44, clearDay)) * visible * (1.0 - rain);
    if (starlight > .001) {
        float moonlight = max(0.,moon.y)*(.5-.5*dot(sun,moon));
        sky += starlight*(1.-.48*moonlight)*vesperStars(worldToStars*ray,pixel,ray.y,ticks);
    }
    if (dayIndex >= 0 && visible > 0. && sun.y < .09 && rain < 1.)
        sky += visible*(1.-rain)*vesperEvents(ray,sun,pixel,dayIndex,ticks,1.-smoothstep(-.16,.0,sun.y));

    // Expensive surface shading is restricted to pixels touching either disc.
    if (min(ds, dm) <= displayRadius + 2.0 * pixel && ray.y>-.006) {
        vec3 axis = abs(moon.z) < 0.999 ? vec3(0,0,1) : vec3(0,1,0);
        vec3 east = normalize(cross(axis, moon));
        vec3 north = cross(moon, east);
        vec3 sum = vec3(0.0);
        float edge = 0.58 * pixel / sqrt(float(VESPER_SKY_SAMPLES));
        for (int i = 0; i < VESPER_SKY_SAMPLES; ++i) {
            // Stratified, static positions so there is no temporal noise.
            int j = (3 * i + VESPER_SKY_SAMPLES / 2) % VESPER_SKY_SAMPLES;
            vec2 sub = (vec2(i, j) + 0.5) / float(VESPER_SKY_SAMPLES) - 0.5;
            vec3 sampleRay = normalize(ray + dx * sub.x + dy * sub.y);
            sum += vesperDiscs(sky, sampleRay, sun, moon, east, displayRadius, north, edge);
        }
        sky = mix(sky, sum / float(VESPER_SKY_SAMPLES), max(visible,smoothstep(-.006,.001,ray.y)*(1.-smoothstep(.01,.04,ds))));
    }
    // A continuous upper deck behind the broken lower clouds, including reflections.
    float deck = smoothstep(0.0, 0.55, rain);
    vec3 overcast = mix(vec3(0.084, 0.097, 0.116), vec3(0.53, 0.55, 0.57), clearDay);
    overcast *= 1.0 - 0.11 * smoothstep(0.0, 1.0, ray.y);
    return clamp(mix(sky, overcast, deck), 0.0, 2.0);
}

// External ephemerides own events unless a clock is supplied explicitly.
vec3 vesperSkyExternal(vec3 ray, vec3 sun, vec3 moon, mat3 rotation, float rain) {
    return vesperSkyTimed(ray,sun,moon,rotation,rain,-1,0);
}

mat3 vesperToStars(vec3 sun) {
    // The vanilla Sun moves on the XY great circle. Undo that rotation
    // before sampling stars, including when the camera looks straight up.
    vec2 sc = length(sun.xy) > 0.00001 ? normalize(sun.xy) : vec2(0.0, 1.0);
    return mat3(sc.y, sc.x, 0.0, -sc.x, sc.y, 0.0, 0.0, 0.0, 1.0);
}

vec3 vesperSky(vec3 worldRay, vec3 worldSun, int worldDay, int worldTime, float rainStrength) {
    vec3 sun = normalize(worldSun);
    vec3 moon = vesperMoon(sun, worldDay, worldTime);
    return vesperSkyTimed(worldRay, sun, moon, vesperToStars(sun), rainStrength, worldDay, worldTime);
}
#endif

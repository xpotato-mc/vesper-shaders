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

float vesperLunarAlbedo(vec2 p) {
    // A few dark basalt plains and bright crater rims on the near face.
    vec2 q = p + 0.055 * sin(12.0 * p.yx + 2.0 * sin(p * 7.0));
    float seas = min(length((q - vec2(-0.38, 0.18)) * vec2(1.1, 0.77)),
                     length((q - vec2( 0.31, 0.26)) * vec2(0.90, 1.34)));
    float crater = abs(length(p - vec2(-0.10, -0.59)) - 0.064);
    return 0.92 - 0.27 * (1.0 - smoothstep(0.24, 0.39, seas))
         + 0.075 * (1.0 - smoothstep(0.005, 0.035, crater));
}

vec3 vesperDiscs(vec3 sky, vec3 ray, vec3 sun, vec3 moon, vec3 lunarEast, float displayRadius,
                 vec3 lunarNorth, float edge) {
    float ds = length(ray - sun);
    float dm = length(ray - moon);
    float sunlight = 1.0 - smoothstep(vesperSunRadius - edge, vesperSunRadius + edge, ds);
    float moonMask = 1.0 - smoothstep(displayRadius - edge, displayRadius + edge, dm);
    float limb = sqrt(max(0.0, 1.0 - (ds * ds) / (vesperSunRadius * vesperSunRadius)));
    vec3 solarColor=mix(vec3(1.82,1.18,.68),vec3(1.72,1.70,1.64),smoothstep(.025,.32,sun.y));
    solarColor*=mix(vec3(.82,.80,.76),vec3(1.),limb);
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
        vec3 rock = reflected * phase * vesperLunarAlbedo(uv);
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
    sky += vec3(0.42, 0.32, 0.19) * clearDay * exp2(-8.5 * ds);
    sky += vec3(0.45, 0.52, 0.63) * smoothstep(0.94, 1.0, cover)
         * exp2(-100.0 * ds) * smoothstep(displayRadius, displayRadius + pixel, dm);
    // A compact aureole and broader scattering around the physical solar disc.
    float r=ds/vesperSunRadius;
    vec3 glow=mix(vec3(1.,.57,.28),vec3(1.,.96,.89),smoothstep(.04,.38,sun.y));
    sky+=glow*clearDay*(.48*exp2(-.78*r)+.15*exp2(-.13*r));
    float rain = clamp(rainStrength, 0.0, 1.0);
    float starlight = (1.0 - smoothstep(0.0, 0.44, clearDay)) * visible * (1.0 - rain);
    if (starlight > .001) {
        float moonlight = max(0.,moon.y)*(.5-.5*dot(sun,moon));
        sky += starlight*(1.-.48*moonlight)*vesperStars(worldToStars*ray,pixel,ray.y,ticks);
    }
    if (dayIndex >= 0 && visible > 0. && sun.y < .09 && rain < 1.)
        sky += visible*(1.-rain)*vesperEvents(ray,sun,pixel,dayIndex,ticks,1.-smoothstep(-.16,.0,sun.y));

    // Expensive surface shading is restricted to pixels touching either disc.
    if (min(ds, dm) <= displayRadius + 2.0 * pixel && visible > 0.0) {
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
        sky = mix(sky, sum / float(VESPER_SKY_SAMPLES), visible);
    }
    vec3 overcast = mix(vec3(0.084, 0.102, 0.130), vec3(0.49, 0.54, 0.59), clearDay);
    return clamp(mix(sky, overcast, rain * 0.94), 0.0, 2.0);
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

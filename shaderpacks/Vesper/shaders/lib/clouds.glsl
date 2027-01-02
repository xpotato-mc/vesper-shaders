uniform int heightLimit;
uniform int logicalHeightLimit;
float vesperBase() {
    return heightLimit==2048 && logicalHeightLimit==2048 ? 800.0 : 192.0;
}
float vesperRainAt(float y) {
    return 1.0-smoothstep(vesperBase(),vesperBase()+46.0,y);
}
#if VESPER_CLOUD_STEPS > 0
// Periodic lattice. The two wind components travel exactly one
// tile per hour. Repeating the field every 3600 s avoids a
// jump when the frame timer wraps, even in a paused world.
uniform sampler2D vesperLattice;
float vesperCloudNoise(vec2 p) {
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    // One texel stores all four periodic corners in the original mix order.
    vec4 n = texelFetch(vesperLattice, ivec2(floor(p)) & ivec2(63), 0);
    return mix(mix(n.x, n.y, f.x), mix(n.z, n.w, f.x), f.y);
}

// Shared by the sky, reflections, terrain and light shafts. The duplicate
// border closes the periodic lattice for Iris' clamp-to-edge sampler.
#ifdef VESPER_CLOUD_CACHE
#if defined(IRIS_FEATURE_CUSTOM_IMAGES) && defined(IRIS_FEATURE_COMPUTE_SHADERS)
#define VESPER_USE_BODY_LUT
#endif
#endif
#ifdef VESPER_USE_BODY_LUT
uniform sampler2D vesperBodyLut;
float vesperCloudBody(vec2 p) {
    vec2 cell = fract(p / 64.0) * 4096.0;
    return textureLod(vesperBodyLut, (cell + .5) / 4097.0, 0.).r;
}
#else
float vesperCloudBody(vec2 p) {
    return 0.57 * vesperCloudNoise(p) +
           0.26 * vesperCloudNoise(vec2(2*p.x-p.y, p.x+2*p.y) + 11.3) +
           0.17 * vesperCloudNoise(5.0*p + 7.7);
}

#endif
#endif
#ifndef VESPER_CLOUD_PROJECTION
#if VESPER_CLOUD_STEPS > 0
// Eight world-space bearings, E SE S SW W NW N NE. Absent bridge = all zero.
uniform vec4 vesperHorizon0;
uniform vec4 vesperHorizon1;
uniform vec4 vesperHorizon2;
uniform vec4 vesperHorizon3;
vec2 vesperFront(vec3 ray) {
    if(all(equal(vesperHorizon0,vec4(0.))) && all(equal(vesperHorizon1,vec4(0.))) &&
       all(equal(vesperHorizon2,vec4(0.))) && all(equal(vesperHorizon3,vec4(0.))))return vec2(0.);
    vec2 d = ray.xz * inversesqrt(max(dot(ray.xz,ray.xz),.0001));
    vec4 axes = vec4(d.x, (d.x+d.y)*.70710678, d.y, (d.y-d.x)*.70710678);
    vec4 a=max(axes,vec4(0.)), b=max(-axes,vec4(0.));
    a*=a; b*=b; a*=a; b*=b; a*=a; b*=b;
    float weight = (1.-smoothstep(.32,.85,ray.y))/max(.001,dot(a+b,vec4(1.)));
    return vec2(dot(a,vesperHorizon0)+dot(b,vesperHorizon1),
                dot(a,vesperHorizon2)+dot(b,vesperHorizon3))*weight;
}

// A backlit edge is bright at intermediate optical depth. Suppress
// both clear pixels and dense cores, including during a solar eclipse.
vec3 sunlitCloud(vec3 sky,vec3 light,float transmission,float alignment,
                 float elevation,float rain,float eclipse){
    float facing=clamp(alignment,0.,1.);
    float day=smoothstep(.025,.19,elevation)*(1.-eclipse)*(1.-smoothstep(.0,.55,rain));
    float thin=4.*transmission*(1.-transmission);
    float rim=thin*thin*day*(.29*pow(facing,28.)+.41*pow(facing,270.));
    vec3 tint=mix(vec3(1.,.53,.22),vec3(1.,.96,.89),smoothstep(.055,.48,elevation));
    // Direct light through a thin veil and a softer forward scattering lobe.
    float veil=day*thin*pow(facing,650.)*.14;
    return light+sky*transmission+tint*rim+veil*min(sky,vec3(1.));
}

// Integrate a bounded cloud slab front to back. A second, coarser sample
// toward the sun estimates how much light reaches each billow.
vec3 vesperClouds(vec3 sky, vec3 ray, vec3 sun, float eclipse,
                  vec3 camera, float time, float rain) {
    if(ray.y<=.035)return sky;
    float bottom = vesperBase();
    const float depth = 46.0;
    float low = max(0.0, (camera.y - bottom) / depth);
    if (low >= 1.0) return sky;
    vec2 front=vesperFront(ray)*(1.-smoothstep(.0,.7,rain));
    if(ray.y<=.055 && front.y<=.001)return sky;
    float day = smoothstep(-0.14, 0.16, sun.y) * sqrt(max(0.0, 1.0-eclipse));
    float dusk = exp2(-30.0*sun.y*sun.y) * (1.0-eclipse);
    float glow = pow(max(dot(ray, sun), 0.0), 14.0);
    vec3 shade = mix(vec3(0.058,0.076,0.120), vec3(0.56,0.67,0.81), day);
    vec3 direct = mix(vec3(0.022,0.030,0.042), vec3(0.54,0.47,0.34), day);
    direct = mix(direct, vec3(0.88,0.36,0.12), dusk);
    // Diffuse skylight loses its blue cast under a precipitation deck.
    float deck = smoothstep(0.0, 0.55, rain);
    shade = mix(shade, mix(vec3(.067,.077,.094), vec3(.64,.66,.68), day), deck);
    direct = mix(direct, mix(vec3(.022,.026,.032), vec3(.36,.37,.38), day), deck);
    shade *= 1.0 - 0.34 * rain;
    direct *= (1.0 + 0.55 * glow) * (1.0 - 0.67 * rain);
    shade *= 1.-.22*front.y;
    direct *= 1.-.52*front.y;
    vec2 drift = vec2(64.0, -64.0) * (time / 3600.0);
    vec2 origin = mod(camera.xz,8192.0) / 128.0 - drift;
    vec2 slope = ray.xz / (128.0 * ray.y);
    float stepSize = (1.0-low) / float(VESPER_CLOUD_STEPS);
    float optical = stepSize * 6.0 / max(0.28, ray.y);
    vec3 light = vec3(0.0);
    float transmission = 1.0;
    for (int i=0; i<VESPER_CLOUD_STEPS; ++i) {
        float h = low + (float(i)+0.5)*stepSize;
        // Collapse far slices toward their mean to suppress horizon banding.
        float sampleHeight = mix(0.5*(1.0+low), h, smoothstep(0.10, 0.63, ray.y));
        vec2 p = origin + (bottom + sampleHeight*depth - camera.y)*slope;
        float profile = 0.24 * (h-0.34)*(h-0.34) + 0.12 * smoothstep(0.68,1.0,h);
        float body = vesperCloudBody(p);
        float edge = body - profile + 0.24*rain + .13*front.x + .07*front.y - 0.49;
        if (edge < -0.10) continue;
        edge += 0.125 * (vesperCloudNoise(11.0*p + h*2.0)-0.5);
#if VESPER_CLOUD_STEPS >= 5
        edge += 0.060 * (vesperCloudNoise(29.0*p - h*4.0)-0.5);
#endif
        if(edge<=-.015)continue;
        float density = smoothstep(-0.015, 0.19, edge);
        float alpha = 1.0 - exp2(-optical*density);
        float occlusion = vesperCloudBody(p + 0.23*sun.xz);
        float irradiance = clamp(0.45 + 0.73*h + 2.7*(body-occlusion) - 0.44*density, 0.0, 1.0);
        light += transmission * alpha * (shade + direct * irradiance);
        transmission *= 1.0-alpha;
        if (transmission<0.015) break;
    }
    float haze = smoothstep(0.055,0.30,ray.y);
    float alignment=dot(ray,sun);
    // Make clouds attenuate the low sun before the horizon haze takes over.
    haze=max(haze,smoothstep(.055,.135,ray.y)*smoothstep(.95,.999,alignment));
    vec3 result=mix(sky,sunlitCloud(sky,light,transmission,alignment,sun.y,rain,eclipse),haze);
    if(front.y>.035 && ray.y<.4 && camera.y<bottom) {
        // Integrate a few broad, overlapping rain cells below the cloud base.
        // Sample the same drifting field as the clouds at different depths.
        vec2 bearing=normalize(ray.xz);
        float height=bottom-camera.y;
        float reach=clamp(height/128.,.65,2.);
        float density=0.;
        float slopeY=ray.y/length(ray.xz);
        for(int i=0;i<4;++i) {
            float range=2.55+float(i)*.92;
            float fall=1.-slopeY*range;
            vec2 cell=origin+bearing*(range*reach)+vec2(.23,-.18)*fall;
            float body=vesperCloudNoise(cell);
            float column=smoothstep(-.20,.16,fall);
            density+=column*smoothstep(.415,.82,body);
        }
        float strength=smoothstep(.035,.84,front.y)*(1.-smoothstep(bottom-48.,bottom,camera.y));
        float depthFade=smoothstep(.035,.135,ray.y)*(1.-smoothstep(.30,.4,ray.y));
        float opacity=(1.-exp2(-.93*density))*strength*depthFade;
        vec3 mist=mix(vec3(.036,.046,.068),vec3(.27,.34,.44),day);
        result=mix(result,mix(mist,sky,.14),opacity);
    }
    return result;
}
#endif
#endif

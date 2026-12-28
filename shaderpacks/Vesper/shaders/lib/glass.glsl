#ifndef VESPER_GLASS_GLSL
#define VESPER_GLASS_GLSL
// RGB transmission in Vesper display space, in block.properties order.
const vec3 glassRGB[16]=vec3[16](
 vec3(.95),vec3(1,.50,.16),vec3(.91,.29,.86),vec3(.35,.76,1),
 vec3(1,.93,.18),vec3(.60,.99,.17),vec3(1,.54,.71),vec3(.40,.43,.46),
 vec3(.72),vec3(.16,.73,.79),vec3(.61,.24,.95),vec3(.22,.36,1),
 vec3(.62,.37,.21),vec3(.26,.72,.15),vec3(.98,.17,.12),vec3(.15));
bool stained(int id){return id>=10100 && id<10116;}

#endif

// GLSL 330: the isolated low bit is an exact power of two, even at bit 31.
int popLampBit(inout uint bits){
    uint low=bits & (0u-bits);
    bits &= bits-1u;
    return int(floatBitsToUint(float(low))>>23)-127;
}
// Stop at the light cell. Starting just outside the receiver avoids self-shadowing.
vec3 transmission(vec3 start,ivec3 target,float distanceToLamp){
    vec3 ray=vec3(target)+.5-start;
    ivec3 cell=ivec3(floor(start)), stepDir=ivec3(sign(ray));
    vec3 delta=1./max(abs(ray),vec3(1e-7));
    vec3 next=(.5+sign(ray)*(.5-fract(start)))*delta;
    vec3 pass=vec3(1.);
    float entry=0.;
    // The working volume leaves at least 8 blocks for the lamp search.
    // Steps are monotone toward an in-grid light, so every cell is in bounds.
    // At most floor(sqrt(3)*7.9 + 1.5) = 15 grid crossings.
    for(int i=0;i<16;i++){
        if(all(equal(cell,target)))return pass;

        uint id=(imageLoad(vesperGrid,blockTexel(cell)).r>>blockShift(cell))&31u;
        if(id==1u)return vec3(0.);
        float nearest=min(next.x,min(next.y,next.z));
        // Soften partial intersections at the edges of coloured panes.
        if(id>=2u && id<=17u){
            float chord=max(0.,nearest-entry)*distanceToLamp;
            pass*=mix(vec3(1.),glassRGB[int(id)-2],smoothstep(0.,.62,chord));
        }
        entry=nearest;
        bvec3 axes=lessThanEqual(next,vec3(nearest));
        cell+=ivec3(axes)*stepDir;
        next+=vec3(axes)*delta;
    }
    return vec3(1.);
}
vec3 lampFilter(vec3 p,vec3 n,bool solidWall,bool ground,out vec3 fire,out vec3 cold){
    cold=vec3(0.);
    fire=vec3(0.);
    vec3 start=gridPos(p)+n*.035;
    // Keep both ends of the 7.9-block trace inside the snapped grid.
    float horizontal=length(p.xz);
    if(horizontal>=84. || abs(p.y)>=35.)return vec3(1.);
    float coverage=(1.-smoothstep(68.,84.,horizontal))*(1.-smoothstep(27.,35.,abs(p.y)));
    const float radius=7.9;
    vec3 size=vec3(cellSize);
    // 7.9 < 8, so a contributing lamp can be at most one column away.
    // Include two vertical cells on either side of this four-block cell.
    ivec3 home=ivec3(floor(start/size));
    uint nearby=imageLoad(vesperGrid,vicinity(home.xz)).r;
    if((nearby & (31u<<max(0,home.y-2)))==0u)return vec3(1.);
    // Project the front hemisphere onto each axis. On the rear side
    // the furthest possible lamp lies on the equator perpendicular to n.
    // Use the other two components to avoid cancellation near axial faces.
    // Walls also count blocked lamps, so they require the full sphere.
    vec3 lower=vec3(radius), upper=vec3(radius);
    if(!solidWall && !ground){
        vec3 sq=n*n;
        vec3 back=min(vec3(radius),radius*sqrt((sq.yzx+sq.zxy)/max(dot(n,n),1.e-12))+.001);
        lower=mix(lower,back,greaterThan(n,vec3(0.)));
        upper=mix(upper,back,lessThan(n,vec3(0.)));
    }
    ivec3 lo=max(ivec3(0),ivec3(floor((start-lower+.5)/size)));
    ivec3 hi=min(gridExtent/cellSize-1,ivec3(floor((start+upper-.5)/size)));
    float total=0., strongest=0., peak=0., clearPeak=0.;
    vec3 sum=vec3(0.);
    uint range=((1u<<(hi.y+1))-1u)&~((1u<<lo.y)-1u);
    for(int z=lo.z;z<=hi.z;z++)for(int x=lo.x;x<=hi.x;x++){
      uint mask=imageLoad(vesperGrid,columnMask(ivec2(x,z))).r&range;
      if(mask==0u)continue;
      for(int y=lo.y;y<=hi.y;y++){
        if((mask&(1u<<y))==0u)continue;
        ivec3 index=ivec3(x,y,z);
        vec3 local=start-vec3(index)*size;
        vec3 gap=local-clamp(local,vec3(.5),size-.5);
        if(dot(gap,gap)>=radius*radius)continue;
        ivec3 cell=lampBase+index;
        uint warm=imageLoad(vesperGrid,cell).r;
        uint blue=imageLoad(vesperGrid,cell+soulOffset).r;
        uint slices=warm|blue;
        uint flame=imageLoad(vesperGrid,cell+ivec3(48,0,0)).r;
        uint lamps=0u;
        int slice=0;
        while((flame|slices|lamps)!=0u){
            bool isFire=flame!=0u;
            bool isCold;
            ivec3 lamp;
            if(isFire){
                lamp=unpackLamp(flame);
                isCold=(flame&soulFlag)!=0u;
                flame=0u;
            }else{
                if(lamps==0u){
                    slice=popLampBit(slices);
                    lamps=imageLoad(vesperGrid,lampSlice(index,slice)).r;
                    if(lamps==0u)continue;
                }
                int bit=popLampBit(lamps);
                lamp=index*cellSize+ivec3(bit&7,bit>>3,slice);
                isCold=(blue&(1u<<slice))!=0u;
                if(isCold && (warm&(1u<<slice))!=0u)
                    isCold=((imageLoad(vesperGrid,blockTexel(lamp)).r>>blockShift(lamp))&coldVoxel)!=0u;
            }
            vec3 d=vec3(lamp)+.5-start;
            float dist=length(d);
            // A buried fire cannot illuminate the top of its surrounding rim.
            // Keep ordinary lamp weighting on upward-facing terrain.
            bool rejectBack = solidWall || (ground && isFire);
            float facing=dot(n,d);
            float weight=(1.-smoothstep(3.8,radius,dist))*(rejectBack ? 1. : smoothstep(0.,.35,facing));
            if(weight<=0.)continue;
            strongest=max(strongest,weight);
            weight/=1.+dist*dist;
            total+=weight;
            if(n.y>.99)peak=max(peak,weight);
            if(facing>0.){
                vec3 pass=transmission(start,lamp,dist);
                if(n.y>.99 && all(equal(pass,vec3(1.))))clearPeak=max(clearPeak,weight);
                // Preserve the glass tint curve only for transmitted light.
                // An opaque hit must contribute exactly zero.
                if(any(greaterThan(pass,vec3(0.)))){
                    vec3 contribution=weight*mix(vec3(1.),pass,.94);
                    sum+=contribution;
                    if(isCold)cold+=contribution;
                }
                if(isFire){
                    vec3 hue=isCold ? vec3(.16,.76,1.) : vec3(1.,.55,.18);
                    float wrap=.52+.48*clamp(facing/max(.01,dist),0.,1.);
                    fire=max(fire,pass*hue*(wrap*(1.-smoothstep(2.,7.,dist))/(1.+.11*dist*dist)));
                }
            }
        }
    }
    }
    // Ground block light already follows the strongest source. A distant
    // occluded torch must not cut a hard stripe into a nearer clear one.
    // Scale RGB and the soul fraction together; never lift a fully blocked ray.
    if(clearPeak>0.){
        float gain=max(1.,(clearPeak/peak)*total/max(sum.r,max(sum.g,sum.b)));
        sum*=gain;
        cold*=gain;
    }
    cold*=strongest*coverage/max(total,1e-7);
    fire*=coverage;
    return mix(vec3(1.),sum/max(total,1e-7),strongest*coverage);
}

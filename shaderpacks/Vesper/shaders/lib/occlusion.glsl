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

        uint id=(imageLoad(vesperGrid,blockTexel(cell)).r>>blockShift(cell))&255u;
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
    float total=0., strongest=0.;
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
        uint first=imageLoad(vesperGrid,cell).r;

        uint last=imageLoad(vesperGrid,cell+ivec3(24,0,0)).r^lampMask;
        uint flame=imageLoad(vesperGrid,cell+ivec3(48,0,0)).r;
        // The two atomic extrema coincide when the cell has just one lamp.
        uint blue=imageLoad(vesperGrid,cell+soulOffset).r;
        uint blueLast=blue==0u?0u:(imageLoad(vesperGrid,cell+soulOffset+ivec3(24,0,0)).r^lampMask);
        int count=blue!=0u?(blue==blueLast?4:5):(flame!=0u?3:(last==first?1:2));
        for(int slot=0;slot<count;slot++){
            uint code=slot==0 ? first : (slot==1 ? last : (slot==2 ? flame : (slot==3 ? blue : blueLast)));
            if((code&lampFlag)==0u)continue;
            if(slot==1 && (code==first || (code>>23)!=1u))continue;
            ivec3 lamp=unpackLamp(code);
            vec3 d=vec3(lamp)+.5-start;
            float dist=length(d);
            // A buried fire cannot illuminate the top of its surrounding rim.
            // Keep ordinary lamp weighting on upward-facing terrain.
            bool rejectBack = solidWall || (ground && slot==2);
            float facing=dot(n,d);
            float weight=(1.-smoothstep(3.8,radius,dist))*(rejectBack ? 1. : smoothstep(0.,.35,facing));
            if(weight<=0.)continue;
            strongest=max(strongest,weight);
            weight/=1.+dist*dist;
            total+=weight;
            if(facing>0.){
                vec3 pass=transmission(start,lamp,dist);
                // Preserve the glass tint curve only for transmitted light.
                // An opaque hit must contribute exactly zero.
                if(any(greaterThan(pass,vec3(0.)))){
                    vec3 contribution=weight*mix(vec3(1.),pass,.94);
                    sum+=contribution;
                    if(slot>=3 || (slot==2 && (code&soulFlag)!=0u))cold+=contribution;
                }
                if(slot==2){
                    vec3 hue=(code&soulFlag)!=0u ? vec3(.16,.76,1.) : vec3(1.,.55,.18);
                    float wrap=.52+.48*clamp(facing/max(.01,dist),0.,1.);
                    fire=max(fire,pass*hue*(wrap*(1.-smoothstep(2.,7.,dist))/(1.+.11*dist*dist)));
                }
            }
        }
    }
    }
    cold*=strongest*coverage/max(total,1e-7);
    fire*=coverage;
    return mix(vec3(1.),sum/max(total,1e-7),strongest*coverage);
}

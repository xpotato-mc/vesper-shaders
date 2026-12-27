// Stop at the light cell. Starting just outside the receiver avoids self-shadowing.
bool pathOpen(vec3 start,ivec3 target){
    vec3 ray=vec3(target)+.5-start;
    ivec3 cell=ivec3(floor(start)), stepDir=ivec3(sign(ray));
    vec3 delta=1./max(abs(ray),vec3(1e-7));
    vec3 next=(.5+sign(ray)*(.5-fract(start)))*delta;
    for(int i=0;i<24;i++){
        if(all(equal(cell,target)))return true;
        if(!insideGrid(cell) || imageLoad(vesperGrid,cell).r!=0u)return false;
        float nearest=min(next.x,min(next.y,next.z));
        bvec3 axes=lessThanEqual(next,vec3(nearest));
        cell+=ivec3(axes)*stepDir;
        next+=vec3(axes)*delta;
    }
    return false;
}
float lampVisibility(vec3 p,vec3 n){
    vec3 start=gridPos(p)+n*.035;
    // Fade in continuous camera space. The atlas scrolls in eight-block steps.
    float edge=length(p);
    if(edge>=35.)return 1.;
    ivec3 base=ivec3(floor(start/vec3(cellSize)-vec3(.5,1.5,.5)));
    float available=0.,visible=0.;
    for(int i=0;i<16;i++){
        ivec3 cell=base+ivec3(i&1,(i>>1)&3,i>>3);
        uint packedLamp=imageLoad(vesperGrid,lampBase+cell).r;
        if((packedLamp>>21)!=1u)continue;
        ivec3 lamp=ivec3(packedLamp&127u,(packedLamp>>7)&127u,(packedLamp>>14)&127u);
        vec3 d=vec3(lamp)+.5-start;
        float dist=length(d);
        float energy=1.-smoothstep(3.8,7.9,dist);
        if(energy<=0.)continue;
        available=max(available,energy);
        if(energy>visible && dot(n,d)>0. && pathOpen(start,lamp))visible=energy;
    }
    // Leave a weak bounce term and preserve unknown sources outside coverage.
    return 1.-.94*(available-visible)*(1.-smoothstep(27.,35.,edge));
}

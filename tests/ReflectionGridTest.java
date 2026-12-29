// Optional desktop OpenGL 4.3 regression test. Run from the repository root
// with LWJGL 3 (core, GLFW, OpenGL and natives) on the class path.
import java.nio.file.*;
import java.util.*;
import org.lwjgl.opengl.GL;
import static org.lwjgl.opengl.GL43.*;
import static org.lwjgl.glfw.GLFW.*;
class ReflectionGridTest {
 static String src(String name) throws Exception{return Files.readString(Path.of("shaderpacks/Vesper/shaders/"+name));}
 static int link(String fs){
    int prog=glCreateProgram();
    for(int type:new int[]{GL_VERTEX_SHADER,GL_FRAGMENT_SHADER}){
        int sh=glCreateShader(type);
        glShaderSource(sh,type==GL_VERTEX_SHADER?"#version 430 compatibility\nvoid main(){gl_Position=gl_Vertex;}":fs);
        glCompileShader(sh);if(glGetShaderi(sh,GL_COMPILE_STATUS)==0)throw new AssertionError(glGetShaderInfoLog(sh));glAttachShader(prog,sh);
    }
    glLinkProgram(prog);if(glGetProgrami(prog,GL_LINK_STATUS)==0)throw new AssertionError(glGetProgramInfoLog(prog));
    glUseProgram(prog);return prog;
 }
 static void draw(String name,float r,float g,float b){
    glRectf(-1,-1,1,1);float[] out=new float[4];glReadPixels(8,8,1,1,GL_RGBA,GL_FLOAT,out);
    System.out.println(name+" "+Arrays.toString(out));
    if(glGetError()!=0||!(Math.abs(out[0]-r)<.015&&Math.abs(out[1]-g)<.015&&Math.abs(out[2]-b)<.015))throw new AssertionError();
 }
 static void sample(int index,int size,float... data){
    glActiveTexture(GL_TEXTURE0+index);glBindTexture(GL_TEXTURE_2D,glGenTextures());
    glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MIN_FILTER,GL_NEAREST);
    glTexImage2D(GL_TEXTURE_2D,0,GL_RGBA16F,size,size,0,GL_RGBA,GL_FLOAT,Arrays.copyOf(data,4*size*size));
 }
 static void voxel(int x,int y,int z,int value){
    glTexSubImage3D(GL_TEXTURE_3D,0,x,y,z,1,1,1,GL_RED_INTEGER,GL_UNSIGNED_INT,new int[]{value});
    if(y>=96 && x<72 && value!=0)glTexSubImage3D(GL_TEXTURE_3D,0,72+x%24,96,z,1,1,1,GL_RED_INTEGER,GL_UNSIGNED_INT,new int[]{1<<(y-96)});
 }
 static void block(int x,int y,int z,int value){
    voxel(x>>1,y,z>>1,value<<((x&1)*8+(z&1)*16));
 }
 static int lamp(int x,int y,int z){return 0x800000|x|(y<<8)|(z<<15);}
 public static void main(String[] args)throws Exception{
    if(!glfwInit())throw new Error();glfwWindowHint(GLFW_VISIBLE,GLFW_FALSE);
    long w=glfwCreateWindow(960,540,"Vesper",0,0);glfwMakeContextCurrent(w);GL.createCapabilities();
    String water=src("world0/gbuffers_water.fsh");
    int pr=link("""
    #version 430 compatibility
    #define VESPER_WATER_SSR
    uniform sampler2D colortex4, depthtex1;
    const mat4 gbufferProjection=mat4(1),gbufferProjectionInverse=mat4(1);
    """+water.substring(water.indexOf("vec3 waterScene"),water.indexOf("void main()"))+"""
    layout(location=0)out vec4 result;
    void main(){result=vec4(waterTrace(vec3(0,0,.5),vec3(0,0,-1),vec3(.1,.2,.3)),1);}
    """);
    glUniform1i(glGetUniformLocation(pr,"depthtex1"),0);
    glUniform1i(glGetUniformLocation(pr,"colortex4"),1);
    sample(0,1,.5f,0,0,1);sample(1,1,1,0,1,1);draw("atlas rejected",.1f,.2f,.3f);
    sample(1,1,.24f,.76f,.38f,-1);draw("valid scene",.24f,.76f,.38f);
    sample(1,2,1,0,1,-1);draw("size mismatch",.1f,.2f,.3f);
    sample(1,1,0,0,0,0);draw("cleared buffer",.1f,.2f,.3f);
    int tex=glGenTextures();glBindTexture(GL_TEXTURE_3D,tex);
    glTexStorage3D(GL_TEXTURE_3D,1,GL_R32UI,96,120,96);
    glTexSubImage3D(GL_TEXTURE_3D,0,0,0,0,96,120,96,GL_RED_INTEGER,GL_UNSIGNED_INT,new int[96*120*96]);
    glBindImageTexture(0,tex,0,true,0,GL_READ_WRITE,GL_R32UI);
    glViewport(0,0,16,16);
    String shadow=src("world0/shadow.vsh");
    String common="#version 430 compatibility\nuniform vec3 cameraPosition;\n"+src("lib/grid.glsl").replace("#include \"/lib/glass.glsl\"",src("lib/glass.glsl"));
    int writer=link(common+"\nconst vec4 at_midBlock=vec4(0);\n"+
        shadow.substring(shadow.indexOf("void recordBlock"),shadow.indexOf("#endif",shadow.indexOf("void recordBlock")))+"""
        layout(location=0)out vec4 result;
        void main(){
            int k=int(gl_FragCoord.x)%4;
            vec3 p=vec3(70.5,.5,70.5)+vec3(k%2,0,k/2);
            recordBlock(p,k==0 ? 10009 : 10100+k);
            recordBlock(vec3(75.5,.5,75.5),10005);
            result=vec4(1.);
        }
        """);
    draw("packed writes",1,1,1);
    glMemoryBarrier(GL_SHADER_IMAGE_ACCESS_BARRIER_BIT);
    int packed=link(common+"""
        layout(location=0)out vec4 result;
        void main(){
            uint word=imageLoad(vesperGrid,ivec3(83,48,83)).r;
            uint code=imageLoad(vesperGrid,lampBase+ivec3(21,12,21)).r;
            result=vec4(word==0x05040301u,all(equal(unpackLamp(code),ivec3(171,48,171))),
                imageLoad(vesperGrid,columnMask(ivec2(21))).r==(1u<<12),1.);
        }
        """);
    draw("independent wall and glass bytes, far lamp and mask",1,1,1);
    int grid=link("#version 430 compatibility\nuniform vec3 cameraPosition;\n"+src("lib/grid.glsl").replace("#include \"/lib/glass.glsl\"",src("lib/glass.glsl"))+src("lib/occlusion.glsl")+"""
    layout(location=0)out vec4 result;
    uniform bool wall,showFire,ground;
    uniform float shift;
    void main(){
     vec3 p=vec3(.5,.5,.5+shift)-cameraPosition;
     vec3 fire,cold;
     if(ground)p.y=0.;
     vec3 f=lampFilter(p,ground?vec3(0,1,0):vec3(0,0,1),wall,ground,fire,cold);
     result=vec4(showFire?fire:f,1);
    }
    """);
    draw("empty",1,1,1);
    glUniform1i(glGetUniformLocation(grid,"showFire"),1);
    draw("unlit fire",0,0,0);
    voxel(60,108,12,lamp(96,48,98));
    draw("lit campfire",.702f,.386f,.126f);
    block(96,48,97,1);draw("campfire behind wall",0,0,0);
    block(96,48,97,0);
    voxel(60,108,12,0x1000000|lamp(96,48,98));
    draw("soul campfire",.112f,.534f,.702f);
    voxel(60,108,12,0);
    glUniform1i(glGetUniformLocation(grid,"showFire"),0);
    int ground=glGetUniformLocation(grid,"ground"), glow=glGetUniformLocation(grid,"showFire");
    glUniform1i(ground,1);
    voxel(60,108,12,lamp(96,49,98));
    draw("exposed grass top",1,1,1);
    glUniform1i(glow,1);
    // The ray from the lower lawn crosses the first dirt riser.
    block(96,48,97,1);
    draw("dirt step blocks direct fire",0,0,0);
    glUniform1i(glow,0);
    draw("dirt step blocks lightmap",0,0,0);
    block(96,48,97,0);
    voxel(60,108,12,0);
    voxel(60,107,12,lamp(96,47,98));
    draw("campfire below grass rim",0,0,0);
    voxel(60,107,12,0);
    glUniform1i(ground,0);
    voxel(12,108,12,lamp(96,48,99));
    draw("front",1,1,1);
    block(96,48,97,1);draw("wall",0,0,0);
    block(96,48,97,16);draw("red glass",.9812f,.2198f,.1728f);
    block(96,48,98,13);draw("red then blue",.263f,.118f,.173f);
    block(96,48,97,0);block(96,48,98,0);draw("window",1,1,1);
    voxel(12,108,12,lamp(96,48,95));draw("behind face",1,1,1);
    glUniform1i(glGetUniformLocation(grid,"wall"),1);
    draw("exterior wall",0,0,0);
    glUniform1i(glGetUniformLocation(grid,"wall"),0);
    voxel(12,108,12,lamp(96,50,96));draw("grazing",1,1,1);
    voxel(12,108,12,lamp(96,48,99));
    block(96,48,97,1);
    voxel(36,108,12,(lamp(96,48,97))^0x7fffff);
    draw("second lamp before wall",.83f,.83f,.83f);
    voxel(36,108,12,0);
    voxel(12,108,12,0);
    block(96,48,97,0);
    voxel(12,108,13,lamp(96,48,104));
    block(96,48,103,16);
    int shift=glGetUniformLocation(grid,"shift");
    for(float z:new float[]{3.49f,3.51f,4.0f,2f,1f,0f}){
        glUniform1f(shift,z);
        double t=Math.clamp((8-z-.035-3.8)/4.1,0.,1.);
        float a=(float)(.94*(1-t*t*(3-2*t)));
        draw("tint across old cutoff "+z,1-.02f*a,1-.83f*a,1-.88f*a);
    }
    glUniform1f(shift,0);
    voxel(12,108,13,0);
    block(96,48,103,0);
    int camera=glGetUniformLocation(grid,"cameraPosition");
    for(int i=-11;i<=11;i++){
        int z=96-8*i;
        voxel(12,108,z/8,lamp(96,48,z+3));
        for(float delta:new float[]{-3.999f,3.999f}){
            float eye=8*i+delta;
            glUniform3f(camera,0,0,eye);
            double t=Math.clamp((Math.hypot(.5,eye-.5)-68)/16,0,1);
            float f=(float)(t*t*(3-2*t));
            block(96,48,z+1,1);
            draw("wall "+eye,f,f,f);
            block(96,48,z+1,0);
            draw("window "+eye,1,1,1);
        }
        voxel(12,108,z/8,0);
    }
    int beam=link("""
    #version 430 compatibility
    uniform sampler2D shadowtex0,shadowtex1,shadowcolor0;
    """+src("lib/beam.glsl").replace("#include \"/lib/clouds.glsl\"","")+"""
    layout(location=0)out vec4 result;
    void main(){result=vec4(sunlightAt(vec3(.5),.0001),1);}
    """);
    glUniform1i(glGetUniformLocation(beam,"shadowtex0"),0);
    glUniform1i(glGetUniformLocation(beam,"shadowtex1"),1);
    glUniform1i(glGetUniformLocation(beam,"shadowcolor0"),2);
    sample(0,1,.3f,0,0,1);sample(1,1,.8f,0,0,1);sample(2,1,.98f,.17f,.12f,1);
    draw("sun glass",.98f,.17f,.12f);
    sample(1,1,.4f,0,0,1);draw("solid behind glass",0,0,0);
    sample(1,1,.8f,0,0,1);sample(2,1,0,1,0,1);draw("water",1,1,1);
    sample(0,1,.7f,0,0,1);sample(2,1,.98f,.17f,.12f,1);draw("glass behind surface",1,1,1);
    int solar=link("""
    #version 430 compatibility
    uniform sampler2D shadowtex0,shadowtex1,shadowcolor0;
    """+src("lib/beam.glsl").replace("#include \"/lib/clouds.glsl\"","")+"""
    layout(location=0)out vec4 result;
    void main(){
        vec3 q=vec3(.3125,.3125,.5);
        result=vec4(solarFlux(q,1.,0.).r,solarFlux(q+vec3(.375,0,0),1.,0.).r,solarFlux(q+vec3(1,0,0),1.,0.).r,1.);
    }
    """);
    glUniform1i(glGetUniformLocation(solar,"shadowtex0"),0);
    glUniform1i(glGetUniformLocation(solar,"shadowtex1"),1);
    glUniform1i(glGetUniformLocation(solar,"shadowcolor0"),2);
    float[] depth=new float[256],sky=new float[256];
    for(int i=0;i<256;i+=4){depth[i]=1;sky[i+3]=.95f;}
    sample(0,8,depth);sample(1,8,depth);sample(2,8,sky);
    draw("cleared depth even under bright sky",0,0,0);
    Arrays.fill(depth,.25f);
    sample(0,8,depth);sample(1,8,depth);
    draw("closed rock",0,0,0);
    depth[72]=.8f;
    sample(0,8,depth);sample(1,8,depth);
    draw("isolated depth crack",0,0,0);
    for(int y=1;y<=3;y++)for(int x=1;x<=3;x++)depth[4*(8*y+x)]=.8f;
    sample(0,8,depth);sample(1,8,depth);
    draw("solar gap / blocked oblique path / out of map",1,0,0);
    sky[75]=.03125f;sample(2,8,sky);
    draw("dark rock with missing front geometry",0,0,0);
    sky[75]=.95f;sample(2,8,sky);
    for(int y=1;y<=3;y++)for(int x=1;x<=6;x++)depth[4*(8*y+x)]=x<=3?.25f:.8f;
    sample(0,8,depth);sample(1,8,depth);
    draw("shifted solar projection",0,1,0);
    depth[84]=.31f;sky[84]=.22f;sample(0,8,depth);sample(2,8,sky);
    draw("shaft through stained glass",0,.22f,0);
    int clouds=link("""
    #version 430 compatibility
    #define VESPER_CLOUD_STEPS 12
    """+src("lib/clouds.glsl")+"""
    layout(location=0)out vec4 result;
    void main(){
        float dim=1.,bright=0.;
        vec3 ray=normalize(vec3(.2,1.,.1));
        for(int i=0;i<64;i++){
            vec3 pos=vec3(float(i)*128.,64.,0.);
            vec3 a=vesperClouds(vec3(1),ray,-ray,0.,pos,0.,0.);
            vec3 b=vesperClouds(vec3(0),ray,-ray,0.,pos,0.,0.);
            dim=min(dim,a.x-b.x);
            bright=max(bright,a.x-b.x);
        }
        result=vec4(float(dim<.05),float(bright>.98),0,1);
    }
    """);
    byte[] lattice=Files.readAllBytes(Path.of("shaderpacks/Vesper/shaders/lattice.bin"));
    float[] noise=new float[64*64*4];
    java.nio.ByteBuffer.wrap(lattice).order(java.nio.ByteOrder.LITTLE_ENDIAN).asFloatBuffer().get(noise);
    glUniform1i(glGetUniformLocation(clouds,"vesperLattice"),3);
    glActiveTexture(GL_TEXTURE3);
    glBindTexture(GL_TEXTURE_2D,glGenTextures());
    glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MIN_FILTER,GL_NEAREST);
    glTexImage2D(GL_TEXTURE_2D,0,GL_RGBA32F,64,64,0,GL_RGBA,GL_FLOAT,noise);
    draw("clouds attenuate celestial radiance / clear sky passes",1,1,0);
    glfwTerminate();
 }
}

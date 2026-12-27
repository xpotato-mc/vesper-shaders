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
 }
 public static void main(String[] args)throws Exception{
    if(!glfwInit())throw new Error();glfwWindowHint(GLFW_VISIBLE,GLFW_FALSE);
    long w=glfwCreateWindow(16,16,"Vesper",0,0);glfwMakeContextCurrent(w);GL.createCapabilities();
    String water=src("world0/gbuffers_water.fsh");
    int pr=link("""
    #version 430 compatibility
    #define VESPER_WATER_SSR
    uniform sampler2D colortex4, depthtex1;
    const mat4 gbufferProjection=mat4(1),gbufferProjectionInverse=mat4(1);
    """+water.substring(water.indexOf("vec3 waterTrace"),water.indexOf("void main()"))+"""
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
    int grid=link("#version 430 compatibility\nuniform vec3 cameraPosition;\n"+src("lib/grid.glsl")+src("lib/occlusion.glsl")+"""
    layout(location=0)out vec4 result;
    void main(){
     vec3 p=vec3(.5,.5,.5)-cameraPosition;
     result=vec4(lampVisibility(p,vec3(0,0,1)),lampVisibility(p,vec3(0,0,-1)),lampVisibility(p,vec3(0,1,0)),1);
    }
    """);
    draw("empty",1,1,1);
    voxel(6,108,6,0x200000|48|(48<<7)|(51<<14));
    draw("front / back / side",1,.06f,.06f);
    voxel(48,48,49,1);draw("wall",.06f,.06f,.06f);
    voxel(48,48,49,0);draw("window",1,.06f,.06f);
    voxel(6,108,6,0x200000|48|(51<<7)|(48<<14));draw("upper light",.06f,.06f,1);
    voxel(48,50,48,1);draw("floor",.06f,.06f,.06f);
    int camera=glGetUniformLocation(grid,"cameraPosition");
    for(int i=0;i<=5;i++){
        int z=48-8*i;
        voxel(6,108,z/8,0x200000|48|(51<<7)|(z<<14));
        voxel(48,50,z,1);
        for(float delta:new float[]{-3.999f,3.999f}){
            float eye=8*i+delta;
            glUniform3f(camera,0,0,eye);
            double t=Math.clamp((Math.sqrt(.5+(eye-.5)*(eye-.5))-27)/8,0,1);
            float f=(float)(.06+.94*t*t*(3-2*t));
            draw("camera "+eye,f,f,f);
        }
        voxel(6,108,z/8,0);
    }
    glfwTerminate();
 }
}

// JDK 21, LWJGL 3.3.3 (core, GLFW, OpenGL and natives). Input: expanded water fragments and lattice.bin.
import java.nio.file.*;
import java.util.*;
import org.lwjgl.opengl.GL;
import static org.lwjgl.glfw.GLFW.*;
import static org.lwjgl.opengl.GL43.*;
class WaterBench {
 static int w=1280,h=720;
 static int link(String fs){
  String vs="""
  #version 330 compatibility
  uniform float skyLevel,grade;
  out vec2 uv,lightUV;out vec4 tint;out vec3 relativePos,worldNormal;flat out int material;
  void main(){
    vec2 s=gl_Vertex.xy;
    float d=4./(1.-.50455*s.y);
    relativePos=mat3(1,0,0,0,.7103,-.7039,0,.7039,.7103)*vec3(s.x*d*.89,s.y*.5*d,-d);
    gl_Position=vec4(s*d,d-.2,d);
    relativePos.y+=grade*relativePos.z;
    worldNormal=vec3(0,1,0);
    uv=s*.5+.5;lightUV=vec2(.85,skyLevel);tint=vec4(.22,.44,.84,1);material=10000;
  }
  """;
  int p=glCreateProgram();
  for(int type:new int[]{GL_VERTEX_SHADER,GL_FRAGMENT_SHADER}){
   int s=glCreateShader(type);glShaderSource(s,type==GL_VERTEX_SHADER?vs:fs);glCompileShader(s);
   if(glGetShaderi(s,GL_COMPILE_STATUS)==0)throw new Error(glGetShaderInfoLog(s));glAttachShader(p,s);
  }
  glLinkProgram(p);if(glGetProgrami(p,GL_LINK_STATUS)==0)throw new Error(glGetProgramInfoLog(p));
  glUseProgram(p);
  for(int i=0;i<4;i++)glUniform1i(glGetUniformLocation(p,new String[]{"depthtex1","colortex4","lightmap","vesperLattice"}[i]),i);
  glUniform1f(glGetUniformLocation(p,"far"),192);
  glUniform1i(glGetUniformLocation(p,"worldDay"),25);
  glUniform1i(glGetUniformLocation(p,"worldTime"),18000);
  glUniformMatrix4fv(glGetUniformLocation(p,"gbufferProjection"),false,new float[]{1/.89f,0,0,0,0,2,0,0,0,0,-1,-1,0,0,-.2f,0});
  glUniformMatrix4fv(glGetUniformLocation(p,"gbufferProjectionInverse"),false,new float[]{.89f,0,0,0,0,.5f,0,0,0,0,0,-5,0,0,-1,5});
  for(String name:new String[]{"gbufferModelView","gbufferModelViewInverse"}){ float a=name.endsWith("Inverse")?.7039f:-.7039f;
   glUniformMatrix4fv(glGetUniformLocation(p,name),false,new float[]{1,0,0,0,0,.7103f,-a,0,0,a,.7103f,0,0,0,0,1});}
  return p;
 }
 static void texture(int i,int x,int y,float[] pixels){
  glActiveTexture(GL_TEXTURE0+i);glBindTexture(GL_TEXTURE_2D,glGenTextures());
  glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MIN_FILTER,GL_LINEAR);
  glTexImage2D(GL_TEXTURE_2D,0,GL_RGBA32F,x,y,0,GL_RGBA,GL_FLOAT,pixels);
 }
 public static void main(String[] args)throws Exception{
  if(!glfwInit())throw new Error();glfwWindowHint(GLFW_VISIBLE,GLFW_FALSE);
  long window=glfwCreateWindow(w,h,"Vesper water benchmark",0,0);glfwMakeContextCurrent(window);GL.createCapabilities();
  System.out.println(glGetString(GL_RENDERER)+" "+glGetString(GL_VERSION));
  glViewport(0,0,w,h);
  float[] data=new float[w*h*4];
  for(int y=0;y<h;y++)for(int x=0;x<w;x++){
   int j=4*(y*w+x);boolean hot=x%420<72;
   data[j]=hot?1f:.08f+.05f*((x/12+y/12)%2);data[j+1]=hot?.39f:.08f;data[j+2]=.14f;data[j+3]=-1;
  }
  texture(1,w,h,data);texture(2,1,1,new float[]{.85f,.67f,.45f,1});
  float[] noise=new float[64*64*4];
  java.nio.ByteBuffer.wrap(Files.readAllBytes(Path.of("lattice.bin"))).order(java.nio.ByteOrder.LITTLE_ENDIAN).asFloatBuffer().get(noise);
  texture(3,64,64,noise);
  int q=glGenQueries();
  int[] reference=null;
  for(boolean ssr:new boolean[]{false,true}){
   int[] programs=new int[args.length];
   for(int i=0;i<args.length;i++){
    String f=Files.readString(Path.of(args[i]));
    programs[i]=link(ssr?f.replace("//#define VESPER_WATER_SSR","#define VESPER_WATER_SSR"):f);
   }
   for(String mode:new String[]{"cave","day","night"}){
    boolean cave=mode.equals("cave");
    for(int y=0;y<h;y++)for(int x=0;x<w;x++){
     float d=4/(1-.50455f*((y+.5f)*2/h-1));
     data[4*(y*w+x)]=1-.1f/(d+(cave?.32f:4f));
    }
    texture(0,w,h,data);
    double[][] samples=new double[args.length][61];
    int[][] frames=new int[args.length][256*128];
    for(int k=-10;k<61;k++)for(int j=0;j<args.length;j++){
     int i=Math.floorMod(j+k,args.length),p=programs[i];glUseProgram(p);
     glUniform1f(glGetUniformLocation(p,"skyLevel"),cave?.03f:1);
     glUniform3f(glGetUniformLocation(p,"sunPosition"),0,mode.equals("night")?-.7103f:.7103f,mode.equals("night")?-.7039f:.7039f);
     glUniform1f(glGetUniformLocation(p,"frameTimeCounter"),12+k/60f);
     glBeginQuery(GL_TIME_ELAPSED,q);
     for(int rep=0;rep<1;rep++)glRectf(-1,-1,1,1);
     glEndQuery(GL_TIME_ELAPSED);
     double ms=glGetQueryObjectui64(q,GL_QUERY_RESULT)/1e6;
     if(k==60)glReadPixels(330,260,256,128,GL_RGBA,GL_UNSIGNED_BYTE,frames[i]);
     if(k>=0)samples[i][k]=ms;
    }
    for(int i=1;i<frames.length;i++){
     long diff=0; int peak=0;
     for(int n=0;n<frames[i].length;n++)for(int s=0;s<32;s+=8){
      int d=Math.abs((frames[i][n]>>>s&255)-(frames[0][n]>>>s&255));
      diff+=d;peak=Math.max(d,peak);
     }
     System.out.printf(Locale.ROOT,"RGBA mean delta %.4f peak %d%n",diff/(4.*frames[i].length),peak);
    }
    if(glGetError()!=0)throw new Error("GL error");
    for(int i=0;i<args.length;i++){
     Arrays.sort(samples[i]);System.out.printf(Locale.ROOT,"%s %s %s %.4f %.4f%n",ssr,mode,args[i],samples[i][30],samples[i][57]);
    }
   }
   // Raise a warm opaque wall in the top part of the frame, outside
   // the readback rectangle. Only a reflected ray can bring it into view.
   int p=programs[programs.length-1];glUseProgram(p);
   glUniform1f(glGetUniformLocation(p,"skyLevel"),.03f);
   glUniform1f(glGetUniformLocation(p,"grade"),.08f);
   for(int y=0;y<h;y++)for(int x=0;x<w;x++){
    float d=4/(1-.50455f*((y+.5f)*2/h-1));
    data[4*(y*w+x)]=1-.1f/(y>=410?3.8f:d+.32f);
   }
   texture(0,w,h,data);
   int[] flow=new int[256*128];
   for(int pass=0;pass<2;pass++){
    glUniform1f(glGetUniformLocation(p,"frameTimeCounter"),12+.3f*pass);
    glRectf(-1,-1,1,1);
    int[] frame=new int[flow.length];
    glReadPixels(330,260,256,128,GL_RGBA,GL_UNSIGNED_BYTE,frame);
    if(pass==0){
     if(!ssr)reference=frame;
     else {
      int changed=0;
      for(int j=0;j<frame.length;j++)if((frame[j]&255)>(reference[j]&255)+2)changed++;
      System.out.println("SSR brighter red samples: "+changed);
      if(changed==0)throw new AssertionError("no reflection detected");
     }
     flow=frame;
    }else{
     int motion=0;
     for(int j=0;j<frame.length;j++)if(frame[j]!=flow[j])motion++;
     System.out.println("moving samples: "+motion);
     if(motion==0)throw new AssertionError("flow did not change");
    }
   }
  }
  glfwTerminate();
 }
}

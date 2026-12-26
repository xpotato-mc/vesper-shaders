package dev.xpotato.mc.lighting;

import static dev.xpotato.mc.lighting.FlashTest.require;
import static dev.xpotato.mc.lighting.LightFrame.*;

final class FrameTest {
    private static final Visibility CLEAR = (x,y,z,s,t,u) -> Path.CLEAR;
    private static final Contribution DARK = (id,shape,r,g,b) -> { throw new AssertionError(); };

    static void run() {
        var f = new LightFrame();
        var pool = new FlashPool();
        pool.offer(0,FlashTest.flash(1,0));
        pool.sample(40,29_000_000,64,0,f);
        require(f.count() == 1);
        require(!f.disc(1,0,0,0,0,1,0,2,4,1,1,1));
        f.clear();
        require(!f.disc(2,0,0,0,0,0,0,2,4,1,1,1));
        require(f.disc(2,0,0,0,0,2,0,2,4,1,1,1));
        float[] total = new float[3];
        Contribution collect = (id,shape,r,g,b) -> total[shape.ordinal()] += r;
        f.probe(1,2,0,CLEAR,collect);
        f.probe(4,0,0,CLEAR,collect);
        require(total[Shape.DISC.ordinal()] == .5f);
        f.probe(0,1,0,(x,y,z,s,t,u) -> Path.BLOCKED,DARK);
        f.probe(0,1,0,(x,y,z,s,t,u) -> Path.UNKNOWN,DARK);
        f.clear();
        require(f.segment(3,-5,0,0,5,0,0,2,1,1,1));
        f.probe(0,1,0,CLEAR,collect);
        f.probe(6,0,0,CLEAR,collect);
        f.probe(8,0,0,CLEAR,DARK);
        require(total[Shape.SEGMENT.ordinal()] == .5f);
        require(f.segment(4,0,0,0,0,0,0,1,1,1,1));
        f.probe(0,0,0,CLEAR,collect);
        require(total[Shape.POINT.ordinal()] == 1);
        for (int i = 0; i < 40; i++) f.light(100+i,0,0,0,1,1,1,1);
        require(f.count() == 16);
        f.clear();
        f.probe(0,0,0,CLEAR,DARK);
        System.out.println("XP_EMITTER_OK");
    }
}

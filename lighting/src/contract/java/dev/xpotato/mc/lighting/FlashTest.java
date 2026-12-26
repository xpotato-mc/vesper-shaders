package dev.xpotato.mc.lighting;

import dev.xpotato.mc.lighting.FlashPool.Flash;

public final class FlashTest {
    static void require(boolean condition) { if (!condition) throw new AssertionError(); }
    static Flash flash(long id, long t) {
        return new Flash(id, t, 80, 29_000_000.125, 64, 0, 4, 2, 1, .5f);
    }
    public static void main(String[] args) {
        var pool = new FlashPool();
        FlashPool.Output discard = (id,x,y,z,r,a,b,c) -> {};
        require(pool.offer(0, flash(0,0)));
        require(!pool.offer(0, flash(0,0)));
        for (int pass = 0; pass < 3; pass++)
            require(pool.sample(40,29_000_000,64,1,(id,x,y,z,r,a,b,c) -> {
                require(x == .125f && y == 0 && z == -1 && a == .5f && b == .25f && c == .125f);
            }) == 1);
        require(pool.sample(80,0,0,0,discard) == 0);
        require(!pool.offer(85, flash(0,85)));
        require(!pool.offer(85, flash(1,0)));
        require(!pool.offer(85, flash(1,86)));
        for (int i=1; i<=16; i++) require(pool.offer(100,flash(i,100)));
        require(!pool.offer(100,flash(17,100)));
        require(pool.sample(100,0,0,0,discard) == 16);
        require(pool.offer(180,flash(17,180)));
        require(pool.sample(180,0,0,0,discard) == 1);
        pool.reset();
        require(pool.sample(0,0,0,0,discard) == 0);
        require(pool.offer(0,flash(0,0)));
        pool.reset();
        for (int i = 0; i < 128; i++)
            require(pool.offer(i, new Flash(i, i, 1, 0, 0, 0, 1, 1, 1, 1)));
        require(!pool.offer(128, flash(128,128)));
        require(!pool.offer(999, flash(0,999)));
        require(pool.offer(1000, flash(128,1000)));
        require(!pool.offer(1001, flash(2,1001)));
        try {
            new Flash(1,0,80,Double.NaN,0,0,2,1,1,1);
            throw new AssertionError();
        } catch (IllegalArgumentException expected) {}
        FrameTest.run();
        System.out.println("XP_FLASH_OK");
    }
}

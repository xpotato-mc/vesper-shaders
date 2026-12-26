package dev.xpotato.mc.lighting;

import java.util.Arrays;

/** Per-world render thread. Use monotonic playback milliseconds, frozen during pause. */
public final class FlashPool {
    private final Flash[] active = new Flash[16];
    private final long[] ids = new long[128], until = new long[128];
    private int cursor;
    private long clock;

    public record Flash(long id, long start, int duration, double x, double y, double z,
                        float radius, float r, float g, float b) {
        public Flash {
            if (start < 0 || start > Long.MAX_VALUE - 1000 || duration < 1 || duration > 250
                    || !(Math.max(Math.abs(x), Math.max(Math.abs(y), Math.abs(z))) <= 32_000_000)
                    || !(radius > 0 && radius <= 16) || !channel(r) || !channel(g)
                    || !channel(b) || r + g + b == 0)
                throw new IllegalArgumentException("Invalid transient light");
        }
        private static boolean channel(float v) { return v >= 0 && v <= 8; }
    }

    public interface Output {
        void light(long id, float dx, float dy, float dz, float radius, float r, float g, float b);
    }

    private void advance(long now) {
        if (now < clock) throw new IllegalArgumentException("Playback time moved backwards");
        clock = now;
    }

    public boolean offer(long now, Flash f) {
        advance(now);
        if (now < f.start || now - f.start >= f.duration) return false;
        // Preserve the full duplicate window even under sustained event floods.
        if (until[cursor] > now || now > Long.MAX_VALUE - 1000) return false;
        for (int i = 0; i < ids.length; i++)
            if (until[i] > now && ids[i] == f.id) return false;
        for (int i = 0; i < active.length; i++) {
            Flash old = active[i];
            if (old != null && now - old.start < old.duration) continue;
            active[i] = f;
            ids[cursor] = f.id;
            until[cursor] = now + 1000;
            cursor = (cursor + 1) % ids.length;
            return true;
        }
        return false;
    }

    public int sample(long now, double cx, double cy, double cz, Output out) {
        advance(now);
        int count = 0;
        for (int i = 0; i < active.length; i++) {
            Flash f = active[i];
            if (f == null) continue;
            long age = now - f.start;
            if (age >= f.duration) {
                active[i] = null;
                continue;
            }
            float t = 1f - (float)age / f.duration;
            float scale = t * t;
            out.light(f.id, (float)(f.x-cx), (float)(f.y-cy), (float)(f.z-cz),
                    f.radius, f.r * scale, f.g * scale, f.b * scale);
            count++;
        }
        return count;
    }

    public void reset() {
        Arrays.fill(active, null);
        Arrays.fill(until, 0);
        cursor = 0;
        clock = 0;
    }
}

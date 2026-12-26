package dev.xpotato.mc.lighting;

/**
 * Optional local lighting only. The adapter draws visible effects independently.
 * All coordinates are camera-relative, after subtracting camera position in doubles.
 * Reuse one frame on the render thread. Submit in priority order, once per scene.
 */
public final class LightFrame implements FlashPool.Output {
    public enum Shape { POINT, SEGMENT, DISC }
    public enum Path { CLEAR, BLOCKED, UNKNOWN }

    public interface Visibility {
        Path trace(float x, float y, float z, float sourceX, float sourceY, float sourceZ);
    }

    public interface Contribution {
        void add(long id, Shape shape, float r, float g, float b);
    }

    private static final class Slot {
        long id;
        Shape shape;
        float x,y,z, dx,dy,dz, size, range, r,g,b;

        /** Closest point approximation for comparison with a future GPU pass. */
        void evaluate(float px, float py, float pz, Visibility check, Contribution out) {
            float sx = x, sy = y, sz = z;
            float u = px-x, v = py-y, w = pz-z;
            float projection = u*dx + v*dy + w*dz;
            if (shape == Shape.SEGMENT) {
                float t = Math.clamp(projection, 0f, size);
                sx += t*dx;
                sy += t*dy;
                sz += t*dz;
            } else if (shape == Shape.DISC) {
                u -= projection*dx;
                v -= projection*dy;
                w -= projection*dz;
                float length = (float)Math.sqrt(u*u + v*v + w*w);
                float scale = length > size ? size / length : 1f;
                sx += scale*u;
                sy += scale*v;
                sz += scale*w;
            }
            float a = px-sx, c = py-sy, d = pz-sz;
            float distance = (float)Math.sqrt(a*a+c*c+d*d);
            if (!(distance < range) || check.trace(px,py,pz,sx,sy,sz) != Path.CLEAR) return;
            float t = 1f - distance/range;
            out.add(id,shape,r*t*t,g*t*t,b*t*t);
        }
    }

    private final Slot[] slots = new Slot[16];
    private int count;
    public LightFrame() {
        for (int i = 0; i < slots.length; i++) slots[i] = new Slot();
    }
    public void clear() { count = 0; }
    public int count() { return count; }

    @Override public void light(long id, float x, float y, float z, float range, float r, float g, float b) {
        submit(id,Shape.POINT,x,y,z,0,0,0,0,range,r,g,b);
    }

    /** One tracer stroke, regardless of how many sprites form the streak. */
    public boolean segment(long id, float x, float y, float z, float endX, float endY, float endZ,
                           float range, float r, float g, float b) {
        return submit(id,Shape.SEGMENT,x,y,z,endX-x,endY-y,endZ-z,0,range,r,g,b);
    }

    /** Two-sided approximation for local light. The visible glyph keeps its own alpha mask. */
    public boolean disc(long id, float x, float y, float z, float nx, float ny, float nz, float radius,
                        float range, float r, float g, float b) {
        if (!(radius > 0 && radius <= 16)) return false;
        return submit(id,Shape.DISC,x,y,z,nx,ny,nz,radius,range,r,g,b);
    }

    private boolean submit(long id, Shape shape, float x, float y, float z, float dx, float dy,
                           float dz, float size, float range, float r, float g, float b) {
        if (count >= slots.length || !Float.isFinite(x) || !Float.isFinite(y) || !Float.isFinite(z)
                || !(range > 0 && range <= 16 && r >= 0 && r <= 8 && g >= 0 && g <= 8
                    && b >= 0 && b <= 8 && r+g+b > 0)) return false;
        for (int i = 0; i < count; i++) if (slots[i].id == id) return false;
        float length = (float)Math.sqrt(dx*dx + dy*dy + dz*dz);
        if (!Float.isFinite(length) || (shape == Shape.DISC && length == 0)) return false;
        if (shape == Shape.SEGMENT) {
            if (length > 32) return false;
            if (length == 0) shape = Shape.POINT;
            size = length;
        }
        Slot slot = slots[count++];
        slot.id = id;
        slot.shape = shape;
        slot.x = x; slot.y = y; slot.z = z;
        float divisor = length > 0 ? length : 1f;
        slot.dx = dx/divisor; slot.dy = dy/divisor; slot.dz = dz/divisor;
        slot.range = range; slot.size = size;
        slot.r = r; slot.g = g; slot.b = b;
        return true;
    }

    /** A small number of reference probes only. Do not call this per screen pixel. */
    public void probe(float x, float y, float z, Visibility check, Contribution out) {
        for (int i = 0; i < count; i++) slots[i].evaluate(x,y,z,check,out);
    }
}

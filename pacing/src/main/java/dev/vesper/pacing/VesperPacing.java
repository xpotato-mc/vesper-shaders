package dev.vesper.pacing;

import net.neoforged.fml.common.Mod;
import net.neoforged.api.distmarker.Dist;

@Mod(value="vesper_pacing", dist=Dist.CLIENT)
public final class VesperPacing {
    private static long next;
    public static void reset() { next = allowance = moved = 0L; }
    // Move only unused slack. Remove the delay immediately under load.
    private static long allowance, moved;
    private static final long CAP = 2_100_000L;
    public static void afterSwap() {
        if (allowance < 1_000_000L || next == 0L) return;
        long start = System.nanoTime();
        long budget = Math.min(allowance, next - start - 5_000_000L);
        if (budget < 1_000_000L) return;
        org.lwjgl.glfw.GLFW.glfwWaitEventsTimeout(budget * 1e-9);
        moved = Math.min(budget, System.nanoTime() - start);
    }
    private static void adjust(long slack) {
        long available = Math.min(CAP, moved + slack - 2_800_000L);
        moved = 0L;
        if (slack < 1_000_000L) allowance = 0L;
        else allowance = Math.max(0L, Math.min(available, allowance + 100_000L));
    }

    // Render thread only. Leave long stalls behind instead of bursting to catch up.
    public static void waitFrame() {
        long now = System.nanoTime();
        if (Boolean.getBoolean("vesper.pacing.adaptive")) adjust(next == 0L ? 0L : next - now);
        else allowance = moved = 0L;
        if (next == 0 || next - now > 9_000_000L || now - next > 500_000L) next = now;
        long left;
        while ((left = next - System.nanoTime()) > 0) {
            if (left > 1_100_000L) org.lwjgl.glfw.GLFW.glfwWaitEventsTimeout((left - 900_000L) * 1e-9);
            else if (left > 150_000L) org.lwjgl.glfw.GLFW.glfwWaitEventsTimeout((left - 130_000L) * 1e-9);
            else Thread.onSpinWait();
        }
        next += 8_333_334L;
    }
}

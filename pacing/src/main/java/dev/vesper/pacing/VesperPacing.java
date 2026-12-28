package dev.vesper.pacing;

import net.neoforged.fml.common.Mod;
import net.neoforged.api.distmarker.Dist;

@Mod(value="vesper_pacing", dist=Dist.CLIENT)
public final class VesperPacing {
    private static long next;
    public static void reset() { next = 0; }

    // Render thread only. Leave long stalls behind instead of bursting to catch up.
    public static void waitFrame() {
        long now = System.nanoTime();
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

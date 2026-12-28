package dev.vesper.pacing;

import org.lwjgl.glfw.GLFW;
import org.lwjgl.opengl.GL11;

/** Render-thread only. Absolute deadlines avoid cumulative timer drift. */
public final class FramePacer {
    private static final Settings CONFIG = Settings.load();
    private static long period, next, allowance, moved;

    public static void reset() {
        period = next = allowance = moved = 0L;
    }

    public static boolean enabled() { return CONFIG.enabled(); }

    public static void beforeSwap(int cap) {
        long interval = (1_000_000_000L + cap / 2) / cap;
        if (period != interval) {
            reset();
            period = interval;
        }
        GL11.glFlush();
        long now = System.nanoTime();
        long slack = next - now;
        if (next == 0 || slack > period || slack < -Math.min(period / 10, 500_000L)) {
            next = now;
            allowance = 0;
        } else if (CONFIG.adaptive()) {
            // Keep alpha.2's 120 Hz reserves, scale down at high refresh rates.
            long reserve = Math.min(2_800_000L, period * 336 / 1000);
            long available = Math.min(Math.min(2_100_000L, period / 4), moved + slack - reserve);
            allowance = slack < 1_000_000L ? 0 : Math.max(0, Math.min(available, allowance + 100_000L));
        }
        moved = 0;
        long left;
        while ((left = next - System.nanoTime()) > 0) {
            if (left > 1_100_000L) GLFW.glfwWaitEventsTimeout((left - 900_000L) * 1e-9);
            else if (left > 150_000L) GLFW.glfwWaitEventsTimeout((left - 130_000L) * 1e-9);
            else Thread.onSpinWait();
        }
        next += period;
    }

    public static void afterSwap() {
        if (allowance < 1_000_000L) return;
        long start = System.nanoTime();
        long budget = Math.min(allowance, next - start - Math.min(5_000_000L, period * 3 / 5));
        if (budget < 1_000_000L) return;
        GLFW.glfwWaitEventsTimeout(budget * 1e-9);
        moved = Math.min(budget, System.nanoTime() - start);
    }

    public static int target(int fps) { return CONFIG.target(fps); }
}

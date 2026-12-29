package dev.vesper.pacing.mixin;

import dev.vesper.pacing.FramePacer;
import com.llamalad7.mixinextras.injector.wrapoperation.Operation;
import com.llamalad7.mixinextras.injector.wrapoperation.WrapOperation;
import net.minecraft.client.Minecraft;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Unique;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

@Mixin(Minecraft.class)
public abstract class PacingMixin {
    @Unique private int vesper$armed;
    @Unique private int vesper$paced;

    @Inject(method="runTick", at=@At(value="INVOKE",
        target="Lcom/mojang/blaze3d/platform/Window;updateDisplay()V"), require=0)
    private void vesper$beforeSwap(boolean tick, CallbackInfo ci) {
        Minecraft mc = (Minecraft)(Object)this;
        int actual = vesper$armed;
        vesper$armed = vesper$paced = 0;
        if (FramePacer.enabled() && actual > 0 && mc.level != null && mc.screen == null &&
            mc.getOverlay() == null && mc.isWindowActive() && !mc.isPaused() &&
            !mc.options.enableVsync().get() && mc.options.framerateLimit().get() == actual) {
            int target = FramePacer.target(actual);
            if (target > 0) {
                vesper$paced = actual;
                FramePacer.beforeSwap(target);
                return;
            }
        }
        FramePacer.reset();
    }

    // Re-arm only when vanilla actually calls its limiter. Unlimited skips this call.
    @WrapOperation(method="runTick", at=@At(value="INVOKE",
        target="Lcom/mojang/blaze3d/systems/RenderSystem;limitDisplayFPS(I)V"), require=0)
    private void vesper$limit(int fps, Operation<Void> original) {
        vesper$armed = fps;
        if (vesper$paced > 0 && vesper$paced == fps) FramePacer.afterSwap();
        else original.call(fps);
        vesper$paced = 0;
    }
}

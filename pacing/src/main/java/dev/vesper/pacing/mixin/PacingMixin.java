package dev.vesper.pacing.mixin;

import dev.vesper.pacing.VesperPacing;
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
    @Unique private boolean vesper$armed;
    @Unique private boolean vesper$paced;

    @Inject(method="runTick", at=@At(value="INVOKE",
        target="Lcom/mojang/blaze3d/platform/Window;updateDisplay()V"), require=0)
    private void vesper$beforeSwap(boolean tick, CallbackInfo ci) {
        Minecraft mc = (Minecraft)(Object)this;
        vesper$paced = vesper$armed && mc.level != null && mc.screen == null &&
            mc.getOverlay() == null && mc.isWindowActive() && !mc.isPaused() &&
            !mc.options.enableVsync().get() && mc.options.framerateLimit().get() == 120 &&
            !Boolean.getBoolean("vesper.pacing.disabled");
        vesper$armed = false;
        if (vesper$paced) {
            org.lwjgl.opengl.GL11.glFlush();
            VesperPacing.waitFrame();
        } else VesperPacing.reset();
    }

    // Arm only after seeing the actual vanilla cap. If either hook misses,
    // the game continues using its usual limiter.
    @WrapOperation(method="runTick", at=@At(value="INVOKE",
        target="Lcom/mojang/blaze3d/systems/RenderSystem;limitDisplayFPS(I)V"), require=0)
    private void vesper$limit(int fps, Operation<Void> original) {
        vesper$armed = fps == 120;
        if (!vesper$paced || !vesper$armed) original.call(fps);
        else VesperPacing.afterSwap();
        vesper$paced = false;
    }
}

package dev.vesper.pacing;

import java.io.IOException;
import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.client.gui.components.Button;
import net.minecraft.client.gui.components.EditBox;
import net.minecraft.client.gui.screens.Screen;
import net.minecraft.network.chat.Component;

final class PacingScreen extends Screen {
    private final Screen parent;
    private String mode = FramePacer.config.mode();
    private String fps = Integer.toString(FramePacer.config.ceiling());
    private Button done;
    private boolean failed;

    PacingScreen(Screen parent) {
        super(Component.literal("Vesper Pacing"));
        this.parent = parent;
    }

    private Component label(String key) {
        return Component.translatable("vesper_pacing." + key);
    }

    private void validateInput() {
        failed = false;
        try {
            Settings.fromInput(mode, fps);
            done.active = true;
        } catch (IllegalArgumentException e) {
            done.active = false;
        }
    }

    private void apply() {
        try {
            Settings next = Settings.fromInput(mode, fps);
            next.save();
            FramePacer.config = next;
            FramePacer.reset();
        } catch (IOException | SecurityException | IllegalArgumentException e) {
            failed = true;
            System.getLogger("Vesper Pacing").log(System.Logger.Level.WARNING, "Save failed", e);
            return;
        }
        onClose();
    }

    @Override protected void init() {
        int x = width / 2, y = height / 2;
        addRenderableWidget(Button.builder(label(mode), button -> {
            mode = switch (mode) {
                case "adaptive" -> "fixed";
                case "fixed" -> "off";
                default -> "adaptive";
            };
            button.setMessage(label(mode));
        }).bounds(x-110, y-57, 220, 20).build());
        done = addRenderableWidget(Button.builder(Component.translatable("gui.done"), b -> apply())
            .bounds(x-110, y+54, 108, 20).build());
        addRenderableWidget(Button.builder(Component.translatable("gui.cancel"), b -> onClose())
            .bounds(x+2, y+54, 108, 20).build());
        EditBox box = new EditBox(font, x-40, y-12, 80, 18, label("limit"));
        box.setValue(fps);
        box.setResponder(value -> { fps = value; validateInput(); });
        addRenderableWidget(box);
        validateInput();
    }

    @Override public void render(GuiGraphics g, int mx, int my, float delta) {
        super.render(g, mx, my, delta);
        int x = width / 2, y = height / 2;
        g.drawCenteredString(font, title, x, y-76, 0xffffff);
        g.drawCenteredString(font, label("limit"), x, y-29, 0xffffff);
        g.drawCenteredString(font, label("range"), x, y+14, done.active ? 0xdddddd : 0xff7777);
        g.drawCenteredString(font, label(failed ? "error" : "hint"), x, y+31, failed ? 0xff7777 : 0xcccccc);
    }

    @Override public void onClose() { minecraft.setScreen(parent); }
}

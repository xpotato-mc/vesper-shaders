package dev.vesper.pacing;
import net.neoforged.fml.common.Mod;
import net.neoforged.api.distmarker.Dist;

@Mod(value="vesper_pacing", dist=Dist.CLIENT)
public final class NeoEntry {
    public NeoEntry(net.neoforged.fml.ModContainer container) {
        container.registerExtensionPoint(net.neoforged.neoforge.client.gui.IConfigScreenFactory.class,
            (mod, parent) -> new PacingScreen(parent));
    }
}

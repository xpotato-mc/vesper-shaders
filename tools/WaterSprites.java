import java.awt.image.BufferedImage;
import java.nio.file.*;
import java.util.*;
import javax.imageio.ImageIO;

/** Minecraft 1.21.1 uses PARTICLE_SHEET_OPAQUE for splash and rain.
 * Design silhouettes for cutout rendering, independent of alpha blending.
 * Run: java tools/WaterSprites.java resourcepacks/Vesper-Particles
 */
class WaterSprites {
    static final int SIZE = 16;
    static Path root;
    static int color(char c) {
        return switch (c) {
            case '.' -> 0;
            case 's' -> 0xff517f99;
            case 'm' -> 0xff76a5ba;
            case 'g' -> 0xffa2c8d5;
            case 't' -> 0xffbdd0d6; // drips receive a blue tint from Minecraft
            default -> throw new IllegalArgumentException("Unknown pixel " + c);
        };
    }

    static void write(String name, String... frames) throws Exception {
        var ids = new StringJoiner(",", "{\"textures\":[", "]}");
        for (int i=0; i<frames.length; i++) {
            String id = "vesper_" + name + i;
            String[] rows = frames[i].split("/");
            int w = rows[0].length(), h = rows.length;
            var img = new BufferedImage(SIZE, SIZE, BufferedImage.TYPE_INT_ARGB);
            int visible=0, glints=0;
            for (int y=0; y<h; y++) {
                if (rows[y].length()!=w) throw new IllegalArgumentException(id);
                for (int x=0; x<w; x++) {
                    char c = rows[y].charAt(x);
                    if (c!='.') visible++;
                    if (c=='g') glints++;
                    img.setRGB(x+(SIZE-w)/2, y+(SIZE-h)/2, color(c));
                }
            }
            if (visible==0 || ((name.equals("splash") || name.equals("rain")) &&
                    (visible>7 || glints>1 || w>4 || h>3))) throw new IllegalStateException(id);
            var file=root.resolve("textures/particle/"+id+".png");
            ImageIO.write(img,"png",file.toFile());
            ids.add("\"minecraft:"+id+"\"");
        }
        // A sprite is picked once per particle. Never thin animated pop frames.
        int blank = switch(name) {
            case "bubble", "underwater" -> 3;
            case "bubble_column_up", "current_down" -> 1;
            default -> 0;
        };
        for(int i=0;i<blank;i++) ids.add("\"minecraft:vesper_clear\"");
        Files.writeString(root.resolve("particles/"+name+".json"),ids.toString());
    }

    public static void main(String[] args) throws Exception {
        root=Path.of(args[0],"assets","minecraft");
        Files.createDirectories(root.resolve("textures/particle"));
        Files.createDirectories(root.resolve("particles"));
        // Rain and splash sprites may be randomly selected, not played in sequence.
        write("splash",".g./.mm/ss.", "gm./.ms", "..g/.ms/.s.", ".gm./ssms");
        write("rain","g./ms", ".m/sm", "gm/s.", "m/s");
        ImageIO.write(new BufferedImage(SIZE,SIZE,BufferedImage.TYPE_INT_ARGB),
            "png",root.resolve("textures/particle/vesper_clear.png").toFile());
        String bubble=".m../s.../...s/..s.";
        write("bubble",bubble);
        write("bubble_column_up",".mm./s.../...s/.s..");
        write("current_down",bubble);
        write("bubble_pop",bubble,".m../s.../...s/....","..m./..../...s/....",
              "....m/...../...../s..../.....","...s./...../...../...../.....");
        write("underwater","s");
        for (String suffix : List.of("water","dripstone_water")) {
            write("dripping_"+suffix, ".m./.tm/mms/.s.");
            write("falling_"+suffix, ".m/tm/ms/.s");
        }
    }
}

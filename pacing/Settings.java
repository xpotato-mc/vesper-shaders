package dev.vesper.pacing;

import java.io.IOException;
import java.nio.file.*;
import java.util.Properties;

record Settings(boolean enabled, boolean adaptive, int ceiling) {
    private static final String DEFAULTS = """
        # Vesper Pacing - restart Minecraft after editing.
        # mode: adaptive, fixed, off
        mode=adaptive
        # 0 follows the in-game slider. 10..259 adds an exact ceiling.
        # Example: 144 with the slider at 150. Unlimited always bypasses pacing.
        maxFps=0
        """;

    static Settings load() {
        Path file = Path.of("config", "vesper-pacing.properties");
        try {
            Files.createDirectories(file.getParent());
            if (Files.notExists(file)) Files.writeString(file, DEFAULTS, StandardOpenOption.CREATE_NEW);
            var props = new Properties();
            try (var input = Files.newBufferedReader(file)) { props.load(input); }
            var s = parse(props);
            System.getLogger("Vesper Pacing").log(System.Logger.Level.INFO, s.toString());
            return s;
        } catch (IOException | IllegalArgumentException | SecurityException e) {
            System.getLogger("Vesper Pacing").log(System.Logger.Level.WARNING,
                "Cannot load " + file + ". Using Minecraft limiter.", e);
            return new Settings(false, false, 0);
        }
    }

    static Settings parse(Properties props) {
        int limit = Integer.parseInt(props.getProperty("maxFps", "0").trim());
        if (limit != 0 && (limit < 10 || limit >= 260))
            throw new IllegalArgumentException("maxFps must be 0 or 10..259");
        return switch (props.getProperty("mode", "adaptive").trim()) {
            case "adaptive" -> new Settings(true, true, limit);
            case "fixed" -> new Settings(true, false, limit);
            case "off" -> new Settings(false, false, limit);
            default -> throw new IllegalArgumentException("Expected mode=adaptive, fixed or off");
        };
    }

    String mode() { return !enabled ? "off" : adaptive ? "adaptive" : "fixed"; }

    static Settings fromInput(String mode, String fps) {
        var props = new Properties();
        props.setProperty("mode", mode);
        props.setProperty("maxFps", fps);
        return parse(props);
    }

    void save() throws IOException {
        Path file = Path.of("config", "vesper-pacing.properties");
        Files.createDirectories(file.getParent());
        var props = new Properties();
        if (Files.exists(file)) {
            try (var reader = Files.newBufferedReader(file)) { props.load(reader); }
        }
        props.setProperty("mode", mode());
        props.setProperty("maxFps", Integer.toString(ceiling));
        Path tmp = Files.createTempFile(file.getParent(), "vesper-pacing", ".tmp");
        try {
            try (var writer = Files.newBufferedWriter(tmp)) {
                props.store(writer, "Vesper Pacing - mode: adaptive, fixed, off. maxFps: 0 or 10..259.");
            }
            try {
                Files.move(tmp, file, StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
            } catch (AtomicMoveNotSupportedException e) {
                Files.move(tmp, file, StandardCopyOption.REPLACE_EXISTING);
            }
        } finally {
            Files.deleteIfExists(tmp);
        }
    }

    int target(int fps) {
        if (!enabled || fps < 10 || fps >= 260) return 0;
        return ceiling == 0 ? fps : Math.min(ceiling, fps);
    }
}

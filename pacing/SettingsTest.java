package dev.vesper.pacing;

import java.nio.file.Files;
import java.nio.file.Path;

public final class SettingsTest {
    public static void main(String[] args) throws Exception {
        if (!SettingsTest.class.desiredAssertionStatus()) throw new AssertionError("Use -ea");
        Path file = Path.of("config/vesper-pacing.properties");
        if (Files.exists(file)) throw new IllegalStateException("Run in an empty directory");
        assert Settings.load().equals(new Settings(true, true, 0));
        Files.writeString(file, "other=value\n", java.nio.file.StandardOpenOption.APPEND);
        for (String mode : new String[]{"adaptive","fixed","off"}) {
            for (int n : new int[]{0,10,144,259}) {
                Settings s = Settings.fromInput(mode, Integer.toString(n));
                s.save();
                assert Settings.load().equals(s);
                assert s.mode().equals(mode);
                assert s.ceiling() == n;
                assert s.target(260) == 0;
                assert s.target(150) == (!s.enabled() ? 0 : n == 0 ? 150 : Math.min(150,n));
            }
        }
        assert Files.readString(file).contains("other=value");
        for (String value : new String[]{"", "-1", "9", "260", "144.5", "xyz", "99999999999999"}) {
            try {
                Settings.fromInput("adaptive", value);
                throw new AssertionError(value);
            } catch (IllegalArgumentException expected) {}
        }
        System.out.println("Settings tests passed");
    }
}

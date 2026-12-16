using Toybox.Application;
import Toybox.Lang;

// Single validated configuration model. The values are edited in the Connect IQ mobile app settings
// (resources/settings/settings.xml), stored in Application.Properties and reloaded by the application
// in onSettingsChanged(). The watch face only reads them and works without a connected phone.
class AppSettings {
    var themeId = Config.THEME_ENDURO;
    var lightBackground = false;
    var bottomField = Config.FIELD_STEPS;
    var showSeconds = true;
    var showRing = true;

    // Effective colors [primary, secondary, tertiary, background, track].
    var palette as Array<Number> = Config.DARK_THEMES[0];

    // Incremented on every reload so the view can detect changes without polling storage.
    var revision = 0;

    function initialize() {
        load();
    }

    function load() as Void {
        themeId = readNumber("ThemeId", Config.THEME_ENDURO, 0, Config.THEME_COUNT - 1);
        lightBackground = readBoolean("LightBackground", false);
        bottomField = readNumber("BottomField", Config.FIELD_STEPS, 0, Config.FIELD_COUNT - 1);
        showSeconds = readBoolean("ShowSeconds", true);
        showRing = readBoolean("ShowRing", true);

        // The white background switch applies to the preset themes; the custom theme has its own background.
        // Custom colors are used exactly as selected.
        var p;
        if (themeId == Config.THEME_CUSTOM) {
            p = [
                readNumber("ColorPrimary", 0xAAAA55, 0, 0xFFFFFF),
                readNumber("ColorSecondary", 0xFFFFFF, 0, 0xFFFFFF),
                readNumber("ColorTertiary", 0x555555, 0, 0xFFFFFF),
                readNumber("ColorBackground", 0x000000, 0, 0xFFFFFF)
            ];
        } else if (lightBackground) {
            p = Config.LIGHT_THEMES[themeId];
        } else {
            p = Config.DARK_THEMES[themeId];
        }
        var bg = p[Config.ROLE_BACKGROUND];
        palette = [
            p[Config.ROLE_PRIMARY],
            p[Config.ROLE_SECONDARY],
            p[Config.ROLE_TERTIARY],
            bg,
            trackColor(bg)
        ];
        revision += 1;
    }

    // Color of the divider lines and the inactive battery ring: every channel moves one MIP palette level
    // (0x55) away from the background, giving 0x555555 on black and 0xAAAAAA on white.
    hidden function trackColor(bg as Number) as Number {
        var track = 0;
        for (var shift = 0; shift <= 16; shift += 8) {
            var c = (bg >> shift) & 0xFF;
            c = c < 0x80 ? c + 0x55 : c - 0x55;
            track = track | (c << shift);
        }
        return track;
    }

    hidden function readNumber(key as String, fallback as Number, min as Number, max as Number) as Number {
        try {
            var v = Application.Properties.getValue(key);
            if (v instanceof Lang.Number && v >= min && v <= max) {
                return v;
            }
        } catch (ex) {
            // Use the default below.
        }
        return fallback;
    }

    hidden function readBoolean(key, fallback) {
        try {
            var v = Application.Properties.getValue(key);
            if (v instanceof Lang.Boolean) {
                return v;
            }
        } catch (ex) {
            // Use the default below.
        }
        return fallback;
    }
}

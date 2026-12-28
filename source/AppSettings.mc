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
        // Custom colors are used exactly as selected; only colors removed from the settings are replaced.
        var p;
        var custom = loadCustomColors();
        if (themeId == Config.THEME_CUSTOM) {
            p = custom;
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

    // Reads the custom colors [primary, secondary, tertiary, background]. Values that are no longer selectable are
    // replaced and stored once, so the settings in the mobile app match the face and later loads change nothing.
    hidden function loadCustomColors() as Array<Number> {
        var keys = ["ColorPrimary", "ColorSecondary", "ColorTertiary", "ColorBackground"] as Array<String>;
        var defaults = [0xAAFF55, 0xFFFFFF, 0x555555, 0x000000] as Array<Number>;
        var stored = [0, 0, 0, 0] as Array<Number>;
        var colors = [0, 0, 0, 0] as Array<Number>;
        for (var i = 0; i < 4; i++) {
            stored[i] = readNumber(keys[i], defaults[i], 0, 0xFFFFFF);
            colors[i] = supportedColor(stored[i], defaults[i]);
        }
        var bg = colors[Config.ROLE_BACKGROUND];
        for (var i = 0; i < 4; i++) {
            // A replacement must not make a readable text unreadable.
            if (i != Config.ROLE_BACKGROUND && isReadable(stored[i], stored[Config.ROLE_BACKGROUND])
                    && !isReadable(colors[i], bg)) {
                colors[i] = luminance(bg) < 180 ? 0xFFFFFF : 0x000000;
            }
            if (colors[i] != stored[i]) {
                try {
                    Application.Properties.setValue(keys[i], colors[i]);
                } catch (ex) {
                    // The replacement is still used and is stored on a later load.
                }
            }
        }
        return colors;
    }

    // Returns a selectable color unchanged, the replacement of a color offered up to 0.9.0, or the default.
    hidden function supportedColor(color as Number, fallback as Number) as Number {
        switch (color) {
            case 0x000000:
            case 0x555555:
            case 0xAAAAAA:
            case 0xFFFFFF:
            case 0xFF0000:
            case 0xFF5500:
            case 0xFFFF55:
            case 0xFF0055:
            case 0x00FF00:
            case 0xAAFF55:
            case 0x0055FF:
            case 0x00FFFF:
                return color;
            case 0xFF5555: // Coral
                return 0xFF0000;
            case 0xFFAA00: // Amber
            case 0xAA5500: // Brown
                return 0xFF5500;
            case 0xFFFF00: // Yellow
                return 0xFFFF55;
            case 0xFF00FF: // Magenta
            case 0xFF55AA: // Pink
                return 0xFF0055;
            case 0xAAAA55: // Olive
            case 0xAAFF00: // Lime
                return 0xAAFF55;
            case 0x555500: // Dark olive
                return 0x555555;
            case 0x00FFAA: // Mint
            case 0x00AAAA: // Teal
            case 0x00AAFF: // Sky blue
                return 0x00FFFF;
            case 0x0000AA: // Navy
            case 0x5500AA: // Purple
            case 0xAA55FF: // Violet
                return 0x0055FF;
            default:
                return fallback;
        }
    }

    // Contrast ratio of at least 2:1 (dark gray on black, the default of the labels, has 2.8:1).
    hidden function isReadable(a as Number, b as Number) as Boolean {
        var la = luminance(a) + 50;
        var lb = luminance(b) + 50;
        return la > lb ? la >= 2 * lb : lb >= 2 * la;
    }

    // Relative luminance 0-1000 of a MIP palette color.
    hidden function luminance(color as Number) as Number {
        var levels = [0, 91, 402, 1000] as Array<Number>;
        return (213 * levels[((color >> 16) & 0xFF) / 0x55]
            + 715 * levels[((color >> 8) & 0xFF) / 0x55]
            + 72 * levels[(color & 0xFF) / 0x55]) / 1000;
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

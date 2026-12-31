using Toybox.Application;
import Toybox.Lang;

// Single validated configuration model. The values are edited in the Connect IQ mobile app settings
// (resources/settings/settings.xml), stored in Application.Properties and reloaded by the application
// in onSettingsChanged(). The watch face only reads them and works without a connected phone.
class AppSettings {
    var bottomField = Config.FIELD_STEPS;
    var secondsMode = Config.SECONDS_ACTIVE;
    var showRing = true;

    // Colors of the selected theme, indexed by Config.ROLE_*.
    var palette as Array<Number> = Config.COLORS_GREEN;

    // Incremented on every reload so the view can detect changes without polling storage.
    var revision = 0;

    function initialize() {
        load();
    }

    function load() as Void {
        palette = Config.themeColors(loadTheme());
        bottomField = readNumber("BottomField", Config.FIELD_STEPS, 0, Config.FIELD_COUNT - 1);
        secondsMode = loadSecondsMode();
        showRing = readBoolean("ShowRing", true);
        revision += 1;
    }

    // Returns the selected theme. Themes stored up to 0.9.1 (separate white background, Custom theme) are converted
    // and stored once, so the settings in the mobile app match the face and later loads change nothing.
    hidden function loadTheme() as Number {
        var stored = readNumber("ThemeId", -1, 0, Config.THEME_NEUTRAL_LIGHT);
        var white = readBoolean("LightBackground", false);
        var theme = stored;
        if (stored < 0) {
            theme = Config.THEME_GREEN;
        } else if (stored == Config.THEME_LEGACY_CUSTOM) {
            theme = themeOfCustomColors();
        } else if (white) {
            theme = Config.THEME_NEUTRAL_LIGHT;
        }
        if (theme != stored) {
            store("ThemeId", theme);
        }
        if (white) {
            // Must not turn a theme selected later into Neutral Light.
            store("LightBackground", false);
        }
        return theme;
    }

    // Returns the seconds mode. Seconds switched off up to 0.9.2 (ShowSeconds) are converted and stored once; the
    // former setting then returns to its default, so it never overrides a mode selected later.
    hidden function loadSecondsMode() as Number {
        var mode = readNumber("SecondsMode", Config.SECONDS_ACTIVE, Config.SECONDS_OFF, Config.SECONDS_ALWAYS);
        if (!readBoolean("ShowSeconds", true)) {
            if (mode == Config.SECONDS_ACTIVE) {
                mode = Config.SECONDS_OFF;
                store("SecondsMode", mode);
            }
            store("ShowSeconds", true);
        }
        return mode;
    }

    // Replacement of the former Custom theme: a white background becomes Neutral Light, the exact colors of a dark
    // theme become that theme and everything else becomes Green.
    hidden function themeOfCustomColors() as Number {
        var colors = [
            readNumber("ColorPrimary", -1, 0, 0xFFFFFF),
            readNumber("ColorSecondary", -1, 0, 0xFFFFFF),
            readNumber("ColorTertiary", -1, 0, 0xFFFFFF),
            readNumber("ColorBackground", -1, 0, 0xFFFFFF)
        ] as Array<Number>;
        if (colors[Config.ROLE_BACKGROUND] == 0xFFFFFF) {
            return Config.THEME_NEUTRAL_LIGHT;
        }
        for (var theme = Config.THEME_GREEN; theme <= Config.THEME_NEUTRAL_DARK; theme++) {
            var p = Config.themeColors(theme);
            var role = 0;
            while (role < colors.size() && colors[role] == p[role]) {
                role++;
            }
            if (role == colors.size()) {
                return theme;
            }
        }
        return Config.THEME_GREEN;
    }

    hidden function store(key as String, value) as Void {
        try {
            Application.Properties.setValue(key, value);
        } catch (ex) {
            // The converted value is still used and is stored on a later load.
        }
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

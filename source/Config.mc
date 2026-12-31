import Toybox.Lang;

// Shared constants of the configuration model.
module Config {
    // Stored theme ids. Id 3 was the Custom theme up to 0.9.1; it is only read for the migration in AppSettings
    // and must not be reused.
    const THEME_GREEN = 0;
    const THEME_ORANGE = 1;
    const THEME_NEUTRAL_DARK = 2;
    const THEME_LEGACY_CUSTOM = 3;
    const THEME_NEUTRAL_LIGHT = 4;

    const FIELD_STEPS = 0;
    const FIELD_BODY_BATTERY = 1;
    const FIELD_HEART_RATE = 2;
    const FIELD_DISTANCE = 3;
    const FIELD_NONE = 4;
    const FIELD_NOTIFICATIONS = 5;
    const FIELD_COUNT = 6;

    // Seconds: hidden, shown only in active (high-power) mode, or shown also in low-power mode.
    const SECONDS_OFF = 0;
    const SECONDS_ACTIVE = 1;
    const SECONDS_ALWAYS = 2;

    const ROLE_PRIMARY = 0;
    const ROLE_SECONDARY = 1;
    const ROLE_TERTIARY = 2;
    const ROLE_BACKGROUND = 3;
    // Divider lines and the inactive part of the battery ring.
    const ROLE_TRACK = 4;

    // Theme colors indexed by role, exact values of the 64-color MIP palette. Text differs from the background by at
    // least two palette levels, which the anti-aliased label font needs on the display.
    const COLORS_GREEN = [0x00FF00, 0xFFFFFF, 0xAAAAAA, 0x000000, 0x555555] as Array<Number>;
    const COLORS_ORANGE = [0xFF5500, 0xFFFFFF, 0xAAAAAA, 0x000000, 0x555555] as Array<Number>;
    const COLORS_NEUTRAL_DARK = [0xFFFFFF, 0xFFFFFF, 0xAAAAAA, 0x000000, 0x555555] as Array<Number>;
    const COLORS_NEUTRAL_LIGHT = [0x000000, 0x000000, 0x555555, 0xFFFFFF, 0xAAAAAA] as Array<Number>;

    function themeColors(themeId as Number) as Array<Number> {
        switch (themeId) {
            case THEME_ORANGE:
                return COLORS_ORANGE;
            case THEME_NEUTRAL_DARK:
                return COLORS_NEUTRAL_DARK;
            case THEME_NEUTRAL_LIGHT:
                return COLORS_NEUTRAL_LIGHT;
            default:
                return COLORS_GREEN;
        }
    }
}

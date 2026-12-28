using Toybox.Lang;

// Shared constants of the configuration model.
module Config {
    const THEME_ENDURO = 0;
    const THEME_FENIX = 1;
    const THEME_NEUTRAL = 2;
    const THEME_CUSTOM = 3;
    const THEME_COUNT = 4;

    const FIELD_STEPS = 0;
    const FIELD_BODY_BATTERY = 1;
    const FIELD_HEART_RATE = 2;
    const FIELD_DISTANCE = 3;
    const FIELD_NONE = 4;
    const FIELD_NOTIFICATIONS = 5;
    const FIELD_COUNT = 6;

    const ROLE_PRIMARY = 0;
    const ROLE_SECONDARY = 1;
    const ROLE_TERTIARY = 2;
    const ROLE_BACKGROUND = 3;
    // Derived from the background (not configurable): divider lines and the inactive battery ring.
    const ROLE_TRACK = 4;

    // Preset palettes: [primary, secondary, tertiary, background]; indexed by theme id.
    // Theme ids keep their original names: ENDURO is shown as Green, FENIX as Orange.
    const DARK_THEMES = [
        [0x00FF00, 0xFFFFFF, 0xAAAAAA, 0x000000],
        [0xFF5500, 0xFFFFFF, 0xAAAAAA, 0x000000],
        [0xFFFFFF, 0xFFFFFF, 0xAAAAAA, 0x000000]
    ];

    // Variants for the white background (tertiary texts in dark gray).
    const LIGHT_THEMES = [
        [0x005500, 0x000000, 0x555555, 0xFFFFFF],
        [0xAA5500, 0x000000, 0x555555, 0xFFFFFF],
        [0x000000, 0x000000, 0x555555, 0xFFFFFF]
    ];

    // Colors selectable for the custom theme are listed in resources/settings/settings.xml (exact values
    // of the 64-color MIP palette); AppSettings.supportedColor() must accept the same values.
}

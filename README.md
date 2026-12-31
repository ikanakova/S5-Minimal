# S5 Minimal

A minimalist digital watch face for Garmin watches with MIP displays, inspired by the Suunto 5. Designed for reliability, battery life and readability.

<p align="left">
  <img src="docs/images/s5-minimal-enduro3-preview.png" alt="S5 Minimal on Garmin Enduro 3 - AI-generated illustration" height="280">
  <img src="docs/images/s5-minimal-green-dark.png" alt="S5 Minimal Green theme - Connect IQ simulator screenshot" height="280">
</p>

<sup><sub>*Left: AI-generated product illustration. Right: actual Connect IQ simulator screenshot.*</sub></sup>

## Features

- 12/24-hour time, date and battery ring.
- Three seconds modes: Off, Active mode only (default) and Always.
- Configurable data field: Steps, Body Battery, Heart rate, Distance, Notifications or None.
- Four themes: Green, Orange, Neutral Dark and Neutral Light.
- Energy-conscious design: one update per minute in low-power mode unless seconds are set to Always, no timers, sensor polling or background services.
- English and Czech localization.
- Settings via the Garmin Connect IQ mobile app.
- No advertisements, telemetry or network communication. See [Privacy](PRIVACY.md).

### Seconds modes

- **Off:** seconds are hidden.
- **Active mode only:** seconds are shown in active mode. This mode is controlled by the watch, not by the backlight; gestures, buttons and touch may not reliably activate it, and seconds may appear without user interaction.
- **Always:** seconds are also updated in low-power mode and may increase battery consumption. After selecting Always, restart the watch face to enable low-power seconds. Restarting after leaving Always also removes the unused partial-update callback.

## Compatibility

| Device | Validation |
|---|---|
| Garmin Enduro 3 (primary) | Simulator regression; versions 0.9.1 and 0.9.2 tested on a physical watch |
| Garmin fēnix 7 Pro | Simulator regression only |

**Version 0.9.3 (beta)** has been tested in the simulator. Physical-device validation of this version and battery measurements are still pending. A stable 1.0.0 release is planned after hardware validation.

## Documentation

- [Development, building and testing](docs/DEVELOPMENT.md)
- [Changelog](CHANGELOG.md)

## About the project

S5 Minimal is a personal hobby project originally created for my own use and shared freely with the community.

Active development, regular updates, technical support and compatibility with future Garmin devices are not guaranteed.

Developed with AI assistance under human-led design, testing and final decision-making. This project is not affiliated with or endorsed by Garmin or Suunto.

## License

Available under the [PolyForm Noncommercial License 1.0.0](LICENSE), a source-available license permitting independent noncommercial use, modification and distribution under its terms. See the license for full terms and exceptions.

The Saira fonts and derived bitmap fonts are separately licensed under the SIL Open Font License 1.1. Copyright 2016 The Saira Project Authors. See [font notices](licenses/FONTS.txt) and [font licenses](licenses/).

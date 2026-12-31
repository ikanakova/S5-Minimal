# Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

### 0.9.3 — seconds modes and stable seconds (publication pending)

#### Added

- Three seconds modes instead of the on/off setting: Off, Active mode only (default) and Always. Always also shows seconds in low-power mode and may increase battery consumption. If it is selected while the watch face is running, seconds appear in low-power mode after the next start of the watch face.

#### Changed

- Saved settings are converted once: seconds that were off stay off, seconds that were on become Active mode only.
- Active mode only and Off still run no code between the minute updates in low-power mode.

#### Fixed

- Seconds could appear on their own and stay frozen when the watch returned to low-power mode without telling the watch face, for example after a notification. They now appear only after a reported wake-up or once the display is seen to update every second.

#### Known limitations

- Active mode is controlled by the watch and is not strictly tied to the backlight. Some watches do not report a wrist gesture to watch faces while the gesture backlight is off, and can also become active without any user action. Seconds follow what the watch reports.

#### Validation

- Targeted simulator tests on both devices, including missing, delayed, repeated and unexpected system notifications. The new version has not yet been verified on a physical watch.

### 0.9.2 — energy efficiency and simplification

#### Changed

- Seconds are shown only while the watch face is active, for example after a wrist gesture, and hidden in low-power mode. They can still be switched off completely. Active mode is not strictly tied to the backlight.
- Four fixed themes replace the previous presets and the Custom theme: Green (default), Orange, Neutral Dark and Neutral Light.
- Saved settings are converted once: white backgrounds become Neutral Light, Custom colors matching a dark theme become that theme and other Custom configurations become Green.
- Less recurring work: no code runs between the minute updates in low-power mode, the battery ring is drawn without overlapping arcs, and layout and data are no longer checked or read repeatedly. The appearance is unchanged. Real battery consumption has not been measured yet.

#### Removed

- The Custom theme, its four color settings and the separate white background setting.
- Partial updates (`onPartialUpdate`) and the related power-budget handling.
- The `label-solid` font. It was needed only for color combinations that can no longer be selected.

#### Validation

- Targeted simulator tests on both devices. The new version has not yet been verified on a physical watch.

### 0.9.1 — public beta update
#### Changed

- The Olive theme is replaced by Green, which is now the default. Installations using Olive switch to Green automatically.
- The Custom theme offers 12 clearly distinguishable colors instead of 24. Yellow and Pink have new values, and Yellow Green replaces Olive.
- Saved colors that are no longer offered are replaced by the closest available color. If this would make text hard to read, black or white is used instead.

#### Fixed

- Labels in the Custom theme could appear broken on the watch display when the text and background colors were too close, for example dark gray on black. These labels now use a solid font variant.

#### Development tools

- The font generator creates and verifies the additional `label-solid` font.

#### Validation

- Simulator only: a regression of 116 scenarios per device before the color changes, followed by targeted tests of the colors, saved settings and rendering. One known check on fēnix 7 Pro still fails; it concerns an unspecified distance between the date and the battery ring and is unchanged from 0.9.0.
- The new colors and the corrected labels have not yet been verified on a physical watch.

### 0.9.0 — first public beta

The signed production package has been built and verified for both supported devices and published as *S5 Minimal (Beta)* in the Connect IQ Store. The same production application identity is planned for the stable 1.0.0 release.

#### Added

- Digital time with optional seconds, date, battery ring and one configurable data field.
- Olive, Orange and Neutral themes with optional white backgrounds, plus a Custom theme.
- English and Czech localization.
- Support for Garmin Enduro 3 (primary) and fēnix 7 Pro.
- Saira-derived bitmap fonts, original font inputs and their OFL licenses.
- Source code, privacy documentation and development tools under their respective licenses.

#### Fixed

- Minute data are refreshed immediately after returning to the watch face instead of waiting for the next minute change.

#### Development tools

- Read-only font verification, portable paths and SHA-256 checks of the TTF inputs.
- Explicit report output with destination validation and overwrite protection.
- Duplicate font selections are rejected; `fonts.xml` is regenerated only with `--all`.
- Existing launcher icons are protected from accidental overwriting.

See the [development tools documentation](tools/README.md) for details.

#### Validation

- Both devices built successfully with Connect IQ SDK 9.3.1, with no observed compiler warnings or errors. Package integrity and the manifest signature were independently checked.
- Enduro 3 simulator regression on earlier builds: 111 passed, 0 failed, 5 blocked. fēnix 7 Pro received basic simulator testing only.
- Physical-device validation is pending. The final independent audit found no confirmed runtime defects, but the full audit and simulator regression were not repeated on the production package.

See the [development guide](docs/DEVELOPMENT.md) for verification details and known limitations.

## Private development history

An earlier private beta (0.1.0-beta.1) used a different application identity and was never publicly released. Its exact source revision was not recorded. It is not part of the public release history.

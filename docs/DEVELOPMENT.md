# Development guide

Technical information for S5 Minimal 0.9.3. For a general introduction, see the [README](../README.md).

## Design and runtime behavior

S5 Minimal is a native Monkey C watch face. Design priorities, in order, are reliability, battery life, readability, aesthetics and pixel accuracy.

- In active (high-power) mode the system calls `onUpdate()` every second, typically for about ten seconds after a gesture or after returning to the watch face. In low-power mode it calls `onUpdate()` once per minute. Complication change notifications are subscribed only in active mode.
- Seconds have three modes, see [Seconds](#seconds).
- Data are refreshed once per minute, without custom timers, animations or per-second health, battery or settings reads. In active mode, Body Battery and heart rate are also refreshed when the system reports a change.
- The platform does not guarantee that the display content survives between updates, so every update draws the complete face. Texts, positions and the battery ring angle are computed only when their inputs change.
- Time uses a fixed digit grid and leading zeros in both 12-hour and 24-hour mode. The watch's system time format is respected. The space of the seconds stays reserved unless they are off, so the time never moves; without seconds the time is centered.
- Custom bitmap fonts derived from Saira use fixed, verified metrics.
- The battery ring grows counter-clockwise from 12 o'clock as remaining capacity increases.
- There are no accounts, servers, companion application, advertisements or telemetry. See [PRIVACY.md](../PRIVACY.md).

### Supported devices

| Device | SDK product ID | Display |
|---|---|---|
| Garmin Enduro 3 (primary) | `enduro3` | 280 × 280 |
| Garmin fēnix 7 Pro | `fenix7pro` | 260 × 260 |

Minimum declared Connect IQ API level: 4.2.0. Other devices are not supported.

### Data fields and localization

| Field | Source | Display |
|---|---|---|
| Steps | Activity monitor | Integer with thousands separator |
| Body Battery | System complication | 0–100 |
| Heart rate | System complication | 1–254 |
| Distance | Activity monitor | km or mi, following the system setting |
| Notifications | Device settings | Count only |
| None | — | No bottom field |

Distance is rounded to two decimals below 10, one decimal below 100 and whole units above. Unavailable or invalid values are displayed as `--`; valid zero values are displayed as `0`.

English uses a decimal point and comma thousands separator; Czech uses a decimal comma and space thousands separator. Date, field labels and settings strings follow the watch's system language. Cached texts may require a data change or watch face restart after changing the system language.

### Configuration

Settings are managed in the Garmin Connect IQ mobile app, not through an on-watch settings menu.

| Setting | Default |
|---|---|
| Theme | Green |
| Bottom field | Steps |
| Seconds | Active mode only |
| Battery ring | On |

Missing or invalid settings fall back to their individual defaults.

| Theme | ID | Primary | Secondary | Tertiary | Background | Dividers and ring track |
|---|---|---|---|---|---|---|
| Green | 0 | `#00FF00` | `#FFFFFF` | `#AAAAAA` | `#000000` | `#555555` |
| Orange | 1 | `#FF5500` | `#FFFFFF` | `#AAAAAA` | `#000000` | `#555555` |
| Neutral Dark | 2 | `#FFFFFF` | `#FFFFFF` | `#AAAAAA` | `#000000` | `#555555` |
| Neutral Light | 4 | `#000000` | `#000000` | `#555555` | `#FFFFFF` | `#AAAAAA` |

#### Settings stored by earlier versions

ID `3` was the Custom theme and must not be reused. When settings are loaded, never while drawing, former configurations are converted and stored once:

| Stored configuration | Theme |
|---|---|
| Green, Orange or Neutral with the white background | Neutral Light |
| Custom with a white background | Neutral Light |
| Custom with exactly the four colors of a dark theme | That theme |
| Any other Custom configuration | Green |
| Unknown theme ID | Green |

Since 0.9.3 the seconds mode is stored as `SecondsMode` (`0` Off, `1` Active mode only, `2` Always). A stored `ShowSeconds = false` becomes Off; `ShowSeconds` then returns to its default, so the conversion never runs again. Missing or invalid modes become Active mode only.

The former properties `ShowSeconds`, `LightBackground` and `ColorPrimary` to `ColorBackground` have no setting any more. They stay defined in `properties.xml` because the platform refuses to read undefined keys. Whether the platform keeps stored settings during an app update is outside the app's control.

### Seconds

| Mode | Active mode | Low-power mode |
|---|---|---|
| Off | Hidden | Hidden |
| Active mode only | Visible | Hidden |
| Always | Visible | Visible, updated by partial updates |

- **Always** uses `AlwaysSecondsView`, the only view with `onPartialUpdate()`. The system calls this method every second as soon as a view defines it, even if it returns immediately. Watch faces cannot replace their view while running (`switchToView()` throws an exception), so the view is chosen at startup. After selecting Always, seconds are shown in low-power mode from the next start of the watch face. After leaving Always, the method returns immediately until the next start.
- Partial updates redraw only the seconds inside a clip. If the system reports that the power budget is exceeded, seconds are hidden in low-power mode until the watch face restarts.
- **Lifecycle notifications are not reliable.** Garmin forum reports describe wrist gestures that never reach watch faces while the gesture backlight is off, a return from a phone notification without `onEnterSleep()`, and one full update per second in low-power mode. Therefore the reported mode alone does not make seconds visible: they appear at once when the visible face leaves low-power mode, otherwise only after full updates are seen to run every second. After a start or a return to the watch face this takes about one second.
- **Remaining limits:** the watch decides when active mode starts, also without a user action, and gives no reason. If the wake-up is not reported, seconds stay hidden. If the end of active mode is not reported while the face stays visible, the last seconds remain until the next full minute. Neither can be corrected without running code every second in low-power mode. Showing seconds without a reported wake-up was rejected, because one update per second can also occur in low-power mode and the seconds could freeze.

### Text rendering on MIP displays

Both devices use an ARGB2222 frame buffer: each color channel has only the levels `00`, `55`, `AA` and `FF`. Every color of the themes uses these levels. Anti-aliased text needs an intermediate level between the text and the background, so text must differ from the background by at least two levels in one channel. All themes meet this rule. A new color combination that does not, for example `#555555` on `#000000`, would break up the thin labels.

## Building

### Prerequisites

- [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) and the device files for the intended target. Releases 0.9.0 to 0.9.3 use SDK 9.3.1.
- Java runtime, as required by the SDK.
- Your own Connect IQ developer key. Keep it outside the repository and never commit signing keys.
- Node.js is needed only for development tools, not for ordinary watch face compilation.

Run the following examples from the repository root with the SDK tools available on `PATH`. Replace the example signing key path with your own.

### Windows (PowerShell)

```powershell
$key = 'C:\path\to\developer_key'
New-Item -ItemType Directory -Path bin -Force | Out-Null
monkeyc.bat -f monkey.jungle -d enduro3 -o bin/S5Minimal.prg -y $key -w
```

Start the Connect IQ simulator (`connectiq`), then run:

```powershell
monkeydo.bat bin/S5Minimal.prg enduro3
```

For fēnix 7 Pro, use `fenix7pro` in place of `enduro3` in both commands. For a multi-device Store package, use release mode with `-e -r` and omit `-d`:

```powershell
monkeyc.bat -f monkey.jungle -e -r -w -o bin/S5-Minimal-0.9.3.iq -y $key
```

### Linux (not yet verified for this project)

```sh
key="$HOME/path/to/developer_key"
mkdir -p bin
monkeyc -f monkey.jungle -d enduro3 -o bin/S5Minimal.prg -y "$key" -w
```

Start the simulator before running `monkeydo bin/S5Minimal.prg enduro3`. Use the corresponding device ID for fēnix 7 Pro. The release export flags are the same as on Windows.

For sideloading, a compiled `.prg` can be copied to the watch's `GARMIN/APPS` folder over USB using the standard Connect IQ procedure. This has not been validated on physical hardware for S5 Minimal.

## Development tools

The dependency-free Node.js tools in [tools/](../tools/) generate bitmap fonts and the launcher icon. They are not included in the compiled application. See [tools/README.md](../tools/README.md) for detailed usage and [font provenance](../tools/fonts/FONTS.md) for font sources.

```sh
node tools/generate-fonts.js --check        # read-only verification
node tools/generate-fonts.js --all          # regenerate all fonts and fonts.xml
node tools/generate-fonts.js --only small   # regenerate one font
```

The generated fonts are `time`, `day`, `small` and `label`. Regeneration checks the fixed metrics in `source/FontData.mc`; after localization changes, run `--check` to verify glyph coverage. Reproducibility was verified on Windows with Node.js v26.15.0.

## Testing and release verification

- **Version 0.9.3:** targeted simulator tests on both devices: the three seconds modes, conversion of older settings, changes while running, transitions between active and low-power mode, and the power-budget fallback. Isolated diagnostic builds withheld, delayed, repeated or added system notifications and simulated a return from an overlay in low-power mode. In the last case 0.9.2 kept frozen seconds on the display and 0.9.3 hid them. Apart from the seconds, the display is pixel-identical to 0.9.2.
- **Low-power cost per second (simulator, Watchface Diagnostics):** Off and Active mode only 6 µs, the same as 0.9.2; Always about 9,850 µs, close to 0.9.1. A view with an empty `onPartialUpdate()` measured 31 µs. These figures do not establish physical battery consumption.
- **Version 0.9.2:** targeted simulator tests on both devices: the four themes in both languages, conversion of older settings, settings changes while running, active and low-power transitions, minute to year transitions, 12-hour and 24-hour time, all data fields and battery levels from 0 to 100 %. Compared with 0.9.1, the date, time and field areas are pixel-identical for equal data; the battery ring differs by at most 6 isolated pixels on its outer edge. The tested builds were debug builds of the released source.
- **Recurring work, 0.9.1 → 0.9.2 (simulator):** callbacks per minute in low-power mode with seconds enabled 61 → 1; arc length drawn per update at 93 % battery 694° → 360°; memory used 20.5 → 17.3 kB on fēnix 7 Pro. These figures do not establish physical battery consumption.
- **Version 0.9.1:** 116 simulator scenarios per device before the color changes: Enduro 3 113 passed, 0 failed, 3 blocked; fēnix 7 Pro 112 passed, 1 failed, 3 blocked. The failed check concerns an unspecified distance between the date and the battery ring and is unchanged from 0.9.0. The color palette, saved settings, label rendering and seconds were then covered by targeted simulator tests on both devices.
- **Production package 0.9.0:** both devices built successfully on Windows with SDK 9.3.1, with no observed compiler warnings or errors. Package contents, SHA-256 integrity and the manifest's RSA-4096/SHA-256 signature were checked. A scan for selected personal-data patterns found no matches. Individual PRG signatures were not independently verified.
- **Enduro 3 (0.9.0):** 116 simulator scenarios on earlier builds of the same watch face code, including isolated diagnostic cases: 111 passed, 0 failed and 5 blocked. The regression included automated simulator scenarios, manual checks and visual review. Peak observed memory was 22.2 kB of 123.9 kB. No separate full simulator regression was performed on the signed production package.
- **fēnix 7 Pro (0.9.0):** successful builds and basic simulator testing; no comprehensive regression.
- **Development tools:** a 51-case portability and reproducibility test suite passed on Windows. Subsequent targeted tests covered the final tooling corrections. The full independent audit suite was not repeated after those corrections.
- **Independent reviews:** the final audit found no confirmed watch face runtime defects. AI-assisted implementation and audits were guided and reviewed by the project owner.

### Known limitations

- Versions 0.9.1 and 0.9.2 were used on a physical Enduro 3. Version 0.9.3 has not been verified on a physical watch, and fēnix 7 Pro has not been tested physically at all. Real battery consumption, display contrast and long-term stability remain unverified. Simulator memory and timing measurements do not establish physical battery consumption.
- Direct startup in low-power mode cannot be produced in the simulator; seconds stay hidden then until the updates are seen to run every second. This case and notification counts above 20 have not been verified.
- Mobile settings synchronization, real sensor values and missing-data behavior need hardware validation.
- In the tested Enduro 3 simulator, the activity monitor distance input behaved as meters despite its centimeter label. The watch face follows the API contract and converts distance from centimeters.
- Linux builds and font regeneration on other Node.js versions have not been verified.

See the [changelog](../CHANGELOG.md) for release history. The planned stable 1.0.0 release will follow physical-device validation.

# Development guide

Technical information for S5 Minimal 0.9.1. For a general introduction, see the [README](../README.md).

## Design and runtime behavior

S5 Minimal is a native Monkey C watch face. Design priorities, in order, are reliability, battery life, readability, aesthetics and pixel accuracy.

- Data are refreshed once per minute, without custom timers, animations or per-second health, battery or settings reads.
- Time uses a fixed digit grid and leading zeros in both 12-hour and 24-hour mode. The watch's system time format is respected.
- Optional seconds use partial updates in low-power mode. If the platform reports a power-budget violation, low-power seconds are suppressed until the watch face restarts. Their layout space remains reserved, and seconds remain available in high-power mode.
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
| White background (preset themes) | Off |
| Custom primary | `#AAFF55` |
| Custom secondary | `#FFFFFF` |
| Custom tertiary | `#555555` |
| Custom background | `#000000` |
| Bottom field | Steps |
| Seconds | On |
| Battery ring | On |

The presets are Green, Orange and Neutral. The Custom theme provides four independently configurable color roles, each selected from 12 MIP colors. The separate white-background setting is not used by Custom. Missing or invalid settings fall back to their individual defaults.

The theme is stored as a numeric ID. ID `0` was Olive up to 0.9.0 and is Green in later builds, so existing installations with this ID change color without any migration. Olive is no longer available.

| Custom color | Value | Custom color | Value |
|---|---|---|---|
| Black | `#000000` | Yellow | `#FFFF55` |
| Dark Gray | `#555555` | Pink | `#FF0055` |
| Silver | `#AAAAAA` | Green | `#00FF00` |
| White | `#FFFFFF` | Yellow Green | `#AAFF55` |
| Red | `#FF0000` | Blue | `#0055FF` |
| Orange | `#FF5500` | Cyan | `#00FFFF` |

Colors are stored by value. Values offered only up to 0.9.0 are replaced when settings are loaded, never while drawing:

| Former color | Replacement |
|---|---|
| Coral | Red |
| Amber, Brown | Orange |
| Yellow `#FFFF00` | Yellow |
| Magenta, Pink `#FF55AA` | Pink |
| Olive, Lime | Yellow Green |
| Dark olive | Dark Gray |
| Mint, Teal, Sky blue | Cyan |
| Navy, Purple, Violet | Blue |

If a replacement would reduce a readable text to a contrast below 2:1, black or white is used. The new values are stored once. Setting keys and types are unchanged, but whether the platform keeps stored settings during an app update is outside the app's control.

### Text rendering on MIP displays

Both devices use an ARGB2222 frame buffer: each color channel has only the levels `00`, `55`, `AA` and `FF`. Anti-aliased text needs an intermediate level between the text and the background. When every channel of the two colors is at most one level apart (for example `#555555` on `#000000`), the thin labels use the `label-solid` font, which has the same metrics but only fully opaque pixels. The font is selected when settings are applied, not while drawing. The presets never need it.

## Building

### Prerequisites

- [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) and the device files for the intended target. Releases 0.9.0 and 0.9.1 use SDK 9.3.1.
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
monkeyc.bat -f monkey.jungle -e -r -w -o bin/S5-Minimal-0.9.1.iq -y $key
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

The generated fonts are `time`, `day`, `small`, `label` and `label-solid`. Regeneration checks the fixed metrics in `source/FontData.mc`; after localization changes, run `--check` to verify glyph coverage. Reproducibility was verified on Windows with Node.js v26.15.0.

## Testing and release verification

- **Version 0.9.1:** 116 simulator scenarios per device before the color changes: Enduro 3 113 passed, 0 failed, 3 blocked; fēnix 7 Pro 112 passed, 1 failed, 3 blocked. The failed check concerns an unspecified distance between the date and the battery ring and is unchanged from 0.9.0. The color palette, saved settings, label rendering and seconds were then covered by targeted simulator tests on both devices.
- **Production package 0.9.0:** both devices built successfully on Windows with SDK 9.3.1, with no observed compiler warnings or errors. Package contents, SHA-256 integrity and the manifest's RSA-4096/SHA-256 signature were checked. A scan for selected personal-data patterns found no matches. Individual PRG signatures were not independently verified.
- **Enduro 3 (0.9.0):** 116 simulator scenarios on earlier builds of the same watch face code, including isolated diagnostic cases: 111 passed, 0 failed and 5 blocked. The regression included automated simulator scenarios, manual checks and visual review. Peak observed memory was 22.2 kB of 123.9 kB. No separate full simulator regression was performed on the signed production package.
- **fēnix 7 Pro (0.9.0):** successful builds and basic simulator testing; no comprehensive regression.
- **Power-budget handling:** the genuine callback and suppression of low-power seconds were exercised in an isolated diagnostic build using artificial workload. That diagnostic code is not part of the production watch face.
- **Development tools:** a 51-case portability and reproducibility test suite passed on Windows. Subsequent targeted tests covered the final tooling corrections. The full independent audit suite was not repeated after those corrections.
- **Independent reviews:** the final audit found no confirmed watch face runtime defects. AI-assisted implementation and audits were guided and reviewed by the project owner.

### Known limitations

- Physical-device validation, real battery consumption, display contrast and long-term stability remain unverified. Simulator memory and timing measurements do not establish physical battery consumption.
- Direct startup in low-power mode and notification counts above 20 have not been verified.
- Mobile settings synchronization, real sensor values and missing-data behavior need hardware validation.
- In the tested Enduro 3 simulator, the activity monitor distance input behaved as meters despite its centimeter label. The watch face follows the API contract and converts distance from centimeters.
- Linux builds and font regeneration on other Node.js versions have not been verified.

See the [changelog](../CHANGELOG.md) for release history. The planned stable 1.0.0 release will follow physical-device validation.

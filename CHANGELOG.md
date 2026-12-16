# Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

### 0.9.0 — first public beta (publication pending)

The signed production package has been built and verified for both supported devices. Publication as *S5 Minimal (Beta)* in the Connect IQ Store is pending. The same production application identity is planned for the stable 1.0.0 release.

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

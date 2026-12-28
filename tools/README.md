# S5 Minimal development tools

Dependency-free Node.js scripts that generate and verify the bitmap fonts and the launcher icon of the watch face. These are development tools only. They are outside the Connect IQ source and resource paths and are not compiled into the application.

| File | Purpose |
|---|---|
| `generate-fonts.js` | Generates or verifies `resources/fonts/*.fnt`, `*.png` and `fonts.xml`; verifies the constants in `source/FontData.mc` |
| `make-icon.js` | Generates `resources/drawables/launcher_icon.png` |
| `measure.js` | Prints TTF metrics of the font inputs (diagnostics only) |
| `ttf.js`, `png.js` | Minimal TrueType reader/rasterizer and PNG encoder/decoder used by the scripts above |
| `fonts/` | Approved Saira TTF inputs, their OFL license texts and attribution (`fonts/FONTS.md`) |

## Prerequisites

- Node.js. No npm packages are required, and nothing needs to be installed.
- Verified with Node.js v26.15.0 on Windows. Other versions and Linux have not been verified.

## Paths

Default paths are resolved relative to the script location, so the scripts work from any working directory:

- project root: the parent directory of `tools/`
- font inputs: `tools/fonts/`

Explicit overrides are supported. Relative override paths are resolved against the current working directory.

| Option | Scripts | Meaning |
|---|---|---|
| `--project <dir>` | `generate-fonts.js`, `make-icon.js` | Project root to verify or write |
| `--fonts <dir>` | `generate-fonts.js`, `measure.js` | Directory containing the TTF inputs |
| `--report <file>` | `generate-fonts.js` (write modes only) | Also write the verification report to a new file (see [Report file](#report-file)) |
| `--out <file>` | `make-icon.js` | Explicit icon output file (not combined with `--project`) |
| `--force` | `make-icon.js` | Allow overwriting an existing icon |

Paths containing spaces or non-ASCII characters are supported. Quote them on the command line.

## Verifying the generated assets (read-only)

Windows (PowerShell or cmd):

```text
node tools\generate-fonts.js --check
node "C:\path with spaces\garmin-watchface\tools\generate-fonts.js" --check --project "D:\Projekty\Hodinky čeština"
```

Linux/macOS:

```sh
node tools/generate-fonts.js --check
node tools/generate-fonts.js --check --project "/home/user/hodinky čeština" --fonts "/opt/fonts/saira"
```

`--check` is strictly read-only. It creates, overwrites and deletes nothing, not even a report. The report goes to standard output.

The check covers the following:

- TTF input checksums.
- `.fnt` text with line endings normalized, so CRLF and LF are equivalent.
- `.fnt` metadata, glyph coverage and atlas bounds.
- Decoded PNG pixels. Equivalent PNG encodings pass; changed pixels fail.
- Atlas dimensions.
- `fonts.xml` entries and referenced files.
- `FontData.mc` constants.
- The decimal and thousands separator glyphs required by the English and Czech strings.

Exit codes: `0` all checks passed, `1` verification failed, `2` usage error, `3` internal or input error, for example a missing TTF.

## Regenerating fonts

Run regeneration only when a font change has been approved. Verify the result with `--check` afterwards.

```text
node tools/generate-fonts.js --all                 # all fonts and fonts.xml
node tools/generate-fonts.js --only label          # selected fonts only (comma separated: time,day,small,label,label-solid)
node tools/generate-fonts.js --all --report out/font-report.txt
```

Behaviour of the write modes:

- All fonts are always built in memory, and every check runs first.
- Files are written only if all checks pass. The files written are the selected `.fnt` and `.png` files, plus `fonts.xml` with `--all`.
- `fonts.xml` is written only in explicit `--all` mode. `--only` never writes it, even when all font names are listed. In `--only` mode `fonts.xml` is verified instead.
- `--only` accepts each font name at most once. A duplicate name, for example `--only time,time`, is a usage error (exit `2`), and nothing is written.
- Fonts that are not selected are verified, not written.
- Generated `.fnt` and `fonts.xml` files use LF line endings.
- `source/FontData.mc` is maintained by hand and is never written. When the generator reports a constant mismatch, update the file manually and run `--check` again.
- If the label strings in `resources*/strings/strings.xml` gain new characters, regenerate both label fonts with `--only label,label-solid`.
- `label-solid` contains the same glyphs, atlas layout and metrics as `label`, reduced to fully opaque pixels (at least 1/3 coverage).

### Report file

`--report <file>` writes the same report that is printed on standard output to a new file:

- The destination must not exist. An existing file or directory is never overwritten; the run stops with exit `2`.
- The destination must not be a generator input or output: the TTF inputs, the strings resources, `source/FontData.mc`, `resources/fonts/fonts.xml` or any `.fnt`/`.png` font file. This applies even if that file is currently missing. Different spellings of the same path, for example in a different letter case on Windows, are detected. Such a destination is rejected with exit `2`.
- Missing parent directories are created.
- The destination is validated at startup. The report file is created before any font file is written. If its directory or the file cannot be created, the run stops with exit `3` and no font file is written.
- Rejected destinations are reported with an `ERROR:` message on standard error.
- The report is also written when verification fails (exit `1`). In that case it ends with `Nothing written.`

## Regenerating the icon

The icon is never overwritten without `--force`:

```text
node tools/make-icon.js                                 # fails with exit 1 if the icon already exists
node tools/make-icon.js --force                         # overwrites resources/drawables/launcher_icon.png
node tools/make-icon.js --out "/tmp/icon test/launcher_icon.png"
```

Exit codes: `0` written, `1` output exists or cannot be written, `2` usage error.

## Reproducibility

With the approved TTF inputs, `--all` reproduces the approved font assets byte for byte, and `make-icon.js` reproduces the approved icon byte for byte. This was verified with Node.js v26.15.0 on Windows. PNG output depends on the `zlib` deflate implementation bundled with Node.js. If another Node.js version produces different PNG bytes, the decoded pixels must still be identical, and `--check` verifies exactly that.

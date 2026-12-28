# Saira font inputs

These files are the unmodified source fonts used by `../generate-fonts.js` to produce the bitmap fonts in `resources/fonts` (`time`, `day`, `small`, `label`, `label-solid`). They are development inputs only and are not compiled into the application.

| File | Family / style | Version | Size (bytes) | SHA-256 |
|---|---|---|---:|---|
| `SairaExtraCondensed-Light.ttf` | Saira ExtraCondensed Light | 0.072 | 95116 | `c0084b0e163ec7369938d6e5122d648aa719b902029728da953b78de11845856` |
| `SairaCondensed-Regular.ttf` | Saira Condensed Regular | 0.072 | 95068 | `8f26edd9f227794818b66f936037dc35bd22674b287087d5d19a93d554d9a6f6` |

The generator refuses to write output if either file does not match these checksums.

## Attribution and license

Copyright 2016 The Saira Project Authors (omnibus.type@gmail.com), with reserved font name "Saira". Designer: Hector Gatti with collaboration of the Omnibus-Type team. Vendor: Omnibus-Type.

Both fonts are licensed under the SIL Open Font License, Version 1.1. The license texts are `SairaExtraCondensed-OFL.txt` and `SairaCondensed-OFL.txt` in this directory. They are byte-identical to the copies in `licenses/`, which also cover the derived bitmap fonts shipped with the application.

The TTF files are redistributed unmodified. The derived bitmap fonts use neutral names (`time`, `day`, `small`, `label` and `label-solid`) and do not use the reserved font name.

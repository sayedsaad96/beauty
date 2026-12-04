# Bundled fonts

The Android app bundles these fonts; nothing is downloaded at runtime. Each
file is the unmodified upstream file under the SIL Open Font License 1.1, and
the license text sits beside this file. Replace a font only with the upstream
file and update its SHA-256 here.

## IBM Plex Sans Arabic (400, 500, 600, 700)

Source: `ofl/ibmplexsansarabic` in [google/fonts] at commit `702964cf`.
Copyright 2019 IBM Corp. Reserved font name "Plex".

| File | SHA-256 |
|---|---|
| `IBMPlexSansArabic-Regular.ttf` | `6f611412270a132bbac838da9259d4c68569b4175f3b3b8fa3fa36a30b56dab9` |
| `IBMPlexSansArabic-Medium.ttf` | `b8363ab9f733dfa4f8e96b8b2102c24b5cf4110fb96d1d3d9a9412f6fb49cf74` |
| `IBMPlexSansArabic-SemiBold.ttf` | `597bd5502e5997be4414e4c9c88834b30ff3784250c84f20bce2b20e53ebd467` |
| `IBMPlexSansArabic-Bold.ttf` | `691e0c891a38637ae6bbdb69700f8042cb0724a137bee615068ffdb92244f61f` |

## Amiri (400, 700)

Source: `ofl/amiri` in [google/fonts] at commit `c29af71b`.
Copyright 2010-2022 The Amiri Project Authors.

| File | SHA-256 |
|---|---|
| `Amiri-Regular.ttf` | `ab391c4147d054c48976e98322ad0eefe1427aa0e0502a12a4c75d80a70cfcd7` |
| `Amiri-Bold.ttf` | `cfccb794268e7d573d857e6d6a67f89cf8a053e8ffd85dfa0c8ec1bb36fc4827` |

## Cormorant Garamond (600)

[google/fonts] ships this family as a variable font only, so the app bundles
the static 600 instance served by the Google Fonts CSS API for
`family=Cormorant+Garamond:600` (v21). The license text is
`ofl/cormorantgaramond` in [google/fonts] at commit `28bc5f04`.
Copyright 2015 the Cormorant Project Authors.

| File | SHA-256 |
|---|---|
| `CormorantGaramond-SemiBold.ttf` | `d1af0ea1094f009574b87365cd57b3fe28edff002e1a261cf45ab82b8b0a2b1d` |

[google/fonts]: https://github.com/google/fonts

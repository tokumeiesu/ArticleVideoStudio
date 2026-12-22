# AVS 00.950: scope of upstream acknowledgments

This document records provenance; it does not grant a license for the AVS application or change the terms of existing distributions.

- **[FilmCraft 0.21.1](https://github.com/storytold/filmcraft/tree/v0.21.1):** caption excerpts and AVS integration. The upstream MIT/Apache-2.0 terms and notices remain attached to the upstream portions.
- **[PhotoCraft 0.24.6](https://github.com/storytold/photocraft):** vendored engine components and AVS integration. Original code notices remain; models, fixtures and ICC profiles require separate asset-level provenance.
- **[JIZURA 0.14.0](https://github.com/852wa/JIZURA):** planner reference and bundled integration. The upstream MIT notice, font OFL notices and mp4-muxer MIT notice are separate. The matching embedded muxer and the provenance of generated style assets are not yet confirmed.

This attribution note is not a complete application source release. Unresolved terms must be confirmed before redistributing the affected components.

## Asset notes

- FilmCraft: the gradient definition shares the start color, end color and angle fields with v0.21.1. The AVS file also has an offset field; the complete declaration is not identical. The origin of the added field is not asserted here.
- PhotoCraft-related test PSDs: test use and exact file identities were checked. The PSDs are not granted a redistribution license by the library notice. The ICC source attribution records CC0-1.0, but the current two profiles differ from the checked upstream file candidates. The converted face model has a separate BSD-3-Clause notice; the corresponding upstream snapshot and conversion need verification.
- JIZURA: bundled planner assets and the separate AVS MP4 export route are distinct. The [mp4-muxer v5.2.2 MIT notice](https://github.com/Vanilagy/mp4-muxer/blob/v5.2.2/LICENSE) matches the notice collected for review; the actual implementation supplying the call inside the bundled HTML has not yet been established. Generated style assets remain under provenance review.

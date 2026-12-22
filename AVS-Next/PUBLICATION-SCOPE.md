# AVS Next 00.950 — source publication staging

This directory is the AVS Next 00.950 source snapshot, not a binary release. AVS original portions are intended for GPL-3.0-only where the scope is confirmed; see Docs/licensing/SCOPE.md and Docs/licensing/GPL-3.0-only.txt. This statement is not a relicensing of the whole tree. Third-party terms, copyright notices, and original license texts are retained in place.

- FilmCraft v0.21.1: upstream caption types and appearance properties, AVS adjustments, upstream MIT/Apache notices under Docs/VendorFilmCraftCaption944.
- PhotoCraft v0.24.6 and craft-libs 5645472602bd6021c93542c3706c83d58ee1795d: separate vendor terms; two ICC profiles CC0 and face weights BSD-3-Clause with original notice.
- JIZURA 0.14.0 at 46a33b7efda08eab72c14e458394f6350959a798: MIT source and attribution retained in Docs/JizuraUpstream. Baked style cards derived through documented rendering. Source HTML has references to an upstream MP4 supplier not present as its original byte sequence; this is not a claim of redistribution of that supplier.
- Niji tracker packaged source: model bundles correspond to the official Apache-2.0 downloads; tracker, MediaPipe C API headers, modified headers and toolchain recipes retain their separate notices. Remaining adapters/recipes and fetched dependencies are to be resolved before release.
- Python Packaging 25.0 is the separate embedded archive and retains its own upstream Apache/BSD texts; no license is inferred from this draft for any wrapper.

Only previously generated verification logs are removed from the local source staging; functions and tracked materials were not replaced, omitted or patched. The original manager inventory still identifies its original release tree, not this public staging layout.

# Next 00.633 — KRA import

File → KRAをインポート… in the existing modeling dock. Import runs in an isolate, then commits a single new INX asset/placement via create_puppet_placement606 after the revision, transport and folder checks. Source is read-only. No external Krita/CLI installation or extraction.

Supported subset: native Krita VERSION 2, RGBA8, 64×64 tiles, raw BGRA and LZF planar BGRA, normal paint layers with opacity and visibility, full-opacity normal nested groups, signed tile and paint-layer offsets, tight alpha bounds including off-canvas pixels, empty transparent layers. sRGB assumed for supported profile names; no ICC transformation. Unsupported masks, special blends, animation streams, nontransparent default pixels and other color modes are rejected rather than flattened. Archive limit 128 MiB, 512 nodes, 32 group levels, 4096 tiles/layer, 4096² crop, 256 MiB decoded crop budget, existing ZIP reader limits also apply. Krita-specific metadata such as locks, collapse state and original UUIDs is not imported. No KRA export.

Reference: bundled nijigenerate io/kra.d and its pinned kra-d parser (6a0bd415c2bb948e4414e9e3b9d2113f1bf21e42); Krita kis_tile_compressor_2.cpp/.h and kis_lzf_compression.cpp for wire format (independent implementation). Synthetic fixture tests are not real Krita application round trips. Flutter SDK absent in packaging environment.

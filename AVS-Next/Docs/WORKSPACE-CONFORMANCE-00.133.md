# SharedDecodedFrames

Overlapping identical render requests share both readback and image decode. Consumers own independent cloned ui.Image handles; original disposed after all acquisitions settle. Metadata excludes RGBA. No completed-frame cache or native zero-copy. Flutter tests not run without SDK.

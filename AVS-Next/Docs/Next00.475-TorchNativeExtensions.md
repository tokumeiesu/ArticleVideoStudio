# Next00.475 Torch native extension wheel preparation

The existing desktop embedded CPython and verified fixed torch bundle remain the base. The existing PyTorch dependency-wheel setup dialog accepts an optional `[extensions]` section after the ordinary pure custom-node requirements. All extension entries must be explicit `package==version` pins, including their active dependencies not provided by the fixed base. Example structure (placeholders, not an installable music model):

```text
custom-node-package==<version>
[extensions]
native-dependency==<version>
additional-dependency==<version>
```

The plan selects compatible PyPI wheel tags for the actual desktop ABI, validates fixed dependency metadata, presents both locks for approval, streams downloads with SHA-256 and size verification, checks archive contents and actual wheel metadata, and publishes the combined lock only after both groups validate. No pip, source builds, direct URLs, unpinned versions, extras, replacement of the fixed torch stack, `.pth` or startup hooks. Standard wheel CLI scripts are skipped, other `.data` layouts are unsupported. Existing pure-only locks remain compatible. Limits for extension wheels: 64 packages, 256 MiB per archive, 1 GiB compressed aggregate, 2 GiB expanded and 60,000 entries. These are dependency wheel limits, not model size limits.

Before approved execution the lock and wheel files are verified again. Native wheels are extracted into job-owned scratch and made available to the fixed torch interpreter before torch import. The existing pure custom node remains the graph entry. The execution plan and consent include the extension lock. Scratch cleanup is owned by the Flutter child-process lifecycle after the worker exits (including on Windows). This is lifecycle separation, not a security sandbox. No changes to external ComfyUI policy, dock layout, native generator, or frame interpolation.

Tests: offline fixture HTTP/index, actual host C extension compiled into an ABI-tagged wheel, actual host PyTorch AUDIO processing, WAV PCM verification, rejection of altered wheel, missing dependency, traversal, namespace collision, startup hooks, unapproved/changed lock. Fixed private torch initialization is substituted in the native extension integration test; model inference and production installation on Windows/macOS/Linux are not claimed. No CUDA or mobile runtime support added. ACE-Step, YuE2, MiniMax-Music3, HeartMuLa and Stable Audio need their own actual dependencies, adapters and model files; standard ComfyUI runtime is still incomplete. Flutter/Rust SDKs unavailable.

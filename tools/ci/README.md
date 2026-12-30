# AVS Next GitHub-hosted builds

Open **Actions → AVS Next (5 OS) → Run workflow**. Select **all** to
run independently on Windows, Linux, and Apple runners; individual targets
can be selected to retry just one build. The workflow calls the ordinary
`AVS-Next/Tools/build.py` entry point and does not depend on Universal
Manager, an attached Windows PC, or a private Apple SDK.

| Target | Hosted image | Artifact file |
| --- | --- | --- |
| Windows x64 | windows-2022 | NSIS installer |
| Linux x64 | ubuntu-24.04 | AppImage |
| Android ARM64 and x64 | ubuntu-24.04 | APK |
| macOS | macos-26 | DMG |
| iOS ARM64 device | macos-26-intel | IPA marked RESIGN-REQUIRED |

Download a successful job's artifact for its package, SHA-256, and build
receipt. The receipt must match the checked-out source manifest and emitted
file; a skipped package is a job failure. Other targets continue after an
individual target fails.

Windows uses Visual Studio 2022 because the current WebView plugin still uses the experimental coroutine header rejected by MSVC 18. This does not modify the plugin.

These are CI candidates, not releases, and build success is not runtime
validation. iOS must be re-signed and provisioned before installation.
Android isn't Play Store-signed; macOS output isn't notarized. No release,
store upload, certificate, or distribution signing secrets are used. Confirm
licenses, package contents, distribution eligibility and real-device operation
separately before promoting an artifact.

CI artifacts identify the checkout commit in the artifact name and the
checkout source manifest in the receipt. Test maintenance on main does
not change or replace historical GitHub Release packages or tags.

# AVS 1.0.0 build 1006: optional Play Diffusion
The standard Android build (including GitHub distribution) still provides the bundled APK. Windows, Linux, macOS and iOS are unchanged by this Play route. Models are not executables and remain in the existing model setup flow.
For an isolated local Android App Bundle build, open PowerShell with the supported Android/Flutter toolchain. Opt in only for this process, set the actual application ID already registered in your Play Console, then run the normal Android source build:
```powershell
$env:AVS_ANDROID_DISTRIBUTION = 'play'
$env:AVS_ANDROID_PLAY_APPLICATION_ID = '<your verified Play Console application ID>'
$env:AVS_ANDROID_PLAY_BUNDLETOOL = '<absolute path to official pinned bundletool JAR>'
python -B Tools/build.py android
```
This is an unsigned local candidate, not production signed, uploaded, or cleared for Play. A standard Manager will show the build candidate; the AAB path is marked PLAY LOCAL CANDIDATE in the log. Closing this PowerShell restores the standard environment. Do not use this submission route with a guessed application ID, reused build code, or debug credentials.
The optional feature uses Play Feature Delivery, not a third-party .so download. Test actual download, cancellation, relaunch and native inference via official bundletool local testing and a Play internal test before release, with an ARM64 16 KiB configuration where available. The stock build keeps existing GPU capability constraints: it does not invent x64 Diffusion support.
Official reference: https://developer.android.com/guide/playcore/feature-delivery/on-demand

# Next 00.491 — Desktop WebView

Exact base: Next00.490-ManagerHandoff. No change to embedded Python ABI or backend code.

- Replaces the single ComfyUI WebView dependency with pinned `webview_all: 1.5.5`, using Windows WebView2, Linux WebKitGTK 4.1, Android WebView and Apple WKWebView. All targets stage the same Dart GUI. No external browser launch. The change also affects the three previously supported platforms: their actual builds must be checked again.
- The existing static preview, official backend, approved custom-node and Manager launch paths all present the same `ComfyWebView491` widget. Its owned session is explicitly closed on removal, URI change, load failure or timeout; generation checks reject late completions. It accepts only the exact internal IPv4 loopback HTTP origin in navigation callbacks. The HTTP preview checks do not follow redirects. These controls are not a sandbox for subresources, JavaScript, or Python; external popup/download behavior and complete navigation enforcement need device testing.
- Linux builder checks `pkg-config --exists webkit2gtk-4.1`; if missing, selects apt/dnf/pacman and invokes the OS package manager with administrator authorization (pkexec when not root), then checks again. Unsupported distributions, unavailable authorization, or failed installs stop the build. Windows needs installed WebView2 Runtime; this update supplies an error hint, not its automatic installer. macOS generated runner minimum is raised to 11 if lower, never lowered. The package requires Android API 24+ / iOS 14+; existing iOS adapter uses 16.0, Android native library targets 24. No arbitrary Python/GPU environment changes.
- Linux's native GTK overlay is not a Flutter texture. Floating dock overlap, clipping, scroll, focus and touch behavior require testing; do not certify equivalence to Desktop. The official GUI's actual functionality depends on the real upstream backend, still not runtime verified. Mobile backend remains unconnected.

## Verification

SDK-free Python: 7 new test cases, 116 existing ComfyUI tests, and Android/Apple local-network adapter staging script. Tests cover package selection, authorization/recheck, failure, deployment minimum and byte-identical common GUI staging for five targets. Existing tests use fixtures. `Flutter/test/comfy_webview491_test.dart` adds two origin-policy tests (not run without Flutter SDK). No `flutter pub get`, compilation, actual WebView rendering, OS package installation, upstream ComfyUI inference or real Manager execution was tested here.

Reproduce Python tests from source root with `PYTHONPATH` containing `Flutter/assets/embedded_python`, its `Packaging-E11c-25.0.zip`, and `Tests` (in that order), use `python -BP Tests/comfy_webview491.py`. The `-P` avoids a legacy test/production module name collision.

References: https://pub.dev/packages/webview_all/versions/1.5.5 ; https://abandoft.github.io/webview_all/getting-started/platform-setup/ ; https://abandoft.github.io/webview_all/guides/controller/ .

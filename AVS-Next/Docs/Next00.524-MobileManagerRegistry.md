# Next00.524 — Mobile Manager Registry

## Changes

Android and experimental iOS Manager sessions may load explicitly approved enabled Registry/GitHub nodes. The existing Manager setup action resolves the official, Manager and enabled-node requirements together. Manager-only and Manager+Registry candidates use distinct persistent cache directories (`mobile-manager-closure515` and `mobile-manager-registry-closure524`). Combined mode requires both flags and `manager_registry524: true`; the receipt binds the selected node hashes, source/frontend identity, target ABI and dependency inventory. Node version or selection changes invalidate the combined candidate. The existing Manager auto-update setting rebuilds it after changes; with no enabled nodes the Manager-only mode is selected. Both approvals are required before loading nodes. Node files and dependencies are copied into the private session, not executed from the shared store. The Manager session's model directory stays isolated. No SDK or Windows-native Android build changes.

## Verification

Nine new host tests cover independent caches, changed/disabled nodes, dependency conflict, explicit approval, iOS target, actual concatenated Python sources (within the existing transfer limit), and simultaneous Manager/node imports and authenticated HTTP and WebSocket calls in fixture Android and iOS execution paths. The previous 31 regression scripts (311 unittest cases) passed. These are host tests, not an official ComfyUI/model run. Initial fixture failures from simulated platform identity, missing Path import, and a deliberately non-importable test wheel were corrected before retesting.

## Limits

No Flutter, Android APK or iOS IPA build, device execution, signing, or real model/GPU inference was performed. Manager's own Git/pip behavior and new installs are still only partially supported; its runtime could refuse a node even if it is on the whitelist. Manager model store remains isolated and iOS transfer back is not wired. iOS still seals the persistent interpreter after complete stop; Manager park/resume remains disabled because not all background work can be tracked. No Python reinitialization or arbitrary model size cap was added. Full compatibility is not asserted.

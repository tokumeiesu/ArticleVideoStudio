# Wayland picker and first frame
Portal user cancellation, portal reply timeout, and failure to get a video
frame after consent are different outcomes. The helper enforces an eight-second
first-frame deadline only after the portal returns an approved PipeWire source.
AVS waits for helper stderr briefly before presenting a failure. The camera,
whole display and wider scopes are never selected automatically. This does not
change availability of an actual Wayland compositor or the portal picker.

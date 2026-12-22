# Portable ImageStitch
Use the shared ComfyUI workspace to combine two single RGB images left, right,
up or down without resizing. The bounded built-in path follows upstream
centering, gap rounding and color rules. Automatic Lanczos matching with two
inputs is not admitted to the portable path; it is never approximated silently.

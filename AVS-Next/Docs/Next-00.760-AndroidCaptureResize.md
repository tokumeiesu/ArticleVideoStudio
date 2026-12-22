# Android selected-app capture during geometry change
The MediaProjection adapter now binds pixel data to its ImageReader generation. Rotation or selected app bounds changes discard frames from the former reader even when its pixel copy is still running. Session stop/restart also invalidates older generations. The existing capture UI and system approval flow are unchanged.

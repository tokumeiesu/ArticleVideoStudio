# AVS Next 00.879: Blender Viewport Tools and four workflows

- GPU viewport: neutral gray solid faces regardless of selection, selection indicated by placement origin and Outliner. View-only zoom 0.05–8 with mouse wheel, on-screen zoom/pan handles, standard middle-button orbit/pan/zoom and trackpad pan/zoom. Camera output uses its existing separate path.
- Tool shelf: nine Blender Object-mode entries on the supported object workflow; combined transforms use a choose-tool menu. Freehand annotations are temporary and view-specific. Measure takes two actual GPU scene surface points, independently of selection and 3D cursor. Click or tap; Ctrl gives vertex snapping where available. Delete clears; no angle/thickness or annotation document persistence. Mesh edit adds edge-slide and long-press select/box group. Not all Blender tools or flyouts are implemented.
- Object transform clear controls in Properties, object context menu, and Alt+G/R/S all reuse the scene pose command. Only the selected base channel changes; animation and mesh data are left alone.
- Geometry: Set Position constant XYZ and Flip Faces, with materials/UV winding preserved. No general field links.
- Sculpt: Face Sets visibility operations and H, Shift+H, Alt+H in sculpt mode. Editing session only.
- Materials: Separate Color RGB with independent R/G/B sockets in live GPU and bake. No HSV/HSL separate node mode.
- Physics: optional collision dimensions measured from each unmodified model at bake start; sphere uses outer radius, box uses floor-normal support distance. Analytic Bake to Keyframes only, not live rigid-body contact.

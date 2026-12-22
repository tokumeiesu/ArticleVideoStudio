# AVS Next 00.895: Standard 3D Primitives

New Blender-style UV spheres and cylinders use the Blender default segment counts. Icosphere is now available; cone and torus preserve their original density but expose logical faces. New spherical and toroidal surfaces use smooth shading, and cylinder/cone sides smooth without softening the cap rim. Existing saved meshes and schema-1 defaults are unchanged on load. Rendering stores triangles with logical face grouping where applicable. Reference: https://docs.blender.org/manual/en/4.1/modeling/meshes/primitives.html .

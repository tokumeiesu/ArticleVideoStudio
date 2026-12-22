# Geometry Nodes: point distribution, instances and realization

Reference: the supplied Blender 5.4 Alpha source snapshot (5192fc68e7a5496bbb1892722459146870dbc61c), specifically node_geo_mesh_to_points.cc, node_geo_distribute_points_on_faces.cc, node_geo_instance_on_points.cc and node_geo_realize_instances.cc. AVS independently implements the bounded subset below.

1. In a mesh's Geometry Nodes graph, connect a mesh to Mesh to Points (Vertices) or Distribute Points on Faces (Random). Random samples triangle area with deterministic density and seed; the point sequence is reproducible in AVS, not Blender's exact scatter.
2. Connect those points to the Points socket of Instance on Points; connect a small Cube or another mesh to its second socket. Rotation and scale are editable; mesh and point data remain separate, with one prototype referenced by the instances.
3. Connect Instances to Realize Instances. The result can feed existing mesh nodes or Group Output. For direct output only, AVS also resolves the instance references at the renderer boundary. The modifier remains non-destructive until applying it normally.

The standard AVSM mesh budget and a 512 point budget are checked without silently truncating results. Face material slots, UV assignments, transforms, Undo/Redo and graph save/reopen remain supported. This is not point cloud rendering, Poisson Disk, attribute fields (including wired Normal/Rotation or Selection), nested/collection instancing, per-instance random source selection, or a Blender project importer. The AVS renderer receives resolved meshes; there is no draw-call instancing claim.

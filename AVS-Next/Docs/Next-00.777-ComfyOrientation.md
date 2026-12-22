# Portable ComfyUI image orientation
ImageRotate and ImageFlip run locally through the same Comfy workspace on all
five targets for supported RGB-only graphs. The four rotation values and two
mirror axes follow the upstream core node contracts. There is no interpolation,
model load, or external service. The existing graph and pixel budgets still
apply; these nodes do not expand tensor or custom-node support.

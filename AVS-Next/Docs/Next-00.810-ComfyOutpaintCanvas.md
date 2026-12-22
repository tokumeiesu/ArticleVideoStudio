# Portable ComfyUI outpaint preparation
The existing shared workflow canvas exposes the standard ImagePadForOutpaint node with IMAGE (0) and MASK (1) outputs. All five targets use the same offline implementation for admitted image-only graphs. The node places the original pixel data at the selected inset, emits a 0.5 canvas outside it, and applies the upstream quadratic edge mask on the padded sides only. Float32 RGB and alpha are preserved, including through Join/Split, within the existing 1024 per-axis and total graph budgets.
Reference: https://github.com/Comfy-Org/ComfyUI/blob/master/nodes.py (ImagePadForOutpaint).
This adds the preparation node, not a diffusion outpainting model; unsupported graph nodes still require their own adapters.

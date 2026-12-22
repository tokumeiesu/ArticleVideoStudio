# Shared AVS Graph execution for selected images
Windows / Linux / Android / macOS / iOS: ComfyUI → Graph → テンプレート → 選択画像を切り抜いてプレビュー → 実行 → 画像を選択。
The same local RGB CPU subset runs without Python, PyTorch, models, network access or external ComfyUI. It adds ImageCrop, ImageCropV2 and PrimitiveBoundingBox plus PreviewImage with a valid selected image. SaveImage and PreviewImage publish into the existing preview/results; use the ordinary素材プール action to import a result. Neither node writes to an arbitrary path.
AVSLoadImage and ComfyUI LoadImage require explicit selection. An original filename is a label only; the workflow cannot read that path. LoadImage mask (output port 1), batch image execution and RGBA preservation are not included. Transparent source pixels are composited on white, following the previous AVS selected-image route.
Tensor, model, custom nodes and the official UI still use their existing paths without silent fallback. This is not full ComfyUI or CUDA/MPS/Vulkan parity.
[ComfyUI upstream crop node definitions](https://github.com/Comfy-Org/ComfyUI/blob/master/comfy_extras/nodes_images.py)

# SharedPreviewRender

Identical outstanding GPU readback requests (including dimensions) share one render future. No completed frame cache; different source times, transforms and dimensions remain separate. Each consumer owns its decoded image independently. Renderer release is deferred until no live preview or single-frame dialog uses it. Export retains its existing serialized render/release path. No shared native texture or measured FPS claim. Flutter tests added but SDK absent in packaging environment.

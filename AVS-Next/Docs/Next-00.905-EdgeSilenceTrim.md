# AVS Next 00.905: edge silence trim

The AI Edit dock can inspect the actual decoded channels of a single selected supported normal-speed media clip, review a conservative silence-only head/tail trim, and apply it explicitly as one normal timeline edit. Exact zeros only, at least 250ms, with at least 60ms padding and a bounded search. No interior silence is removed. The selected source is checked again before committing.

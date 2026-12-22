# AVS Next 00.902: Batch edits

An explicit multiline AI Edit request previews one split or trim for the selected video together with a caption and/or narration. Caption and narration start at the confirmed playhead. All assets are staged before one native timeline transaction. Failed asset validation or stale project state leaves the timeline unchanged. The compound request parser is deterministic and does not use MCP or an LLM.

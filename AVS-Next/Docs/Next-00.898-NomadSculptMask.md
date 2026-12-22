# AVS Next 00.898: Nomad Sculpt Mask

The Nomad-style dock now has a working vertex mask brush. Choose Mask in the toolbox, or toggle it through the left shortcut; Sub erases. Mask options include Clear, Invert and Mask all. Weights protect vertices from sculpt displacement and appear dark in the Nomad viewport. Each change is an AVS project transaction and round-trips with the model; topology changes with no valid vertex mapping remove the old mask rather than misapplying it. Final rendering does not show the authoring tint. Guide: https://nomadsculpt.com/manual/ja/tools#mask .

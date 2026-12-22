# 00.138 PrimaryTimelineScope

Primary timeline folder navigation is now workspace-local, using the same lifecycle helper as secondary navigation. Existing shared dock operations still target the primary timeline of the current workspace. Project replacement clears both scope maps, invalid references are pruned, and drag end/cancel clears owner. No project IDs are serialized. Flutter runtime not verified.

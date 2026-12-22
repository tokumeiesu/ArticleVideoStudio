# AVS Next 00.908: interior silence

AI Edit can preview bounded exact digital-silence intervals inside a selected media clip. Approving one or more reviewed ranges cuts only that clip and closes their gaps without moving neighboring timeline items. The proposal and every selected range are checked again atomically; one Undo restores the original clip. Supported transcript captions wholly inside retained media are reattached to the retained segment while preserving source timing and identity; cutting through a linked caption is not allowed. Unsupported linking and effects are rejected.

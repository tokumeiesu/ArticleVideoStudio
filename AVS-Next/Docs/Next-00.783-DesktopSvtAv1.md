# Desktop AV1 software encoder feature parity
Desktop FFmpeg builds with SVT-AV1 and without a usable libaom can run the same
AV1 recording and enhanced FLV paths. The exact options must pass an independent
encode/decode of local synthetic audio and video before a user recording or
network session starts. SVT-AV1 never satisfies a hardware-only request.
Windows, Linux and macOS share the selection; Android and iOS keep their own
native codecs. No automatic retries once a live output starts.

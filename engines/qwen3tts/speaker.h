#pragma once

namespace studio {

// `--extract-speaker --request <file>`: computes the speaker embedding a LoRA was trained with from its
// reference audio. docs/engines.md describes the request, the events and the codes. Returns the exit code.
int extract_speaker(int argc, char **argv);

}  // namespace studio

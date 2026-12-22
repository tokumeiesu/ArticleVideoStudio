#include "AvsLlamaChat801.h"
#include <cassert>

int main() {
    const std::string hybrid = "{% if enable_thinking %}<|im_start|>assistant<think></think>{% endif %}";
    const std::string chat = "<|im_start|>user\nJapanese test<|im_end|>\n<|im_start|>assistant\n";
    auto prompt = chat;
    assert(avs::applyQwen3NonThinking("qwen3", hybrid, prompt));
    assert(prompt == chat + "<think>\n\n</think>\n\n");
    assert(!avs::applyQwen3NonThinking("qwen3", hybrid, prompt));
    assert(prompt == chat + "<think>\n\n</think>\n\n");
    prompt = chat;
    assert(avs::applyQwen3NonThinking("qwen3moe", hybrid, prompt));
    prompt = chat;
    assert(!avs::applyQwen3NonThinking("llama", hybrid, prompt));
    assert(!avs::applyQwen3NonThinking("qwen3", "ChatML", prompt));
    assert(prompt == chat);
    prompt = "text<think>not a plain assistant boundary";
    assert(!avs::applyQwen3NonThinking("qwen3", hybrid, prompt));
}

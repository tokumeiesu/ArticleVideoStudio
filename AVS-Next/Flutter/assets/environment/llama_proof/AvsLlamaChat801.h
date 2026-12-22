#pragma once
#include <string>
#include <string_view>

namespace avs {
inline bool applyQwen3NonThinking(std::string_view architecture,
                                   std::string_view chatTemplate,
                                   std::string& rendered) {
    // Match only the hybrid Qwen3 ChatML template. Other models and already
    // rendered thinking prefixes are left unchanged.
    constexpr std::string_view assistant = "<|im_start|>assistant\n";
    if ((architecture != "qwen3" && architecture != "qwen3moe") ||
        chatTemplate.find("enable_thinking") == std::string_view::npos ||
        chatTemplate.find("<think>") == std::string_view::npos ||
        chatTemplate.find("</think>") == std::string_view::npos ||
        chatTemplate.find("<|im_start|>assistant") == std::string_view::npos ||
        rendered.size() < assistant.size() ||
        rendered.compare(rendered.size() - assistant.size(), assistant.size(), assistant) != 0) {
        return false;
    }
    // Equivalent to enable_thinking=false in the published Qwen3 template.
    rendered += "<think>\n\n</think>\n\n";
    return true;
}
} // namespace avs

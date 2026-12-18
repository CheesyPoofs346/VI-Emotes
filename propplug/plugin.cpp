// Resolve logical clip requests only for this pack's bound private banks.
#include <vise.hpp>
#include <Windows.h>
#include <algorithm>
#include <atomic>
#include <cstdio>
#include <cstring>
#include "private_prop_clip.hpp"
#include "private_prop_banks.hpp"

namespace {
vise::Host host{nullptr};
uint64_t base{};
vise_handle_t hook{};
using Lookup = void*(uint32_t, uint32_t, bool);
Lookup* original{};
std::atomic<unsigned> logged{};

void* fallback(uint32_t dictionary, uint32_t clip) {
    __try {
        using Bank = void*(__fastcall*)(uint32_t);
        void* bank = reinterpret_cast<Bank>(base + 0x2bae1f0)(dictionary);
        return private_prop_clip::lookup(bank, dictionary, clip);
    } __except (EXCEPTION_EXECUTE_HANDLER) { return nullptr; }
}

void* on_lookup(uint32_t dictionary, uint32_t clip, bool direct) {
    void* result = original(dictionary, clip, direct);
    if (result || !std::binary_search(std::begin(private_prop_banks), std::end(private_prop_banks), dictionary))
        return result;
    result = fallback(dictionary, clip);
    if (result && logged.fetch_add(1) < 16) {
        char message[192];
        std::snprintf(message, sizeof(message), "[VI prop anim] resolved bound private clip dict=%08x clip=%08x direct=%u", dictionary, clip, direct);
        host.log(VISE_LOG_INFO, message);
    }
    return result;
}
}

VISE_PLUGIN_ENTRY(const vise_host_api_v1* api, vise_plugin_info_v1* info) {
    host = vise::Host(api);
    if (auto s = host.check(); s != VISE_OK) return s;
    if (auto s = vise::fill_info(info, "vi-emotes-prop-anim", "0.1.0", "VI Emotes"); s != VISE_OK) return s;
    vise_target_image_info_v1 image{}; image.size = sizeof(image);
    if (!host.has_hooks() || host.target_image(&image) != VISE_OK || image.image_size != 0xb06d000) return VISE_OK;
    base = image.base_address;
    const uint8_t expected[]{0x41,0x56,0x56,0x57,0x55,0x53,0x48,0x83,0xec,0x40};
    const uint8_t bank_start[]{0x56,0x48,0x83,0xec,0x20,0x85,0xc9};
    if (std::memcmp(reinterpret_cast<void*>(base + 0x1396220), expected, sizeof(expected)) ||
        std::memcmp(reinterpret_cast<void*>(base + 0x2bae1f0), bank_start, sizeof(bank_start))) return VISE_OK;
    auto s = host.register_hook(0x1396220, &on_lookup, &original, &hook, expected);
    if (s == VISE_OK) host.log(VISE_LOG_INFO, "[VI prop anim] private clip resolver ready; stock lookup preserved");
    return s;
}

VISE_PLUGIN_SHUTDOWN(const vise_host_api_v1*) {}

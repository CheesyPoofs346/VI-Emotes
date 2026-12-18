#pragma once
#include <cstdint>
#include <cstring>

namespace private_prop_clip {
template<class T> T at(const void* p, size_t offset) {
    T value;
    std::memcpy(&value, static_cast<const uint8_t*>(p) + offset, sizeof(value));
    return value;
}

// Private banks have exactly one clip. Require the runtime bound flag in
// addition to the qualified-key flag; unbound/on-disk resources are rejected.
inline void* lookup(const void* bank, uint32_t dictionary, uint32_t clip) {
    if (!bank || at<uint32_t>(bank, 0x68) != dictionary ||
        (at<uint32_t>(bank, 0x6c) & 6) != 6 || at<uint32_t>(bank, 0x58) != 1)
        return nullptr;
    const uint32_t count = at<uint32_t>(bank, 0x50);
    const auto buckets = at<const void* const*>(bank, 0x48);
    if (!count || count > 4096 || !buckets) return nullptr;
    const uint64_t key = (uint64_t(dictionary) << 32) | clip;
    const void* node = buckets[key % count];
    // A one-entry dictionary must have a single, correctly keyed terminal node.
    if (!node || at<uint64_t>(node, 0) != key || at<const void*>(node, 16)) return nullptr;
    void* result = at<void*>(node, 8);
    if (!result || at<uint32_t>(result, 0x20) != 1 || at<uint64_t>(result, 0x58) != key)
        return nullptr;
    return result;
}
}

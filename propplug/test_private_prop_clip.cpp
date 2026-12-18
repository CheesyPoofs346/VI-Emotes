#include "private_prop_clip.hpp"
#include <array>
#include <cassert>
#include <cstdio>

template<class T, size_t N> void put(std::array<uint8_t,N>& a, size_t p, T x) { std::memcpy(a.data()+p,&x,sizeof(x)); }
int main() {
    std::array<uint8_t,0x90> bank{}, clip{};
    std::array<uint8_t,24> node{};
    std::array<const void*,3> buckets{};
    constexpr uint32_t dictionary=0x294c0da, name=0xb0a57ba7;
    constexpr uint64_t key=(uint64_t(dictionary)<<32)|name;
    put(bank,0x68,dictionary);put(bank,0x6c,uint32_t(6));put(bank,0x50,uint32_t(3));put(bank,0x58,uint32_t(1));
    put(bank,0x48,buckets.data());buckets[key%3]=node.data();put(node,0,key);put(node,8,clip.data());
    put(clip,0x20,uint32_t(1));put(clip,0x58,key);
    assert(private_prop_clip::lookup(bank.data(),dictionary,name)==clip.data());
    assert(!private_prop_clip::lookup(bank.data(),dictionary+1,name));
    assert(!private_prop_clip::lookup(bank.data(),dictionary,name+1));
    put(bank,0x6c,uint32_t(2));assert(!private_prop_clip::lookup(bank.data(),dictionary,name));put(bank,0x6c,uint32_t(6));
    put(bank,0x58,uint32_t(2));assert(!private_prop_clip::lookup(bank.data(),dictionary,name));put(bank,0x58,uint32_t(1));
    put(node,16,node.data());assert(!private_prop_clip::lookup(bank.data(),dictionary,name));put(node,16,static_cast<void*>(nullptr));
    put(clip,0x58,key+1);assert(!private_prop_clip::lookup(bank.data(),dictionary,name));
    assert(!private_prop_clip::lookup(nullptr,dictionary,name));
    std::puts("PASS 8 private clip resolution checks: exact identity, binding, shape and lifetime boundary");
}

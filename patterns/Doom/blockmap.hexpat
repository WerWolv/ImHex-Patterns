#pragma description Doom BLOCKMAP lump (Vanilla and XBM1 formats)
#pragma author Mia McMahill
#pragma magic [ 58 42 4D 31 00 00 00 00 ] @ 0x00

import std.attrs;
import std.core;
import std.fxpt;
import std.io;
import std.mem;

#pragma endian little

const bool is_xbm1 = std::mem::read_string(0, 8) == "XBM1\0\0\0\0";

const u32 data_start = is_xbm1 ? 8 : 0;
const u32 list_terminator = is_xbm1 ? 0xFFFFFFFF : 0xFFFF;

struct UInt : std::attr::Literal<"to_integer"> {
    if (is_xbm1) {
        u32 value;
    } else {
        u16 value;
    }
};

fn to_integer(auto val) {
    return val.value;
};

// use name doom devs expect
struct fixed_t {
    if (is_xbm1) {
        s32 value;
    } else {
        s16 value;
    }
} [[sealed, format_read("format_as_fixed_pt")]];

fn format_as_fixed_pt(fixed_t val) {
    if (is_xbm1)
        return std::format("{}", std::fxpt::to_float(val.value, 16));
    return to_integer(val);
};

struct BlockmapHeader {
    fixed_t origin_x;
    fixed_t origin_y;
    UInt width;
    UInt height;
};

BlockmapHeader header @ data_start;

const u64 block_count = u64(header.width) * u64(header.height);

UInt offsets[block_count] @ $;

fn block_list_size(u32 offset) {
    u32 pos = offset;
    u32 size = 0;

    while (true) {
        UInt linedef @ pos;

        if (linedef.value == list_terminator)
            return size;

        size += 1;
        pos += sizeof(UInt);
    }
};

struct BlockList {
    const u32 index = std::core::array_index();
    const u32 offset = offsets[index] * sizeof(UInt) + data_start;
    const u32 count = block_list_size(offset);

    UInt lines[count] @ offset [[inline]];
    UInt terminator @ offset + count * sizeof(UInt) [[hidden]];
};

BlockList lists[block_count] @ $;

#pragma endian little
#pragma magic 0x0F1B0A6D @ 0x00
#pragma author FireBlade
#pragma description ClipboardEdit Clipboard Snapshot format


import std.io;
import std.core;
import std.time;
import type.time;
import std.string;

enum ID : u32 {
    CF_TEXT = 1,
    CF_BITMAP,
    CF_METAFILEPICT,
    CF_SYLK,
    CF_DIF,
    CF_TIFF,
    CF_OEMTEXT,
    CF_DIB,
    CF_PALETTE,
    CF_PENDATA,
    CF_RIFF,
    CF_WAVE,
    CF_UNICODETEXT,
    CF_ENHMETAFILE,
    CF_HDROP,
    CF_LOCALE,
    CF_DIBV5,
    CF_OWNERDISPLAY = 0x80,
    CF_DSPTEXT,
    CF_DSPBITMAP,
    CF_DSPMETAFILEPICT,
    CF_DSPENHMETAFILE = 0x8E,
};

struct ClipboardEntry
{
    u32 format [[format("id_to_format")]];
    u32 length;
    u8 data[length];
};

struct ClipboardSnapshot_v1 {
    u32 count;

    ClipboardEntry entries[count];

    type::FILETIME filetimeTakenUtc [[format("to_utc")]];
};

struct FormatEntry {
   u32 id;
   u8 len; // technically this is 7 bits long, but there's no u7
   char name[len];
};

struct ClipboardSnapshot_v2 {
  u32 fmtTableCount;
  FormatEntry formatTable[fmtTableCount];
  
  ClipboardSnapshot_v1 snapshot;
};


fn id_to_format(auto v) {
    ID id = v;
    str result = std::format("{}",id);
    u32 resultLength = std::string::length(result)-4;
    result = std::string::substr(result,4,resultLength);
    
    if (result == "???")
    {
        if (header.version == 0x20000000) {
            for (u32 i = 0, i < header.snapshot.fmtTableCount, i += 1) {
                if (header.snapshot.formatTable[i].id == id) {
                    return header.snapshot.formatTable[i].name;
                }
            }
        }
    
        return std::format("{:#X} {}",v,v);
    }
    
    return result;
};

fn to_utc(auto v) {
    type::time64_t unix_time = std::time::filetime_to_unix(v);
    return type::impl::format_time_t(unix_time);
};

struct ClipboardSnapshotHeader
{
    u32 magic;
    u32 version;
    
    if (version == 0x10000000)
        ClipboardSnapshot_v1 snapshot;
    else if (version == 0x20000000)
        ClipboardSnapshot_v2 snapshot;
    else
        std::error("Unrecognized file version");
};

ClipboardSnapshotHeader header @ 0x00;

if (header.magic != 0x0F1B0A6D)
    std::error("Invalid Clipboard Snapshot file");
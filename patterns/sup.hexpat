#pragma description SUP Bluray Subtitle

#pragma magic [ 50 47 ] @ 0x00
#pragma endian big

import std.mem;
import type.magic;

bitfield PGSRLEMeta {
    padding : 1;
    isLong : 1;
};
bitfield PGSMetaShort{
    hasColor : 1;
    isLong : 1;
    length: 6;
};
bitfield PGSMetaLong{
    hasColor : 1;
    isLong : 1;
    length: 14;
};

u24 PGSRLELineLength = 0;
struct PGSRLEEntry{
    u8 paletteId;
    if (paletteId == 0) {
        PGSRLEMeta lengthMeta [[no_unique_address,hidden]];
        if (lengthMeta.isLong){
            PGSMetaLong metadata [[inline]];
            if (metadata.hasColor) {
                u8 actualPaletteId;
            }
            PGSRLELineLength += metadata.length;
        }
        else{
            PGSMetaShort metadata [[inline]];
            if (metadata.hasColor){
                u8 actualPaletteId;
            }
            PGSRLELineLength += metadata.length;
        }
    }
    else{
        PGSRLELineLength += 1;
    }
};

u24 PGSRLELineCount = 0;
struct PGSRLELine<auto W>{
    PGSRLEEntry entries[while(PGSRLELineLength < W)];
    type::Magic<"\x00\x00"> eol;
    PGSRLELineLength = 0;
    PGSRLELineCount += 1;
};

struct PGSRLEData<auto W, auto H>{
    PGSRLELine<W> lines[while(PGSRLELineCount < H)];
    PGSRLELineCount = 0;
};


fn format_segment_type(auto st){
    match(st){
        (0x14): return "PaletteDefinitionSegment";
        (0x15): return "ObjectDefinitionSegment";
        (0x16): return "PresentationCompositionSegment";
        (0x17): return "WindowDefinitionSegment";
        (0x80): return "END";
    }
    return "unknown";
};

enum SegmentType : u8{
    PaletteDefinitionSegment=0x14,
    ObjectDefinitionSegment=0x15,
    PresentationCompositionSegment=0x16,
    WindowDefinitionSegment=0x17,
    END=0x80
} [[format("format_segment_type")]];



enum CompositionState : u8 {
    Normal=0x00,
    AcquisitionPoint=0x40,
    EpochStart=0x80
};
enum PaletteUpdateFlag : u8 {
    False=0x00,
    True=0x80
};
bitfield ObjectCompositionFlag{
    cropped: 1;
    forced: 1;
};
struct CompositionObject{
    u16 objectID;
    u8 windowID;
    ObjectCompositionFlag objectCompositionFlag;
    u16 objectHorizontalPosition;
    u16 objectVerticalPosition;
    if (objectCompositionFlag.cropped){
        u16 objectCroppingHorizontalPosition;
        u16 objectCroppingVerticalPosition;
        u16 objectCroppingWidth;
        u16 objectCroppingHeight;
    }
};
struct PresentationCompositionSegment{
    u16 width;
    u16 height;
    u8 framerate;
    u16 compositionNumber;
    CompositionState compositionState;
    PaletteUpdateFlag paletteUpdateFlag;
    u8 paletteID;
    u8 numberOfCompositionObjects;
    CompositionObject compositionObject[numberOfCompositionObjects];
};

struct WindowDefinitionObject{
    u8 windowID;
    u16 windowHorizontalPosition;
    u16 windowVerticalPosition;
    u16 windowWidth;
    u16 windowHeight;
};
struct WindowDefinitionSegment{
    u8 numberOfWindows;
    WindowDefinitionObject windows[numberOfWindows];
};

fn paletteCount(){
    u64 len = (parent.parent.header.segmentSize-7)/5+1;
    return len;
};
struct PaletteEntry{
    u8 paletteEntryID;
    u8 luminance;
    u8 colorDifferenceRed [[color("FF0000")]];
    u8 colorDifferenceBlue [[color("0000FF")]];
    u8 Transparency;
};
struct PaletteDefinitionSegment{
    u8 paletteID;
    u8 paletteVersionNumber;
    PaletteEntry paletteEntry[paletteCount()];
};

bitfield PGSODSSequenceFlag{
    first: 1;
    last: 1;
    padding:6;
};
struct ObjectDefinitionSegment<auto size>{
    u32 temp = $;
    u16 objectID;
    u8 objectVersionNumber;
    PGSODSSequenceFlag sequenceFlag;
    u24 objectDataLength;
    if (sequenceFlag.first){
        u16 width;
        u16 height;
        if (sequenceFlag.last) {
            u8 objectData[objectDataLength - 4];
        }
        else{
            u8 objectData[size - ($ - temp)];
        }
    }
    else{
        u8 objectData[size - ($ - temp)];
    }
};


struct PGSHeader{
    type::Magic<"PG"> header;
    u32 presentationTimeStamp;
    u32 decodingTimeStamp;
    SegmentType segmentType;
    u16 segmentSize;
};

fn format_segment(auto t){
    return t.header.segmentType;
};

struct PGSSegment{
    PGSHeader header;
    match(header.segmentType){
        (0x14): PaletteDefinitionSegment paletteDefinitionSegment;
        (0x15): ObjectDefinitionSegment<header.segmentSize> objectDefinitionSegment;
        (0x16): PresentationCompositionSegment presentationCompositionSegment;
        (0x17): WindowDefinitionSegment windowDefinitionSegment;
    }
} [[format("format_segment")]];


fn format_display_set(auto t){
    u32 totalms = t.segments[0].header.presentationTimeStamp;
    u32 ms = totalms % 100000;
    u32 s = totalms / 100000 % 60;
    u32 m = totalms / 100000 / 60 % 60;
    u32 h = totalms / 100000 / 3600;
    return std::format("{:01d}:{:02d}:{:02d}.{:05d} - {}", h, m, s, ms, t.compositionSegment.segment.compositionState);
};
struct PGSDSHeaderSegment{
    PGSHeader header;
    PresentationCompositionSegment segment;
} [[format("format_segment")]];
SegmentType lastDSSegType;
struct PGSDSDataSegment{
    PGSHeader header;
    lastDSSegType = header.segmentType;
    match(header.segmentType){
        (0x14): PaletteDefinitionSegment paletteDefinitionSegment;
        (0x15): ObjectDefinitionSegment<header.segmentSize> objectDefinitionSegment;
        (0x17): WindowDefinitionSegment windowDefinitionSegment;
        (SegmentType::END): break;
    }
} [[format("format_segment")]];
struct PGSDisplaySet{
    PGSDSHeaderSegment compositionSegment;
    PGSDSDataSegment segments[while(!std::mem::eof())] [[inline]];
    std::assert_warn(lastDSSegType == SegmentType::END, std::format("All display sets should end with an END segment but the display set starting at 0x{:x} ended with {}", addressof(this), lastDSSegType));
} [[format("format_display_set")]];

PGSDisplaySet displaySets[while(!std::mem::eof())] @ 0;
#pragma description SUP Bluray Subtitle

#pragma magic [ 50 47 ] @ 0x00
#pragma endian big

import std.mem;
import type.magic;

enum SegmentType : u8{
    PaletteDefinitionSegment=0x14,
    ObjectDefinitionSegment=0x15,
    PresentationCompositionSegment=0x16,
    WindowDefinitionSegment=0x17,
    END=0x80
};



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

struct PGSSegment{
    PGSHeader header;
    match(header.segmentType){
        (0x14): PaletteDefinitionSegment paletteDefinitionSegment;
        (0x15): ObjectDefinitionSegment<header.segmentSize> objectDefinitionSegment;
        (0x16): PresentationCompositionSegment presentationCompositionSegment;
        (0x17): WindowDefinitionSegment windowDefinitionSegment;
    }
};


PGSSegment pgsSegment[while(!std::mem::eof())] @ 0;
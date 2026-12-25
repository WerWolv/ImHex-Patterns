#pragma author agerescue
#pragma description Compound File Binary format (OLE2 container of DOC, XLS, PPT, MSI, MSG and HWP files)
#pragma endian little
#pragma magic [ D0 CF 11 E0 A1 B1 1A E1 ] @ 0x00
#pragma MIME application/x-ole-storage
#pragma MIME application/CDFV2

#pragma eval_depth 200
#pragma loop_limit 0
#pragma array_limit 0
#pragma pattern_limit 0

// Based on the [MS-CFB] specification:
// https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-cfb/53989ce4-7b05-4f8d-829b-d08d6148375b
//
// A compound file is a small file system. Its streams are cut into sectors that can lie anywhere in the file.
// - "root" shows the storages and streams. The "extents" of a stream are the places in the file that hold its data.
// - The "Streams" section holds each stream in one piece. The streams are also added to the Virtual Filesystem,
//   so that each one can be opened and parsed on its own.
// What a stream contains depends on the program that wrote it and is not parsed here.

import std.core;
import std.io;
import std.math;
import std.mem;
import std.sys;
import type.guid;
import type.magic;
import type.time;
#ifdef __IMHEX__
    import hex.core;
#endif

#define END_OF_CHAIN 0xFFFFFFFE
#define NO_STREAM 0xFFFFFFFF
#define DIRECTORY_ENTRY_SIZE 128
#define DIFAT_ENTRIES_IN_HEADER 109

fn format_sector(u32 value) {
    match (value) {
        (0xFFFFFFFC): return "DIFAT sector";
        (0xFFFFFFFD): return "FAT sector";
        (0xFFFFFFFE): return "End of chain";
        (0xFFFFFFFF): return "Free";
    }
    return std::format("{}", value);
};

fn format_stream_id(u32 value) {
    return value == NO_STREAM ? "None" : std::format("{}", value);
};

using Sector = u32 [[format("format_sector")]];
using StreamID = u32 [[format("format_stream_id")]];

struct Header {
    type::Magic<"\xD0\xCF\x11\xE0\xA1\xB1\x1A\xE1"> signature;
    type::GUID clsid;
    u16 minorVersion;
    u16 majorVersion;
    u16 byteOrder;
    u16 sectorShift;
    u16 miniSectorShift;
    padding[6];
    u32 directorySectorCount;
    u32 fatSectorCount;
    Sector firstDirectorySector;
    u32 transactionSignature;
    u32 miniStreamCutoff;
    Sector firstMiniFatSector;
    u32 miniFatSectorCount;
    Sector firstDifatSector;
    u32 difatSectorCount;
    Sector difat[DIFAT_ENTRIES_IN_HEADER];
};

enum ObjectType : u8 {
    Unused  = 0x00,
    Storage = 0x01,
    Stream  = 0x02,
    Root    = 0x05,
};

enum Color : u8 {
    Red   = 0x00,
    Black = 0x01,
};

// Length of the name without the terminating null character
fn name_length(u16 size) {
    std::assert(size <= 64, "A directory entry has a name that is too long!");
    return size >= 2 ? size / 2 - 1 : 0;
};

u32 directoryEntryIndex = 0;

struct DirectoryEntry {
    u32 id = directoryEntryIndex;
    directoryEntryIndex += 1;

    char16 name[name_length(std::mem::read_unsigned($ + 64, 2))];
    padding[64 - sizeof(name)];
    u16 nameSize;
    ObjectType type;
    Color color;
    StreamID leftSibling;
    StreamID rightSibling;
    StreamID child;
    type::GUID clsid;
    u32 stateBits;
    type::FILETIME creationTime;
    type::FILETIME modifiedTime;
    Sector firstSector;
    u64 size;
} [[name(std::format("[{}]", id)), format("format_entry")]];

// Names can start with a control character, like "\x05SummaryInformation". It is written as "[5]SummaryInformation"
fn printable_name(ref auto entry) {
    str name = "";
    for (u32 i = 0, i < name_length(entry.nameSize), i += 1) {
        if (entry.name[i] < 0x20)
            name += std::format("[{}]", u16(entry.name[i]));
        else
            name += std::format("{}", entry.name[i]);
    }
    return name;
};

fn format_entry(ref auto entry) {
    return entry.type == ObjectType::Unused ? "Unused" : printable_name(entry);
};

Header header @ 0x00;

std::assert(header.majorVersion == 3 || header.majorVersion == 4, "Only versions 3 and 4 are supported!");
std::assert(header.sectorShift == (header.majorVersion == 3 ? 9 : 12), "Invalid sector size!");
std::assert(header.miniSectorShift == 6, "Invalid mini sector size!");

u64 sectorSize = 1 << header.sectorShift;
u64 miniSectorSize = 1 << header.miniSectorShift;
u64 sectorCount = std::mem::size() / sectorSize;

std::assert(header.fatSectorCount <= sectorCount, "The file has fewer sectors than its FAT needs, it is damaged or cut short!");
std::assert(header.miniFatSectorCount <= sectorCount, "The file has fewer sectors than its mini FAT needs, it is damaged or cut short!");
std::assert(header.difatSectorCount <= sectorCount, "The file has fewer sectors than its DIFAT needs, it is damaged or cut short!");

fn sector_address(u64 sector) {
    u64 address = (sector + 1) * sectorSize;
    std::assert(address < std::mem::size(), std::format("Sector {} is outside of the file, the file is damaged or cut short!", sector));
    return address;
};

// The DIFAT lists the sectors that hold the FAT. The first entries are in the header, the others in a chain of sectors.
struct DifatSector {
    Sector fatSectors[sectorSize / sizeof(u32) - 1];
    Sector nextDifatSector;
};

u32 nextDifatSector = header.firstDifatSector;

struct DifatSectorLocation {
    DifatSector sector @ sector_address(nextDifatSector) [[inline]];
    nextDifatSector = sector.nextDifatSector;
} [[inline]];

DifatSectorLocation difat[header.difatSectorCount] @ 0x00;

fn fat_sector(u32 index) {
    if (index < DIFAT_ENTRIES_IN_HEADER)
        return header.difat[index];
    index -= DIFAT_ENTRIES_IN_HEADER;
    u32 numbersPerSector = sectorSize / sizeof(u32) - 1;
    return difat[index / numbersPerSector].sector.fatSectors[index % numbersPerSector];
};

// The FAT holds the number of the next sector for each sector. It is copied into a section to use it as one array.
struct TableSector {
    Sector nextSectors[sectorSize / sizeof(u32)];
};

std::mem::Section fatSection = std::mem::create_section("FAT");

struct FatSectorLocation {
    u64 address = sector_address(fat_sector(std::core::array_index()));
    TableSector sector @ address [[inline]];
    std::mem::copy_section_to_section(0, address, fatSection, std::core::array_index() * sectorSize, sectorSize);
};

FatSectorLocation fat[header.fatSectorCount] @ 0x00;
u64 fatLength = header.fatSectorCount * sectorSize / sizeof(u32);
u32 nextSectors[fatLength] @ 0x00 in fatSection;

fn next_sector(u64 sector) {
    std::assert(sector < fatLength, std::format("Sector {} is not in the FAT, the file is damaged!", sector));
    return nextSectors[sector];
};

fn chain_length(u64 sector) {
    u64 length = 0;
    while (sector != END_OF_CHAIN) {
        std::assert(length < fatLength, "A chain of sectors never ends, the file is damaged!");
        sector = next_sector(sector);
        length += 1;
    }
    return length;
};

// The directory lists all storages and streams
u64 directorySector = header.firstDirectorySector;

struct DirectorySector {
    DirectoryEntry entries[sectorSize / DIRECTORY_ENTRY_SIZE] [[inline]];
};

struct DirectorySectorLocation {
    DirectorySector sector @ sector_address(directorySector) [[inline]];
    directorySector = next_sector(directorySector);
};

DirectorySectorLocation directory[chain_length(directorySector)] @ 0x00;

u32 entriesPerSector = sectorSize / DIRECTORY_ENTRY_SIZE;
u32 entryCount = std::core::member_count(directory) * entriesPerSector;

fn entry_address(u32 id) {
    std::assert(id < entryCount, std::format("Directory entry {} does not exist, the file is damaged!", id));
    return addressof(directory[id / entriesPerSector].sector.entries[id % entriesPerSector]);
};

fn entry_size(ref auto entry) {
    // Some programs leave garbage in the upper half of the size in version 3 files
    return header.majorVersion == 3 ? entry.size & 0xFFFFFFFF : entry.size;
};

// Streams smaller than the cutoff size are stored in the mini stream, which is cut into smaller sectors with a FAT of its own
std::mem::Section miniFatSection = std::mem::create_section("Mini FAT");
u64 miniFatSector = header.firstMiniFatSector;

struct MiniFatSectorLocation {
    u64 address = sector_address(miniFatSector);
    TableSector sector @ address [[inline]];
    std::mem::copy_section_to_section(0, address, miniFatSection, std::core::array_index() * sectorSize, sectorSize);
    miniFatSector = next_sector(miniFatSector);
};

MiniFatSectorLocation miniFat[header.miniFatSectorCount] @ 0x00;
u64 miniFatLength = header.miniFatSectorCount * sectorSize / sizeof(u32);
u32 nextMiniSectors[miniFatLength] @ 0x00 in miniFatSection;

fn next_mini_sector(u64 sector) {
    std::assert(sector < miniFatLength, std::format("Mini sector {} is not in the mini FAT, the file is damaged!", sector));
    return nextMiniSectors[sector];
};

fn mini_chain_length(u64 sector) {
    u64 length = 0;
    while (sector != END_OF_CHAIN) {
        std::assert(length < miniFatLength, "A chain of mini sectors never ends, the file is damaged!");
        sector = next_mini_sector(sector);
        length += 1;
    }
    return length;
};

// Sectors that follow each other in the file are shown as one extent
u64 extentSector = 0;
u64 extentBytesLeft = 0;

fn use_sectors() {
    u64 first = extentSector;
    u64 size = 0;
    while (size < extentBytesLeft && extentSector == first + size / sectorSize) {
        extentSector = next_sector(extentSector);
        size += sectorSize;
    }
    size = std::math::min(size, extentBytesLeft);
    extentBytesLeft -= size;
    return size;
};

struct Extent {
    u64 address = sector_address(extentSector);
    u64 size = use_sectors();
    std::assert(address + size <= std::mem::size(), "A stream reaches past the end of the file, the file is damaged or cut short!");
    u8 data[size] @ address [[inline]];
} [[format("format_extent")]];

fn format_extent(ref auto extent) {
    return std::format("0x{:X} - 0x{:X}", addressof(extent.data), addressof(extent.data) + sizeof(extent.data) - 1);
};

fn start_extents(u64 sector, u64 size) {
    std::assert(size == 0 || chain_length(sector) * sectorSize >= size, "A stream is longer than its chain of sectors, the file is damaged!");
    extentSector = sector;
    extentBytesLeft = size;
};

DirectoryEntry rootEntry @ entry_address(0) [[hidden]];
start_extents(rootEntry.firstSector, entry_size(rootEntry));
Extent miniStream[while(extentBytesLeft > 0)] @ 0x00;

// Numbers of the sectors that hold the mini stream, in order. Each number is copied from the place that points to the sector
std::mem::Section miniStreamSectorsSection = std::mem::create_section("Mini stream sectors");

fn list_mini_stream_sectors() {
    u64 count = (entry_size(rootEntry) + sectorSize - 1) / sectorSize;
    u64 sector = rootEntry.firstSector;
    for (u64 i = 0, i < count, i += 1) {
        if (i == 0) {
            std::mem::copy_section_to_section(0, addressof(rootEntry.firstSector), miniStreamSectorsSection, 0, sizeof(u32));
        } else {
            std::mem::copy_section_to_section(fatSection, sector * sizeof(u32), miniStreamSectorsSection, i * sizeof(u32), sizeof(u32));
            sector = next_sector(sector);
        }
    }
    return count;
};

u64 miniStreamSectorCount = list_mini_stream_sectors();
u32 miniStreamSectors[miniStreamSectorCount] @ 0x00 in miniStreamSectorsSection;

fn mini_sector_address(u64 sector) {
    u64 offset = sector * miniSectorSize;
    std::assert(offset < miniStreamSectorCount * sectorSize, std::format("Mini sector {} is outside of the mini stream, the file is damaged!", sector));
    return sector_address(miniStreamSectors[offset / sectorSize]) + offset % sectorSize;
};

fn use_mini_sectors() {
    u64 address = mini_sector_address(extentSector);
    u64 size = 0;
    while (size < extentBytesLeft && mini_sector_address(extentSector) == address + size) {
        extentSector = next_mini_sector(extentSector);
        size += miniSectorSize;
        if (extentSector == END_OF_CHAIN)
            break;
    }
    size = std::math::min(size, extentBytesLeft);
    extentBytesLeft -= size;
    return size;
};

struct MiniExtent {
    u64 address = mini_sector_address(extentSector);
    u64 size = use_mini_sectors();
    std::assert(address + size <= std::mem::size(), "A stream reaches past the end of the file, the file is damaged or cut short!");
    u8 data[size] @ address [[inline]];
} [[format("format_extent")]];

fn start_mini_extents(u64 sector, u64 size) {
    std::assert(size == 0 || mini_chain_length(sector) * miniSectorSize >= size, "A stream is longer than its chain of mini sectors, the file is damaged!");
    extentSector = sector;
    extentBytesLeft = size;
};

// Storages and streams. The entries of a storage are the nodes of a binary tree, "child" is its topmost node
std::mem::Section streamsSection = std::mem::create_section("Streams");

fn append_extents(ref auto extents) {
    for (u32 i = 0, i < std::core::member_count(extents), i += 1) {
        u64 address = addressof(extents[i].data);
        u64 size = sizeof(extents[i].data);
        std::mem::copy_section_to_section(0, address, streamsSection, std::mem::get_section_size(streamsSection), size);
    }
};

struct StreamContent<auto Path> {
    u64 size = entry_size(parent.entry);
    if (size > 0) {
        if (size < header.miniStreamCutoff) {
            start_mini_extents(parent.entry.firstSector, size);
            MiniExtent extents[while(extentBytesLeft > 0)] @ 0x00;
        } else {
            start_extents(parent.entry.firstSector, size);
            Extent extents[while(extentBytesLeft > 0)] @ 0x00;
        }

        u64 offset = std::mem::get_section_size(streamsSection);
        append_extents(extents);
        u8 data[size] @ offset in streamsSection;
        #ifdef __IMHEX__
            hex::core::add_virtual_file(Path, data);
        #endif
    }
};

u32 objectCount = 0;

using Siblings<auto ID, auto Path>;

struct Object<auto ID, auto Path> {
    objectCount += 1;
    std::assert(objectCount <= entryCount, "The directory tree loops, the file is damaged!");

    DirectoryEntry entry @ entry_address(ID) [[name("entry")]];
    str objectName = printable_name(entry);
    if (entry.type == ObjectType::Stream)
        StreamContent<Path + objectName> content [[inline]];
    else if (entry.type == ObjectType::Root && entry.child != NO_STREAM)
        Siblings<entry.child, ""> children [[inline]];
    else if (entry.type == ObjectType::Storage && entry.child != NO_STREAM)
        Siblings<entry.child, Path + objectName + "/"> children [[inline]];
} [[name(objectName)]];

struct Siblings<auto ID, auto Path> {
    DirectoryEntry node @ entry_address(ID) [[hidden]];
    if (node.leftSibling != NO_STREAM)
        Siblings<node.leftSibling, Path> left [[inline]];
    Object<ID, Path> object;
    if (node.rightSibling != NO_STREAM)
        Siblings<node.rightSibling, Path> right [[inline]];
};

Object<0, ""> root @ 0x00;

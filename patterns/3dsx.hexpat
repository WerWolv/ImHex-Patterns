
#pragma author TurtleP
#pragma description Nintendo 3DS 3DSX

import type.magic;

struct Header
{
  type::Magic<"3DSX"> magic;
  u16 size;
  u16 reloc_header_size;
  u32 format_version;
  u32 flags;
  u32 code_sgment_size;
  u32 rodata_segment_size;
  u32 data_segment_size;
  u32 bss_segment_size;
};

struct ExtHeader
{
  u32 smdh_offset;
  u32 smdh_size;
  u32 romfs_offset;
};

struct Settings
{
  u8 ratings[16];
  u32 region_lockout;
  u8 matchmaker_id[13];
  u32 flags;
  u16 eula_version;
  u16 zero;
  u32 optimal_bannerframe;
  u32 streetpass_id;
};

struct Title
{
  char16 short_description[0x40];
  char16 long_description[0x80];
  char16 publisher[0x40];
};

struct Smdh
{
  type::Magic<"SMDH"> magic;
  u16 version;
  u16 zero;
  Title titles[16];
  Settings settings;
  u8 reserved[8];
  u16 icon_small[0x240];
  u16 icon_big[0x900];
};

Header header @ 0x0;
if (header.size < 32) {
  return;
}

ExtHeader ext_header @ sizeof(header);

if (ext_header.smdh_size > 0) {
  Smdh smdh @ ext_header.smdh_offset;
}

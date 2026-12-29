#pragma author batoripX
#pragma description GoldSrc Engine Demo (.dem)
#pragma endian little
#pragma magic [ 48 4C 44 45 4D 4F 00 00 ] @ 0x00

import std.mem;
import type.magic;
import type.size;

struct Vector3 {
    float x;
    float y;
    float z;
};

enum FrameType : u8 {
    NetworkMessages0 = 0,
    NetworkMessages1 = 1,
    DemoStart        = 2,
    ConsoleCommand   = 3,
    ClientData       = 4,
    NextSection      = 5,
    Event            = 6,
    WeaponAnimation  = 7,
    Sound            = 8,
    DemoBuffer       = 9
};

struct DemoHeader {
    type::Magic<"HLDEMO\x00\x00"> magic;
    u32 demoProtocol;
    u32 netProtocol;
    char mapName[260];
    char gameDir[260];
    u32 mapCrc;
    u32 directoryOffset;
};

struct ConsoleCommandData {
    char command[64];
};

struct ClientDataFrame {
    Vector3 origin;
    Vector3 viewAngles;
    u32 weaponBits;
    float fov;
};

struct EventData {
    u32 flags;
    u32 index;
    float delay;
    u32 eventArgsFlags;
    s32 entityIndex;
    Vector3 origin;
    Vector3 angles;
    Vector3 velocity;
    s32 ducking;
    float fparam1;
    float fparam2;
    s32 iparam1;
    s32 iparam2;
    s32 bparam1;
    s32 bparam2;
};

struct WeaponAnimationData {
    s32 anim;
    s32 body;
};

struct SoundData {
    s32 channel;
    type::Size<u32> sampleLength;
    char sample[sampleLength];
    float attenuation;
    float volume;
    u32 flags;
    s32 pitch;
};

struct DemoBufferData {
    type::Size<u32> length;
    u8 data[length];
};

struct MoveVars {
    float gravity;
    float stopspeed;
    float maxspeed;
    float spectatormaxspeed;
    float accelerate;
    float airaccelerate;
    float wateraccelerate;
    float friction;
    float edgefriction;
    float waterfriction;
    float entgravity;
    float bounce;
    float stepsize;
    float maxvelocity;
    float zmax;
    float waveHeight;
    s32 footsteps;
    char skyName[32];
    float rollangle;
    float rollspeed;
    float skycolorR;
    float skycolorG;
    float skycolorB;
    float skyvecX;
    float skyvecY;
    float skyvecZ;
};

struct RefParams {
    Vector3 vieworg;
    Vector3 viewangles;
    Vector3 forward;
    Vector3 right;
    Vector3 up;
    float frametime;
    float time;
    s32 intermission;
    s32 paused;
    s32 spectator;
    s32 onground;
    s32 waterlevel;
    Vector3 simvel;
    Vector3 simorg;
    Vector3 viewheight;
    float idealpitch;
    Vector3 clViewangles;
    s32 health;
    Vector3 crosshairangle;
    float viewsize;
    Vector3 punchangle;
    s32 maxclients;
    s32 viewentity;
    s32 playernum;
    s32 maxEntities;
    s32 demoplayback;
    s32 hardware;
    s32 smoothing;
    u32 ptrCmd;
    u32 ptrMovevars;
    s32 viewport[4];
    s32 nextView;
    s32 onlyClientDraw;
};

struct UserCmd {
    s16 lerpMsec;
    u8 msec;
    u8 padding1;
    Vector3 viewangles;
    float forwardmove;
    float sidemove;
    float upmove;
    s8 lightlevel;
    u8 padding2;
    u16 buttons;
    s8 impulse;
    s8 weaponselect;
    u8 padding3[2];
    s32 impactIndex;
    Vector3 impactPosition;
};

struct NetworkMessageData {
    float timestamp;
    RefParams refParams;
    UserCmd userCmd;
    MoveVars moveVars;
    Vector3 view;
    s32 viewmodel;
    s32 incomingSequence;
    s32 incomingAcknowledged;
    s32 incomingReliableAcknowledged;
    s32 incomingReliableSequence;
    s32 outgoingSequence;
    s32 reliableSequence;
    s32 lastReliableSequence;
    type::Size<u32> msgLength;
    u8 msgData[msgLength];
};

struct Frame {
    FrameType type;
    float time;
    u32 frame;

    match (type) {
        (FrameType::NetworkMessages0 | FrameType::NetworkMessages1): NetworkMessageData data;
        (FrameType::DemoStart): {}
        (FrameType::ConsoleCommand): ConsoleCommandData data;
        (FrameType::ClientData): ClientDataFrame data;
        (FrameType::NextSection): {}
        (FrameType::Event): EventData data;
        (FrameType::WeaponAnimation): WeaponAnimationData data;
        (FrameType::Sound): SoundData data;
        (FrameType::DemoBuffer): DemoBufferData data;
    }
};

struct DirectoryEntry {
    u32 type;
    char description[64];
    u32 flags;
    s32 cdTrack;
    float trackTime;
    u32 frameCount;
    u32 offset;
    type::Size<u32> fileLength;

    Frame frames[while (std::mem::read_unsigned($, 1) != FrameType::NextSection)] @ offset;
    Frame nextSection @ addressof(frames) + sizeof(frames);
};

struct Directory {
    u32 entryCount;
    if (entryCount > 0 && entryCount <= 32) {
        DirectoryEntry entries[entryCount];
    }
};

DemoHeader header @ 0x00;
Directory directory @ header.directoryOffset;

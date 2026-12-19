// Added: entire file. See iosGame.h.

#include "Enhanced/iosGame.h"
#include "Enhanced/iosSaberThrowJk.h"
#include "Enhanced/iosSaberThrow.h"

#ifdef JK_ENHANCED

#include <string.h>

#include "Dss/sithGamesave.h"
#include "General/stdString.h"
#include "Main/jkDev.h"
#include "Main/jkCoop.h"
#include "Main/jkHud.h"
#include "Main/sithMain.h"
#include "Gameplay/sithInventory.h"
#include "Gameplay/sithTime.h"
#include "Cog/sithCog.h"
#include "World/sithThing.h"
#include "World/sithWeapon.h"
#include "Devices/sithSoundMixer.h"
#include "Main/jkMain.h"
#include "World/jkPlayer.h"
#include "World/sithWorld.h"
#include "Engine/sithCamera.h"
#include "Enhanced/iosSceneSkip.h"
#include "Enhanced/iosAutoplay.h"
#include "Enhanced/iosLastWeapon.h"
#include "Gui/jkGUIEsc.h"
#include "stdPlatform.h"
#include "jk.h"

#define IOSGAME_QUICKSAVE_FNAME "quicksave.jks"
// How long (game time) a weapon picked on the touch overlay's wheel waits for
// the game to take it: a switch already under way and the new weapon's mount
// take about 1.5 s (iosGame_SelectWeapon)
#define IOSGAME_WEAPON_PICK_WAIT 3.0

// Mysteries of the Sith: the weapon each number key last selected, by weapon
// index (sithWeapon.c; not in its header)
extern int sithWeapon_motsAConv[10];

// The local player, if a level is running and it has player data
static SithThing* iosGame_GetPlayer(void)
{
    SithThing* pPlayer = sithPlayer_g_pLocalPlayerThing;
    if (!sithWorld_g_pCurrentWorld || !pPlayer || pPlayer->type != SITH_THING_PLAYER
        || !pPlayer->actorParams.pPlayer || pPlayer->actorParams.pPlayer == (SithPlayer*)-136)
        return NULL;
    return pPlayer;
}

// ------------------------------------------------------------ Force Jump

static int iosGame_forceJumpStyle = IOSGAME_JUMP_STEPS;

void iosGame_SetForceJumpStyle(int style)
{
    if (style >= 0 && style < IOSGAME_JUMP_NUM_STYLES) iosGame_forceJumpStyle = style;
}

int iosGame_GetForceJumpStyle(void)
{
    return iosGame_forceJumpStyle;
}

int iosGame_GetForceJumpRank(void)
{
    SithThing* pPlayer = iosGame_GetPlayer();
    return pPlayer ? (int)sithInventory_GetInventory(pPlayer, SITHBIN_F_JUMP) : 0;
}

float iosGame_ForceJumpHeld(float secHeld)
{
    const int rank = iosGame_GetForceJumpRank();
    if (iosGame_forceJumpStyle == IOSGAME_JUMP_CLASSIC || rank < 1) return secHeld;
    // (the script: under 0.15 s or past the longest, the highest; between, as held)
    const float longest = rank * IOSGAME_JUMP_STEP_SECS, lowest = 0.16f;
    if (iosGame_forceJumpStyle == IOSGAME_JUMP_STEPS) {
        if (rank == 1) return longest;
        int step = 1 + (int)(secHeld / IOSGAME_JUMP_STEP_SECS);
        if (step > rank) step = rank;
        return lowest + (longest - lowest) * (float)(step - 1) / (float)(rank - 1);
    }
    if (secHeld >= longest) return longest;
    return secHeld < lowest ? lowest : secHeld;
}

const char* iosGame_GetForcePowerName(void)
{
    SithThing* pPlayer = iosGame_GetPlayer();
    return pPlayer ? iosGame_GetPowerName(pPlayer->actorParams.pPlayer->curPower) : NULL;
}

const char* iosGame_GetPowerName(int bin)
{
    switch (bin)
    {
        case SITHBIN_F_JUMP:        return "JUMP";
        case SITHBIN_F_SPEED:       return "SPEED";
        case SITHBIN_F_SEEING:      return "SEEING";
        case SITHBIN_F_PULL:        return "PULL";
        case SITHBIN_F_HEALING:     return "HEALING";
        case SITHBIN_F_PERSUASION:  return "PERSUADE";
        case SITHBIN_F_BLINDING:    return "BLINDING";
        case SITHBIN_F_ABSORB:      return "ABSORB";
        case SITHBIN_F_PROTECTION:  return "PROTECT";
        case SITHBIN_F_THROW:       return "THROW";
        case SITHBIN_F_GRIP:        return "GRIP";
        case SITHBIN_F_LIGHTNING:   return "LIGHTNING";
        case SITHBIN_F_DESTRUCTION: return "DESTRUCT";
        case SITHBIN_F_DEADLYSIGHT: return "DEADLY SIGHT";
        // Mysteries of the Sith
        case SITHBIN_F_DEFENSE:     return "DEFENSE";
        case SITHBIN_F_FARSIGHT:    return "FAR SIGHT";
        case SITHBIN_F_PROJECT:     return "PROJECT";
        case SITHBIN_F_SABERTHROW:  return "SABER THROW";
        case SITHBIN_F_PUSH:        return "PUSH";
        case SITHBIN_F_CHAINLIGHT:  return "CHAIN LIGHT";
        default:                    return NULL;
    }
}

// A save of the player's (fname, as the game names it in the player's
// folder) loaded, as the Load menu would; bLoud: QUICK LOAD's messages
static int iosGame_LoadSaveFile(const char* fname, int bLoud)
{
    char path[128];
    char aFname[64];
    sithGamesave_Header header;
    int bHeaderOk = 0;

    // Single player only, and only once a level is running (the overlay is
    // hidden everywhere else anyway)
    if (sithNet_isMulti || !sithWorld_g_pCurrentWorld || !sithPlayer_g_pLocalPlayerThing)
        return 0;

    stdString_SafeStrCopy(aFname, fname, sizeof(aFname));
    sithGamesave_GetProfilePath(path, sizeof(path), aFname);
    stdFile_t f = pLowLevelHS->fileOpen(path, "rb");
    if (f)
    {
        // Same checks the Load menu makes before it lists a save
        bHeaderOk = pLowLevelHS->fileRead(f, &header, sizeof(header)) == sizeof(header)
                    && (header.version == 6 || header.version == 0x7D6);
        pLowLevelHS->fileClose(f);
    }
    if (!bHeaderOk)
    {
        if (bLoud)
            jkDev_PrintUniString(u"No quicksave yet");
        return 0;
    }
    header.episodeName[sizeof(header.episodeName) - 1] = 0;
    header.jklName[sizeof(header.jklName) - 1] = 0;
    header.saveName[255] = 0;

    // A weapon picked on the touch overlay's wheel and still waiting belongs
    // to the game being thrown away, not the one loaded
    iosGame_CancelWeaponPick();

    // Mirrors jkGuiSaveLoad_Show's load path: a save from this level restores
    // in place; one from another level goes through the level loader.
    if (__strcmpi(header.episodeName, sithWorld_g_pCurrentWorld->episodeName)
        || __strcmpi(header.jklName, sithWorld_g_pCurrentWorld->map_jkl_fname))
    {
        // The menu passes the part of the save name after '~' as the title
        char16_t* pTitle = __wcschr(header.saveName, U'~');
        pTitle = pTitle ? pTitle + 1 : header.saveName;
        jkMain_sub_4034D0(header.episodeName, aFname, header.jklName, pTitle);
    }
    else if (!jkPlayer_LoadSave(aFname))
    {
        if (bLoud)
            jkDev_PrintUniString(u"Quick load failed");
        return 0;
    }

    if (bLoud)
        jkDev_PrintUniString(u"Quick-loaded");
    return 1;
}

int iosGame_QuickLoad(void)
{
    return iosGame_LoadSaveFile(IOSGAME_QUICKSAVE_FNAME, 1);
}

int iosGame_LoadSave(const char* fname, int bLoud)
{
    return iosGame_LoadSaveFile(fname, bLoud);
}

int iosGame_CanOpenSaveLoad(int bSave)
{
    SithThing* pPlayer = sithPlayer_g_pLocalPlayerThing;
    // (single player, a level being played, not already on the way to a menu
    // or another level; not in one of the level's scenes, nor AUTOPLAY's show)
    if (sithNet_isMulti || !sithWorld_g_pCurrentWorld || !pPlayer || jkSmack_stopTick
        || jkSmack_currentGuiState != JK_GAMEMODE_GAMEPLAY || jkHud_bChatOpen)
        return 0;
    if (iosSceneSkip_InScene() || iosSceneSkip_IsSkipping() || iosAutoplay_IsOn())
        return 0;
    // (what the game menu offers: Save not while dead; in Mysteries of the
    // Sith, neither while the player's controls are taken, nor in its
    // cutscenes, where Escape skips the cutscene instead -- jkGuiEsc_Show)
    if (bSave && (pPlayer->flags & SITH_TF_DEAD))
        return 0;
    if (Main_bMotsCompat && ((pPlayer->actorParams.flags & SITH_AF_CONTROLSDISABLED) || jkGuiMultiplayer_mpcInfo.pCutsceneCog))
        return 0;
    return 1;
}

int iosGame_OpenSaveLoad(int bSave)
{
    if (!iosGame_CanOpenSaveLoad(bSave))
        return 0;
    // The game menu, as Escape opens it, told to go straight to the screen
    // and back to the game after it
    jkGuiEsc_ShowDirect(bSave);
    jkMain_do_guistate6();
    return 1;
}

int iosGame_IsMots(void)
{
    return Main_bMotsCompat ? 1 : 0;
}

int iosGame_IsPowerAvailable(int bin)
{
    SithThing* pPlayer = iosGame_GetPlayer();
    if (!pPlayer || bin < 0 || bin >= SITHBIN_NUMBINS)
        return 0;

    // The same test the next/previous power keys make (sithInventory_FindNextTypeID).
    // Jedi Knight's also wants the force power flag; Mysteries of the Sith's
    // goes by its own list of powers instead (sithInventory_aMotsForcePowerBins).
    int flags = sithInventory_g_aTypes[bin].flags;
    if (!(flags & SITHINVENTORY_TYPE_REGISTERED))
        return 0;
    if (!Main_bMotsCompat && !(flags & SITHINVENTORY_TYPE_AUTOAIM))
        return 0;
    return (pPlayer->actorParams.pPlayer->aItems[bin].state & SITHINVENTORY_ITEM_AVAILABLE) != 0;
}

int iosGame_GetPowerLevel(int bin)
{
    SithThing* pPlayer = iosGame_GetPlayer();
    if (!pPlayer || bin < 0 || bin >= SITHBIN_NUMBINS)
        return 0;

    // The stars the Force screen shows (jkGuiForce_ForceStarsDraw): 1-4 in
    // Jedi Knight once learned (none at 0), 0-4 in Mysteries of the Sith.
    // The Force screen stops at 4 (curLevel < 4), but it, the rank-8 capstone
    // and save loads write the bin directly (sithPlayer_SetInvItemAmount,
    // DSS_INVENTORY), without items.dat's min/max, so it is clamped here. A
    // float, truncated as the Force screen does.
    int level = (int)sithInventory_GetInventory(pPlayer, bin);
    return level < 0 ? 0 : (level > 4 ? 4 : level);
}

int iosGame_GetCurPower(void)
{
    SithThing* pPlayer = iosGame_GetPlayer();
    return pPlayer ? pPlayer->actorParams.pPlayer->curPower : -1;
}

void iosGame_SelectPower(int bin)
{
    SithThing* pPlayer = iosGame_GetPlayer();
    if (pPlayer && bin != pPlayer->actorParams.pPlayer->curPower)
        sithInventory_SelectPower(pPlayer, bin);
}

int iosGame_GetItem(int bin, int* pAmount, int* pActive)
{
    SithThing* pPlayer = iosGame_GetPlayer();
    *pAmount = 0;
    *pActive = 0;
    if (!pPlayer || bin < 0 || bin >= SITHBIN_NUMBINS || !sithInventory_IsInventoryAvailable(pPlayer, bin))
        return 0;
    // The HUD's inventory strip lists an item only while it has some
    *pAmount = (int)sithInventory_GetInventory(pPlayer, bin);
    *pActive = sithInventory_IsInventoryActivated(pPlayer, bin);
    return *pAmount > 0;
}

void iosGame_SelectItem(int bin)
{
    SithThing* pPlayer = iosGame_GetPlayer();
    if (pPlayer && bin != pPlayer->actorParams.pPlayer->curItemID)
        sithInventory_SelectItem(pPlayer, bin);
}

// ------------------------------------------------------------ weapons

const char* iosGame_GetWeaponName(int bin)
{
    switch (bin)
    {
        // Jedi Knight: the game's own names (jkstrings.uni SELECT1..SELECT0)
        case SITHBIN_FISTS:              return "FISTS";
        case SITHBIN_BRYARPISTOL:        return "BRYAR PISTOL";
        case SITHBIN_STORMTROOPER_RIFLE: return "STORMTROOPER RIFLE";
        case SITHBIN_THERMAL_DETONATOR:  return "THERMAL DETONATOR";
        case SITHBIN_TUSKEN_PROD:        return "BOWCASTER"; // items.dat's tusken_prod
        case SITHBIN_REPEATER:           return "REPEATER";
        case SITHBIN_RAIL_DETONATOR:     return "RAIL DETONATOR";
        case SITHBIN_SEQUENCER_CHARGE:   return "SEQUENCER CHARGE";
        case SITHBIN_CONCUSSION_RIFLE:   return "CONCUSSION RIFLE";
        case SITHBIN_LIGHTSABER:         return "LIGHTSABER";
        // Mysteries of the Sith: from the bins' names, short enough for its
        // 17 narrower slices with the ammo count under them
        case SITHBIN_MOTS_FISTS:              return "FISTS";
        case SITHBIN_MOTS_BRYARPISTOL:        return "BRYAR";
        case SITHBIN_MOTS_STORMTROOPER_RIFLE: return "RIFLE";
        case SITHBIN_MOTS_THERMAL_DETONATOR:  return "THERMAL";
        case SITHBIN_MOTS_REPEATER:           return "REPEATER";
        case SITHBIN_MOTS_RAIL_DETONATOR:     return "RAIL DET";
        case SITHBIN_MOTS_SEQUENCER_CHARGE:   return "SEQUENCER";
        case SITHBIN_MOTS_CONCUSSION_RIFLE:   return "CONC RIFLE";
        case SITHBIN_MOTS_EWEB:               return "E-WEB";
        case SITHBIN_MOTS_LIGHTSABER:         return "LIGHT- SABER"; // (one word too wide for its slice)
        case SITHBIN_MOTS_BLASTECH:           return "BLASTECH";
        case SITHBIN_MOTS_STORMTROOPER_SCOPE: return "SCOPE RIFLE";
        case SITHBIN_MOTS_FLASH_BOMB:         return "FLASH BOMB";
        case SITHBIN_MOTS_TUSKEN_PROD:        return "BOW- CASTER";
        case SITHBIN_MOTS_RAIL_SEEKER:        return "RAIL SEEKER";
        case SITHBIN_MOTS_MANUAL_SEQUENCER:   return "MANUAL SEQ";
        case SITHBIN_MOTS_CARBO_GUN:          return "CARBO GUN";
        default:                              return NULL;
    }
}

// The bin a weapon's ammo counter shows, as the HUD's (jkHud_GetWeaponAmmo),
// or -1 for none (fists, lightsaber)
static int iosGame_WeaponAmmoBin(int bin)
{
    if (Main_bMotsCompat)
    {
        // By weapon index (jkHud.c, Mysteries of the Sith branch), with the
        // same quirk: a number below 11 there is a weapon index, not a bin
        static const int aAmmo[21] = {
            -1, -1, SITHBIN_ENERGY, SITHBIN_ENERGY, SITHBIN_MOTS_THERMAL_DETONATOR, SITHBIN_CARBPELLETS,
            SITHBIN_POWER, SITHBIN_RAILCHARGES, SITHBIN_MOTS_SEQUENCER_CHARGE, SITHBIN_POWER, SITHBIN_EWEB_ROUNDS,
            -1, SITHBIN_ENERGY, SITHBIN_ENERGY, SITHBIN_MOTS_FLASH_BOMB, SITHBIN_POWER,
            -1, SITHBIN_SEEKRAILS, SITHBIN_MOTS_SEQUENCER_CHARGE, -1, SITHBIN_CARBPELLETS
        };
        int idx = sithInventory_SelectWeaponPrior(bin);
        if (idx < 0 || idx > 20)
            return -1;
        int ammo = aAmmo[idx];
        return (ammo < 11) ? sithInventory_SelectWeaponFollowing(ammo) : ammo;
    }
    // By bin (jkHud.c, Jedi Knight branch): thermal detonators and sequencer
    // charges are their own ammo
    static const int aAmmo[11] = {
        -1, -1, SITHBIN_ENERGY, SITHBIN_ENERGY, SITHBIN_THERMAL_DETONATOR, SITHBIN_POWER,
        SITHBIN_POWER, SITHBIN_RAILCHARGES, SITHBIN_SEQUENCER_CHARGE, SITHBIN_POWER, -1
    };
    return (bin >= 0 && bin <= 10) ? aAmmo[bin] : -1;
}

int iosGame_GetWeapon(int bin, int* pAmmo, int* pbSelectable)
{
    SithThing* pPlayer = iosGame_GetPlayer();
    *pAmmo = -1;
    *pbSelectable = 0;
    if (!pPlayer || bin < 0 || bin >= SITHBIN_NUMBINS || !(sithInventory_g_aTypes[bin].flags & ITEMINFO_WEAPON))
        return 0;
    // Every weapon is available from the start (items.dat's DEFAULT flag):
    // the player has one once its bin isn't empty
    if (sithInventory_GetInventory(pPlayer, bin) == 0.0 || !sithInventory_IsInventoryAvailable(pPlayer, bin))
        return 0;
    int ammoBin = iosGame_WeaponAmmoBin(bin);
    if (ammoBin >= 0 && ammoBin < SITHBIN_NUMBINS)
    {
        int ammo = (int)sithInventory_GetInventory(pPlayer, ammoBin); // truncated, as the HUD does
        *pAmmo = ammo < 0 ? 0 : ammo;
    }
    // What sithWeapon_SelectWeapon asks before it switches: the weapon cog's
    // answer to the ammo query (sender -1), which only reads the inventory.
    // (It turns auto-switching's bit 2 off around the question; so does this.)
    sithCog* pCog = sithInventory_g_aTypes[bin].cog;
    int bOk = 1;
    if (pCog)
    {
        int autoSwitch = sithWeapon_bAutoSwitch & 2, multiAutoSwitch = sithWeapon_bMultiplayerAutoSwitch & 2;
        sithWeapon_bAutoSwitch &= ~2;
        sithWeapon_bMultiplayerAutoSwitch &= ~2u;
        bOk = sithCog_SendMessageEx(pCog, SITH_MESSAGE_AUTOSELECT, SENDERTYPE_SYSTEM, -1, SENDERTYPE_THING, pPlayer->idx, 0, 0.0, 0.0, 0.0, 0.0) >= 0.0;
        sithWeapon_bAutoSwitch |= autoSwitch;
        sithWeapon_bMultiplayerAutoSwitch |= multiAutoSwitch;
    }
    // (Jedi Knight's saber while it is thrown: not until one is back, iosSaberThrowJk)
    if (iosSaberThrowJk_WeaponHeldBack(pPlayer, bin))
        bOk = 0;
    *pbSelectable = bOk;
    return 1;
}

// A weapon picked on the wheel, waiting for the game to take it (-1: none),
// when it was picked and until when it waits (game time)
static int iosGame_pendingWeapon = -1;
static flex32_t iosGame_pendingFrom = 0.0f, iosGame_pendingUntil = 0.0f;

int iosGame_GetCurWeapon(void)
{
    SithThing* pPlayer = iosGame_GetPlayer();
    if (!pPlayer)
        return -1;
    if (iosGame_pendingWeapon >= 0)
        return iosGame_pendingWeapon;
    if (sithWeapon_8BD024 != -1) // a switch under way: the weapon it goes to
        return sithWeapon_8BD024;
    return pPlayer->actorParams.pPlayer->curWeaponID;
}

void iosGame_CancelWeaponPick(void)
{
    iosGame_pendingWeapon = -1;
}

// LAST WPN: the weapon in hand noted each frame (iosLastWeapon), afresh with
// each level, player and game loaded. A saber thrown leaves the fists in
// hand, or none, until it is back: no switch, so from a throw on neither is
// noted until another weapon is in hand (the saber back, as a rule: then
// nothing has changed; one picked meanwhile counts at once). A throw is ours
// (iosSaberThrow, two sabers; iosSaberThrowJk, Jedi Knight's), or the game's
// own (Mysteries of the Sith, one saber): its power switched on while the
// saber flies (a game saved then and loaded too), or the saber in hand, then
// the fists or none, the saber gone from the inventory
#define IOSGAME_MOTS_BIN_SABERTHROW 37 // f_saberthrow
static SithThing* iosGame_pWeaponPlayer = NULL;
static SithWorld* iosGame_pWeaponWorld = NULL;
static int iosGame_bThrowFists = 0;
static int iosGame_bLastWeaponAsked = 0; // iosGame_HasLastWeapon's answer kept (below)

void iosGame_ForgetLastWeapon(void)
{
    iosLastWeapon_Reset();
    iosGame_bThrowFists = 0;
    iosGame_bLastWeaponAsked = 0;
}

void iosGame_WeaponTick(void)
{
    SithThing* pPlayer = iosGame_GetPlayer();
    if (pPlayer != iosGame_pWeaponPlayer || sithWorld_g_pCurrentWorld != iosGame_pWeaponWorld) {
        iosGame_pWeaponPlayer = pPlayer;
        iosGame_pWeaponWorld = sithWorld_g_pCurrentWorld;
        iosGame_ForgetLastWeapon();
    }
    if (!pPlayer || !pPlayer->actorParams.pPlayer) return;
    const int held = pPlayer->actorParams.pPlayer->curWeaponID;
    const int fists = Main_bMotsCompat ? SITHBIN_MOTS_FISTS : SITHBIN_FISTS;
    const int saber = Main_bMotsCompat ? SITHBIN_MOTS_LIGHTSABER : SITHBIN_LIGHTSABER;
    const int bThrown = iosSaberThrow_AnyOut() || iosSaberThrowJk_OnFists()
                     || (Main_bMotsCompat && sithInventory_IsInventoryActivated(pPlayer, IOSGAME_MOTS_BIN_SABERTHROW))
                     || ((held <= 0 || held == fists) && iosLastWeapon_Held() == saber && sithInventory_GetInventory(pPlayer, saber) <= 0.0);
    if (bThrown) iosGame_bThrowFists = 1;
    if (iosGame_bThrowFists) {
        if (held <= 0 || held == fists) return; // (any other weapon picked meanwhile counts at once)
        if (!bThrown) iosGame_bThrowFists = 0;
    }
    if (held > 0 && held < SITHBIN_NUMBINS) iosLastWeapon_Note(held); // (0: none in hand, as in a throw's switch)
}

int iosGame_GetLastWeapon(void)
{
    int ammo = 0, bSelectable = 0;
    const int bin = iosLastWeapon_Get();
    if (bin < 0 || !iosGame_GetPlayer() || !iosGame_GetWeapon(bin, &ammo, &bSelectable) || !bSelectable) return -1;
    return bin;
}

// The question iosGame_GetLastWeapon asks the weapon's cog, asked again only
// when what its answer hangs on changes -- the weapon in hand, the one
// before, how many of it and of its ammo the player has, whether it is
// available or held back by a throw -- or after IOSGAME_LASTWEAPON_RECHECK
// of game time (anything else a level's cog might look at)
#define IOSGAME_LASTWEAPON_RECHECK 0.5
int iosGame_HasLastWeapon(void)
{
    static float aKey[6];
    static flex_t secAsked = 0.0;
    static int bHas = 0;
    SithThing* pPlayer = iosGame_GetPlayer();
    const int bin = iosLastWeapon_Get();
    if (bin < 0 || !pPlayer || !pPlayer->actorParams.pPlayer || bin >= SITHBIN_NUMBINS) {
        iosGame_bLastWeaponAsked = 0;
        return 0;
    }
    const int ammoBin = iosGame_WeaponAmmoBin(bin);
    const float key[6] = {
        (float)pPlayer->actorParams.pPlayer->curWeaponID, (float)bin, (float)sithInventory_GetInventory(pPlayer, bin),
        (ammoBin >= 0 && ammoBin < SITHBIN_NUMBINS) ? (float)sithInventory_GetInventory(pPlayer, ammoBin) : -1.0f,
        (float)sithInventory_IsInventoryAvailable(pPlayer, bin), (float)iosSaberThrowJk_WeaponHeldBack(pPlayer, bin)
    };
    const flex_t now = sithTime_g_secGameTime;
    if (iosGame_bLastWeaponAsked && !memcmp(key, aKey, sizeof aKey) && now >= secAsked && now - secAsked < IOSGAME_LASTWEAPON_RECHECK)
        return bHas;
    memcpy(aKey, key, sizeof aKey);
    secAsked = now;
    iosGame_bLastWeaponAsked = 1;
    bHas = iosGame_GetLastWeapon() >= 0;
    return bHas;
}

// Hands the waiting pick to the game once it would take the weapon's number
// key, as sithWeapon_ProcessWeaponControls does; until then it waits. Called
// on picking and before every gameplay tick that isn't held.
static void iosGame_TryPendingWeapon(void)
{
    int bin = iosGame_pendingWeapon;
    if (bin < 0)
        return;
    SithThing* pPlayer = iosGame_GetPlayer();
    int ammo = 0, bSelectable = 0;
    // (The weapon in hand while a switch is under way is the one being put
    // away: picking it waits for the switch, then switches back.)
    if (!pPlayer || (pPlayer->flags & SITH_TF_DEAD) || !iosGame_GetWeapon(bin, &ammo, &bSelectable) || !bSelectable
        || (bin == pPlayer->actorParams.pPlayer->curWeaponID && sithWeapon_8BD024 == -1)
        || sithTime_g_secGameTime > iosGame_pendingUntil || sithTime_g_secGameTime < iosGame_pendingFrom)
    {
        // taken away, already in hand, waited long enough, or the game clock
        // went back (a game loaded some other way than QUICK LOAD)
        iosGame_pendingWeapon = -1;
        return;
    }
    // The number keys' gates: not while the weapon fires its own targeting,
    // a weapon mounts or holsters, or another switch is under way
    if ((pPlayer->weaponParams.flags & SITH_WF_EMITAITARGETEDEVENT) || sithTime_g_secGameTime < sithWeapon_secMountWait
        || sithWeapon_8BD024 != -1)
        return;
    iosGame_pendingWeapon = -1;
    if (Main_bMotsCompat)
    {
        // As its number key: asks the level's PLAYERACTION cog (it may say no,
        // once, as to a key press), and is remembered as that key's weapon
        int idx = sithInventory_SelectWeaponPrior(bin);
        if (idx <= 0)
            return;
        int inputFunc = INPUT_FUNC_ACTIVATE + ((idx % 10) ? (idx % 10) : 10);
        if (!sithThing_MotsTick(7, 0, (flex_t)inputFunc))
            return;
        sithWeapon_motsAConv[idx % 10] = idx;
    }
    sithWeapon_SelectWeapon(pPlayer, bin, 0);
}

int iosGame_SelectWeapon(int bin)
{
    int ammo = 0, bSelectable = 0;
    if (!iosGame_GetPlayer() || !iosGame_GetWeapon(bin, &ammo, &bSelectable) || !bSelectable)
        return 0;
    iosGame_pendingWeapon = bin;
    iosGame_pendingFrom = sithTime_g_secGameTime;
    iosGame_pendingUntil = sithTime_g_secGameTime + (flex32_t)IOSGAME_WEAPON_PICK_WAIT;
    iosGame_TryPendingWeapon();
    return 1;
}

static int iosGame_holdReasons = 0;
static int iosGame_bHolding = 0;

void iosGame_SetHoldReason(int reason, int bHold)
{
    if (bHold)
        iosGame_holdReasons |= reason;
    else
        iosGame_holdReasons &= ~reason;
}

void iosGame_SetHold(int bHold)
{
    iosGame_SetHoldReason(IOSGAME_HOLD_WHEEL, bHold);
}

int iosGame_WantsHold(void)
{
    return iosGame_holdReasons && !sithNet_isMulti;
}

int iosGame_HoldGameplay(void)
{
    int bHold = iosGame_WantsHold();
    if (bHold && !iosGame_bHolding)
    {
        // Sounds pause with the clock, as when the Esc menu opens
        sithTime_Pause();
        sithSoundMixer_StopAll();
        iosGame_bHolding = 1;
    }
    else if (!bHold && iosGame_bHolding)
    {
        // Picks the clock and the sounds up where they stopped, as leaving the
        // Esc menu does
        sithSoundMixer_ResumeAll();
        sithTime_Resume();
        iosGame_bHolding = 0;
    }
    // The world is still drawn while held, and drawing skips anything already
    // drawn this render tick -- which only the (skipped) update moves on
    if (bHold)
        sithAdvanceRenderTick();
    else
        iosGame_TryPendingWeapon(); // a weapon picked on the wheel, once the game would take it
    return bHold;
}

// Full force meter: Jedi rank x 50, the level the game itself fills it to
// (kyle.cog "Set Mana to full", force_well.cog, pow_mana.cog); the HUD's own
// 0-400 scale is the meter at the top rank. Mysteries of the Sith keeps its
// multiplayer top in the max mana bin (force_well.cog); in single player that
// bin is set out of reach and the cog caps the meter at rank x 50 itself (as it also does in co-op:
// jkCoopForce_CogIsMulti).
static float iosGame_GetForceManaMax(SithThing* pPlayer)
{
    if (Main_bMotsCompat && sithNet_isMulti && !jkCoop_IsActive())
    {
        float maxMana = (float)sithInventory_GetInventory(pPlayer, SITHBIN_MAXMANA);
        if (maxMana > 0.0f)
            return maxMana;
    }
    return (float)sithInventory_GetInventory(pPlayer, SITHBIN_JEDI_RANK) * 50.0f;
}

float iosGame_GetForceMana(int* pbFull)
{
    SithThing* pPlayer = iosGame_GetPlayer();
    *pbFull = 0;
    if (!pPlayer)
        return -1.0f;
    float mana = (float)sithInventory_GetInventory(pPlayer, SITHBIN_FORCEMANA);
    float maxMana = iosGame_GetForceManaMax(pPlayer);
    if (maxMana <= 0.0f)
        return 0.0f;
    if (mana >= maxMana)
        *pbFull = 1;
    float frac = mana / maxMana;
    return frac < 0.0f ? 0.0f : (frac > 1.0f ? 1.0f : frac);
}

int iosGame_GetHud(iosGameHud* pHud)
{
    memset(pHud, 0, sizeof(*pHud));
    pHud->ammo = -1;
    SithThing* pPlayer = iosGame_GetPlayer();
    if (!pPlayer)
        return 0;
    // (as jkHud_DrawGPU reads them for the gauges, kept in the same ranges)
    int maxHealth = (int)pPlayer->actorParams.maxHealth;
    int health = (int)pPlayer->actorParams.health;
    if (maxHealth < 1) maxHealth = 1;
    pHud->maxHealth = maxHealth;
    pHud->health = health < 0 ? 0 : (health > maxHealth ? maxHealth : health);
    int shields = (int)sithInventory_GetInventory(pPlayer, SITHBIN_SHIELDS);
    pHud->shields = shields < 0 ? 0 : (shields > SITHBIN_NUMBINS ? SITHBIN_NUMBINS : shields);
    int battery = (int)sithInventory_GetInventory(pPlayer, SITHBIN_BATTERY);
    pHud->battery = battery < 0 ? 0 : (battery > SITHBIN_NUMBINS ? SITHBIN_NUMBINS : battery);
    int ammo = jkHud_GetWeaponAmmo(pPlayer);
    if (ammo != -999)
    {
        pHud->ammo = ammo < 0 ? 0 : (ammo > 999 ? 999 : ammo);
        int ammoBin = iosGame_WeaponAmmoBin(pPlayer->actorParams.pPlayer->curWeaponID);
        if (ammoBin >= 0 && ammoBin < SITHBIN_NUMBINS)
        {
            int ammoMax = (int)sithInventory_GetInventoryMaximum(pPlayer, ammoBin);
            pHud->ammoMax = ammoMax > 0 ? ammoMax : 0;
        }
    }
    int bFull = 0;
    float mana = iosGame_GetForceMana(&bFull);
    pHud->mana = mana < 0.0f ? 0.0f : mana;
    pHud->bSurge = (pPlayer->playerInfo && pPlayer->playerInfo->bHasForceSurge) ? 1 : 0;
    return 1;
}

int iosGame_IsHolding(void)
{
    return iosGame_bHolding;
}

unsigned int iosGame_GetFrameCount(void)
{
    // Counted once per jkGame_Update, the same count the "framerate" console
    // command divides by time
    return (unsigned int)Video_dword_5528A0;
}

int iosGame_CanFly(void)
{
    return jkDev_Custom_CanFly();
}

int iosGame_ToggleFlight(void)
{
    return jkDev_Custom_ToggleFlight();
}

int iosGame_CanNoclip(void)
{
    return jkDev_Custom_CanNoclip();
}

int iosGame_ToggleNoclip(void)
{
    return jkDev_Custom_ToggleNoclip();
}

// (the overlay's numbers are jkDev's)
typedef char iosGame_assertSwitches[((int)IOSGAME_SWITCH_FLY == (int)JKDEV_SWITCH_FLY && (int)IOSGAME_SWITCH_NOCLIP == (int)JKDEV_SWITCH_NOCLIP
                                     && (int)IOSGAME_SWITCH_SLOWMO == (int)JKDEV_SWITCH_SLOWMO && (int)IOSGAME_SWITCH_NOAI == (int)JKDEV_SWITCH_NOAI
                                     && (int)IOSGAME_SWITCH_MAP == (int)JKDEV_SWITCH_MAP && (int)IOSGAME_NUM_SWITCHES == (int)JKDEV_SWITCH_NUM) ? 1 : -1];

int iosGame_CheatSwitchesUsable(void)
{
    return jkDev_Custom_SwitchesUsable();
}

int iosGame_CheatSwitchIsOn(int which)
{
    return jkDev_Custom_SwitchIsOn(which);
}

int iosGame_SetCheatSwitch(int which, int bOn)
{
    return jkDev_Custom_SetSwitch(which, bOn);
}

void iosGame_CheatSwitchesOff(void)
{
    jkDev_Custom_SwitchesOff();
}

int iosGame_IsSithEwokOn(void)
{
    return jkDev_Custom_SithEwokIsOn();
}

int iosGame_ToggleSithEwok(void)
{
    return jkDev_Custom_ToggleSithEwok();
}

int iosGame_TakeSithEwokTypedOff(void)
{
    return jkDev_Custom_TakeSithEwokTypedOff();
}

int iosGame_TakeSithEwokTypedOn(void)
{
    return jkDev_Custom_TakeSithEwokTypedOn();
}

void iosGame_SetCheatShown(int bShown)
{
    jkDev_Custom_SetSithEwokShown(bShown);
}

int iosGame_IsSaberButtonShown(void)
{
    return jkDev_Custom_SaberButtonShown();
}

float iosGame_SfxVolume(void)
{
    return (float)jkGuiSound_sfxVolume;
}

int iosGame_IsFlying(void)
{
    return jkDev_Custom_IsFlying();
}

int iosGame_NumPickableLevels(void)
{
    return jkDev_Custom_CanPickLevel() ? jkDev_Custom_NumLevels() : 0;
}

int iosGame_GoToLevel(int level)
{
    return jkDev_Custom_GoToLevel(level);
}

int iosGame_NumLevelRows(void)
{
    return jkDev_Custom_NumLevelRows();
}

int iosGame_LevelRowInfo(int row, int* pLevel, char* pTitle, int titleLen, char* pFile, int fileLen)
{
    return jkDev_Custom_LevelRowInfo(row, pLevel, pTitle, titleLen, pFile, fileLen);
}

int iosGame_GoToLevelRow(int row)
{
    return jkDev_Custom_GoToLevelRow(row);
}

int iosGame_IsMultiplayer(void)
{
    return sithNet_isMulti ? 1 : 0;
}

int iosGame_IsAlwaysRun(void)
{
    // The option's checkbox sets bit 2 (jkGuiControlOptions_Show), saved with
    // the player's controls (sithControl_WriteConf "flags="). Both
    // sithControl_PlayerMovement and its Mysteries of the Sith version run
    // when it is set or INPUT_FUNC_FAST (Shift) is held.
    return (sithWeapon_controlOptions & 2) ? 1 : 0;
}

void iosGame_SetAlwaysRun(int bOn)
{
    // As the Controls > Options screen does on OK (jkGuiControlOptions_Show):
    // the bit set or cleared, and the player's settings saved with it
    if (bOn)
        sithWeapon_controlOptions |= 2;
    else
        sithWeapon_controlOptions &= ~2;
    if (jkPlayer_playerShortName[0])
        jkPlayer_WriteConf(jkPlayer_playerShortName);
}

// What one count on a mouse axis adds to an input function's axis, summed
// over its raw bindings to that axis: sithControl_GetAxis reverses each one
// that is reversed and scales it by its binaryAxisVal (none if 0)
static float iosGame_MouseAxisScale(int func, int axis)
{
    float scale = 0.0f;
    stdControlKeyInfo* pInfo = &sithControl_aInputFuncToKeyinfo[func];
    for (uint32_t i = 0; i < pInfo->numEntries; i++)
    {
        stdControlKeyInfoEntry* pEntry = &pInfo->aEntries[i];
        if (pEntry->dxKeyNum != axis || !(pEntry->flags & INPUT_MAPPING_FLAG_RAW_AXIS))
            continue;
        float v = (pEntry->binaryAxisVal != 0.0f) ? (float)pEntry->binaryAxisVal : 1.0f;
        scale += (pEntry->flags & INPUT_MAPPING_FLAG_AXIS_REVERSED) ? -v : v;
    }
    return scale;
}

void iosGame_GetMouseLookDegrees(float* pTurn, float* pPitch)
{
    // The turn axis is how far the player turns left in a frame (degrees:
    // the turn rate is set to it times the frame rate), the pitch axis how
    // far the head tilts up
    *pTurn = -iosGame_MouseAxisScale(INPUT_FUNC_TURN, AXIS_MOUSE_X);
    *pPitch = -iosGame_MouseAxisScale(INPUT_FUNC_PITCH, AXIS_MOUSE_Y);
}

void iosGame_ShowMessage(const char* pAscii)
{
    char16_t msg[128];
    int i = 0;
    for (; pAscii[i] && i < 127; i++)
        msg[i] = (unsigned char)pAscii[i];
    msg[i] = 0;
    jkDev_PrintUniString(msg);
}

void iosGame_ShowMessageInPlace(const char* pAscii)
{
    char16_t msg[128];
    int i = 0;
    for (; pAscii[i] && i < 127; i++)
        msg[i] = (unsigned char)pAscii[i];
    msg[i] = 0;
    jkDev_Custom_PrintInPlace(msg);
}

void iosGame_ToggleChat(void)
{
    if (jkHud_bChatOpen)
    {
        jkHud_idk_time(); // closes it, as Return does after sending
        return;
    }
    if (iosGame_GetPlayer())
        jkHud_Chat();
}

// The view the player picked (VIEW): the game's own camera choice (0 first
// person, 1 third) is kept to it. Only that choice changes here; the camera
// itself only while one of those two is showing, so the idle camera, a
// cutscene's or the photo cameras are left alone, and come back to it
static int iosGame_bThirdPerson = 0;

void iosGame_SetThirdPerson(int bThird)
{
    iosGame_bThirdPerson = bThird ? 1 : 0;
    iosGame_ViewTick();
}

int iosGame_IsThirdPerson(void)
{
    return iosGame_bThirdPerson;
}

void iosGame_ViewTick(void)
{
    SithThing* pPlayer = iosGame_GetPlayer();
    if (!pPlayer || (pPlayer->flags & (SITH_TF_DEAD | SITH_TF_DESTROYED)) || !sithCamera_g_pCurCamera) return;
    sithCamera_g_curCycleCamNum = iosGame_bThirdPerson;
    // (the camera itself: only the player's own view the other way round -- not
    // a cutscene, even one the level shows through the same camera)
    SithCamera* pWant = &sithCamera_g_aCameras[iosGame_bThirdPerson];
    SithCamera* pOther = &sithCamera_g_aCameras[!iosGame_bThirdPerson];
    if (sithCamera_g_pCurCamera == pOther && pOther->pPrimaryFocusThing == pPlayer && pWant->pPrimaryFocusThing == pPlayer
        && !(sithCamera_g_stateFlags & 1))
        sithCamera_SetCurrentToCycleCamera();
}

void iosGame_ViewKeyCycled(void)
{
    // (a keyboard's camera key: taken as the player's pick; the overlay
    // reads it back and remembers it)
    iosGame_bThirdPerson = sithCamera_g_curCycleCamNum ? 1 : 0;
}

#endif // JK_ENHANCED

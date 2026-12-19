// Added: entire file. Game-side helpers for the iOS touch overlay.
//
// iosTouch.m can't include engine headers (types.h's BOOL clashes with
// Objective-C's), so whatever it needs to know about or do to the game goes
// through these plain C functions.

#ifndef _PLATFORM_IOS_IOSGAME_H
#define _PLATFORM_IOS_IOSGAME_H

#ifdef JK_ENHANCED

#ifdef __cplusplus
extern "C" {
#endif

// Short name of the player's currently selected force power ("SPEED",
// "LIGHTNING"...), or NULL if there is no player or no power selected yet.
const char* iosGame_GetForcePowerName(void);

// Loads quicksave.jks: in place if it was saved on the current level, through
// the normal level load (as the Load menu does) if it's from another level.
// Prints a message either way. Returns 1 if a load was started. A weapon
// picked on the touch overlay's wheel and still waiting is dropped.
int iosGame_QuickLoad(void);
// ...and any save of the player's by its file name (AUTOPLAY's Before
// AUTOPLAY save); bLoud: QUICK LOAD's messages. 1: loading (or loaded).
int iosGame_LoadSave(const char* fname, int bLoud);
// The game's own Save (bSave) or Load screen, as the game menu opens it, but
// straight away: back to the game once it is done (saved, cancelled; a save
// loaded). The touch overlay's SAVE and LOAD tapped. 1 if it is on its way;
// 0 where the game menu wouldn't offer it now (multiplayer, no level being
// played, dead for Save; Mysteries of the Sith's controls taken or a
// cutscene), nor in one of the level's scenes, AUTOPLAY's show, or with the
// typing line open.
int iosGame_CanOpenSaveLoad(int bSave);
int iosGame_OpenSaveLoad(int bSave);

// Whether Mysteries of the Sith is running (it has its own force powers).
int iosGame_IsMots(void);

// Whether the player can select this force power (bin) right now: learned,
// and allowed by rank and path. The test the next/previous power keys make.
int iosGame_IsPowerAvailable(int bin);

// A force power's level, 0-4: its bin's amount (the stars its Force screen
// shows), whole stars only. 0 if there is no player.
int iosGame_GetPowerLevel(int bin);

// Short name of a force power bin ("SPEED"...), or NULL if it isn't one.
const char* iosGame_GetPowerName(int bin);

// The selected force power's bin, or -1.
int iosGame_GetCurPower(void);

// Selects a force power, as the next/previous power keys do.
void iosGame_SelectPower(int bin);

// Force Jump's style (the tray's JUMP; remembered by the overlay). The game's
// own script (force_jump.cog) jumps on the lift, as high as FORCE was held:
// from 0.15 s to its longest, 0.35 s a star (4 stars: 1.4 s); but a tap
// under 0.15 s, like a hold past the longest, is its highest jump.
//   SMOOTH: a tap is its lowest jump, a hold goes higher
//     smoothly, to the highest at the longest.
//   STEPS (the default): as high as the step reached, one a star: the lowest at once, one
//     step higher every 0.35 s, the highest at the last.
//   CLASSIC: the game's own, unchanged.
enum { IOSGAME_JUMP_SMOOTH = 0, IOSGAME_JUMP_STEPS, IOSGAME_JUMP_CLASSIC, IOSGAME_JUMP_NUM_STYLES };
#define IOSGAME_JUMP_STEP_SECS 0.35f // (a star's hold, as the game's script has it)
void iosGame_SetForceJumpStyle(int style);
int iosGame_GetForceJumpStyle(void);
// The local player's Force Jump stars (its bin's amount; 0: not learned)
int iosGame_GetForceJumpRank(void);
// For the game's script, as it ends a Force Jump (sithCogFunctionPlayer's
// DeactivateBin, single player, the local player): how long FORCE was held
// in the style chosen, for the jump to go as high as it says
float iosGame_ForceJumpHeld(float secHeld);

// Short name of a weapon bin ("BRYAR PISTOL"...; Mysteries of the Sith's are
// bins 121-140), or NULL if it isn't one.
const char* iosGame_GetWeaponName(int bin);

// Whether the player has this weapon: its bin isn't empty (thermal
// detonators' and sequencer charges' bins are their count) and it is
// available. *pAmmo: what the HUD's ammo counter would show with it in hand
// (the same ammo bin, whole and at least 0), -1 for none (fists, lightsaber);
// *pbSelectable: whether selecting it would be taken -- the weapon cog's
// answer to the game's ammo question (as sithWeapon_SelectWeapon asks it) is
// not "no". All 0 / -1 if there is no player or it isn't a weapon.
int iosGame_GetWeapon(int bin, int* pAmmo, int* pbSelectable);

// The weapon in hand -- or the one it is changing to (a switch under way, or
// a pick waiting, see iosGame_SelectWeapon), or -1 if there is no player.
int iosGame_GetCurWeapon(void);

// Selects a weapon as its number key would, once the game would take that
// key: not while a weapon mounts or another switch is under way (the keys are
// ignored then), so the pick waits, trying again before every gameplay tick,
// for up to 3 s of game time. The weapon a switch under way is putting away
// can be picked too: once the switch is done, the game switches back. It is
// dropped if the weapon can't be selected any more, or the game clock goes
// back (a game loaded). Mysteries of the Sith: asks the level's PLAYERACTION
// cog first, as the key does, and is remembered as that key's weapon.
// Returns 1 if it was taken or is waiting.
int iosGame_SelectWeapon(int bin);
// LAST WPN: the weapon held before the one in hand (however the switch came
// about), noted once a frame (iosGame_WeaponTick, from enh_Tick); its bin if
// the player can switch to it now (had, with ammo), else -1. A new level or
// a game loaded starts afresh; a Saber Throw's fists in the meantime aren't
// a switch.
void iosGame_WeaponTick(void);
int iosGame_GetLastWeapon(void);
// ...whether it has one, for LAST WPN's look each frame (the weapon's cog
// asked again only when what its answer hangs on changes)
int iosGame_HasLastWeapon(void);
// A game loaded or a level opened: nothing held before (jkDev)
void iosGame_ForgetLastWeapon(void);

// Drops a pick still waiting (NEXT WPN tapped, the overlay reset, QUICK LOAD).
void iosGame_CancelWeaponPick(void);

// Whether the player has an item (bin) to use right now; also its count and
// whether it is switched on (field light, IR goggles).
int iosGame_GetItem(int bin, int* pAmount, int* pActive);

// Makes an item the selected one, so the use-item key uses it.
void iosGame_SelectItem(int bin);

// While any reason is set, gameplay holds still (single player only): the
// world is drawn but not updated. Each reason is set and cleared on its own,
// so one ending never lets go of another.
#define IOSGAME_HOLD_WHEEL  1 // the touch overlay's force or weapon wheel is open
#define IOSGAME_HOLD_PHOTOS 2 // the system is asking for Photos access
#define IOSGAME_HOLD_SELFIE 4 // a selfie is being taken (iosSelfie)
#define IOSGAME_HOLD_FREEZE 8 // the action frozen for photos (iosFreeze)
#define IOSGAME_HOLD_PADMENU 16 // a game controller's options are open (iosPad)
#define IOSGAME_HOLD_LEVELS 32 // the touch overlay's level list is open (cheat mode)
#define IOSGAME_HOLD_AUTOPLAY 64 // the touch overlay's AUTOPLAY panel is open
#define IOSGAME_HOLD_MOVE 128 // the touch overlay's MOVE BUTTONS is open
#define IOSGAME_HOLD_CHEATMENU 256 // the touch overlay's cheat menu is open (CHEAT tapped)
void iosGame_SetHoldReason(int reason, int bHold);

// The wheels' reason (IOSGAME_HOLD_WHEEL).
void iosGame_SetHold(int bHold);

// Called once per gameplay tick: returns 1 if this tick should not update the
// world (and keeps the game clock paused meanwhile). A tick that does update
// it first hands the game a weapon picked on the wheel, if it would take it.
int iosGame_HoldGameplay(void);

// Whether gameplay is being held right now (drawing still runs: what it
// animates on its own, like the weapon in view, should stay still too).
int iosGame_IsHolding(void);

// Whether something wants the game held (a wheel...; never in multiplayer):
// what iosGame_HoldGameplay acts on, asked without doing anything
int iosGame_WantsHold(void);

// Opens the typing line (where cheats go), or closes it if it is open.
void iosGame_ToggleChat(void);

// A line on the game's message line, as "Game saved" is (plain ASCII).
void iosGame_ShowMessage(const char* pAscii);
// ...one that changes as it goes (a count): in place of the last one put up
// this way, while that is still the newest line showing
void iosGame_ShowMessageInPlace(const char* pAscii);

// How full the force meter is, 0..1 (*pbFull: as full as it gets right now),
// or -1 when there is no player.
float iosGame_GetForceMana(int* pbFull);

// What the HUD's corner gauges show, for the overlay's pills (the tray's HUD:
// SPLIT, STRIP): health (0..its maximum), shields (0..200), the ammo of the
// weapon in hand as the right gauge counts it (-1 for none: fists, the
// saber), how much of it there can be (0 unknown), the Force meter as FORCE's
// ring has it (0..1), a Force surge, the battery (0..200). Returns 0 (all
// cleared) when there is no player.
typedef struct {
    int health, maxHealth;
    int shields;
    int ammo, ammoMax;
    float mana;
    int bSurge;
    int battery;
} iosGameHud;
int iosGame_GetHud(iosGameHud* pHud);

// Frames the game has drawn so far (it goes back to 0 when the video mode is
// set again). For the touch overlay's FPS readout.
unsigned int iosGame_GetFrameCount(void);

// Whether the game's Always Run option (Setup > Controls > Options) is on.
// Both games run while it is on, or while the run key (Shift) is held. It
// can change in the options menu, so the touch overlay reads it every frame.
int iosGame_IsAlwaysRun(void);
// ...switched on or off as that checkbox does (and saved with the player's
// settings, as its screen's OK does): the touch overlay's tray RUN
void iosGame_SetAlwaysRun(int bOn);

// The sithewok cheat's flight (jkDev_Custom_ToggleFlight): whether it can be
// switched now (sithewok on, single player, not noclip, alive), and switching
// it (1: flying now; 0: not; -1: can't). Android's touch overlay's JUMP held
// still switches it (iOS's: the cheat menu, iosGame_SetCheatSwitch).
int iosGame_CanFly(void);
int iosGame_ToggleFlight(void);

// ...and its noclip, likewise (jkDev_Custom_ToggleNoclip): Android's touch
// overlay's ACT held still switches it.
int iosGame_CanNoclip(void);
int iosGame_ToggleNoclip(void);

// The touch overlay's cheat menu (a tap on CHEAT): the games' own cheats as
// switches (jkDev_Custom_SetSwitch), single player only, sithewok on or not:
// IOSGAME_SWITCH_FLY (as "eriamjh": JUMP rises, DUCK sinks), _NOCLIP,
// _SLOWMO ("slowmo": a fifth of the speed), _NOAI ("whiteflag": the AI off,
// enemies stand still), _MAP ("5858lvr": the whole map). Whether they can be
// switched now; each one's state; setting one (1: on now; 0: off; -1:
// can't); and all those the menu turned on, off (CHEAT hidden). A new level
// or a game loaded ends those the menu turned on, by itself.
enum { IOSGAME_SWITCH_FLY = 0, IOSGAME_SWITCH_NOCLIP, IOSGAME_SWITCH_SLOWMO, IOSGAME_SWITCH_NOAI, IOSGAME_SWITCH_MAP, IOSGAME_NUM_SWITCHES };
int iosGame_CheatSwitchesUsable(void);
int iosGame_CheatSwitchIsOn(int which);
int iosGame_SetCheatSwitch(int which, int bOn);
void iosGame_CheatSwitchesOff(void);

// ...and its level pick (jkDev_Custom_GoToLevel): how many levels can be
// picked now (0: none, sithewok off or multiplayer), and loading one by
// number (1: loading). The touch overlay's DUCK held counts them.
int iosGame_NumPickableLevels(void);
// The sithewok cheat itself: whether it is on (as the typed cheat left it
// too), and switching it as typing it would (typing "sithewok" switches it).
// Toggle: 1 on now, 0 off now, -1 can't (multiplayer, no player).
int iosGame_IsSithEwokOn(void);
int iosGame_ToggleSithEwok(void);
// Whether sithewok last went off by being typed ("sithewok" again),
// once: the overlay then hides CHEAT
int iosGame_TakeSithEwokTypedOff(void);
// Whether sithewok last went on by being typed, once: the overlay then plays
// the Emperor (iosCheatLaugh), as its own CHEAT does; never for AUTOPLAY's
int iosGame_TakeSithEwokTypedOn(void);
// Whether the overlay's CHEAT button is showing (glowing red while the cheat
// is on): then a new level puts sithewok on again without saying so
void iosGame_SetCheatShown(int bShown);
// Whether the overlay's SABER shows: the player has the saber for real (the
// game gave it, not just a cheat), or sithewok is on
int iosGame_IsSaberButtonShown(void);
// The view the player picked (the overlay's VIEW: 0 first person, 1 third;
// remembered there). Kept as the game's own camera choice (its camera key's):
// a new level, a load or the game's own idle camera ending come back to it,
// and the idle camera (and the photo cameras) are left to come and go
void iosGame_SetThirdPerson(int bThird);
int iosGame_IsThirdPerson(void);
// Once a frame: the game's camera choice put back to the player's, if
// something reset it (a new level, a load); and the camera key's own change
// taken as the player's
void iosGame_ViewTick(void);
void iosGame_ViewKeyCycled(void);
// The game's sound effects volume (0..1, the Sound setup screen's)
float iosGame_SfxVolume(void);

// Whether sithewok's flight is on now (Android's overlay: JUMP held rises
// then, rather than switching it off: a double tap does that)
int iosGame_IsFlying(void);
int iosGame_GoToLevel(int level);
// The level list (the touch overlay's LEVEL, in cheat mode,
// jkDev_Custom_NumLevelRows): how many rows it has now (0: no level can be
// picked now); row n's (from 0) level number (*pLevel; 0 for Mysteries of the
// Sith's secret level, a last row when the player's files have it), its title
// as the loading screen shows it (UTF-8, "" if it has none) and its file (0:
// no such row); and loading row n (1: loading). A level number with two
// levels (Jedi Knight's light and dark paths) has a row for each.
int iosGame_NumLevelRows(void);
int iosGame_LevelRowInfo(int row, int* pLevel, char* pTitle, int titleLen, char* pFile, int fileLen);
int iosGame_GoToLevelRow(int row);
// Whether a multiplayer game (co-op too) is going on
int iosGame_IsMultiplayer(void);

// How far one count of mouse movement turns the view (*pTurn: degrees right
// per count right) and tilts it (*pPitch: degrees down per count down), as
// the game's mouse look bindings have it (Setup > Controls > Mouse:
// sensitivity, reverse); 0 for an axis with nothing bound. Lets the touch
// overlay's gyro aiming turn the view by an exact angle. Read every frame:
// the bindings can change in the menu.
void iosGame_GetMouseLookDegrees(float* pTurn, float* pPitch);

#ifdef __cplusplus
}
#endif

#endif // JK_ENHANCED

#endif // _PLATFORM_IOS_IOSGAME_H

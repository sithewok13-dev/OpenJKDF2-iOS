// Added: entire file. See iosTouch.h.
// Written to work with or without ARC (no weak refs; the overlay lives for
// the whole process).

#ifdef TARGET_IOS

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreMotion/CoreMotion.h>
#import <AudioToolbox/AudioToolbox.h>
#include <SDL3/SDL.h>
#include <os/lock.h>
#include <math.h>
#include <string.h>

#include "Platform/iOS/iosTouch.h"
#include "Platform/iOS/iosGame.h"
#include "Platform/iOS/iosCapture.h"
#include "Platform/iOS/iosPhotos.h"
#include "Platform/iOS/iosCheatLaugh.h"
#include "Platform/iOS/iosSelfie.h"
#include "Platform/iOS/iosSelfieShots.h"
#include "Platform/iOS/iosFreeze.h"
#include "Platform/iOS/iosCinema.h"
#include "Platform/iOS/iosSaber.h"
#include "Enhanced/iosSaberShape.h"
#include "Enhanced/iosSaberThrowJk.h"
#include "Enhanced/iosSaberWheel.h"
#include "Enhanced/enhTick.h"
#include "Platform/platServices.h"
#include "Platform/iOS/iosPad.h"
#include "Platform/iOS/iosPadPanel.h"
#include "Platform/iOS/iosKbMouse.h"
#include "Platform/iOS/iosAutoplayPanel.h"
#include "Enhanced/iosAutoplay.h"
#include "Enhanced/iosSceneSkip.h"
#include "Enhanced/iosItemIcons.h"
#include "Enhanced/iosWeaponPics.h"
#include "Platform/iOS/IOSTouchLayout.h"
#include "Platform/iOS/iosHudGauges.h"
#include "Platform/iOS/iosHudPills.h"

// (what is made here and handed on: let go of once used, with ARC or without)
#if __has_feature(objc_arc)
#define IOSTOUCH_AUTORELEASE(x) (x)
#else
#define IOSTOUCH_AUTORELEASE(x) [(x) autorelease]
#endif

extern SDL_Window* displayWindow;
extern int stdControl_bControlsActive;
extern int stdControl_bControllerEscapeKey;
extern int jkCutscene_isRendering;
extern int jkGuiRend_IsMenuActive(void);
extern int jkHud_IosGetRightGaugeRectPt(float* pX0, float* pY0, float* pX1, float* pY1);
extern int jkHud_IosGetLeftGaugeRectPt(float* pX0, float* pY0, float* pX1, float* pY1);
extern int Window_lastXRel;
extern int Window_lastYRel;
extern int jkHud_bChatOpen;
extern unsigned int jkHud_IosDialFrames(void);

// Look speed: game mouse units per point of finger travel.
#define IOSTOUCH_LOOK_SCALE_X 1.6f
#define IOSTOUCH_LOOK_SCALE_Y 1.3f
// Stick: radius in points (and its knob's), dead zone as a fraction of it.
// It appears wherever the left thumb lands in the left IOSTOUCH_STICK_ZONE of
// the screen, and only while that thumb is down. It walks, however far it is
// pushed.
#define IOSTOUCH_STICK_ZONE 0.42f
#define IOSTOUCH_STICK_RADIUS 60.0f
#define IOSTOUCH_STICK_KNOB 24.0
#define IOSTOUCH_STICK_DEADZONE 0.30f
// Running, as in Alien: Isolation: while the game's Always Run option is off,
// a run marker shows with the stick -- a small circle (radius IOSTOUCH_RUN_R)
// IOSTOUCH_RUN_DIST above the stick's centre, joined to its ring by a line.
// Where the top row or the top of the screen is in the way it comes down
// toward the stick, no nearer than IOSTOUCH_RUN_MIN_DIST (just clear of the
// ring, and past IOSTOUCH_RUN_ON, so a thumb on it always runs); where even
// that doesn't fit, there is no marker and the stick only walks. The thumb
// pushed up past the ring to it -- at least IOSTOUCH_RUN_ON from the stick's
// centre, pointing within IOSTOUCH_RUN_CONE degrees of the marker -- runs
// straight ahead (W + Shift, the run key), the knob on the marker; back under
// IOSTOUCH_RUN_OFF, or more than IOSTOUCH_RUN_CONE_OFF degrees off, it walks
// again.
#define IOSTOUCH_RUN_R 15.0
#define IOSTOUCH_RUN_DIST 100.0
#define IOSTOUCH_RUN_MIN_DIST 76.0
#define IOSTOUCH_RUN_ON 70.0
#define IOSTOUCH_RUN_OFF 60.0
#define IOSTOUCH_RUN_CONE 30.0
#define IOSTOUCH_RUN_CONE_OFF 40.0

// Buttons show at this opacity while untouched, so they hide less of the game;
// a touched one shows at full strength
#define IOSTOUCH_IDLE_ALPHA 0.65
// Edge-to-edge gap between the buttons around FIRE (the arc, ALT and FORCE)
#define IOSTOUCH_CLUSTER_GAP 30.0f
// A button takes touches up to this far outside its edge (buttonAt, isPoint)
#define IOSTOUCH_TOUCH_SLOP 6.0
// The wheels (force and weapons, see the maps below): the outer radius, at most
// IOSTOUCH_WHEEL_R1_MAX points; the hole in the middle, a fraction of that;
// how far the slice pointed at pops out
#define IOSTOUCH_WHEEL_R1_MAX 168.0
#define IOSTOUCH_WHEEL_R0_FRAC 0.37
#define IOSTOUCH_WHEEL_POP 10.0
#define IOSTOUCH_PICWHEEL_UNITS 524.0 // the weapon wheel's glass look: its previews' ring, in their pixels (sizes are scaled from it)
// FORCE WHEEL, NEXT WPN and LAST WPN each take three gestures. A quick tap
// (lifted sooner than IOSTOUCH_WHEEL_HOLD by the touch's own clock, never
// IOSTOUCH_WHEEL_OPEN_SLIDE from where it went down) presses the button's key:
// the next learned power, the next weapon (LAST WPN: back to the weapon held
// before, if there is one). Sliding that far opens the wheel (LAST WPN's:
// the weapon wheel, NEXT WPN's)
// at once, to slide to a slice; held still for IOSTOUCH_WHEEL_HOLD (known as
// the SAVE hold is) it opens to tap one.
// Sliding to pick is measured from where the thumb went down on the button:
// it points nowhere until IOSTOUCH_WHEEL_DEAD points away (keep this small:
// NEXT WPN, in the top row, has only ~30pt of screen above it for the slices
// pointing up; LAST WPN too), the point it is measured from trails at most
// IOSTOUCH_WHEEL_LEASH behind the thumb (so turning back after a long slide
// is quick), and a slice stays picked until the thumb points
// IOSTOUCH_WHEEL_HYST degrees past its edge. On the wheel itself the slice
// under the thumb is picked. A lift that never slid as far as
// IOSTOUCH_WHEEL_DEAD leaves the wheel open to tap a slice.
#define IOSTOUCH_WHEEL_OPEN_SLIDE 10.0
#define IOSTOUCH_WHEEL_HOLD 0.3
#define IOSTOUCH_WHEEL_DEAD 14.0
#define IOSTOUCH_WHEEL_LEASH 60.0
#define IOSTOUCH_WHEEL_HYST 4.0
#define IOSTOUCH_WHEEL_CANCEL (-2) // "slice" of the gap at the bottom
// A learned power's level (0-4) shows under its name as a row of
// IOSTOUCH_WHEEL_STARS star slots, the first that many filled: each in a cell
// IOSTOUCH_WHEEL_STAR_CELL points across, IOSTOUCH_WHEEL_STAR_STEP apart,
// IOSTOUCH_WHEEL_STAR_GAP below the name. The star's points reach
// IOSTOUCH_WHEEL_STAR_R from its middle, the notches between them a fraction
// IOSTOUCH_WHEEL_STAR_INNER of that. Empty stars are outlines
// IOSTOUCH_WHEEL_STAR_LINE wide; filled ones have an IOSTOUCH_WHEEL_STAR_EDGE
// dark edge. All but the gap scale down together on a wheel whose slices are
// too narrow for them.
#define IOSTOUCH_WHEEL_STARS 4
#define IOSTOUCH_WHEEL_STAR_CELL 8.0
#define IOSTOUCH_WHEEL_STAR_STEP 9.0
#define IOSTOUCH_WHEEL_STAR_GAP 2.0
#define IOSTOUCH_WHEEL_STAR_R 4.3
#define IOSTOUCH_WHEEL_STAR_INNER 0.45
#define IOSTOUCH_WHEEL_STAR_LINE 0.9
#define IOSTOUCH_WHEEL_STAR_EDGE 0.2
#define IOSTOUCH_WHEEL_STAR_MIN 0.6 // smallest scale (fitWheelLabels)
// A weapon's ammo count shows under its name the same way, as a number in
// the IOSTOUCH_WHEEL_AMMO_FONT pt digits font, fitted for three digits; on a
// wheel too narrow for that, smaller, down to IOSTOUCH_WHEEL_AMMO_MIN. Its row
// is as tall as the digits themselves (IOSTOUCH_WHEEL_AMMO_INK of the font
// size: the system font's digits are as tall as its capitals, 1443 of its
// 2048 units), not the whole line, so they sit the star gap under the name as
// the stars do; the digits are about centred in their line, so the label,
// a line tall, is centred on the row.
#define IOSTOUCH_WHEEL_AMMO_FONT 9.0
#define IOSTOUCH_WHEEL_AMMO_MIN 0.7
#define IOSTOUCH_WHEEL_AMMO_INK 0.705
// The name in the middle of the wheel shrinks to fit on one line, down to
// IOSTOUCH_WHEEL_TITLE_MIN of its size; a weapon's name that would need to go
// smaller ("STORMTROOPER RIFLE") goes on two lines instead
#define IOSTOUCH_WHEEL_TITLE_MIN 0.6
// A button's label that changes (FORCE's power, the tray's settings) is as
// big as fits its round, IOSTOUCH_LABEL_MARGIN inside its border (FORCE's:
// inside the force meter's ring), down to IOSTOUCH_LABEL_MIN; one too long
// for that goes condensed (IOSTouch_FitRound)
#define IOSTOUCH_LABEL_MIN 8.0
#define IOSTOUCH_LABEL_MARGIN 1.5
// FORCE's power name starts this big (the overlay's largest button lettering):
// a short one ("PULL") stays so, a long one ("LIGHTNING") comes down to fit
#define IOSTOUCH_FORCE_NAME_MAX 16.0
// SAVE and LOAD have to be held this long to quick save or quick load, so a
// stray tap can't save over the quicksave or throw away progress; a tap
// (lifted on the button sooner, by the touch's own clock, never slid off)
// opens the game's own Save or Load screen instead, as the game menu's do
#define IOSTOUCH_QUICKSAVE_HOLD 0.3
#define IOSTOUCH_QUICKLOAD_HOLD 0.3
// MENU held this long opens its tray (gyro, FPS, keyboard); a tap opens the
// menu as it lifts, holding Escape down for this many iosTouch_Update calls
#define IOSTOUCH_MENU_HOLD 0.45
#define IOSTOUCH_MENU_PULSE_UPDATES 2
// The tray's buttons are IOSTOUCH_TRAY_STEP apart in a row; where its backing
// would come nearer than IOSTOUCH_TRAY_CLEAR to the buttons round FIRE, the
// row moves left, as far as the screen allows
#define IOSTOUCH_TRAY_STEP 50.0
// FORCE WHEEL, smaller, by FORCE: its radius, and the room (edge to edge) it
// keeps from FORCE and the other buttons round FIRE
#define IOSTOUCH_WHEEL_BTN_R 20.0f
#define IOSTOUCH_WHEEL_BTN_GAP 12.0
// ...from FORCE itself (a touch in between is FORCE's: -buttonAt:), and how
// much further out it still counts as beside FORCE
#define IOSTOUCH_WHEEL_BTN_FORCE_GAP 10.0
// ...or this much where it fits as well, IOSTOUCH_WHEEL_BTN_EDGE_ROOM or more
// from the screen's edges
#define IOSTOUCH_WHEEL_BTN_FORCE_GAP_ROOMY 16.0
#define IOSTOUCH_WHEEL_BTN_EDGE_ROOM 16.0
#define IOSTOUCH_WHEEL_BTN_NEAR 18
// ...and the width (each side) it may cost the game's top message line to keep
// clear of MENU's tray rather than hide while it is open
#define IOSTOUCH_WHEEL_BTN_SMALL_LOSS 4.0
#define IOSTOUCH_TRAY_CLEAR 8.0
// The build stamp (iosTouch_VersionText), while the tray is open: small
// dim text IOSTOUCH_VERSION_H tall, just under the tray (or the row open
// under it); the game's text there goes under it
#define IOSTOUCH_VERSION_H 14.0
// The FPS readout counts frames over at least this many seconds; whether it
// shows is kept in the app's settings under this key
#define IOSTOUCH_FPS_PERIOD 0.5
// The game's top message text sits this far under the top row, and keeps
// clear sideways of any other button whose top is less than
// IOSTOUCH_TOPTEXT_DEPTH below the text's top (about three lines)
#define IOSTOUCH_TOPTEXT_GAP 6.0
#define IOSTOUCH_TOPTEXT_DEPTH 70.0
#define IOSTOUCH_TOPTEXT_SIDE 8.0
#define IOSTOUCH_FPS_DEFAULTS_KEY @"iosTouchShowFps"
// The frame rate asked of the screen: 60 (the default), or 120 on a
// ProMotion screen (smoother, more battery). The tray's FPS held still
// IOSTOUCH_MENU_HOLD (a ring fills) switches it; remembered
#define IOSTOUCH_MAXFPS_DEFAULTS_KEY @"iosTouchMaxFps"
// The CAMERA button: shown while switched on in MENU's tray (remembered); a
// photo request that no frame takes this soon is dropped
#define IOSTOUCH_CAMERA_DEFAULTS_KEY @"iosTouchShowCamera"
#define IOSTOUCH_CAMERA_TIMEOUT 0.5
// Which photos a tap takes (IOSCAPTURE_* bits), set by holding the tray's
// camera switch: CLEAN alone unless changed (remembered)
#define IOSTOUCH_CAMKINDS_DEFAULTS_KEY @"iosTouchCameraKinds"
// The SABER button (between CAMERA and SAVE): shown once the player
// has the saber for real, or while sithewok is on (iosGame_IsSaberButtonShown,
// read every frame), it opens the saber wheel (iosSaberWheel: a card for each
// hand, its hilt and each blade's colour), its picture the sabers as they
// are. With a FOLD lit in hand, a tap flips it instead (one in each hand: the
// right one, a second tap soon after the left one too; a slide or a hold
// still opens the wheel). Every choice is remembered (keepSaberChoices),
// but the hand the ring paints: the RIGHT card's, each time the app starts.
// The CHEAT button (right of SABER): cheat mode. Switched on in MENU's tray
// (off unless switched on; remembered), it shows, and sithewok goes on;
// switched off, sithewok goes off, the cheat menu's switches go off and it
// hides. Held still this long (sliding off cancels) it switches sithewok on
// or off, as typing "sithewok" does; a tap opens the cheat menu under it
// (the Half-Life port's design, see "the cheat menu" below). Red whenever the cheat is
// on, however it was switched (iosGame_IsSithEwokOn, read every frame).
// The Emperor (iosCheatLaugh) each time the player switches it on: the
// tray's switch, CHEAT held, or typed; never as it goes off, nor for AUTOPLAY.
#define IOSTOUCH_CHEAT_DEFAULTS_KEY @"iosTouchShowCheat"
// The VIEW button (right of CHEAT, or of SABER without it): first or third
// person, a tap each way at once; it says 1P or 3P. Switched on in MENU's
// tray (off unless switched on; remembered); switched off, it hides and the
// view stays as picked. The view picked is remembered too (first person to
// start with); the game's own idle camera still comes and goes over it
// (iosGame_SetThirdPerson)
#define IOSTOUCH_VIEW_DEFAULTS_KEY @"iosTouchShowView"
#define IOSTOUCH_THIRDPERSON_DEFAULTS_KEY @"iosTouchThirdPerson"
#define IOSTOUCH_CHEAT_HOLD 0.5
// BACTA: a tap (lifted on it, never slid off it, however long it was down)
// uses a bacta tank, one a tap, two quick taps two; with its picture, the
// liquid in its glass flashes brighter and fades over IOSTOUCH_BACTA_FLASH
#define IOSTOUCH_BACTA_FLASH 0.25
// ...a tap waits for the use key (another press still being read) at most
// this long, else it is dropped (a photo mode or a slow frame between: never
// a tank used seconds after the tap); at most IOSTOUCH_BACTA_MAX_TAPS wait
#define IOSTOUCH_BACTA_TAP_WAIT 0.3
#define IOSTOUCH_BACTA_MAX_TAPS 8
// LIGHT, IR and BACTA as the game's own icons (iosItemIcons), the item alone
// over its button: 1.6 pt for each of the icon's 24 pixels (made for the
// screen's own pixels), each item's middle at the button's (iosItemIcons_Centre),
// a soft shadow under it. BACTA's count (1 and up) straight on its glass, in
// the game's own HUD health digits, the tank's pale lilac with a soft dark
// purple edge (iosItemIcons_Count: a picture on the BACTA picture's own grid,
// laid over it; 1-9). Without them (missing, a mod's, a count of 10 and up),
// its middle at IOSTOUCH_BACTA_GLASS_X, _Y (the glass between the caps: the
// icon's pixels 5-15 across, 7-17 down) in the system's rounded font, heavy,
// IOSTOUCH_BACTA_NUM_FONT pt (a figure some 12.7 pt tall, two thirds of the
// glass), in the same lilac with a dark purple edge (the game's own tile
// purple) IOSTOUCH_BACTA_NUM_EDGE pt wide round each figure and a soft
// shadow, so it reads over the liquid, its flash and any wall; a count too
// wide for that across IOSTOUCH_BACTA_NUM_ROOM (edges and all: two figures,
// a mod's) smaller
// Every top-row button is the same round (radius 22 pt, times its MOVE &
// SIZE size), and the pictures standing alone on theirs (LIGHT, IR, BACTA,
// CHEAT's emblem) all fill it alike: the picture's longest side
// IOSTOUCH_PIC_SHARE of the radius, so it reaches the inside of the hold's
// ring (r - 2.5, 3 pt wide: 18 pt on a 22 pt round) and no further (the
// owner's ask: uniform buttons). The items' longest sides, measured on the game's own
// pictures as made (edge and all, in the icons' grid units: iosItemIcons
// only makes the game's own), give each its points per grid unit
// (IOSTOUCH_ITEM_PT was 1.6 for all three: 34, 33.6 and 32.8 pt across).
#define IOSTOUCH_PIC_SHARE 1.64
static const float iosTouch_aItemLongest[3] = { 21.25f, 21.0f, 20.5f }; // (LIGHT, IR, BACTA: IOSITEMICONS_LIGHT..)
static CGFloat iosTouch_ItemPt(int item, CGFloat r)
{
    return IOSTOUCH_PIC_SHARE * r / iosTouch_aItemLongest[item < 0 || item > 2 ? 0 : item];
}
#define IOSTOUCH_ITEM_PT_MAX (IOSTOUCH_PIC_SHARE * 22.0 / 20.5) // (1.76) // (the biggest of them, BACTA's: the pictures made at it)
#define IOSTOUCH_BACTA_GLASS_X 10.5 // (in the icon's pixels)
#define IOSTOUCH_BACTA_GLASS_Y 12.5
#define IOSTOUCH_BACTA_NUM_FONT 18.0
#define IOSTOUCH_BACTA_NUM_EDGE 1.5
#define IOSTOUCH_BACTA_NUM_ROOM 19.0
// (its colours, 0xRRGGBB, here alone: the figures -- the digits' lilac,
// iosItemIcons.c's ii_aLilac -- and their edge)
#define IOSTOUCH_BACTA_NUM_FILL_RGB 0xF8C4FF
#define IOSTOUCH_BACTA_NUM_EDGE_RGB 0x31005A
// A tank BACTA asked for counts as used (a light tick) if the game takes it
// within this long; the last one used, BACTA stays, empty, this long, then
// fades out over IOSTOUCH_BACTA_FADE: gone some 0.55 s after, its tap's
// flash (IOSTOUCH_BACTA_FLASH) seen first
#define IOSTOUCH_BACTA_TAKEN 1.0
#define IOSTOUCH_BACTA_EMPTY 0.3
#define IOSTOUCH_BACTA_FADE 0.25
// (the saber wheel's choices: "iosTouchSaber" + each name iosSaberWheel keeps, loadSaberChoices;
// builds before kept iosTouchSaberStyle, iosTouchSaberHilt, iosTouchSaberColour.<style>.<blade>)
#define IOSTOUCH_SABERLOOK_DEFAULTS_KEY @"iosTouchSaberLook" // (by its name: CLASSIC, REFORGED)
#define IOSTOUCH_SABERSHAPE_DEFAULTS_KEY @"iosTouchSaberShape" // (by its name as kept: SPIKE, BEAM (FILM on the screen); iosSaberShape)
#define IOSTOUCH_SABERTHROW_DEFAULTS_KEY @"iosTouchSaberThrow" // (THROW, on or off: Jedi Knight's Saber Throw, iosSaberThrowJk)
// The saber wheel's parts beside the ring (hiltmock's design; what each one
// does: iosSaberWheel): a card for each hand on its own side of the ring --
// the RIGHT card right of it; the LEFT card left of it with two sabers, else
// a dashed "+ 2ND SABER" slot there -- each with its hand's name, a dot and a
// name for its blades' colours (STAFF and FOLD two, joined while linked),
// its own HILT button, and on the LEFT card a x (back to one saber); SAME
// COLOUR and SAME HILT under the LEFT card; FILM (the blade's shape) under
// the RIGHT card, AUTO under FILM while a FOLD is in either hand, and RANDOM
// under where AUTO goes (shown or not, so it never moves); EQUIP and the look
// in the middle; THROW at the top right (Jedi Knight).
enum { IOSTOUCH_CHIP_CARD_R = 0, IOSTOUCH_CHIP_CARD_L, // (the hand cards: a tap picks the hand for the ring to paint)
       IOSTOUCH_CHIP_PLUS,       // ("+ 2ND SABER", with one saber: two)
       IOSTOUCH_CHIP_SAMECOLOUR, // (under the LEFT card: a colour tapped paints every blade of both hands)
       IOSTOUCH_CHIP_SAMEHILT,   // (under it: a HILT tapped changes both hands)
       IOSTOUCH_CHIP_EQUIP, // (in the middle: the saber in hand, as it is set; lit while the player has it)
       IOSTOUCH_CHIP_LOOK,  // (in the middle, over the colour's name: the colours' look, CLASSIC or REFORGED)
       IOSTOUCH_CHIP_SHAPE, // (under the RIGHT card: the blade's shape, FILM on or off -- SPIKE, the game's;
                            // dim while every hilt in use has blades of its own shape, CROSS's)
       IOSTOUCH_CHIP_AUTO,  // (under FILM, while a FOLD is in either hand: FOLD's AUTO, iosSaberFold; "AUTO OPEN")
       IOSTOUCH_CHIP_THROW, // (at the top right, beside the ring: THROW, a switch, Saber Throw on the Force wheel ("SABER THROW");
                            // Jedi Knight's, single player only: iosSaberThrowJk)
       IOSTOUCH_CHIP_RANDOM, // (under AUTO's spot: a tap, a new hilt and new colours for each saber held; held
                             // IOSTOUCH_RANDOM_HOLD, a ring filling, new colours only: iosSaberWheel_Random)
       IOSTOUCH_NUM_CHIPS,
       // (touches inside the cards, with no view of their own: each card's
       // HILT, the LEFT card's x, and each blade's dot on a card with two;
       // and RANDOM held, its colours only)
       IOSTOUCH_CHIP_HILT_R = IOSTOUCH_NUM_CHIPS, IOSTOUCH_CHIP_HILT_L, IOSTOUCH_CHIP_CLOSE,
       IOSTOUCH_CHIP_DOT_R0, IOSTOUCH_CHIP_DOT_R1, IOSTOUCH_CHIP_DOT_L0, IOSTOUCH_CHIP_DOT_L1, IOSTOUCH_CHIP_RANDOM_COLOURS };
// The switches (FILM, AUTO, THROW, SAME COLOUR, SAME HILT): a track this big
// at their right, its knob to the right and gold while on. A name on two
// lines (AUTO OPEN, SABER THROW) starts IOSTOUCH_SWITCH_INSET2 further in,
// its corners clear of the switch's round end.
#define IOSTOUCH_SWITCH_W 20.0
#define IOSTOUCH_SWITCH_H 12.0
#define IOSTOUCH_SWITCH_INSET2 4.0
// A card (a hand's, or "+ 2ND SABER"), this far out from the popped ring;
// the switches under each card, this far under it and apart, SAME COLOUR and
// SAME HILT as wide as the card, FILM, AUTO, THROW and EQUIP
// IOSTOUCH_SABER_CHIP_W; HILT this big, this far into its card; the x's
// touch at the card's top right, this big (a tap on the card can't drop it)
#define IOSTOUCH_SABER_CARD_W 104.0
#define IOSTOUCH_SABER_CARD_H 78.0
#define IOSTOUCH_SABER_CARD_OUT 20.0
#define IOSTOUCH_SABER_UNDER_GAP 10.0
#define IOSTOUCH_SABER_SWITCH_GAP 6.0
#define IOSTOUCH_SABER_CHIP_W 64.0
#define IOSTOUCH_SABER_CHIP_H 28.0
#define IOSTOUCH_SABER_HILT_X 8.0
#define IOSTOUCH_SABER_HILT_Y 42.0
#define IOSTOUCH_SABER_HILT_W 88.0
#define IOSTOUCH_SABER_HILT_H 28.0
#define IOSTOUCH_SABER_CLOSE_W 40.0
#define IOSTOUCH_SABER_CLOSE_H 22.0 // (its touch, down to the colours' row: IOSTOUCH_SABER_ROW_Y)
#define IOSTOUCH_SABER_ROW_Y 22.0
// (each part's touch reaches this far round it -- half the gap between two,
// so no two meet; the middle's EQUIP and the look, and THROW, as far as ever)
#define IOSTOUCH_SABER_PART_TOUCH 3.0
#define IOSTOUCH_SABER_CHIP_TOUCH 6.0
#define IOSTOUCH_SABER_CHIP_DIM 0.4 // (a card's HILT with only its own hilt to go to)
#define IOSTOUCH_SABER_CHIP_HELD 0.7 // (SABER THROW while sithewok holds it on: on, a little dim)
// RANDOM held this long (as SAVE: 0.3 s, a ring filling round it, gold
// as the wheel's picks): new colours only, the hilts kept. Lifted sooner, the
// tap; slid off it, nothing. Its dice this big, this far in from its left.
#define IOSTOUCH_RANDOM_HOLD 0.3
#define IOSTOUCH_RANDOM_DIE 13.0
#define IOSTOUCH_RANDOM_DIE_X 7.0
// The look's switch: this big at most, its middle this far over the wheel's,
// smaller to keep it inside the middle on a small wheel (inputWheel.c's the same)
#define IOSTOUCH_SABER_LOOK_W 76.0
#define IOSTOUCH_SABER_LOOK_H 24.0
#define IOSTOUCH_SABER_LOOK_Y 33.0
// Where the FPS readout (54 pt wide) and the burst's count (30 pt) sit, which
// SABER keeps clear of
#define IOSTOUCH_FPS_LABEL_X 216.0     // (its middle, this far in from the right)
#define IOSTOUCH_FPS_LABEL_HALF 27.0
// One of the level's own scenes (a dark Jedi met before a duel: iosSceneSkip):
// a tap skips it -- anywhere but SAVE, LOAD, MENU and the tray,
// and nothing else (the game takes no controls then anyway) -- and a hint
// says so as the scene starts, for this long (s), fading out over the last
// part of it; while the skip runs (the game unseen, a black frame), a line
// says so in the middle
#define IOSTOUCH_SCENE_HINT 4.0
#define IOSTOUCH_SCENE_HINT_FADE 0.6
#define IOSTOUCH_SCENE_TAP 0.8          // a tap: lifted within this (s)...
#define IOSTOUCH_SCENE_STILL 30.0       // ...moving no further than this (pt)
#define IOSTOUCH_SCENE_HINT_LIFT 34.0   // the hint's middle, this far above the bottom of the safe area (pt)
#define IOSTOUCH_BURST_LABEL_HALF 15.0
// On the CAMERA button: lifted sooner than this (not slid) takes the photos;
// held still this long is the selfie; slid IOSTOUCH_WHEEL_OPEN_SLIDE starts a
// burst of clean shots this far apart, for as long as the finger stays down
#define IOSTOUCH_SELFIE_HOLD 0.5
// How many photos a selfie takes (the camera options' SELFIES; remembered,
// 3 unless changed): its timing is iosSelfieShots'
#define IOSTOUCH_SELFIES_DEFAULTS_KEY @"iosTouchSelfieShots"
// Action Freeze (iosFreeze), with FREEZE on in the camera options (on by
// default): CAMERA slid down this far (mostly down) stops the action to look
// round it -- further than a burst's slide, so it isn't set off by chance;
// slid up as far, the cinematic burst (iosCinema: five photos round the
// frozen action, then the game goes on). Sideways, still the burst.
// While it is up: one finger turns the camera round what it looks at, this
// many degrees per point; two fingers move it (and pinch to zoom); CAMERA
// takes a clean photo; the X goes back to the game.
// JUMP and ACT only ever jump and act (flying and noclip are the cheat
// menu's: a tap on CHEAT). The cheat's level pick (iosGame_GoToLevel): the
// tray's LEVEL (there while the cheat is on) held IOSTOUCH_FLY_HOLD, and
// still (moved less than IOSTOUCH_FLY_STILL), shows 1 on the button, then one more
// every IOSTOUCH_LEVEL_STEP up to the last level, then round to 1 again, for
// as long as it is held; lifted, that level loads. Moved as far, or the tray
// closed, no level; a quick tap only says to hold it. (DUCK is only ever a
// crouch: held still behind cover, it never goes to another level.)
#define IOSTOUCH_FLY_HOLD 0.5
#define IOSTOUCH_FLY_STILL 10.0
#define IOSTOUCH_LEVEL_STEP 0.4
#define IOSTOUCH_FREEZE_DEFAULTS_KEY @"iosTouchFreeze"
// Force Jump's style (the tray's JUMP: SMOOTH, IOSGAME_JUMP_STEPS, the default,
// or CLASSIC; remembered). In SMOOTH and STEPS, while FORCE is held with Force
// Jump selected, a gold ring inside it fills to how high the jump will go
// (STEPS: a step a star, a tick at each); SMOOTH ticks once, at the highest
#define IOSTOUCH_JUMPSTYLE_DEFAULTS_KEY @"iosTouchJumpStyle"
// The controls' sides (the tray's CONTROLS: NORMAL, the move stick on the
// left and FIRE and its buttons on the right; or SWAPPED, the other way
// round; remembered). Swapped, the buttons round FIRE are laid out as ever
// and mirrored across the screen (kept clear of the left gauge, the cutout
// if it is on the left, and the top row's left end), and the stick starts in
// the right IOSTOUCH_STICK_ZONE of the screen; the top row stays as it is
#define IOSTOUCH_SWAPPED_DEFAULTS_KEY @"iosTouchControlsSwapped"
#define IOSTOUCH_FORCEJUMP_BIN 21 // (SITHBIN_F_JUMP, in both games)
#define IOSTOUCH_FREEZE_SWIPE 36.0
#define IOSTOUCH_FREEZE_EDGE 6.0       // (up: to this near the top of the screen counts as far enough...)
#define IOSTOUCH_FREEZE_SWIPE_MIN 16.0 // (...but never less than this)
#define IOSTOUCH_FREEZE_ORBIT 0.3
// The fingers' moves are gathered as they come and the camera follows them
// once per frame, smoothly (through two smoothing steps of this many seconds
// each): touches and frames don't keep step, and moving it at each touch
// gave frames that moved twice as far as the next (seen as jitter on an
// iPhone)
#define IOSTOUCH_FREEZE_SMOOTH 0.03
#define IOSTOUCH_FREEZE_CLOSE_RADIUS 22.0
// (the overlay's views, at most, whose see-through-ness a selfie keeps)
#define IOSTOUCH_MAX_SUBVIEWS 96
#define IOSTOUCH_BURST_GAP 0.2
#define IOSTOUCH_BURST_MAX 10
// iOS's camera shutter sound (not a documented ID, but long stable); a burst
// plays its own short tick instead (burst_tick.wav in the app)
#define IOSTOUCH_CAMERA_SOUND 1108
// Gyro aiming (see iosTouch_GyroUpdate). CoreMotion's device motion gives the
// rotation rate with the gyro's bias already taken out, IOSTOUCH_GYRO_HZ
// times a second. Turning left and right is measured about the way up
// (against gravity), so it works the same however far back the phone is
// tipped ("player space": what the screen's yaw and roll axes turn about up
// together -- made up by as much as IOSTOUCH_GYRO_YAW_RELAX times for a phone
// held rolled a little to one side, but never more than the two turn in
// all). Where up says nothing about which way the player's head is -- the
// screen facing down at a player lying under it, or rolled over on its side
// -- it is about the screen's own up axis instead ("local space"). Tilting
// is about the screen's own side-to-side axis. Under
// IOSTOUCH_GYRO_SMOOTH deg/s the motion is averaged over the last
// IOSTOUCH_GYRO_SMOOTH_N samples (all of it under half that), and under
// IOSTOUCH_GYRO_SOFT deg/s it is scaled down, to nothing at rest, so a phone
// held still doesn't creep. A gap between two samples longer than
// IOSTOUCH_GYRO_MAX_DT (a stall) is skipped, and so is what the phone did
// between two frames more than IOSTOUCH_GYRO_MAX_FRAME apart (the game was
// stopped: it would come all at once), or in the IOSTOUCH_GYRO_TURN_HOLD
// after the screen turned round to the other landscape side (the phone is
// still on its way round). The mode and the sensitivity (one of
// iosTouch_aGyroSens: at 1.0x the view turns as far as the phone does) are
// kept in the app's settings under these keys.
#define IOSTOUCH_GYRO_HZ 100.0
#define IOSTOUCH_GYRO_YAW_RELAX 1.41
#define IOSTOUCH_GYRO_SMOOTH 4.0
#define IOSTOUCH_GYRO_SMOOTH_N 12 // about 0.125 s
#define IOSTOUCH_GYRO_SOFT 1.5
#define IOSTOUCH_GYRO_MAX_DT 0.05
#define IOSTOUCH_GYRO_MAX_FRAME 0.5
#define IOSTOUCH_GYRO_TURN_HOLD 0.35
#define IOSTOUCH_GYRO_DEFAULTS_KEY @"iosTouchGyroMode"
#define IOSTOUCH_GYRO_SENS_DEFAULTS_KEY @"iosTouchGyroSens"
#define IOSTOUCH_GYRO_LAST_DEFAULTS_KEY @"iosTouchGyroLastMode" // the mode GYRO's tap switches back on
#define IOSTOUCH_GYRO_DEFAULT_SENS 1 // 1.5x
// The tray's LOOK: how fast a finger's drag turns the view, times the usual
// (IOSTOUCH_LOOK_SCALE_X/Y). A tap is the next of iosTouch_aLookSteps up
// (round to the first); held still IOSTOUCH_MENU_HOLD (a ring fills), back to
// 1x. Remembered under this key.
#define IOSTOUCH_LOOKSCALE_DEFAULTS_KEY @"iosTouchLookScale"
// The tray's BUTTONS (one entry for the touch buttons: a tap opens its panel
// under the tray, two rows, OPACITY below and MOVE & SIZE, MOVE BUTTONS'
// editor: the panel and the tray put away; lit while the panel is out, a
// touch off it closes it; held still IOSTOUCH_MENU_HOLD, a ring filling,
// everything back: 100% and every button in its normal place and size, a
// word and a success haptic, the panel closed). OPACITY, its first row: how strongly the touch controls show in play (every
// button with its label, rings and pictures, the move stick, its run marker
// and the force meter), times each one's own idle or pressed look; the tray,
// the rows under it, the wheels (and the button lit above one while it is
// open), the readouts (FPS, a burst's count) and Action Freeze's X stay at
// full. Its slider, in BUTTONS' panel (BUTTONS tapped again, or a touch
// anywhere off the panel, closes it): from
// IOSTOUCH_OPACITY_MIN, so MENU can always be found, to 100%, in
// IOSTOUCH_OPACITY_STEP steps, the controls following as it slides (only
// while it is out), kept as the finger lifts or the slider goes, its value
// at the right. Remembered under this key (100% unless set, or set to
// something that isn't a number). The panel is IOSTOUCH_OPACITY_W x _H, its
// top where a row under the tray starts.
#define IOSTOUCH_OPACITY_DEFAULTS_KEY @"iosTouchOpacity"
#define IOSTOUCH_OPACITY_MIN 0.2
#define IOSTOUCH_OPACITY_STEP 0.05
#define IOSTOUCH_OPACITY_W 300.0
#define IOSTOUCH_OPACITY_ROW_H 40.0
// ICON, a third row when the app has icons to pick (its Info.plist's
// SWIconChoices, two or more names, the first the app's own icon:
// packaging/ios/icon_choices.sh; none: no row, the panel two rows): a small
// picture of each icon (IconChoice-<name>.png), the one in use ringed gold; a
// tap makes it the home screen's icon (iOS says so in its own notice); ICON's
// name tapped = the first, the default. BUTTONS held leaves the icon alone.
static NSArray<NSString*>* iosTouch_aIconChoices;
#define IOSTOUCH_OPACITY_H ((iosTouch_aIconChoices ? 3 : 2) * IOSTOUCH_OPACITY_ROW_H + 8.0) // (OPACITY, MOVE & SIZE, ICON)
#define IOSTOUCH_ICON_THUMB 34.0
// The tray's LEVEL in cheat mode (in multiplayer only for a co-op host who
// may pick the level): a tap opens the list of the episode's levels
// (iosGame_LevelRowInfo; Jedi Knight's light and dark paths a row each, Mysteries of the Sith's secret level a last one when the files have it), the game held still while it is open (single player); a level tapped loads, its X or a tap off it closes it. The list
// is a card IOSTOUCH_LEVELS_W wide at most, its rows IOSTOUCH_LEVELS_ROW tall.
#define IOSTOUCH_LEVELS_W 440.0
#define IOSTOUCH_LEVELS_ROW 48.0
#define IOSTOUCH_LEVELS_TITLE_H 40.0
// A one-off key press is held for this many control reads, then released for one
#define IOSTOUCH_PULSE_READS 2

#define IOSTOUCH_MAX_TOUCHES 10
#define IOSTOUCH_NUM_SCANCODES 512

enum {
    ROLE_NONE = 0,
    ROLE_STICK,
    ROLE_LOOK,
    ROLE_BUTTON,
    ROLE_WHEEL,   // a touch on the open wheel (force or weapons)
    ROLE_IGNORED, // was down when the wheel opened, or only closed the MENU tray, or a second finger on FORCE WHEEL / NEXT WPN / LAST WPN; ignored until it lifts
    ROLE_FREEZE,      // Action Freeze: moving the camera (one finger turns it, two move and zoom it)
    ROLE_FREEZESHOT,  // Action Freeze: on CAMERA (a tap takes a photo)
    ROLE_FREEZECLOSE, // Action Freeze: on its X (a tap goes back to the game)
    ROLE_AUTOPLAY,    // AUTOPLAY's show: anywhere (its gestures: a double tap, a long press)
    ROLE_SCENESKIP,   // one of the level's scenes: anywhere but SAVE, LOAD, MENU and the tray (a tap skips it)
    ROLE_MOVE,        // MOVE BUTTONS: dragging a button (its button)
    ROLE_GAUGE,       // MOVE BUTTONS: dragging one of the HUD's corner gauges up or down (button: IOSHUDGAUGE_LEFT / _RIGHT)
};

enum {
    KIND_KEY = 0,  // holds its key while touched
    KIND_MENU,     // Escape (via stdControl_bControllerEscapeKey) when the touch lifts on it; held, opens the tray
    KIND_HOLDSAVE, // SAVE: hold IOSTOUCH_QUICKSAVE_HOLD seconds for one press of its key (quick save); a tap, the Save screen
    KIND_HOLDLOAD, // LOAD: hold IOSTOUCH_QUICKLOAD_HOLD seconds to quick load; a tap, the Load screen
    KIND_WHEEL,    // tap: one press of its key; slide or hold: opens its wheel (FORCE WHEEL: force, NEXT WPN: weapons; LAST WPN, which has no key: a tap goes back to the weapon held before (iosGame_GetLastWeapon), with none nothing, and its wheel is the weapons'; SABER, which has no key: a tap opens it too, to tap)
    KIND_ITEM,     // uses an inventory item when the touch lifts on it; only shown while the player has it
    KIND_CHAT,     // (MENU tray) opens or closes the typing line for cheats, when the touch lifts on it
    KIND_FPS,      // (MENU tray) shows or hides the FPS readout, when the touch lifts on it; held, 60 or 120 frames a second
    KIND_GYRO,     // (MENU tray) gyro aiming on or off (back to its last mode), when the touch lifts on it; held: its options
    KIND_RUN,      // (MENU tray) the game's Always Run option on or off, when the touch lifts on it
    KIND_LOOKSPEED, // (MENU tray) the touch look speed's next step, when the touch lifts on it; held: back to 1x
    KIND_OPACITY,  // (MENU tray) BUTTONS: opens or closes its panel under the tray (OPACITY's slider, MOVE & SIZE), when the touch lifts on it; held: everything back (100%, every button in its place and size)
    KIND_HUDPANEL, // (MENU tray) HUD: opens or closes its panel under the tray (LOOK, FONT, the HUD's opacity), when the touch lifts on it; held: the HUD back to its defaults
    KIND_GYROMODE, // (gyro options) the mode gyro aiming goes on in: TOUCH or ALWAYS
    KIND_GYROSENS, // (gyro options) the next gyro aiming sensitivity, when the touch lifts on it
    KIND_CAMSWITCH, // (MENU tray) shows or hides the CAMERA button, when the touch lifts on it
    KIND_CHEAT,    // held still IOSTOUCH_CHEAT_HOLD: the sithewok cheat on or off; a tap (lifted on it, not slid): the cheat menu
    KIND_CHEATSWITCH, // (MENU tray) shows or hides the CHEAT button, when the touch lifts on it
    KIND_LEVEL,    // (MENU tray, while sithewok is on; in multiplayer only for the co-op host) a tap: the level list; held still: counts the levels; lifted, goes to the one on show
    KIND_VIEW,     // tap (on lift): first person or third (iosGame_SetThirdPerson)
    KIND_VIEWSWITCH, // (MENU tray) shows or hides the VIEW button, when the touch lifts on it
    KIND_CONTROLS, // (MENU tray) the controls' sides: NORMAL or SWAPPED
    KIND_JUMPSTYLE, // (MENU tray) Force Jump's next style: SMOOTH, STEPS or CLASSIC (iosGame_SetForceJumpStyle)
    KIND_CAMERA,   // tap: the photos ticked in the camera options; slide: a burst; hold: the selfie
    KIND_CAMPHOTO, // (camera options) opens or closes the photo kinds' row under them
    KIND_SELFIES,  // (camera options) how many photos a selfie takes: 1, 3 or 5
    KIND_FREEZEOPT, // (camera options) Action Freeze on CAMERA's slide down, on or off
    KIND_CAMKIND,  // (photo kinds, under the camera options) ticks or unticks one kind of photo (bin: its IOSCAPTURE_* bit)
    KIND_AUTOPLAY, // (MENU tray) opens AUTOPLAY's panel (iosAutoplayPanel), when the touch lifts on it; single player only
};

// Keys are the game's default keyboard bindings (sithControl_RegisterKeyboardBindings).
// Inventory bins of the usable items (SITHBIN_* in types_enums.h, which can't
// be included here); KIND_ITEM buttons select one, then press use-item (Return).
#define SITHBIN_BACTATANK_IOS 40
#define SITHBIN_IRGOGGLES_IOS 41
#define SITHBIN_FIELDLIGHT_IOS 42
typedef struct {
    const char* label;
    int kind;
    int scancode;       // -1 if the button isn't a key
    float radius;       // points
    int bLookWhileHeld; // dragging on this button also turns the view
    int bin;            // KIND_ITEM: the inventory bin it uses
    float x, y;         // centre, set in layout
} iosTouchButton;

// Layout (see layoutSubviews). Bottom right, under the right thumb: FIRE, an
// arc of DUCK / ACT / JUMP around it, ALT above the ammo gauge and FORCE right
// of JUMP, above ALT (or, where the cutout or the top row is in the way, over
// JUMP) -- all IOSTOUCH_CLUSTER_GAP apart. FORCE uses the selected
// power for as long as it is held (Force Jump charges, Lightning keeps going).
// These all pass drags through to looking, so a thumb that lands on one while
// aiming keeps aiming. FORCE WHEEL, which picks the power, smaller, just
// above FORCE where it fits (or beside it), so picking a power and using it
// are both under the right thumb. Top left: next weapon, LAST WPN (back to
// the weapon held before), and a button for each usable item while the
// player has it (field light, IR goggles, bacta), each always in its own place. Top right: SAVE
// and LOAD (a tap, the game's Save or Load screen; a short hold, quick save
// or quick load) and the menu. Holding MENU opens a tray
// just under it: gyro aiming's sensitivity and mode, FPS, which shows or hides
// a frame rate readout left of SAVE, the camera and saber switches
// (the CAMERA and SABER buttons along the top), and the keyboard, for the
// typing line (cheats). ACT is the door/switch key. NEXT WPN and FORCE WHEEL:
// a tap is the next weapon / learned power (G, E: the game's own keys for
// them), a slide or a hold opens the weapon / force wheel; LAST WPN the
// same, a tap back to the weapon held before. SABER: a tap or a
// hold opens the saber wheel to tap a colour, a slide to slide to one (with
// a FOLD lit in hand, a tap flips it).
enum {
    BTN_FIRE, BTN_ALT, BTN_DUCK, BTN_ACT, BTN_JUMP, BTN_FORCE,
    BTN_NEXTWPN, BTN_LASTWPN, // top left
    BTN_WHEEL,  // FORCE WHEEL: by FORCE (laid out with the buttons round FIRE, though not one of their range)
    BTN_LIGHT, BTN_IR, BTN_BACTA,
    BTN_QUICKSAVE, BTN_QUICKLOAD, BTN_MENU,
    BTN_CAMERA, // the middle of the top row, while switched on in the tray
    BTN_SABER,  // between CAMERA and SAVE, once the saber is had (or sithewok is on)
    BTN_CHEAT,  // ...right of SABER, in cheat mode (switched on in the tray)
    BTN_VIEW,   // ...right of CHEAT: first or third person (switched on in the tray)
    BTN_TRAYGYRO, BTN_TRAYRUN, BTN_TRAYLOOK, BTN_TRAYBUTTONS, BTN_TRAYHUD, BTN_TRAYFPS, BTN_TRAYCAM, BTN_TRAYAUTO, BTN_TRAYCHEAT, BTN_TRAYLEVEL, BTN_TRAYVIEW, BTN_TRAYJUMP, BTN_TRAYCTRL, BTN_TRAYKEYS, // MENU's tray (left to right), hidden unless it is open (LEVEL only while sithewok is on; in multiplayer only for the co-op host)
    // Rows under the tray, one at a time (iosTouch_optRow), hidden until opened:
    BTN_GYROOPT_MODE, BTN_GYROOPT_SENS,  // the gyro options (a hold on the tray's GYRO)
    BTN_CAMROW_PHOTO, BTN_CAMROW_SELFIES, BTN_CAMROW_FREEZE, // the camera options (a hold on the tray's camera switch)
    BTN_CAMOPT_CLEAN, BTN_CAMOPT_HUD, BTN_CAMOPT_BTNS, // the photo kinds (PHOTO in the camera options), under those
    BTN_COUNT,
    BTN_MOVE_COUNT = BTN_TRAYGYRO, // MOVE BUTTONS: the buttons in play, BTN_FIRE to BTN_VIEW, move and size (the tray's and its rows' don't)
    BTN_TRAY_FIRST = BTN_TRAYGYRO, BTN_TRAY_LAST = BTN_TRAYKEYS,
    BTN_GYROOPT_FIRST = BTN_GYROOPT_MODE, BTN_GYROOPT_LAST = BTN_GYROOPT_SENS,
    BTN_CAMROW_FIRST = BTN_CAMROW_PHOTO, BTN_CAMROW_LAST = BTN_CAMROW_FREEZE,
    BTN_CAMOPT_FIRST = BTN_CAMOPT_CLEAN, BTN_CAMOPT_LAST = BTN_CAMOPT_BTNS
};
static iosTouchButton iosTouch_aButtons[] = {
    [BTN_FIRE]      = { "FIRE",        KIND_KEY,      SDL_SCANCODE_LCTRL,  42.0f, 1 },
    [BTN_ALT]       = { "ALT",         KIND_KEY,      SDL_SCANCODE_Z,      28.0f, 1 },
    [BTN_DUCK]      = { "DUCK",        KIND_KEY,      SDL_SCANCODE_C,      29.0f, 1 },
    [BTN_ACT]       = { "ACT",         KIND_KEY,      SDL_SCANCODE_SPACE,  29.0f, 1 },
    [BTN_JUMP]      = { "JUMP",        KIND_KEY,      SDL_SCANCODE_X,      31.0f, 1 },
    [BTN_FORCE]     = { "FORCE",       KIND_KEY,      SDL_SCANCODE_F,      30.0f, 1 },
    [BTN_NEXTWPN]   = { "NEXT\nWPN",   KIND_WHEEL,    SDL_SCANCODE_G,      22.0f, 0 },
    [BTN_LASTWPN]   = { "LAST\nWPN",   KIND_WHEEL,    -1,                  22.0f, 0 },
    [BTN_WHEEL]     = { "POWERS",      KIND_WHEEL,    SDL_SCANCODE_E,      IOSTOUCH_WHEEL_BTN_R, 0 }, // (FORCE WHEEL, the control's name)
    [BTN_LIGHT]     = { "LIGHT",       KIND_ITEM,     SDL_SCANCODE_RETURN, 22.0f, 0, SITHBIN_FIELDLIGHT_IOS },
    [BTN_IR]        = { "IR",          KIND_ITEM,     SDL_SCANCODE_RETURN, 22.0f, 0, SITHBIN_IRGOGGLES_IOS },
    [BTN_BACTA]     = { "BACTA",       KIND_ITEM,     SDL_SCANCODE_RETURN, 22.0f, 0, SITHBIN_BACTATANK_IOS },
    [BTN_QUICKSAVE] = { "SAVE",        KIND_HOLDSAVE, SDL_SCANCODE_F9,     22.0f, 0 },
    [BTN_QUICKLOAD] = { "LOAD",        KIND_HOLDLOAD, -1,                  22.0f, 0 },
    [BTN_MENU]      = { "MENU",        KIND_MENU,     -1,                  22.0f, 0 },
    [BTN_CAMERA]    = { "",            KIND_CAMERA,   -1,                  22.0f, 0 },
    [BTN_SABER]     = { "",            KIND_WHEEL,    -1,                  22.0f, 0 },
    [BTN_CHEAT]     = { "",            KIND_CHEAT,    -1,                  22.0f, 0 },
    [BTN_VIEW]      = { "1P",          KIND_VIEW,     -1,                  22.0f, 0 },
    [BTN_TRAYGYRO]  = { "GYRO",        KIND_GYRO,     -1,                  20.0f, 0 },
    [BTN_TRAYRUN]   = { "",            KIND_RUN,      -1,                  20.0f, 0 },
    [BTN_TRAYLOOK]  = { "LOOK",        KIND_LOOKSPEED, -1,                 20.0f, 0 },
    [BTN_TRAYBUTTONS] = { "BUTTONS",   KIND_OPACITY,  -1,                  20.0f, 0 }, // (its panel: OPACITY, MOVE & SIZE, ICON)
    [BTN_TRAYHUD]   = { "HUD\nCLASSIC", KIND_HUDPANEL, -1,                 20.0f, 0 }, // (its panel: LOOK, FONT, HUD; the label says the look)
    [BTN_TRAYFPS]   = { "FPS",         KIND_FPS,      -1,                  20.0f, 0 },
    [BTN_TRAYCAM]   = { "",            KIND_CAMSWITCH, -1,                 20.0f, 0 },
    [BTN_TRAYAUTO]  = { "AUTO\nPLAY",   KIND_AUTOPLAY, -1,                  20.0f, 0 },
    [BTN_TRAYCHEAT] = { "",            KIND_CHEATSWITCH, -1,               20.0f, 0 },
    [BTN_TRAYLEVEL] = { "LEVEL",       KIND_LEVEL,    -1,                  20.0f, 0 },
    [BTN_TRAYVIEW]  = { "VIEW",        KIND_VIEWSWITCH, -1,                20.0f, 0 },
    [BTN_TRAYJUMP]  = { "JUMP",        KIND_JUMPSTYLE, -1,                 20.0f, 0 },
    [BTN_TRAYCTRL]  = { "CONTROLS",    KIND_CONTROLS, -1,                  20.0f, 0 },
    [BTN_TRAYKEYS]  = { "",            KIND_CHAT,     -1,                  20.0f, 0 },
    [BTN_GYROOPT_MODE] = { "MODE",     KIND_GYROMODE, -1,                  20.0f, 0 },
    [BTN_GYROOPT_SENS] = { "SENS",     KIND_GYROSENS, -1,                  20.0f, 0 },
    [BTN_CAMROW_PHOTO] = { "PHOTO",    KIND_CAMPHOTO, -1,                  20.0f, 0 },
    [BTN_CAMROW_SELFIES] = { "SELFIES", KIND_SELFIES, -1,                  20.0f, 0 },
    [BTN_CAMROW_FREEZE] = { "FREEZE",  KIND_FREEZEOPT, -1,                 20.0f, 0 },
    [BTN_CAMOPT_CLEAN] = { "CLEAN",    KIND_CAMKIND,  -1,                  20.0f, 0, IOSCAPTURE_CLEAN },
    [BTN_CAMOPT_HUD]   = { "HUD",      KIND_CAMKIND,  -1,                  20.0f, 0, IOSCAPTURE_HUD },
    [BTN_CAMOPT_BTNS]  = { "HUD+\nBTNS", KIND_CAMKIND, -1,                 20.0f, 0, IOSCAPTURE_HUDBTNS },
};
#define IOSTOUCH_NUM_BUTTONS ((int)(sizeof(iosTouch_aButtons) / sizeof(iosTouch_aButtons[0])))
typedef char iosTouch_assertButtonCount[(IOSTOUCH_NUM_BUTTONS == BTN_COUNT) ? 1 : -1];

static int iosTouch_IsTrayButton(int button)
{
    return button >= BTN_TRAY_FIRST && button <= BTN_TRAY_LAST;
}

static int iosTouch_IsCamOptButton(int button)
{
    return button >= BTN_CAMOPT_FIRST && button <= BTN_CAMOPT_LAST;
}

// The rows under the tray: the gyro options, the camera options or
// OPACITY's slider (one at a time), and the photo kinds under the camera
// options
enum { IOSTOUCH_ROW_NONE = 0, IOSTOUCH_ROW_GYRO, IOSTOUCH_ROW_CAMERA, IOSTOUCH_ROW_OPACITY, IOSTOUCH_ROW_HUD };
static int iosTouch_IsOptButton(int button)
{
    return (button >= BTN_GYROOPT_FIRST && button <= BTN_GYROOPT_LAST)
           || (button >= BTN_CAMROW_FIRST && button <= BTN_CAMROW_LAST) || iosTouch_IsCamOptButton(button);
}

// (one of the level's scenes, iosSceneSkip: what still works as always --
// SAVE, LOAD, MENU and the tray; a touch anywhere else skips it)
static int iosTouch_KeptInScene(int button)
{
    return button == BTN_QUICKSAVE || button == BTN_QUICKLOAD || button == BTN_MENU || iosTouch_IsTrayButton(button) || iosTouch_IsOptButton(button);
}

// A tray button held still opens its row (GYRO, the camera switch)
static int iosTouch_IsRowOpener(int button)
{
    return button == BTN_TRAYGYRO || button == BTN_TRAYCAM;
}

// A tray button with a hold of its own (a ring fills; the lift is then no
// tap): the row openers, LOOK (back to 1x), OPACITY (back to 100%) and FPS
// (60 or 120 frames a second)
static int iosTouch_IsTrayHold(int button)
{
    return iosTouch_IsRowOpener(button) || button == BTN_TRAYLOOK || button == BTN_TRAYBUTTONS || button == BTN_TRAYHUD || button == BTN_TRAYFPS;
}

// A strength for OPACITY: in its range, at its nearest step (one that isn't
// a number: 100%, the default)
static float iosTouch_OpacityStep(float k)
{
    if (k != k) return 1.0f;
    if (k < IOSTOUCH_OPACITY_MIN) return IOSTOUCH_OPACITY_MIN;
    if (k > 1.0f) return 1.0f;
    return roundf(k / IOSTOUCH_OPACITY_STEP) * IOSTOUCH_OPACITY_STEP;
}

static int iosTouch_IsQuickHold(int button)
{
    return button == BTN_QUICKSAVE || button == BTN_QUICKLOAD;
}

// ------------------------------------------------------------ wheel maps

// Every power has its own fixed slice of the force wheel, whether or not the
// player has learned it yet (those are dimmed), so a power is always in the
// same place; every weapon likewise on the weapon wheel. The slices come in
// coloured groups, a small gap between groups and a wider one at the bottom,
// which cancels. Angles are the slice's middle, in degrees counter-clockwise
// from pointing right (90 is up).
#define IOSTOUCH_WHEEL_MAX 17
#define IOSTOUCH_WHEEL_MAX_GROUPS 5
typedef struct {
    int bin;   // SITHBIN_F_* or a weapon's SITHBIN_* (types_enums.h can't be included here)
    int group;
    float deg;
} iosTouchWheelSlice;
typedef struct {
    const char* title; // shown beside the ring, or NULL
    float titleDeg;    // about where (it keeps clear of the ring and the top row)
    unsigned char r, g, b;
} iosTouchWheelGroup;
typedef struct {
    const iosTouchWheelSlice* aSlices;
    int numSlices;
    const iosTouchWheelGroup* aGroups;
    int numGroups;
    float sliceDeg; // each slice's width
    float gapDeg;   // between two groups (the gap at the bottom is what is left)
    float nameMin;  // the smallest a name goes to keep its row (its stars) at their size; 0: 7 pt, as alone
} iosTouchWheelMap;

// Jedi Knight, as its Force screen lays the powers out: the light side down
// the left and the dark side down the right, each from its first power at the
// top to its capstone (Protection, Deadly Sight) by the gap, and the neutral
// powers across the top.
static const iosTouchWheelGroup iosTouch_aJkWheelGroups[] = {
    { "LIGHT\nSIDE", 150.0f, 120, 200, 255 },
    { NULL,           90.0f, 255, 214, 120 },
    { "DARK\nSIDE",   30.0f, 255, 105,  90 },
};
static const iosTouchWheelSlice iosTouch_aJkWheelSlices[] = {
    { 29, 0, 239.0f }, { 28, 0, 217.0f }, { 27, 0, 195.0f }, { 26, 0, 173.0f }, { 25, 0, 151.0f }, // Protection, Absorb, Blinding, Persuasion, Healing
    { 21, 1, 123.0f }, { 22, 1, 101.0f }, { 23, 1,  79.0f }, { 24, 1,  57.0f },                    // Jump, Speed, Seeing, Pull
    { 30, 2,  29.0f }, { 31, 2,   7.0f }, { 32, 2, -15.0f }, { 33, 2, -37.0f }, { 34, 2, -59.0f }, // Throw, Grip, Lightning, Destruction, Deadly Sight
};
// ...and with Saber Throw on it (THROW, or the sithewok cheat: iosSaberThrowJk),
// fifteen slices a little narrower (20.5 degrees, 5 between the sides), Saber
// Throw at the top between Speed and Seeing, the gap at the bottom a little
// wider (42.5 degrees, the fourteen's 40); the rest in the same order. The
// names of the ones that need it go smaller (down to 6.5 pt), so that every
// power keeps its stars, as big as can be
static const iosTouchWheelSlice iosTouch_aJkThrowWheelSlices[] = {
    { 29, 0, 238.5f }, { 28, 0, 218.0f }, { 27, 0, 197.5f }, { 26, 0, 177.0f }, { 25, 0, 156.5f }, // Protection, Absorb, Blinding, Persuasion, Healing
    { 21, 1, 131.0f }, { 22, 1, 110.5f }, { IOSSABERTHROWJK_BIN, 1, 90.0f }, { 23, 1, 69.5f }, { 24, 1, 49.0f }, // Jump, Speed, Saber Throw, Seeing, Pull
    { 30, 2,  23.5f }, { 31, 2,   3.0f }, { 32, 2, -17.5f }, { 33, 2, -38.0f }, { 34, 2, -58.5f }, // Throw, Grip, Lightning, Destruction, Deadly Sight
};
// Mysteries of the Sith has no light and dark side. It sorts its powers into
// four tiers instead (jkPlayer_aMotsFpBins), opened at Jedi ranks 1, 2, 5 and
// 7 and shown as the four columns of its Force screen. They go round
// clockwise in that order from the bottom left: tier I reads its column top
// to bottom down the left, tier IV its column down the right except that
// Deadly Sight swaps with Protection to sit by the gap, as in JK; tier II is
// in the game's own power order, and tier III puts its long names where the
// slices have room for them. Defense is multiplayer only and can't be
// selected, so it isn't on the wheel.
static const iosTouchWheelGroup iosTouch_aMotsWheelGroups[] = {
    { "TIER I",   207.0f, 255, 214, 120 },
    { "TIER II",  120.0f, 110, 220, 170 },
    { "TIER III",  42.0f, 120, 200, 255 },
    { "TIER IV",  -36.0f, 190, 150, 255 },
};
static const iosTouchWheelSlice iosTouch_aMotsWheelSlices[] = {
    { 38, 0, 243.0f }, { 22, 0, 225.0f }, { 23, 0, 207.0f }, { 36, 0, 189.0f }, { 21, 0, 171.0f }, // Push, Speed, Seeing, Projection, Jump
    { 24, 1, 147.0f }, { 31, 1, 129.0f }, { 35, 1, 111.0f }, { 37, 1,  93.0f },                    // Pull, Grip, Far Sight, Saber Throw
    { 39, 2,  69.0f }, { 25, 2,  51.0f }, { 27, 2,  33.0f }, { 26, 2,  15.0f },                    // Chain Lightning, Healing, Blinding, Persuasion
    { 28, 3,  -9.0f }, { 33, 3, -27.0f }, { 29, 3, -45.0f }, { 34, 3, -63.0f },                    // Absorb, Destruction, Protection, Deadly Sight
};
#define IOSTOUCH_COUNT(a) ((int)(sizeof(a) / sizeof((a)[0])))
static const iosTouchWheelMap iosTouch_jkWheel = {
    iosTouch_aJkWheelSlices, IOSTOUCH_COUNT(iosTouch_aJkWheelSlices),
    iosTouch_aJkWheelGroups, IOSTOUCH_COUNT(iosTouch_aJkWheelGroups), 22.0f, 6.0f
};
static const iosTouchWheelMap iosTouch_jkThrowWheel = {
    iosTouch_aJkThrowWheelSlices, IOSTOUCH_COUNT(iosTouch_aJkThrowWheelSlices),
    iosTouch_aJkWheelGroups, IOSTOUCH_COUNT(iosTouch_aJkWheelGroups), 20.5f, 5.0f, 6.5f
};
static const iosTouchWheelMap iosTouch_motsWheel = {
    iosTouch_aMotsWheelSlices, IOSTOUCH_COUNT(iosTouch_aMotsWheelSlices),
    iosTouch_aMotsWheelGroups, IOSTOUCH_COUNT(iosTouch_aMotsWheelGroups), 18.0f, 6.0f
};

// The weapon wheels: every weapon of the game in its slot, owned or not
// (those are dimmed), each with its ammo count under its name, in the game's
// own order (the number keys, and NEXT WPN's), clockwise from the bottom
// left, with the gap at the bottom to cancel. The groups are colours only,
// by ammo: none, energy, power cells, explosives, and Mysteries of the
// Sith's heavy weapons.
static const iosTouchWheelGroup iosTouch_aWeaponGroups[] = {
    { NULL, 0.0f, 255, 214, 120 }, // fists, lightsaber
    { NULL, 0.0f, 120, 200, 255 }, // energy
    { NULL, 0.0f, 110, 220, 170 }, // power cells
    { NULL, 0.0f, 255, 105,  90 }, // thermals, rail charges, sequencers
    { NULL, 0.0f, 190, 150, 255 }, // E-Web rounds, carbonite (Mysteries of the Sith)
};
// Jedi Knight: keys 1-9 and 0 (bins 1-10), the bowcaster and the repeater
// either side of straight up, the fists and the lightsaber either side of the gap
static const iosTouchWheelSlice iosTouch_aJkWeaponSlices[] = {
    {  1, 0, 234.0f }, {  2, 1, 202.0f }, {  3, 1, 170.0f }, {  4, 3, 138.0f }, {  5, 2, 106.0f }, // Fists, Bryar, Rifle, Thermal, Bowcaster
    {  6, 2,  74.0f }, {  7, 3,  42.0f }, {  8, 3,  10.0f }, {  9, 2, -22.0f }, { 10, 0, -54.0f }, // Repeater, Rail det, Sequencer, Concussion, Saber
};
// Mysteries of the Sith (bins 121-140: weapon index + 120): each key's two
// weapons side by side, in the order NEXT WPN goes through them. 125, 136 and
// 139 are left out: the all-weapons cheat (jkDev_CmdAllWeapons) doesn't give them.
static const iosTouchWheelSlice iosTouch_aMotsWeaponSlices[] = {
    { 121, 0, 242.0f }, { 131, 0, 223.0f }, { 122, 1, 204.0f }, { 132, 1, 185.0f }, { 123, 1, 166.0f }, { 133, 1, 147.0f }, // Fists, Saber, Bryar, Blastech, Rifle, Scope rifle
    { 124, 3, 128.0f }, { 134, 3, 109.0f }, { 135, 2,  90.0f }, { 126, 2,  71.0f }, { 127, 3,  52.0f }, { 137, 3,  33.0f }, // Thermal, Flash bomb, Bowcaster, Repeater, Rail det, Rail seeker
    { 128, 3,  14.0f }, { 138, 3,  -5.0f }, { 129, 2, -24.0f }, { 130, 4, -43.0f }, { 140, 4, -62.0f },                     // Sequencer, Manual seq, Concussion, E-Web, Carbo gun
};
static const iosTouchWheelMap iosTouch_jkWeaponWheel = {
    iosTouch_aJkWeaponSlices, IOSTOUCH_COUNT(iosTouch_aJkWeaponSlices),
    iosTouch_aWeaponGroups, IOSTOUCH_COUNT(iosTouch_aWeaponGroups), 32.0f, 0.0f
};
static const iosTouchWheelMap iosTouch_motsWeaponWheel = {
    iosTouch_aMotsWeaponSlices, IOSTOUCH_COUNT(iosTouch_aMotsWeaponSlices),
    iosTouch_aWeaponGroups, IOSTOUCH_COUNT(iosTouch_aWeaponGroups), 19.0f, 0.0f
};
typedef char iosTouch_assertWheelSize[(IOSTOUCH_COUNT(iosTouch_aJkWheelSlices) <= IOSTOUCH_WHEEL_MAX
                                       && IOSTOUCH_COUNT(iosTouch_aJkThrowWheelSlices) <= IOSTOUCH_WHEEL_MAX
                                       && IOSTOUCH_COUNT(iosTouch_aMotsWheelSlices) <= IOSTOUCH_WHEEL_MAX
                                       && IOSTOUCH_COUNT(iosTouch_aJkWeaponSlices) <= IOSTOUCH_WHEEL_MAX
                                       && IOSTOUCH_COUNT(iosTouch_aMotsWeaponSlices) <= IOSTOUCH_WHEEL_MAX
                                       && IOSTOUCH_COUNT(iosTouch_aMotsWheelGroups) <= IOSTOUCH_WHEEL_MAX_GROUPS
                                       && IOSTOUCH_COUNT(iosTouch_aWeaponGroups) <= IOSTOUCH_WHEEL_MAX_GROUPS) ? 1 : -1];
// The saber wheel: every blade colour (iosSaber) in its own slice and in its
// own colour, the game's own by the gap on the left, then red round through
// the hues to pink, white and black by the gap on the right. Filled in as the
// overlay starts (iosTouch_SetupSaberWheel).
#define IOSTOUCH_SABER_SLICE_DEG 18.0f
static iosTouchWheelSlice iosTouch_aSaberSlices[IOSTOUCH_WHEEL_MAX];
static iosTouchWheelGroup iosTouch_aSaberGroups[IOSTOUCH_WHEEL_MAX]; // (one per slice: its colour)
static iosTouchWheelMap iosTouch_saberWheel = {
    iosTouch_aSaberSlices, 0, iosTouch_aSaberGroups, 0, IOSTOUCH_SABER_SLICE_DEG, 0.0f
};
static void iosTouch_SetupSaberWheel(void)
{
    // (each colour this game's wheel offers, in order: a slice's bin is its colour)
    int aId[IOSTOUCH_WHEEL_MAX], n = 0;
    for (int id = 0; id < iosSaber_NumColours() && n < IOSTOUCH_WHEEL_MAX; id++)
        if (iosSaber_ColourOnWheel(id)) aId[n++] = id;
    for (int i = 0; i < n; i++) {
        iosTouchWheelGroup* g = &iosTouch_aSaberGroups[i];
        g->title = NULL;
        g->titleDeg = 0.0f;
        iosSaber_ColourRGB(aId[i], &g->r, &g->g, &g->b);
        iosTouch_aSaberSlices[i].bin = aId[i];
        iosTouch_aSaberSlices[i].group = i;
        iosTouch_aSaberSlices[i].deg = 90.0f + IOSTOUCH_SABER_SLICE_DEG * ((n - 1) * 0.5f - i);
    }
    iosTouch_saberWheel.numSlices = n;
    iosTouch_saberWheel.numGroups = n;
}
enum { IOSTOUCH_WHEEL_FORCE = 0, IOSTOUCH_WHEEL_WEAPONS, IOSTOUCH_WHEEL_SABER, IOSTOUCH_WHEEL_NUM_KINDS };
static void iosTouch_ReadWheelSlices(int kind); // (below)

// The look's switch, at the top of the saber wheel's middle (of radius R0):
// its size, and how far over the middle its own middle is -- a pill kept
// wholly inside the middle, clear of the slices (inputWheel.c's the same)
static void iosTouch_LookChipSize(CGFloat R0, CGSize* pSize, CGFloat* pUp)
{
    const CGFloat h = MIN(IOSTOUCH_SABER_LOOK_H, round(R0 * 0.42));
    const CGFloat up = MIN(IOSTOUCH_SABER_LOOK_Y, round(R0 * 0.62));
    // (its round ends' middles, a either side and up over the wheel's
    // middle, no further out than R0 - 1 - h/2: a^2 + up^2 <= that^2)
    const CGFloat k = R0 - 1.0 - h * 0.5, a2 = k * k - up * up;
    const CGFloat w = a2 > 0.0 ? 2.0 * (sqrt(a2) + h * 0.5) : h;
    *pSize = CGSizeMake(MIN(IOSTOUCH_SABER_LOOK_W, floor(w)), h);
    *pUp = up;
}

// ------------------------------------------------------------ state

typedef struct {
    UITouch* touch; // not retained; only compared
    int role;
    int button;
    CGPoint origin;
    CGPoint last;
    CFTimeInterval tDown; // when the touch began reaching us (CACurrentMediaTime, as -tick counts)...
    NSTimeInterval tDownTouch; // ...and when it began, by the touch's own clock (UITouch.timestamp)
    int bFired;           // SAVE, LOAD: the hold is over (a save or load went off, from this finger or another one on either button; or it slid off, or typing). MENU: the hold is over (tray opened, or slid off)
    int bSeen;            // KIND_KEY: the game has read the key as held at least once
    int trayButton;       // MENU, after its tray opened: the tray button under the finger, or -1
    int wheelSlot;        // ROLE_WHEEL: the slice picked (index into the map), IOSTOUCH_WHEEL_CANCEL, or -1
    int bWheelOpener;     // ROLE_WHEEL: the touch on FORCE WHEEL / NEXT WPN / LAST WPN that opened it...
    int bWheelHeld;       // ...by holding still: the wheel is open to tap, until it slides IOSTOUCH_WHEEL_DEAD
    int bArmed;           // ...has slid out of the dead zone
    CGPoint wheelOrigin;  // ...where its slide is measured from
    CGFloat wheelAim;     // ...which way it points (degrees, as for slices)
    int bSwipe;           // CAMERA, with FREEZE on: slid up or down, on its way to the cinematic burst or Action Freeze (no tap, no selfie hold)
    int bFlyDone;         // CHEAT: this press has switched sithewok, or can't (it slid; no tap either). BACTA: no tap (slid off). The tray's LEVEL: no level pick on this press (it moved, or no level can be picked)
    int levelPick;        // the tray's LEVEL: the level number on show (sithewok's level pick), or 0
    int randomHold;       // ROLE_WHEEL: went down on the saber wheel's RANDOM, 1 while it may still tap or hold; 2 done (held, or slid off)
    int bApEdge;          // ROLE_AUTOPLAY: went down at the screen's edge (no long press from it: iOS's own gestures start there)
    int bSaberAgain;      // SABER: down soon after the lift of a tap that flipped the right hand's of two FOLDs, with nothing on SABER between (a tap: the left's)
} iosTouchSlot;

static iosTouchSlot iosTouch_aSlots[IOSTOUCH_MAX_TOUCHES];

// MOVE BUTTONS (the tray's BUTTONS, its panel's MOVE & SIZE, and HUD's, for the HUD's pieces; the standard is the owner's, from
// the DOOM 3 port, the same in every port): the game holds still
// (IOSGAME_HOLD_MOVE, single player) and every button in play shows, ringed,
// MENU too (no stick, no look); a finger drags one anywhere, each button on
// its own (nothing follows another: not POWERS FORCE, nor LAST WPN NEXT WPN).
// Let go, it is kept in the safe area, clear of the rounded corners, the
// camera cutout's band and the home indicator, and at least
// IOSTOUCHLAYOUT_GAP from the others (IOSTouchLayout.c, plain C). A bar under
// the top row: a hint, the size, the SIZE slider, ALL, RESET (held
// IOSTOUCH_MOVE_RESET_HOLD with a filling ring: every button back; a tap only
// says so) and DONE. Sizes (IOSTOUCHLAYOUT_SIZE_MIN to _MAX of the normal
// size, 5% steps): a button touched is picked (a gold ring) and SIZE sizes it
// alone ("FIRE 120%"); a touch off the buttons, or ALL, picks none and SIZE
// sets every button to its value ("ALL 100%"). A double tap puts one button
// back (place and size). The moves are kept for each screen size
// (IOSTOUCH_MOVE_DEFAULTS_KEY + "_<w>x<h>": a phone, an iPad and Display Zoom
// each their own), as offsets from the normal places, so a button never moved
// keeps its own wherever the layout puts it (the small screens' fallbacks:
// POWERS under MENU, the burst's count under CAMERA...); moved or sized ones
// are laid out again by the same rules (IOSTouchLayout_Resolve). The buttons
// round FIRE (FIRE to FORCE, and POWERS) keep their moves mirrored with the
// controls SWAPPED. MENU's tray (and the rows and slider under it) still hangs
// from MENU's normal place, wherever MENU is. AUTOPLAY's CONTROLS ON shows the
// buttons where they were moved, at their sizes.
#define IOSTOUCH_MOVE_DEFAULTS_KEY "iosTouchButtonOffsets"
#define IOSTOUCH_MOVE_CORNER 30.0 // (how far down from the top a moved button keeps inside the safe area across: the rounded corners)
#define IOSTOUCH_MOVE_RESET_HOLD 0.5
static int iosTouch_bMoving = 0;
static int iosTouch_bMoveHud = 0; // (the editor opened from HUD's panel: the HUD's pieces only; from BUTTONS': the buttons only)
static float iosTouch_aMoveX[BTN_MOVE_COUNT], iosTouch_aMoveY[BTN_MOVE_COUNT]; // (points; unswapped for the buttons round FIRE)
static float iosTouch_aMoveSize[BTN_MOVE_COUNT];   // (1: the normal size; set as the overlay is made)
static float iosTouch_aBaseRadius[BTN_MOVE_COUNT]; // (each button's normal radius: iosTouch_aButtons' radius is it times its size, once laid out)
static char iosTouch_moveKey[96];                  // (the key the moves were read under: the screen's size)
static int iosTouch_movePicked = -1;               // (the button SIZE sizes alone; -1: none, ALL)
// the names the moves are kept under (never changed: the kept text uses
// them), and the ones the size shows
static const char* const iosTouch_aMoveNames[BTN_MOVE_COUNT] = {
    "FIRE", "ALT", "DUCK", "ACT", "JUMP", "FORCE", "NEXTWPN", "LASTWPN", "POWERS", "LIGHT", "IR", "BACTA",
    "SAVE", "LOAD", "MENU", "CAMERA", "SABER", "CHEAT", "VIEW",
};
static const char* const iosTouch_aMoveTitles[BTN_MOVE_COUNT] = {
    "FIRE", "ALT", "DUCK", "ACT", "JUMP", "FORCE", "NEXT WPN", "LAST WPN", "POWERS", "LIGHT", "IR", "BACTA",
    "SAVE", "LOAD", "MENU", "CAMERA", "SABER", "CHEAT", "VIEW",
};

// The HUD's two corner gauges (health and shields left, ammo and the Force
// right: drawn by the game, jkHud.c) are in the HUD's editor (HUD's MOVE &
// SIZE), each shown as an outline where the game draws it, picked, dragged
// and sized as a button is (SIZE, a double tap, RESET, ALL). Sideways each
// stays against its own screen edge (the art's straps end in a straight cut
// only the edge hides): it only moves up and down, never lower than its
// normal place (clear of the home indicator) and its top on screen
// (iosHudGauge_Place, plain C, which the game draws by too). Kept per screen
// size beside the buttons' (IOSTOUCH_GAUGE_DEFAULTS_KEY + "_<w>x<h>", the
// same text: "LGAUGE:0,dy,size"); handed to the game each layout
// (iosHudGauge_Set), so AUTOPLAY and a game controller's play draw them
// there too.
#define IOSTOUCH_GAUGE_DEFAULTS_KEY "iosTouchGaugeOffsets"
static float iosTouch_aGaugeDx[IOSHUDGAUGE_COUNT], iosTouch_aGaugeDy[IOSHUDGAUGE_COUNT]; // (dx: always 0, kept for the text's form)
static float iosTouch_aGaugeSize[IOSHUDGAUGE_COUNT] = { 1.0f, 1.0f, 1.0f, 1.0f, 1.0f };
static int iosTouch_gaugePicked = -1; // (the gauge SIZE sizes; -1: none, a button or ALL)
static const char* const iosTouch_aGaugeNames[IOSHUDGAUGE_COUNT] = { "LGAUGE", "RGAUGE", "LPILL", "RPILL", "CPILL" };
static const char* const iosTouch_aGaugeTitles[IOSHUDGAUGE_COUNT] = { "HEALTH", "AMMO", "HEALTH", "AMMO", "HUD" };
// The pills of the HUD's SPLIT and STRIP looks (iosHudPills.m) are pieces
// of the editor too (LPILL, RPILL, CPILL; outlines HEALTH, AMMO, HUD): only
// the look's own show. The editor is one or the other (iosTouch_bMoveHud):
// from BUTTONS' panel the buttons only; from HUD's panel the HUD's pieces
// only (the dials or the pills, the buttons dimmed and left be), its ALL and
// RESET theirs.
//
// HUD's panel (the tray's HUD): LOOK, SPLIT / STRIP / CLASSIC / NONE
// (iosHudGauge_SetLook, read by the game: CLASSIC its gauges, the others
// none; the pills the overlay's), kept as the other ports keep it
// (iosTouchHud: SPLIT 0, STRIP 1, CLASSIC 2, NONE 3; default CLASSIC); FONT,
// the pills' numbers DIGITAL / MODERN (iosTouchHudFont 0 / 1; default
// DIGITAL); HUD, how strongly the HUD shows (the gauges and their numbers,
// or the pills), 20% to 100% in 5% steps, live, kept on lift
// (iosHudGauge_SetOpacity, read by the game); the buttons' OPACITY apart
#define IOSTOUCH_HUDOPACITY_DEFAULTS_KEY @"iosTouchHudOpacity"
#define IOSTOUCH_HUDLOOK_DEFAULTS_KEY @"iosTouchHud"
#define IOSTOUCH_HUDFONT_DEFAULTS_KEY @"iosTouchHudFont"
#define IOSTOUCH_HUD_W 360.0
// (its rows: LOOK always; FONT only for SPLIT and STRIP; HUD and MOVE &
// SIZE -- the editor with the HUD's own pieces -- not for NONE)
#define IOSTOUCH_HUD_ROWS 4
static int iosTouch_HudRowShown(int row)
{
    const int look = iosHudGauge_Look();
    if (row == 1) return look == IOSHUDLOOK_SPLIT || look == IOSHUDLOOK_STRIP;
    if (row == 2 || row == 3) return look != IOSHUDLOOK_NONE;
    return row == 0;
}
static int iosTouch_HudRows(void)
{
    int n = 0;
    for (int r = 0; r < IOSTOUCH_HUD_ROWS; r++) n += iosTouch_HudRowShown(r);
    return n;
}

static int iosTouch_Movable(int b)
{
    return b >= 0 && b < BTN_MOVE_COUNT;
}

// how big a button is drawn (1 its normal size)
static CGFloat iosTouch_SizeOf(int b)
{
    return iosTouch_Movable(b) ? (CGFloat)iosTouch_aMoveSize[b] : 1.0;
}

// its normal radius (what its view is drawn at, inside its scale; before
// MOVE BUTTONS has kept it, as the overlay is made, the button's own)
static CGFloat iosTouch_BaseRadius(int b)
{
    return iosTouch_Movable(b) && iosTouch_aBaseRadius[b] > 0.0f ? (CGFloat)iosTouch_aBaseRadius[b] : iosTouch_aButtons[b].radius;
}

// one of the buttons round FIRE (mirrored with the controls SWAPPED: their moves too)
static int iosTouch_InCluster(int b)
{
    return (b >= BTN_FIRE && b <= BTN_FORCE) || b == BTN_WHEEL;
}

// The cheat menu (a tap on CHEAT; the Half-Life port's design, its
// Documentation/ios-cheat-menu.md): a panel under CHEAT, a row for each of
// the games' own cheats as a switch (iosGame_SetCheatSwitch): its name, a
// line saying what it does, ON or OFF (gold while on). A tap on a row
// switches it and the menu stays; a touch anywhere else closes it and does
// nothing more; the game holds still while it is open (IOSGAME_HOLD_CHEATMENU).
// Single player only (it doesn't open otherwise; it closes if that changes).
// The switches are their own, apart from sithewok (CHEAT held): either works
// without the other; those the menu turned on go off at a new level or a
// game loaded, and when CHEAT is hidden (only what a switch turned on is
// turned off). JUMP and ACT never switch anything: flying, JUMP rises and
// DUCK sinks, the game's own way.
#define IOSTOUCH_CHEATMENU_W 320.0
#define IOSTOUCH_CHEATMENU_ROW 46.0
#define IOSTOUCH_CHEATMENU_TITLE 34.0
static int iosTouch_bCheatMenu = 0;
static const char* const iosTouch_aCheatRowName[IOSGAME_NUM_SWITCHES] = { "Fly", "Noclip", "Slow motion", "Freeze enemies", "Full map" };
static const char* const iosTouch_aCheatRowAbout[IOSGAME_NUM_SWITCHES] = {
    "No gravity: JUMP rises, DUCK sinks",
    "Fly through walls, nothing hurts",
    "The game at a fifth of its speed",
    "Their AI stops: they stand still",
    "The whole level on the map",
};
// AUTOPLAY's show (iosAutoplay_IsOn; the game side is src/Enhanced/iosAutoplay.c):
// the overlay shows nothing -- or, with CONTROLS ON, the controls as a
// player's thumbs would work them (iosAutoplay_GetDisplay: the stick under a
// left thumb, the buttons lit as used; display only) -- and every touch is
// one of the show's gestures, reaching nothing else: two quick taps close
// together, a new fight (a light tap of the phone); one held still
// IOSTOUCH_AP_HOLD, not down at the screen's edge nor taken by iOS, the end
// (the game loaded back, a success tap). A single tap does nothing.
#define IOSTOUCH_AP_TAP 0.30       // a tap: lifted within this (s)...
#define IOSTOUCH_AP_STILL 14.0     // ...moving no further than this (pt), as a long press must stay
#define IOSTOUCH_AP_DOUBLE 0.40    // the second tap down within this of the first's lift (s)...
#define IOSTOUCH_AP_DOUBLE_NEAR 70.0 // ...and this near it (pt)
#define IOSTOUCH_AP_HOLD 0.5       // a long press (s)
#define IOSTOUCH_AP_EDGE 22.0      // a touch down this near an edge (pt) is no long press
static int iosTouch_bAutoplay = 0;    // the show is on (as -tick last saw it)
static int iosTouch_bApShown = 0;     // ...with the controls shown (CONTROLS ON)
static unsigned int iosTouch_apLit = 0; // ...lit: a bit for each button (1 << BTN_*)
static double iosTouch_tApTap = -1.0; // the last tap's lift (the touch's clock), for the double tap
static unsigned int iosTouch_sceneSerial = 0; // the level's scenes begun, as -tickScene: last saw (iosSceneSkip_Serial)...
static double iosTouch_tSceneHint = -1.0;     // ...and when the last one's hint came up (-1: none)
static CGPoint iosTouch_apTapAt;
static CGPoint iosTouch_apStick;      // where the shown stick sits (a left thumb's place, a little different each show)
#define IOSTOUCH_AP_MAX_VIEWS 128
static UIView* iosTouch_aApView[IOSTOUCH_AP_MAX_VIEWS]; // the overlay's views as they were (not retained: only compared)...
static CGFloat iosTouch_aApAlpha[IOSTOUCH_AP_MAX_VIEWS]; // ...and their opacity, put back after the show
static int iosTouch_numApViews = 0;
static int iosTouch_levelToLoad; // the tray's LEVEL pick, lifted: loaded at the next tick (as quick load)
static int iosTouch_levelRowToLoad; // the level list's row tapped, plus 1: loaded at the next tick
static double iosTouch_tSaberTapUp = -1.0; // ...on SABER, flipping the right hand's of two FOLDs (by the touch's clock): the left's next (-1: anything else since)
static int iosTouch_aButtonHeld[IOSTOUCH_NUM_BUTTONS];
static unsigned char iosTouch_aKeyDown[IOSTOUCH_NUM_SCANCODES];
// One-off presses waiting to be read, and the one being read right now
static unsigned char iosTouch_aPulseQueue[IOSTOUCH_NUM_SCANCODES];
static unsigned char iosTouch_aPulseReads[IOSTOUCH_NUM_SCANCODES];
static unsigned char iosTouch_aPulseGap[IOSTOUCH_NUM_SCANCODES];
static float iosTouch_lookX = 0.0f, iosTouch_lookY = 0.0f;
static float iosTouch_stickX = 0.0f, iosTouch_stickY = 0.0f;
static int iosTouch_bStickActive = 0;
// The game's Always Run option as last read (-1: not yet); whether the stick
// has its run marker, where (its centre) and which way that is from the
// stick's centre (degrees, as for the wheel: 90 is up); whether the thumb is
// on it
static int iosTouch_bAlwaysRun = -1;
static int iosTouch_bRunMarker = 0;
static CGPoint iosTouch_runMarkerPos;
static CGFloat iosTouch_runDeg = 90.0;
static int iosTouch_bStickRunning = 0;
// The HUD gauge rectangle and cutout side the current layout was made for
static int iosTouch_bLayoutGauge = 0;
// Where the game's top message text goes, in points: top, left, right
static int iosTouch_bTopText = 0;
static float iosTouch_aTopText[3];
// ...and where it goes while MENU's tray is open (it would be under the
// tray: the level count, LEVEL's hint): under the tray, or under the row
// open below it (the gyro options, the camera options, the photo kinds,
// OPACITY's slider)
static float iosTouch_aTopTextTray[6][3];
static float iosTouch_aLayoutGauge[4];
static int iosTouch_layoutCutoutRight = -1;
// The wheel: open or not (and whether it is open to tap a slice), which one
// (force or weapons, and the button that opened it), the map it shows, which
// of the map's slices can be picked (a learned power; a weapon the player has
// and could switch to), and where it is. All read as it opens: the game holds
// still while it is open.
static int iosTouch_bWheelOpen = 0;
static int iosTouch_bWheelTapMode = 0;
static int iosTouch_wheelKind = IOSTOUCH_WHEEL_FORCE;
static int iosTouch_wheelButton = BTN_WHEEL;
static const iosTouchWheelMap* iosTouch_pWheelMap = NULL;
static int iosTouch_aWheelEarned[IOSTOUCH_WHEEL_MAX];
static int iosTouch_aWheelLevel[IOSTOUCH_WHEEL_MAX]; // force: as the wheel opened (iosGame_GetPowerLevel)
static int iosTouch_aWheelOwned[IOSTOUCH_WHEEL_MAX]; // weapons: the player has it...
static int iosTouch_aWheelAmmo[IOSTOUCH_WHEEL_MAX];  // ...and its ammo count (-1: none to show)
static CGPoint iosTouch_wheelCentre;
static CGFloat iosTouch_wheelR0 = 0.0, iosTouch_wheelR1 = 0.0;
// A game controller (iosPad): the touch controls hidden while it is played
// (wanted; not while a selfie, Action Freeze or the cinematic burst is up,
// which are worked by touch), by masking the overlay down to the open wheel
// and the FPS readout; the wheel opened from it, and the slice its stick
// points at (a slice, IOSTOUCH_WHEEL_CANCEL, or -1: nothing) and which way
typedef char iosTouch_assertPadWheels[(IOSPAD_WHEEL_FORCE == IOSTOUCH_WHEEL_FORCE && IOSPAD_WHEEL_WEAPONS == IOSTOUCH_WHEEL_WEAPONS
                                       && IOSPAD_WHEEL_SABER == IOSTOUCH_WHEEL_SABER) ? 1 : -1];
// A keyboard and mouse (iosKbMouse) hide the touch controls the same way,
// and open the same wheels, pointing with the mouse: iosTouch_bPadHud is
// then who hid them (IOSTOUCH_HUD_*), iosTouch_bPadWheel any outside
// controller's wheel and iosTouch_bKbmWheel the keyboard's.
static int iosTouch_bPhotosAsking = 0; // (iOS asking for Photos access, the game held)
#define IOSTOUCH_HUD_PAD 1
#define IOSTOUCH_HUD_KBM 2
static int iosTouch_bPadHud = 0;
static int iosTouch_bPadMasked = 0;
static CAShapeLayer* iosTouch_pPadMask = nil;
static int iosTouch_bPadWheel = 0;
static int iosTouch_bKbmWheel = 0;
static int iosTouch_bPanelWheel = 0; // (the saber wheel opened from AUTOPLAY's panel: iosTouch_OpenSaberWheelForPanel)
static int iosTouch_padSlot = -1;
static CGFloat iosTouch_padAim = 0.0;
static CGFloat iosTouch_padRandomHold = 0.0; // (a pad's View or the keys' R held on the saber wheel: RANDOM's ring, iosTouch_PadSaberHold)
// MENU's tray; Escape held down for a MENU tap (iosTouch_Update calls left);
// the FPS readout
static int iosTouch_bTrayOpen = 0;
static int iosTouch_bTrayLevel = 0; // the tray's LEVEL in its row (sithewok on, not multiplayer, as the tray last read it)
static float iosTouch_lookScale = 1.0f; // the tray's LOOK (remembered)
static const float iosTouch_aLookSteps[] = { 0.5f, 0.75f, 1.0f, 1.25f, 1.5f, 2.0f, 2.5f, 3.0f };
static float iosTouch_opacity = 1.0f; // the tray's OPACITY: the touch controls' strength (remembered)
// MENU's tray as laid out: one row, or two (iosTouch_TrayPlace); each row's
// left and right buttons' x and its y
static int iosTouch_numTrayRows = 1;
static CGFloat iosTouch_aTrayRow[2][3];
// FORCE WHEEL laid out where MENU's tray (or a row under it) opens: hidden
// while the tray is open (small screens)
static int iosTouch_bWheelBtnUnderTray = 0;
// ...and the width it takes from the game's top message line (none, unless
// nothing beside FORCE leaves the line as it was): for the overlay rig's
// checks only
static CGFloat iosTouch_wheelBtnTextLost = 0.0;
static int iosTouch_menuPulse = 0;
static int iosTouch_bShowFps = 0;
static int iosTouch_maxFps = 60; // (the tray's FPS held: 60 or 120)
static int iosTouch_bShowCamera = 0;
static int iosTouch_bShowSaber = 0;
static int iosTouch_bShowCheat = 0;
static int iosTouch_bShowView = 0;
static int iosTouch_bThirdPerson = 0; // VIEW: the view picked, as shown (3P)
static int iosTouch_bCheatOn = 0;   // the sithewok cheat, as last read (CHEAT red)
static int iosTouch_bFpsBottom = 0; // the FPS readout at the bottom of the screen, making room for SABER and CHEAT
static int iosTouch_bBurstUnder = 0; // the burst's count under CAMERA, not beside it (making room for SABER)
static CFTimeInterval iosTouch_tCameraAsked = 0; // when the CAMERA button asked for photos (0: not waiting)
static int iosTouch_cameraKinds = IOSCAPTURE_CLEAN;
static int iosTouch_optRow = 0;      // IOSTOUCH_ROW_*: the row open under the tray
static int iosTouch_bKindsOpen = 0;  // the photo kinds' row, under the camera options
static int iosTouch_selfieShots = 3; // photos a selfie takes (1, 3 or 5; remembered)
static int iosTouch_bFreezeOn = 1;   // CAMERA's slide down: Action Freeze (remembered)
static int iosTouch_jumpStyle = IOSGAME_JUMP_STEPS; // the tray's JUMP (remembered)
static int iosTouch_bSwapped = 0; // the tray's CONTROLS: SWAPPED (remembered)
static int iosTouch_jumpTicked = 0;  // how far FORCE's Force Jump ring has ticked this press (steps; SMOOTH: 1 at full)
static int iosTouch_bFreezing = 0;   // Action Freeze is up
static int iosTouch_bCinema = 0;     // the cinematic burst is running
// Action Freeze: the fingers' moves not yet followed (degrees round and up,
// screen heights across and down, and the zoom as a log), and part way
// through the smoothing
enum { IOSTOUCH_FZ_YAW = 0, IOSTOUCH_FZ_PITCH, IOSTOUCH_FZ_PANX, IOSTOUCH_FZ_PANY, IOSTOUCH_FZ_ZOOM, IOSTOUCH_FZ_NUM };
static float iosTouch_aFreezeMove[IOSTOUCH_FZ_NUM], iosTouch_aFreezeMid[IOSTOUCH_FZ_NUM];
static UITouch* iosTouch_pBurstTouch = nil; // the finger a burst goes on for (not retained; only compared)
static int iosTouch_burstShots = 0;
static int iosTouch_selfieFlashes = 0; // a selfie's photos taken so far (after the first, a burst's lighter flash and click)
static SystemSoundID iosTouch_burstSound = 0; // (0: not loaded; then the shutter)
static CFTimeInterval iosTouch_tBurstNext = 0;
// A selfie going on (iosSelfieShots runs it; the overlay hides its buttons
// and ignores touches meanwhile)
enum { IOSTOUCH_SELFIE_NONE = 0, IOSTOUCH_SELFIE_POSING };
static int iosTouch_selfieStage = IOSTOUCH_SELFIE_NONE;
// Gyro aiming: its mode, its sensitivity (an index into iosTouch_aGyroSens),
// the motion manager (one for the app, as Apple asks) and the queue its
// samples are handled on, whether its updates are running, whether iOS
// refused them (no motion permission), and whether the last frame could have
// used them (and when it was); the mouse counts it has yet to hand over (the
// part short of a whole count); the landscape side the screen was last
// turned and when it turned round to it. Under iosTouch_gyroLock, as the
// samples come in on that queue: which way round the screen is (+1 landscape
// left, -1 landscape right, 0 neither, so no aiming), how far the view is to
// turn (degrees, + left) and tilt (+ up) for the samples since the last
// frame, what the samples keep (the last one's time, the smoothing's), and
// whether one came back refused.
enum { IOSTOUCH_GYRO_OFF = 0, IOSTOUCH_GYRO_TOUCH, IOSTOUCH_GYRO_ALWAYS, IOSTOUCH_GYRO_NUM_MODES };
static const float iosTouch_aGyroSens[] = { 1.0f, 1.5f, 2.0f, 3.0f };
static int iosTouch_gyroMode = IOSTOUCH_GYRO_OFF; // until it is switched on in MENU's tray
static int iosTouch_gyroLastMode = IOSTOUCH_GYRO_TOUCH; // the mode GYRO switches back on in
static int iosTouch_gyroSens = IOSTOUCH_GYRO_DEFAULT_SENS;
static CMMotionManager* iosTouch_pMotion = nil;
static NSOperationQueue* iosTouch_pMotionQueue = nil;
static int iosTouch_bGyroRunning = 0;
static int iosTouch_bGyroRefused = 0;
static int iosTouch_bGyroWasOk = 0;
static CFTimeInterval iosTouch_gyroLastFrame = 0.0;
static float iosTouch_gyroCountX = 0.0f, iosTouch_gyroCountY = 0.0f;
static int iosTouch_gyroLastSide = 0;
static CFTimeInterval iosTouch_gyroTurnedRound = -1.0e9;
static os_unfair_lock iosTouch_gyroLock = OS_UNFAIR_LOCK_INIT;
static int iosTouch_gyroSide = 0;
static double iosTouch_gyroYaw = 0.0, iosTouch_gyroPitch = 0.0;
static NSTimeInterval iosTouch_gyroLastT = 0.0;
static double iosTouch_aGyroSmooth[IOSTOUCH_GYRO_SMOOTH_N][2];
static int iosTouch_gyroSmoothNext = 0;
static int iosTouch_bGyroRefusedOnQueue = 0;

static void iosTouch_QueuePress(int scancode)
{
    if (scancode < 0 || scancode >= IOSTOUCH_NUM_SCANCODES) return;
    if (iosTouch_aPulseQueue[scancode] < 255) iosTouch_aPulseQueue[scancode]++;
}

// SAVE's or LOAD's hold done (button): one quick save or quick load, once. It
// ends every hold on SAVE and LOAD, so two fingers on one button save or
// load once (a finger that comes down after that starts a new hold), and the
// two buttons held together do whichever completes first, never both (both
// would only load back the game just saved, or save again the one just
// loaded). A quick load from a lift waits for the next tick, as the holds'.
static int iosTouch_bQuickLoadDue = 0;
static void iosTouch_QuickHoldDone(int button, int bNow)
{
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* o = &iosTouch_aSlots[i];
        if (o->touch && o->role == ROLE_BUTTON && iosTouch_IsQuickHold(o->button)) o->bFired = 1;
    }
    if (button == BTN_QUICKSAVE) iosTouch_QueuePress(iosTouch_aButtons[BTN_QUICKSAVE].scancode); // saves once
    else if (bNow) iosGame_QuickLoad();
    else iosTouch_bQuickLoadDue = 1;
}

// The name of a slice's power or weapon on the open wheel
static const char* iosTouch_WheelSlotName(int bin)
{
    if (iosTouch_wheelKind == IOSTOUCH_WHEEL_SABER) return iosSaber_ColourName(bin);
    return (iosTouch_wheelKind == IOSTOUCH_WHEEL_WEAPONS) ? iosGame_GetWeaponName(bin) : iosGame_GetPowerName(bin);
}

// The wheel a KIND_WHEEL button opens (LAST WPN: NEXT WPN's, the weapons)
static int iosTouch_WheelKindOf(int button)
{
    if (button == BTN_NEXTWPN || button == BTN_LASTWPN) return IOSTOUCH_WHEEL_WEAPONS;
    if (button == BTN_SABER) return IOSTOUCH_WHEEL_SABER;
    return IOSTOUCH_WHEEL_FORCE;
}

// The action buttons (JUMP, ACT, ALT, FIRE, DUCK, FORCE, and FORCE WHEEL
// by it) hidden while the saber wheel is open (every touch is the wheel's
// then: there is nothing to press them for), so its parts have the room; the
// top row stays
static int iosTouch_SaberWheelHides(int button)
{
    return iosTouch_bWheelOpen && iosTouch_wheelKind == IOSTOUCH_WHEEL_SABER && ((button >= BTN_FIRE && button <= BTN_FORCE) || button == BTN_WHEEL);
}

// A press on FORCE WHEEL, NEXT WPN, LAST WPN or SABER still waiting to see
// which gesture it is: a tap, a slide or a hold
static int iosTouch_IsWheelPress(const iosTouchSlot* s)
{
    return s->touch && s->role == ROLE_BUTTON && iosTouch_aButtons[s->button].kind == KIND_WHEEL;
}

static void iosTouch_RecomputeKeys(void)
{
    memset(iosTouch_aKeyDown, 0, sizeof(iosTouch_aKeyDown));
    // MENU's Escape comes and goes on its own (see iosTouch_Update). Only
    // ever set here: a game controller's Start (Window_SdlUpdate, iosPad)
    // sets it too, and a touch coming in between mustn't let go of that
    if (iosTouch_menuPulse > 0) stdControl_bControllerEscapeKey = 1;
    if (iosTouch_bWheelOpen) return; // the wheel takes every touch
    for (int i = 0; i < IOSTOUCH_NUM_BUTTONS; i++) {
        if (!iosTouch_aButtonHeld[i]) continue;
        iosTouchButton* b = &iosTouch_aButtons[i];
        if (b->kind == KIND_KEY && b->scancode >= 0) iosTouch_aKeyDown[b->scancode] = 1;
    }

    if (iosTouch_bStickActive && iosTouch_bStickRunning) {
        // On the run marker: straight ahead, holding the run key
        iosTouch_aKeyDown[SDL_SCANCODE_W] = 1;
        iosTouch_aKeyDown[SDL_SCANCODE_LSHIFT] = 1;
    }
    else if (iosTouch_bStickActive) {
        float x = iosTouch_stickX, y = iosTouch_stickY;
        if (y < -IOSTOUCH_STICK_DEADZONE) iosTouch_aKeyDown[SDL_SCANCODE_W] = 1;
        if (y >  IOSTOUCH_STICK_DEADZONE) iosTouch_aKeyDown[SDL_SCANCODE_S] = 1;
        if (x < -IOSTOUCH_STICK_DEADZONE) iosTouch_aKeyDown[SDL_SCANCODE_A] = 1;
        if (x >  IOSTOUCH_STICK_DEADZONE) iosTouch_aKeyDown[SDL_SCANCODE_D] = 1;
    }
}

// Distance from p to the segment (ax,ay)-(bx,by)
static CGFloat iosTouch_DistToSegment(CGPoint p, CGFloat ax, CGFloat ay, CGFloat bx, CGFloat by)
{
    CGFloat vx = bx - ax, vy = by - ay;
    CGFloat len2 = vx * vx + vy * vy;
    CGFloat t = len2 > 0 ? ((p.x - ax) * vx + (p.y - ay) * vy) / len2 : 0;
    if (t < 0) t = 0;
    if (t > 1) t = 1;
    CGFloat dx = p.x - (ax + t * vx), dy = p.y - (ay + t * vy);
    return sqrt(dx * dx + dy * dy);
}

// The open wheel's centre and its slices' outer radius, for the safe area's
// edges (as -layoutWheel lays it out: FORCE WHEEL's place keeps clear of it)
static CGPoint iosTouch_WheelPlace(CGFloat left, CGFloat right, CGFloat top, CGFloat bottom, CGFloat* pR1)
{
    *pR1 = MIN(IOSTOUCH_WHEEL_R1_MAX, (bottom - top) * 0.5 - IOSTOUCH_WHEEL_POP - 6.0);
    return CGPointMake((left + right) * 0.5, (top + bottom) * 0.5 + 4.0);
}

// Whether the tray's LEVEL belongs in it now: cheat mode on, and in a
// multiplayer game only for a co-op host who may pick the level (as before
// the list; iosGame_NumPickableLevels says)
static int iosTouch_WantsTrayLevel(void)
{
    return iosGame_IsSithEwokOn() && (!iosGame_IsMultiplayer() || iosGame_NumPickableLevels() > 0);
}

// Whether a tray button is in its row now: all of them, LEVEL only while
// sithewok is on, in multiplayer only for the co-op host (iosTouch_bTrayLevel); and a tray
// button's place in the row, counted from its right end (the keyboard, 0)
static int iosTouch_TrayShown(int button)
{
    return button != BTN_TRAYLEVEL || iosTouch_bTrayLevel;
}

static int iosTouch_TrayFromRight(int button)
{
    int n = 0;
    for (int i = button + 1; i <= BTN_TRAY_LAST; i++) n += iosTouch_TrayShown(i);
    return n;
}

// Where MENU's tray goes (see layoutSubviews), with FORCE at *pForce: its n
// buttons in a row (top n), or in two (the first top of them above, the rest
// under them, at the end away from FIRE: the left end, or with the controls
// SWAPPED the right; bRight2), IOSTOUCH_TRAY_STEP apart, just under MENU, the
// top row's right end right below it, moved left (4 pt at a time, as long as
// its backing stays right of left, the safe area's edge) until its backing is
// IOSTOUCH_TRAY_CLEAR from every button round FIRE (FIRE, ALT, DUCK, ACT,
// JUMP and FORCE) -- or, if it never is, to wherever the nearest of them is
// furthest from it. Returns the top row's right end (the keyboard's centre,
// in one row); *pClear is how far the backing is from the nearest of them,
// *pForceClear how far from FORCE.
// With pForce NULL, FORCE is left out (FORCE's own search: how clear the tray
// can be without it). FORCE's own search takes the tray as it was before
// OPACITY, in one row without LEVEL (IOSTOUCH_TRAY_FORCE_N), so FORCE never
// moves as the cheat goes on and off, nor with OPACITY (now BUTTONS) in the
// tray: BUTTONS and LEVEL left out of the count.
#define IOSTOUCH_TRAY_FORCE_N (BTN_TRAY_LAST - BTN_TRAY_FIRST - 1)
static CGPoint iosTouch_TrayKeysAt(CGPoint menu, CGFloat left, const CGPoint* pForce, CGFloat* pClear, CGFloat* pForceClear, int n, int top, int bRight2)
{
    const CGFloat ty = menu.y + 52;
    const CGFloat len = IOSTOUCH_TRAY_STEP * (top - 1), len2 = IOSTOUCH_TRAY_STEP * (n - top - 1); // (the second row's, if any)
    CGFloat kx = menu.x, bestClear = -1e9, bestForce = 1e9;
    for (CGFloat x = menu.x; ; x -= 4) {
        CGFloat clear = 1e9, forceClear = 1e9;
        const CGFloat x2 = bRight2 ? x - len2 : x - len; // (the second row's left end)
        for (int i = BTN_FIRE; i <= BTN_FORCE; i++) {
            iosTouchButton* c = &iosTouch_aButtons[i];
            CGPoint p = CGPointMake(c->x, c->y);
            if (i == BTN_FORCE) {
                if (!pForce) continue;
                p = *pForce;
            }
            CGFloat d = iosTouch_DistToSegment(p, x - len, ty, x, ty);
            if (top < n) d = MIN(d, iosTouch_DistToSegment(p, x2, ty + 52, x2 + len2, ty + 52));
            d -= 26 + c->radius;
            clear = MIN(clear, d);
            if (i == BTN_FORCE) forceClear = d;
        }
        if (clear > bestClear) {
            bestClear = clear;
            bestForce = forceClear;
            kx = x;
        }
        if (clear >= IOSTOUCH_TRAY_CLEAR) break;
        if (x - 4 - len - 26 < left) break; // the next spot would go off the left
    }
    if (pClear) *pClear = bestClear;
    if (pForceClear) *pForceClear = bestForce;
    return CGPointMake(kx, ty);
}

// Where MENU's tray goes, as it is now (LEVEL in it while sithewok is on),
// and in how many rows (*pTop: the buttons in its top row, all n in one;
// iosTouch_TrayKeysAt). One row, as ever, where it fits on the screen and
// keeps IOSTOUCH_TRAY_CLEAR from the buttons round FIRE. Otherwise (with
// OPACITY and LEVEL in it, one row is too long for some screens to keep off
// FORCE, or to fit at all on the smallest) two rows: split as evenly as
// keeps them that clear; if no split does, whichever way is clearest (one
// row too, where it fits).
static CGPoint iosTouch_TrayPlace(CGPoint menu, CGFloat left, CGPoint force, int bRight2, int* pTop)
{
    const int n = iosTouch_TrayFromRight(BTN_TRAY_FIRST) + 1;
    const int bFits = menu.x - IOSTOUCH_TRAY_STEP * (n - 1) - 26 >= left;
    CGFloat bestClear = -1e9;
    CGPoint best = CGPointMake(menu.x, menu.y + 52);
    *pTop = n;
    if (bFits) {
        best = iosTouch_TrayKeysAt(menu, left, &force, &bestClear, NULL, n, n, 0);
        if (bestClear >= IOSTOUCH_TRAY_CLEAR) return best;
    }
    for (int top = (n + 1) / 2; top < n; top++) {
        CGFloat clear;
        const CGPoint k = iosTouch_TrayKeysAt(menu, left, &force, &clear, NULL, n, top, bRight2);
        if (clear >= IOSTOUCH_TRAY_CLEAR || clear > bestClear) {
            best = k;
            bestClear = clear;
            *pTop = top;
        }
        if (clear >= IOSTOUCH_TRAY_CLEAR) break;
    }
    return best;
}

// The build stamp's text, from the app's Info.plist: SWBuildNumber and
// SWBuildDate (YYYY-MM-DD, UTC), which CI writes, as "build 80 · Nov 9"
// (the owner compares it with the builds page). A build without them
// (local, or a date it can't read): "build dev".
static void iosTouch_VersionText(char* out, size_t size, const char* number, const char* date)
{
    static const char* aMonth[12] = { "Jan", "Feb", "Mar", "Apr", "May", "Jun",
                                      "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" };
    int y, m, d;
    if (number && *number && date && sscanf(date, "%4d-%2d-%2d", &y, &m, &d) == 3
        && m >= 1 && m <= 12 && d >= 1 && d <= 31)
        snprintf(out, size, "build %s \u00B7 %s %d", number, aMonth[m - 1], d);
    else
        snprintf(out, size, "build dev");
}

// Whether the camera cutout may be on the right of the screen. Landscape right
// has the bottom of the phone on the right, so the cutout (at the top) is on
// the left; landscape left puts it on the right. Not known yet: assume it can be.
static int iosTouch_CutoutMayBeRight(UIView* v)
{
    UIWindowScene* scene = v.window.windowScene;
    return !(scene && scene.interfaceOrientation == UIInterfaceOrientationLandscapeRight);
}

// a - b, in degrees, as -180..180
static CGFloat iosTouch_AngleDiff(CGFloat a, CGFloat b)
{
    CGFloat d = fmod(a - b, 360.0);
    if (d > 180.0) d -= 360.0;
    if (d < -180.0) d += 360.0;
    return d;
}

// The slice of the open wheel a direction (degrees) points into, or
// IOSTOUCH_WHEEL_CANCEL in the gap at the bottom. The slice already picked
// (cur) holds on IOSTOUCH_WHEEL_HYST past its edges; a gap between two groups
// goes to the nearer slice.
static int iosTouch_WheelSliceForAngle(CGFloat deg, int cur)
{
    const iosTouchWheelMap* m = iosTouch_pWheelMap;
    if (!m) return IOSTOUCH_WHEEL_CANCEL;
    CGFloat half = m->sliceDeg * 0.5;
    if (cur >= 0 && cur < m->numSlices && fabs(iosTouch_AngleDiff(deg, m->aSlices[cur].deg)) <= half + IOSTOUCH_WHEEL_HYST)
        return cur;
    int best = IOSTOUCH_WHEEL_CANCEL;
    CGFloat bestDiff = 0.0;
    for (int i = 0; i < m->numSlices; i++) {
        CGFloat d = fabs(iosTouch_AngleDiff(deg, m->aSlices[i].deg));
        if (d <= half + m->gapDeg * 0.5 && (best < 0 || d < bestDiff)) {
            best = i;
            bestDiff = d;
        }
    }
    return best;
}

// The slice of the open wheel under p (cur as above), IOSTOUCH_WHEEL_CANCEL in
// the gap at the bottom, or -1 off the ring (the middle, or well outside it)
static int iosTouch_WheelSliceAt(CGPoint p, int cur)
{
    CGFloat dx = p.x - iosTouch_wheelCentre.x, dy = iosTouch_wheelCentre.y - p.y;
    CGFloat r = sqrt(dx * dx + dy * dy);
    if (r < iosTouch_wheelR0 - 4.0 || r > iosTouch_wheelR1 + IOSTOUCH_WHEEL_POP + 14.0) return -1;
    return iosTouch_WheelSliceForAngle(atan2(dy, dx) * 180.0 / M_PI, cur);
}

// Whether p is inside the open wheel's slice at deg (not popped out), at
// least pad points in from its edges
static int iosTouch_InWheelSlice(CGPoint p, CGFloat deg, CGFloat pad)
{
    CGFloat dx = p.x - iosTouch_wheelCentre.x, dy = iosTouch_wheelCentre.y - p.y;
    CGFloat r = sqrt(dx * dx + dy * dy);
    if (r < iosTouch_wheelR0 + pad || r > iosTouch_wheelR1 - pad) return 0;
    // the slices are drawn a degree in from their edges
    CGFloat edge = iosTouch_pWheelMap->sliceDeg * 0.5 - 1.0 - pad / r * 180.0 / M_PI;
    return fabs(iosTouch_AngleDiff(atan2(dy, dx) * 180.0 / M_PI, deg)) <= edge;
}

// Whether the stick's thumb at p (the stick centred on o) is on its run
// marker: pushed up to it past the ring, pointing its way. Once on, it stays
// on a little further back and further round (bRunning).
static int iosTouch_StickOnRunMarker(CGPoint p, CGPoint o, int bRunning)
{
    if (!iosTouch_bRunMarker) return 0;
    CGFloat dx = p.x - o.x, dy = o.y - p.y;
    CGFloat d = sqrt(dx * dx + dy * dy);
    if (d < (bRunning ? IOSTOUCH_RUN_OFF : IOSTOUCH_RUN_ON)) return 0;
    CGFloat off = fabs(iosTouch_AngleDiff(atan2(dy, dx) * 180.0 / M_PI, iosTouch_runDeg));
    return off <= (bRunning ? IOSTOUCH_RUN_CONE_OFF : IOSTOUCH_RUN_CONE);
}

// ---------------------------------------------------------------- gyro aiming

// One sample of device motion, on the samples' queue: the rotation rate w
// (rad/s) and gravity g (toward the ground) in the device's own axes (x
// right, y up, z out of the screen, as if held upright), taken at time t.
// Adds how far it turns and tilts the view.
static void iosTouch_GyroSample(double wx, double wy, double wz, double gx, double gy, double gz, NSTimeInterval t)
{
    os_unfair_lock_lock(&iosTouch_gyroLock);
    double dt = iosTouch_gyroLastT > 0.0 ? t - iosTouch_gyroLastT : 0.0;
    iosTouch_gyroLastT = t;
    double s = iosTouch_gyroSide;
    double gn = sqrt(gx * gx + gy * gy + gz * gz);
    if (s != 0.0 && dt > 0.0 && dt <= IOSTOUCH_GYRO_MAX_DT && gn > 0.1) {
        // The screen's axes as the player sees it: right, up, toward them.
        // How fast the phone turns about each (the right-hand way round: +
        // about up turns left), and how far each points up.
        double rx = s * wy, ry = -s * wx, rz = wz;
        double ux = -s * gy / gn, uy = s * gx / gn, uz = -gz / gn;
        // Not while held upside down for the way round the screen is turned
        // (rolled more than 120 degrees either way, unless within 30 of
        // flat): the phone is on its way round to the other landscape side
        double tilt = sqrt(ux * ux + uy * uy);
        if (tilt < 0.5 || uy > -0.5 * tilt) {
            double yaw = ry, pitch = rx;
            if (uz >= 0.0 && (tilt < 0.5 || uy > 0.5 * tilt)) {
                // Player space, while the screen faces up and is held the way
                // round it is turned (rolled less than 60 degrees either way)
                // or about flat: turning is about up, from the screen's up and
                // toward-the-player axes as far as each points up
                yaw = uy * ry + uz * rz;
                double mag = sqrt(ry * ry + rz * rz);
                yaw = copysign(fmin(fabs(yaw) * IOSTOUCH_GYRO_YAW_RELAX, mag), yaw);
            }
            // (Otherwise local space: facing down, or rolled further over --
            // which also leaves out the roll of a phone on its way round.)
            yaw *= 180.0 / M_PI;
            pitch *= 180.0 / M_PI;

            // Smoothed only where it is slow
            double m = sqrt(yaw * yaw + pitch * pitch);
            double direct = (m - IOSTOUCH_GYRO_SMOOTH * 0.5) / (IOSTOUCH_GYRO_SMOOTH * 0.5);
            direct = direct < 0.0 ? 0.0 : (direct > 1.0 ? 1.0 : direct);
            iosTouch_aGyroSmooth[iosTouch_gyroSmoothNext][0] = yaw * (1.0 - direct);
            iosTouch_aGyroSmooth[iosTouch_gyroSmoothNext][1] = pitch * (1.0 - direct);
            iosTouch_gyroSmoothNext = (iosTouch_gyroSmoothNext + 1) % IOSTOUCH_GYRO_SMOOTH_N;
            double sumYaw = 0.0, sumPitch = 0.0;
            for (int i = 0; i < IOSTOUCH_GYRO_SMOOTH_N; i++) {
                sumYaw += iosTouch_aGyroSmooth[i][0];
                sumPitch += iosTouch_aGyroSmooth[i][1];
            }
            yaw = yaw * direct + sumYaw / IOSTOUCH_GYRO_SMOOTH_N;
            pitch = pitch * direct + sumPitch / IOSTOUCH_GYRO_SMOOTH_N;

            // The soft dead zone
            m = sqrt(yaw * yaw + pitch * pitch);
            if (m < IOSTOUCH_GYRO_SOFT) {
                yaw *= m / IOSTOUCH_GYRO_SOFT;
                pitch *= m / IOSTOUCH_GYRO_SOFT;
            }
            iosTouch_gyroYaw += yaw * dt;
            iosTouch_gyroPitch += pitch * dt;
        }
    }
    os_unfair_lock_unlock(&iosTouch_gyroLock);
}

// Whether an error the motion updates hand back is iOS refusing the motion
// data (no permission: none is asked for today, but iOS could start to)
static int iosTouch_GyroIsRefusal(NSError* err)
{
    if (![err.domain isEqualToString:CMErrorDomain]) return 0;
    return err.code == CMErrorNotAuthorized || err.code == CMErrorNotEntitled
           || err.code == CMErrorMotionActivityNotAuthorized || err.code == CMErrorMotionActivityNotEntitled;
}

// Starts or stops the motion updates
static void iosTouch_GyroRun(int bRun)
{
    bRun = bRun != 0;
    if (bRun == iosTouch_bGyroRunning) return;
    iosTouch_bGyroRunning = bRun;
    if (!bRun) {
        [iosTouch_pMotion stopDeviceMotionUpdates];
        return;
    }
    // From scratch: nothing from before it stopped, the smoothing empty
    os_unfair_lock_lock(&iosTouch_gyroLock);
    iosTouch_gyroLastT = 0.0;
    iosTouch_gyroYaw = iosTouch_gyroPitch = 0.0;
    memset(iosTouch_aGyroSmooth, 0, sizeof(iosTouch_aGyroSmooth));
    os_unfair_lock_unlock(&iosTouch_gyroLock);
    iosTouch_pMotion.deviceMotionUpdateInterval = 1.0 / IOSTOUCH_GYRO_HZ;
    // (the reference frame that needs no compass: the attitude isn't used)
    [iosTouch_pMotion startDeviceMotionUpdatesUsingReferenceFrame:CMAttitudeReferenceFrameXArbitraryZVertical
                                                          toQueue:iosTouch_pMotionQueue
                                                      withHandler:^(CMDeviceMotion* dm, NSError* err) {
        if (err && iosTouch_GyroIsRefusal(err)) {
            os_unfair_lock_lock(&iosTouch_gyroLock);
            iosTouch_bGyroRefusedOnQueue = 1;
            os_unfair_lock_unlock(&iosTouch_gyroLock);
        }
        if (!dm || err) return;
        CMRotationRate w = dm.rotationRate;
        CMAcceleration g = dm.gravity;
        iosTouch_GyroSample(w.x, w.y, w.z, g.x, g.y, g.z, dm.timestamp);
    }];
}

// Once, as the overlay is made: the motion manager and the queue for its
// samples (nothing runs yet), and the settings -- OFF and 1.5x unless set
static void iosTouch_GyroSetup(void)
{
    if (iosTouch_pMotion) return;
    iosTouch_pMotion = [[CMMotionManager alloc] init];
    iosTouch_pMotionQueue = [[NSOperationQueue alloc] init];
    iosTouch_pMotionQueue.maxConcurrentOperationCount = 1; // in order, one at a time
    iosTouch_pMotionQueue.qualityOfService = NSQualityOfServiceUserInteractive;

    NSUserDefaults* d = [NSUserDefaults standardUserDefaults];
    // (a mode that was never set, or isn't one, is off)
    if ([d objectForKey:IOSTOUCH_GYRO_DEFAULTS_KEY]) {
        NSInteger m = [d integerForKey:IOSTOUCH_GYRO_DEFAULTS_KEY];
        iosTouch_gyroMode = (m >= 0 && m < IOSTOUCH_GYRO_NUM_MODES) ? (int)m : IOSTOUCH_GYRO_OFF;
    }
    if ([d objectForKey:IOSTOUCH_GYRO_LAST_DEFAULTS_KEY]) {
        NSInteger m = [d integerForKey:IOSTOUCH_GYRO_LAST_DEFAULTS_KEY];
        iosTouch_gyroLastMode = (m == IOSTOUCH_GYRO_ALWAYS) ? IOSTOUCH_GYRO_ALWAYS : IOSTOUCH_GYRO_TOUCH;
    }
    if (iosTouch_gyroMode != IOSTOUCH_GYRO_OFF) iosTouch_gyroLastMode = iosTouch_gyroMode;
    if ([d objectForKey:IOSTOUCH_GYRO_SENS_DEFAULTS_KEY]) {
        float k = [d floatForKey:IOSTOUCH_GYRO_SENS_DEFAULTS_KEY];
        for (int i = 0; i < IOSTOUCH_COUNT(iosTouch_aGyroSens); i++) {
            if (fabsf(iosTouch_aGyroSens[i] - k) < fabsf(iosTouch_aGyroSens[iosTouch_gyroSens] - k)) iosTouch_gyroSens = i;
        }
    }
}

// Whether this device has the gyro aiming needs (not the Simulator), and iOS
// hasn't refused it
static int iosTouch_GyroAvailable(void)
{
    return iosTouch_pMotion && iosTouch_pMotion.deviceMotionAvailable && !iosTouch_bGyroRefused;
}

// GYRO's tap (MENU's tray): off, or back on in the mode it was last on in;
// the gyro options' MODE: the other of TOUCH and ALWAYS (and on in it, if
// it is on); all kept in the app's settings
static void iosTouch_GyroSave(void)
{
    NSUserDefaults* d = [NSUserDefaults standardUserDefaults];
    [d setInteger:iosTouch_gyroMode forKey:IOSTOUCH_GYRO_DEFAULTS_KEY];
    [d setInteger:iosTouch_gyroLastMode forKey:IOSTOUCH_GYRO_LAST_DEFAULTS_KEY];
}
static void iosTouch_GyroToggle(void)
{
    if (iosTouch_gyroMode != IOSTOUCH_GYRO_OFF) {
        iosTouch_gyroLastMode = iosTouch_gyroMode;
        iosTouch_gyroMode = IOSTOUCH_GYRO_OFF;
    }
    else {
        iosTouch_gyroMode = iosTouch_gyroLastMode;
    }
    iosTouch_GyroSave();
}
static void iosTouch_GyroNextMode(void)
{
    iosTouch_gyroLastMode = (iosTouch_gyroLastMode == IOSTOUCH_GYRO_TOUCH) ? IOSTOUCH_GYRO_ALWAYS : IOSTOUCH_GYRO_TOUCH;
    if (iosTouch_gyroMode != IOSTOUCH_GYRO_OFF) iosTouch_gyroMode = iosTouch_gyroLastMode;
    iosTouch_GyroSave();
}
static void iosTouch_GyroNextSens(void)
{
    iosTouch_gyroSens = (iosTouch_gyroSens + 1) % IOSTOUCH_COUNT(iosTouch_aGyroSens);
    [[NSUserDefaults standardUserDefaults] setFloat:iosTouch_aGyroSens[iosTouch_gyroSens] forKey:IOSTOUCH_GYRO_SENS_DEFAULTS_KEY];
}

// Whether either thumb is down on the game, for TOUCH: the left one on the
// move stick (pushed or resting, on the run marker or not), or a right one
// where it aims -- on the look area, or on one of the buttons under the
// right thumb that pass a drag through to looking (FIRE, ALT, DUCK, ACT,
// JUMP, FORCE). So with the left thumb on the stick, the right one can hop
// from the look area onto FIRE (and is in the air for a moment) without the
// aiming stopping. Not the top row, the wheel, the tray, or a touch being
// ignored.
static int iosTouch_GyroThumbDown(void)
{
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (!s->touch) continue;
        if (s->role == ROLE_STICK || s->role == ROLE_LOOK
            || (s->role == ROLE_BUTTON && iosTouch_aButtons[s->button].bLookWhileHeld)) return 1;
    }
    return 0;
}

// Once per frame, from iosTouch_UpdateGyro, after the frame's touches came in
// (bShown: whether the overlay v is up). The motion updates run only while it
// is shown, the app is active, the gyro is on and the screen is turned either
// landscape way. What the phone turned since the last frame goes to the mouse
// axes, on top of the look drag's movement -- if it could aim both then and
// now, so in TOUCH lifting the last thumb freezes the view where it is (the
// frame it lifted in counts for nothing, as does the frame the first one
// lands in) and nothing springs back, and touching again carries on from
// there, from however the phone is held by then. Never while the force
// wheel (or anything else that holds the game), the typing line or the tray
// is open, just after the screen turned round to the other landscape side,
// nor after a frame that took too long.
static void iosTouch_GyroUpdate(int bShown, UIView* v)
{
    UIWindowScene* scene = v.window.windowScene;
    UIInterfaceOrientation o = scene ? scene.interfaceOrientation : UIInterfaceOrientationUnknown;
    int side = (o == UIInterfaceOrientationLandscapeLeft) ? 1 : ((o == UIInterfaceOrientationLandscapeRight) ? -1 : 0);
    int bActive = [UIApplication sharedApplication].applicationState == UIApplicationStateActive;
    CFTimeInterval now = CACurrentMediaTime();
    if (side != 0 && iosTouch_gyroLastSide != 0 && side != iosTouch_gyroLastSide) iosTouch_gyroTurnedRound = now;
    if (side != 0) iosTouch_gyroLastSide = side;
    iosTouch_GyroRun(bShown && bActive && side != 0 && iosTouch_gyroMode != IOSTOUCH_GYRO_OFF && iosTouch_GyroAvailable());

    os_unfair_lock_lock(&iosTouch_gyroLock);
    iosTouch_gyroSide = side;
    double yaw = iosTouch_gyroYaw, pitch = iosTouch_gyroPitch;
    iosTouch_gyroYaw = iosTouch_gyroPitch = 0.0;
    iosTouch_bGyroRefused |= iosTouch_bGyroRefusedOnQueue; // (stops it next frame)
    os_unfair_lock_unlock(&iosTouch_gyroLock);

    int bOk = iosTouch_bGyroRunning
              && (iosTouch_gyroMode == IOSTOUCH_GYRO_ALWAYS || iosTouch_GyroThumbDown())
              && !iosTouch_bWheelOpen && !iosGame_IsHolding() && !jkHud_bChatOpen && !iosTouch_bTrayOpen
              && now - iosTouch_gyroTurnedRound >= IOSTOUCH_GYRO_TURN_HOLD;
    int bUse = bOk && iosTouch_bGyroWasOk && now - iosTouch_gyroLastFrame <= IOSTOUCH_GYRO_MAX_FRAME;
    iosTouch_bGyroWasOk = bOk;
    iosTouch_gyroLastFrame = now;
    if (!bUse) return;

    // Into mouse counts through the game's own mouse look settings (Setup >
    // Controls > Mouse), so the view turns by that angle whatever their
    // sensitivity, and the same way round whether or not they are reversed.
    // Handed on in whole counts; the rest waits for the next frame.
    float turn = 0.0f, tilt = 0.0f; // degrees a count turns the view right / tilts it down
    iosGame_GetMouseLookDegrees(&turn, &tilt);
    float k = iosTouch_aGyroSens[iosTouch_gyroSens];
    if (fabsf(turn) > 0.001f) iosTouch_gyroCountX -= (float)yaw * k / turn;
    if (fabsf(tilt) > 0.001f) iosTouch_gyroCountY -= (float)pitch * k / tilt;
    int dx = (int)iosTouch_gyroCountX;
    int dy = (int)iosTouch_gyroCountY;
    iosTouch_gyroCountX -= (float)dx;
    iosTouch_gyroCountY -= (float)dy;
    Window_lastXRel += dx;
    Window_lastYRel += dy;
}

// ---------------------------------------------------------------- overlay view

// A wheel's labels fitted to its slices (fitWheelLabels), each twice: [0]
// alone, [1] with the row under it (a learned power's stars, a weapon's ammo
// count). One for each wheel, kept until the screen size changes.
typedef struct {
    const iosTouchWheelMap* map;  // the map and size it was fitted for
    CGFloat R1;
    CGFloat rowScale;             // the rows' size, as a fraction of full size
    CGFloat font[IOSTOUCH_WHEEL_MAX][2];   // the label's size (0: the row doesn't fit)...
    CGFloat labelR[IOSTOUCH_WHEEL_MAX][2]; // ...how far out it sits (with the row: their middle)...
    CGSize labelSize[IOSTOUCH_WHEEL_MAX][2]; // ...and how big it is
} iosTouchWheelFit;

@interface IOSTouchOverlay : UIView <UITableViewDataSource, UITableViewDelegate> {
    UIView* stickBase;
    UIView* stickKnob;
    UIView* runMarker;       // the stick's run marker (Always Run off)...
    CAShapeLayer* runChevrons; // ...its "^^"...
    CAShapeLayer* runLink;   // ...and the line joining it to the stick's ring
    int bRunLit;             // what runMarker shows (-1: not yet set)
    UISelectionFeedbackGenerator* runTick;
    UILabel* aButtonViews[IOSTOUCH_NUM_BUTTONS];
    CAShapeLayer* saveRing; // SAVE's hold progress
    CAShapeLayer* levelRing; // the tray's LEVEL's hold progress (sithewok's level pick)
    CAShapeLayer* loadRing; // LOAD's
    CAShapeLayer* menuRing; // MENU's
    CAShapeLayer* wheelRing;  // FORCE WHEEL's (held still, it opens the wheel to tap)
    CAShapeLayer* weaponRing; // NEXT WPN's
    CAShapeLayer* lastRing;   // LAST WPN's
    CAShapeLayer* saberRing;  // SABER's
    CAShapeLayer* cheatRing;  // CHEAT's hold progress
    CAShapeLayer* fjumpRing;  // inside FORCE: how high Force Jump will go (SMOOTH, STEPS)
    // LIGHT, IR and BACTA as the game's own icons (iosItemIcons): a picture
    // over each (the button then shows neither its round nor its name) and
    // BACTA's count on its glass: the HUD's digits (bactaCountPic, its
    // pictures aCountPic for 1-9 while bCountDigits), else the rounded
    // number (aBactaNum: [0] its dark edge and shadow, [1] the lilac figures
    // over it). itemPics: 1 in use;
    // 2 being made; -1 not to be had (the text buttons, as before); 0 not
    // tried yet. The stills (LIGHT, IR off and on) made once; BACTA drawn
    // again as its tanks or its tap's flash change (in 20ths). The last tank
    // used: BACTA shown empty a moment, then faded out (bactaGoneAt: when)
    CALayer* aItemPic[3];
    UILabel* aBactaNum[2];
    CALayer* bactaCountPic;
    CGImageRef aCountPic[10];
    int bCountDigits;
    // LIGHT and IR standing in for the game's own tiles for them (-standsIn:),
    // as last laid into the pad mask: 1 LIGHT, 2 IR
    int standInMask;
    CGImageRef aItemStill[IOSITEMICON_NUM_STILL];
    int itemPics, bactaPicTanks, bactaPicGlow, bactaPicCount;
    CGFloat bactaGlow;
    CFTimeInterval bactaGoneAt;
    // BACTA tapped: the taps waiting for the use key (one press each, in
    // turn); the presses made (bactaAsked) with the tanks then
    // (bactaUseFrom) and how long the game has to take them -- a tick for
    // each tank it does use (at full health it uses none); the tap's flash
    int bactaTaps, bactaAsked;
    CFTimeInterval aBactaTapAt[IOSTOUCH_BACTA_MAX_TAPS]; // (when each waiting tap was made, oldest first)
    int bactaUseFrom;
    CFTimeInterval bactaUseUntil, bactaFlashAt;
    CAShapeLayer* cheatEmblem; // CHEAT's Sith emblem (red, with its edge, while the cheat is on)
    // The saber's picture on SABER: each saber in its hilt's shape, each
    // blade in its colour, two in an X (refreshSaberIcons: drawn again when
    // what it shows changes)
    CALayer* saberIcon;
    iosSaberWheelIcon saberIconShown;
    int bSaberIconSet, saberIconLook;
    CGFloat saberIconR;     // (the radius it was drawn at)
    unsigned saberIconRGB;  // (its blades' colours as drawn: the game's own one is only known once the saber is)
    int saberIconDraws;     // (how many times it was drawn: the rig's)
    UILabel* aSaberChips[IOSTOUCH_NUM_CHIPS]; // the saber wheel's parts beside the ring
    UILabel* aSwitchName[IOSTOUCH_NUM_CHIPS]; // a switch's name, track and knob (FILM, AUTO, THROW, SAME COLOUR, SAME HILT)
    UIView* aSwitchTrack[IOSTOUCH_NUM_CHIPS];
    UIView* aSwitchKnob[IOSTOUCH_NUM_CHIPS];
    CAShapeLayer* randomRing; // RANDOM's hold, filling (gold) round it
    // Inside each hand's card ([0] the RIGHT card, [1] the LEFT)
    UILabel* aCardName[2];        // the hand's name
    UIView* cardClose;            // the LEFT card's x
    UIView* aCardDot[2][2];       // each blade's dot
    UIView* aCardLink[2];         // two dots joined (linked: blade 2 follows blade 1)
    UIView* aCardRing[2];         // the gold ring round the dot of the one blade the ring paints
    UILabel* aCardColour[2][2];   // the colour's name (one; or each blade's)
    UIView* aCardHilt[2];         // its HILT button...
    UILabel* aCardHiltWord[2];    // ..."HILT", the hilt's name and a >
    UILabel* aCardHiltName[2];
    CAShapeLayer* aCardHiltArrow[2];
    CAShapeLayer* plusEdge;       // "+ 2ND SABER"'s dashed edge
    UIView* trayBack;       // behind MENU's tray...
    UIView* trayBack2;      // ...and behind its second row, where it takes two
    UILabel* versionLabel;  // ...and under it, which build this is (iosTouch_VersionText)
    UIView* cameraFlash;    // the CAMERA button's white flash, over everything
    UIImpactFeedbackGenerator* cameraTap;
    UIView* camOptBack;     // behind the photo kinds
    UIView* camRowBack;     // behind the camera options
    UIView* gyroOptBack;    // behind the gyro options
    CAShapeLayer* camOptRing; // the tray's camera switch, held to open the camera options
    CAShapeLayer* gyroOptRing; // the tray's GYRO, held to open the gyro options
    CAShapeLayer* lookRing;    // the tray's LOOK, held to go back to 1x
    CAShapeLayer* opacityRing; // the tray's BUTTONS, held to put everything back
    CAShapeLayer* hudRing;     // the tray's HUD, held to put the HUD back to its defaults
    CAShapeLayer* fpsRing;     // the tray's FPS, held to switch 60 <-> 120
    CADisplayLink* frameRateLink; // asks the screen for iosTouch_maxFps (it draws nothing)
    int ctRefreshTicks;        // (for the log: the screen's real rate once after each change)
    CFTimeInterval tRefreshStart;
    UIView* opacityBack;       // BUTTONS' panel under the tray: its backing...
    UISlider* opacitySlider;   // ...OPACITY's slider, its value...
    UILabel* opacityValue;
    UIView* hudBack;           // HUD's panel under the tray: its backing, its rows' names...
    UIButton* aHudRowName[3];  // (LOOK, FONT, HUD: a tap puts that row back)
    UIButton* aHudLookChip[IOSHUDLOOK_COUNT]; // ...LOOK's chips, in the panel's order SPLIT, STRIP, CLASSIC, NONE...
    UIButton* aHudFontChip[2]; // ...FONT's, DIGITAL and MODERN...
    UISlider* hudOpacitySlider; // ...and HUD's slider (the HUD's strength), its value
    UILabel* hudOpacityValue;
    UIButton* hudMoveButton;   // ...and MOVE & SIZE, the editor with the HUD's pieces only
    UIButton* moveSizeButton;  // ...MOVE & SIZE (the editor)...
    NSMutableArray<UIButton*>* iconThumbs; // ...and ICON's pictures (only with icons to pick)
    CAShapeLayer* runTrayChevrons; // the tray's RUN: the run marker's "^^"
    // The level list (the tray's LEVEL, in cheat mode): made the first time
    // it opens -- the game dimmed behind a card, its title, X and the rows
    UIView* levelBack;
    UIView* levelCard;
    UILabel* levelTitle;
    UITableView* levelTable;
    int numListRows;
    UILabel* burstLabel;    // beside CAMERA: how many shots a burst has taken
    UILabel* freezeClose;   // Action Freeze's X (back to the game)
    CAShapeLayer* cameraRing; // CAMERA's, held for the selfie
    CGFloat aSelfieAlpha[IOSTOUCH_MAX_SUBVIEWS]; // the overlay's views as they were, hidden during a selfie
    UILabel* fpsLabel;      // the FPS readout...
    UILabel* sceneHint;     // "Tap to skip", as one of the level's scenes starts...
    UILabel* sceneSkipping; // ...and "Skipping..." while it is skipped
    int bFpsBase;           // ...counting frames since fpsBaseFrames, at fpsBaseTime
    unsigned int fpsBaseFrames;
    CFTimeInterval fpsBaseTime;
    const char* forceLabelName;
    int bForceLabelSet;
    int bLastWpnOk; // LAST WPN: a weapon to go back to (else dimmed, and a tap does nothing; a slide or a hold still opens the weapon wheel)
    int aItemAmount[IOSTOUCH_NUM_BUTTONS]; // KIND_ITEM: what the label shows (-1: not yet set)
    int aItemActive[IOSTOUCH_NUM_BUTTONS];
    UIView* wheelView;                     // dims the game; holds the wheel
    CAShapeLayer* wheelDisc;               // behind the ring
    CAShapeLayer* aSliceLayers[IOSTOUCH_WHEEL_MAX];
    UILabel* aSliceLabels[IOSTOUCH_WHEEL_MAX];
    int aSlicePopped[IOSTOUCH_WHEEL_MAX];  // the shape it has now (-1: none yet)
    iosTouchWheelFit aWheelFit[IOSTOUCH_WHEEL_NUM_KINDS];
    CAShapeLayer* aSliceStars[IOSTOUCH_WHEEL_MAX][2]; // a learned power's level: its filled stars, its empty ones
    UILabel* aSliceRows[IOSTOUCH_WHEEL_MAX];          // a weapon's ammo count
    CGSize ammoRowSize;                    // "000" in the ammo count's font, at full size
    UILabel* aGroupLabels[IOSTOUCH_WHEEL_MAX_GROUPS];
    CAShapeLayer* wheelNeedle;             // in the middle: which way the sliding thumb points
    UILabel* wheelTitle;                   // in the middle: the power pointed at, or the selected one
    const char* wheelTitleName;            // the name it shows (laid out for it: setWheelTitle)
    int bWheelTitleSet;                    // (0: lay it out again)
    UILabel* wheelHint;                    // under it: what lifting does, or what to do
    UILabel* wheelCancelLabel;             // in the gap at the bottom
    // The weapon wheel's pictures (iosWeaponPics: drawn from the player's own
    // models) and its glass look: each slice's picture, the one in the middle,
    // the middle's ammo count, the frosted disc, its rim and the middle's disc
    CALayer* aSlicePic[IOSTOUCH_WHEEL_MAX];
    CGImageRef aWeaponPic[IOSTOUCH_WHEEL_MAX]; // (by the weapon map's slice)
    iosWeaponPicFit aPicFit[IOSTOUCH_WHEEL_MAX];
    int aPicFitOk[IOSTOUCH_WHEEL_MAX];
    CGFloat picFitR1;                      // the ring the fits are for (0: none yet)
    int weaponPics;                        // 0 not yet, 2 being made, 1 made, -1 not to be had
    int bPicWheel;                         // the open wheel shows them
    CALayer* wheelCentrePic;
    UILabel* wheelAmmo;
    UIVisualEffectView* wheelFrost;
    CAShapeLayer* wheelRim;
    CAShapeLayer* wheelInnerDisc;
    int wheelLastHot;                      // the slice pointed at last (for the haptic tick)
    int bWheelLayingOut;                   // laying out: no animating into place
    UISelectionFeedbackGenerator* wheelTick;
    CAShapeLayer* forceRing;               // around FORCE: how full the force meter is
    float forceRingFrac;                   // what it shows (-1: not yet set)
    int bForceRingFull;
    CFTimeInterval lastTickTime;           // when -tick last ran (0: not yet)
    // MOVE BUTTONS: each button's place before its moves, its ring while
    // editing, where a dragged one started; the bar (a hint, the size, SIZE,
    // ALL, RESET with its ring, DONE) and a line under it; each button as
    // drawn (its scale) and its text as fitted for it
    CGPoint aNormalCentres[BTN_MOVE_COUNT];
    CAShapeLayer* aMoveRings[BTN_MOVE_COUNT];
    CGPoint aMoveFrom[BTN_MOVE_COUNT];
    // ...the gauges' outlines (an outline each, its name) and where a
    // dragged one's move started
    UIView* aGaugeBox[IOSHUDGAUGE_COUNT];
    CAShapeLayer* aGaugeRing[IOSHUDGAUGE_COUNT];
    float aGaugeFrom[IOSHUDGAUGE_COUNT];
    UIView* moveBar;
    UILabel* moveSizeLabel;
    UISlider* moveSizeSlider;
    UIButton* moveAllButton;
    UIButton* moveResetButton;
    UIButton* moveDoneButton;
    CAShapeLayer* moveResetRing;
    BOOL bMoveResetFired;
    UILabel* moveToast;
    CGFloat aDrawnSize[BTN_MOVE_COUNT];
    CGFloat aFitSize[BTN_MOVE_COUNT];
    NSUInteger aFitHash[BTN_MOVE_COUNT];
    UIImpactFeedbackGenerator* moveThump;
    // The cheat menu (made the first time it opens): its card, a row for
    // each switch (a button: its name, what it does, ON or OFF)
    UIView* cheatMenu;
    UIButton* aCheatRow[IOSGAME_NUM_SWITCHES];
    UILabel* aCheatRowName[IOSGAME_NUM_SWITCHES];
    UILabel* aCheatRowState[IOSGAME_NUM_SWITCHES];
    int aCheatRowShown[IOSGAME_NUM_SWITCHES]; // (what each shows: -1 not yet)
}
- (void)resetAll;
- (void)tick;
- (void)endLevelPick:(iosTouchSlot*)s;
- (void)cameraFeedback:(int)mode;
- (void)endSelfie;
- (void)refreshGyroLabels;
- (void)setOptRow:(int)row;
- (void)setKindsOpen:(int)bOpen;
- (void)useOptButton:(int)button;
- (void)releaseOptTouches;
- (void)hideForPhotosKeeping:(UIView*)keep;
- (void)showAfterPhotos;
- (void)startFreeze;
- (void)endFreeze;
- (void)moveFreeze:(iosTouchSlot*)s to:(CGPoint)p;
- (void)takeFreezePhoto;
- (void)tickFreeze:(CFTimeInterval)dt;
- (void)startCinema;
- (void)endCinema;
- (void)refreshButtonLooks;
- (int)standsIn:(int)i;
- (void)keepStandIns;
- (int)itemPicsUp;
- (void)tellStandInPlaces:(int)bShown;
- (void)applyPadMask;
- (void)padHudChanged;
- (void)openWheel:(int)kind button:(int)button tapMode:(int)bTapMode;
- (void)closeWheelSelecting:(int)slice;
- (void)refreshWheelLooks;
- (void)layoutSaberChips;
- (void)saberParts:(CGRect*)aFrame shown:(int*)aShown;
- (BOOL)throwChipSpot:(CGPoint*)pOrigin;
- (int)formerChips:(CGRect*)aOut;
- (int)useSaberChip:(int)chip;
- (void)endBurst;
- (void)setShowFps:(int)bShow;
- (void)setMaxFps:(int)fps;
- (void)applyMaxFps;
- (void)frameRateTick:(CADisplayLink*)link;
- (void)setTrayOpen:(int)bOpen;
- (void)placeVersionLabel;
- (void)openLevels;
- (void)closeLevels;
- (CAShapeLayer*)trayHoldRing:(int)button;
- (BOOL)levelsOpen;
- (void)setAutoplay:(int)bOn;
- (void)tickAutoplay:(CFTimeInterval)now;
- (void)tickScene:(CFTimeInterval)now;
- (void)autoplayLifted:(iosTouchSlot*)s at:(CGPoint)p cancelled:(int)bCancelled time:(NSTimeInterval)t;
- (void)startMovingHud:(int)bHud;
- (void)hudMoveTapped;
- (void)resetMovesOfHud:(int)bHud;
- (void)resetMoves;
- (void)moveSizeTapped;
- (void)buttonsBackToNormal;
- (void)iconChoiceTapped:(UIButton*)b;
- (void)iconNameTapped;
- (void)refreshIconThumbs;
- (void)stopMoving;
- (void)applyMoves;
- (void)setHudOpacity:(float)k keep:(int)bKeep;
- (void)makeHudPanel;
- (void)layoutHudPanel;
- (void)setHudLook:(int)look;
- (void)setHudFont:(int)font;
- (void)hudChanged;
- (void)hudBackToDefaults;
- (void)placePills;
- (void)pillsMoved;
- (void)placeGaugeBoxes;
- (int)gaugeAt:(CGPoint)p;
- (int)heldGauge;
- (void)pickGauge:(int)k;
- (void)setGauge:(int)k dy:(float)dy size:(float)size;
- (void)dragGauge:(iosTouchSlot*)s;
- (void)makeMoveBar;
- (void)fitLabel:(int)i;
- (void)drawAtSize:(int)i;
- (int)movableAt:(CGPoint)p;
- (int)heldForMove;
- (void)moveTouchesBegan:(NSSet<UITouch*>*)touches;
- (void)dragMove:(iosTouchSlot*)s;
- (void)dropMove:(iosTouchSlot*)s;
- (void)moveResetCancel;
- (void)showMoveSize;
- (void)refreshMoveRings;
- (CGRect)itemPic:(int)item onButton:(int)b;
- (void)openCheatMenu;
- (void)closeCheatMenu;
- (void)placeCheatMenu;
- (void)refreshCheatMenu;
@end
static IOSTouchOverlay* iosTouch_pOverlay; // (defined below, with the C entry points)

// CHEAT's picture: the Sith emblem, as drawn from the owner's picture of it:
// the outer hexagon (broken at each side's middle), six spokes from a round
// middle, each ending in a chevron. Points for the top's piece of each,
// turned six ways; the unit is the hexagon's corner radius, y up.
static const CGPoint iosTouch_aSithRing[6] = {
    { 0.4019, 0.7680 }, { 0.0000, 1.0000 }, { -0.4019, 0.7680 }, { -0.3610, 0.6972 }, { 0.0000, 0.9057 }, { 0.3610, 0.6972 }
};
static const CGPoint iosTouch_aSithSpoke[13] = {
    { 0.0438, 0.1961 }, { 0.0980, 0.6679 }, { 0.2026, 0.6075 }, { 0.2026, 0.5761 }, { 0.2288, 0.5761 }, { 0.2288, 0.6491 },
    { 0.0000, 0.7811 },
    { -0.2288, 0.6491 }, { -0.2288, 0.5761 }, { -0.2026, 0.5761 }, { -0.2026, 0.6075 }, { -0.0980, 0.6679 }, { -0.0438, 0.1961 }
};
#define IOSTOUCH_SITH_DISC 0.2843f
// (its size on CHEAT: the hexagon's corners at this much of the button's
// radius; the emblem alone, with no round or edge, so bigger than inside
// one, just inside the hold's ring)
#define IOSTOUCH_SITH_SIZE ((float)(IOSTOUCH_PIC_SHARE * 0.5)) // (0.82: its height IOSTOUCH_PIC_SHARE of the radius, as the items')

static UIBezierPath* IOSTouch_SithEmblemPath(CGPoint c, CGFloat r)
{
    UIBezierPath* path = [UIBezierPath bezierPath];
    for (int k = 0; k < 6; k++) {
        const CGFloat a = k * M_PI / 3.0, ca = cos(a), sa = sin(a);
        for (int piece = 0; piece < 2; piece++) {
            const CGPoint* aPt = piece ? iosTouch_aSithSpoke : iosTouch_aSithRing;
            const int n = piece ? 13 : 6;
            for (int i = 0; i < n; i++) {
                // (turned, then y flipped for the screen)
                CGPoint q = CGPointMake(c.x + r * (aPt[i].x * ca - aPt[i].y * sa), c.y - r * (aPt[i].x * sa + aPt[i].y * ca));
                if (i == 0) [path moveToPoint:q]; else [path addLineToPoint:q];
            }
            [path closePath];
        }
    }
    // the round middle, wound the same way as the spokes it overlaps (so,
    // filled by the non-zero rule, the overlaps stay filled)
    for (int i = 0; i < 48; i++) {
        const CGFloat a = -i * 2.0 * M_PI / 48.0;
        CGPoint q = CGPointMake(c.x + r * IOSTOUCH_SITH_DISC * cos(a), c.y + r * IOSTOUCH_SITH_DISC * sin(a));
        if (i == 0) [path moveToPoint:q]; else [path addLineToPoint:q];
    }
    [path closePath];
    return path;
}

static void iosTouch_PhotosAsked(void);

@implementation IOSTouchOverlay

static UIView* IOSTouch_MakeCircle(CGFloat radius, CGFloat alpha)
{
    UIView* v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, radius * 2, radius * 2)];
    v.backgroundColor = [UIColor colorWithWhite:1.0 alpha:alpha];
    v.layer.cornerRadius = radius;
    v.layer.borderWidth = 1.5;
    v.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
    v.userInteractionEnabled = NO;
    return v;
}

static CGFloat IOSTouch_FontSize(const char* label, CGFloat radius)
{
    if (strchr(label, '\n')) return radius >= 28 ? 10 : 9; // two-line labels
    return radius >= 40 ? 16 : (radius >= 25 ? 13 : 10);
}

// A hold ring's look: blue, 3 pt, empty until it fills (strokeEnd)
static void IOSTouch_StyleHoldRing(CAShapeLayer* ring)
{
    ring.fillColor = [UIColor clearColor].CGColor;
    ring.strokeColor = [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:0.95].CGColor;
    ring.lineWidth = 3.0;
    ring.strokeEnd = 0.0;
}

// A ring round a button of radius r that fills (strokeEnd) while it is held
static CAShapeLayer* IOSTouch_MakeHoldRing(CGFloat r)
{
    CAShapeLayer* ring = [CAShapeLayer layer];
    ring.frame = CGRectMake(0, 0, r * 2, r * 2);
    ring.path = [UIBezierPath bezierPathWithArcCenter:CGPointMake(r, r) radius:r - 2.5
                                           startAngle:-M_PI_2 endAngle:3 * M_PI_2 clockwise:YES].CGPath;
    IOSTouch_StyleHoldRing(ring);
    return ring;
}

// The same ring round a rounded rectangle (iosTouch.h): 2.5 pt inside its
// edge, as the round ones are, filling clockwise from the middle of its top
void iosTouch_ShapeTileHoldRing(CAShapeLayer* ring, CGSize size, CGFloat corner)
{
    if (!ring) return;
    const CGFloat in = 2.5, x0 = in, y0 = in, x1 = size.width - in, y1 = size.height - in;
    const CGFloat cr = MAX(MIN(corner - in, MIN(x1 - x0, y1 - y0) * 0.5), 0.0);
    UIBezierPath* p = [UIBezierPath bezierPath];
    [p moveToPoint:CGPointMake(size.width * 0.5, y0)];
    [p addLineToPoint:CGPointMake(x1 - cr, y0)];
    [p addArcWithCenter:CGPointMake(x1 - cr, y0 + cr) radius:cr startAngle:-M_PI_2 endAngle:0.0 clockwise:YES];
    [p addLineToPoint:CGPointMake(x1, y1 - cr)];
    [p addArcWithCenter:CGPointMake(x1 - cr, y1 - cr) radius:cr startAngle:0.0 endAngle:M_PI_2 clockwise:YES];
    [p addLineToPoint:CGPointMake(x0 + cr, y1)];
    [p addArcWithCenter:CGPointMake(x0 + cr, y1 - cr) radius:cr startAngle:M_PI_2 endAngle:M_PI clockwise:YES];
    [p addLineToPoint:CGPointMake(x0, y0 + cr)];
    [p addArcWithCenter:CGPointMake(x0 + cr, y0 + cr) radius:cr startAngle:M_PI endAngle:3.0 * M_PI_2 clockwise:YES];
    [p closePath];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    ring.bounds = CGRectMake(0, 0, size.width, size.height);
    ring.path = p.CGPath;
    IOSTouch_StyleHoldRing(ring);
    [CATransaction commit];
}

// A picture from n x n premultiplied RGBA pixels (copied), or NULL
static void IOSTouch_FreePixels(void* info, const void* data, size_t size)
{
    free((void*)data);
}

static CGImageRef IOSTouch_ImageFromRGBA(const unsigned char* px, int n)
{
    if (!px || n <= 0) return NULL;
    const size_t len = (size_t)n * (size_t)n * 4;
    void* copy = malloc(len);
    if (!copy) return NULL;
    memcpy(copy, px, len);
    CGDataProviderRef dp = CGDataProviderCreateWithData(NULL, copy, len, IOSTouch_FreePixels);
    if (!dp) {
        free(copy);
        return NULL;
    }
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGImageRef img = cs ? CGImageCreate(n, n, 8, 32, (size_t)n * 4, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast | kCGBitmapByteOrderDefault,
                                        dp, NULL, false, kCGRenderingIntentDefault)
                        : NULL;
    if (cs) CGColorSpaceRelease(cs);
    CGDataProviderRelease(dp);
    return img;
}

// The SABER button's picture (hiltmock's icon.py): each saber on the
// button's diagonal through its middle, the right hand's pointing up to the
// right, the left hand's (with two) up to the left and under it, each drawn
// in its hilt's shape -- NORMAL a hilt and a blade; CROSS with a short guard
// out each side by the emitter, in the blade's colour; STAFF a hilt in the
// middle and a blade out of each end; FOLD folded, two hilts and two blades
// side by side (open: as STAFF, two hilts hinged in the middle, a dot for
// the hinge) -- each blade in its own colour with a white middle and a glow.
// Its parts, along each saber's axis (t from the middle, off to its side, in
// points), for a button r points round
enum { IOSTOUCH_ICON_BLADE = 0, IOSTOUCH_ICON_GUARD, IOSTOUCH_ICON_HILT, IOSTOUCH_ICON_HINGE };
typedef struct {
    int kind, hand, colour; // (colour: the blade's, a guard's; iosSaber's id)
    CGFloat t0, t1, off0, off1, w; // (a guard goes across, off0 to off1 at t0)
} iosTouchIconPart;
#define IOSTOUCH_ICON_MAX_PARTS 24
static int IOSTouch_SaberIconParts(CGFloat r, const iosSaberWheelIcon* ic, iosTouchIconPart* a)
{
    int n = 0;
    const CGFloat hw = MAX(0.2 * r, 3.5), bw = MAX(0.17 * r, 3.0);
    const CGFloat ta = -0.594 * r, tb = -0.2546 * r, tip = 0.6505 * r, h = 0.2 * r, o = 0.105 * r;
#define IOSTOUCH_ICON_PART(k, hd, c, a0, a1, f0, f1, wd) do { if (n < IOSTOUCH_ICON_MAX_PARTS) { \
        iosTouchIconPart* q = &a[n++]; q->kind = (k); q->hand = (hd); q->colour = (c); \
        q->t0 = (a0); q->t1 = (a1); q->off0 = (f0); q->off1 = (f1); q->w = (wd); } } while (0)
    for (int k = ic->numSabers > 1 ? 1 : 0; k >= 0; k--) { // (the left hand's first: under the right's)
        const int hilt = ic->aHand[k].hilt, c1 = ic->aHand[k].aColour[0], c2 = ic->aHand[k].aColour[1];
        if (hilt == IOSSABER_HILT_STAFF || (hilt == IOSSABER_HILT_FOLD && ic->aHand[k].bOpen)) {
            IOSTOUCH_ICON_PART(IOSTOUCH_ICON_BLADE, k, c1, h, tip, 0.0, 0.0, bw);
            IOSTOUCH_ICON_PART(IOSTOUCH_ICON_BLADE, k, c2, -h, -tip, 0.0, 0.0, bw);
            if (hilt == IOSSABER_HILT_STAFF) IOSTOUCH_ICON_PART(IOSTOUCH_ICON_HILT, k, -1, -h, h, 0.0, 0.0, hw);
            else {
                IOSTOUCH_ICON_PART(IOSTOUCH_ICON_HILT, k, -1, -h, -0.9, 0.0, 0.0, hw);
                IOSTOUCH_ICON_PART(IOSTOUCH_ICON_HILT, k, -1, 0.9, h, 0.0, 0.0, hw);
                IOSTOUCH_ICON_PART(IOSTOUCH_ICON_HINGE, k, -1, 0.0, 0.0, 0.0, 0.0, 3.4);
            }
        }
        else if (hilt == IOSSABER_HILT_FOLD) {
            IOSTOUCH_ICON_PART(IOSTOUCH_ICON_BLADE, k, c1, tb, tip, -o, -o, bw * 0.78);
            IOSTOUCH_ICON_PART(IOSTOUCH_ICON_BLADE, k, c2, tb, tip, o, o, bw * 0.78);
            IOSTOUCH_ICON_PART(IOSTOUCH_ICON_HILT, k, -1, ta, tb, -o, -o, hw * 0.7);
            IOSTOUCH_ICON_PART(IOSTOUCH_ICON_HILT, k, -1, ta, tb, o, o, hw * 0.7);
        }
        else {
            IOSTOUCH_ICON_PART(IOSTOUCH_ICON_BLADE, k, c1, tb, tip, 0.0, 0.0, bw);
            if (hilt == IOSSABER_HILT_CROSS) {
                // (the guard: a short blade out each side, by the emitter)
                IOSTOUCH_ICON_PART(IOSTOUCH_ICON_GUARD, k, c1, tb - 1.6, tb - 1.6, 2.0, 5.6, 2.4);
                IOSTOUCH_ICON_PART(IOSTOUCH_ICON_GUARD, k, c1, tb - 1.6, tb - 1.6, -2.0, -5.6, 2.4);
            }
            IOSTOUCH_ICON_PART(IOSTOUCH_ICON_HILT, k, -1, ta, tb, 0.0, 0.0, hw);
        }
    }
#undef IOSTOUCH_ICON_PART
    return n;
}

// A part's line on the button (its axis: up to the right for the right
// hand, up to the left for the left; across it for a guard)
static UIBezierPath* IOSTouch_SaberIconLine(CGFloat r, const iosTouchIconPart* q)
{
    const CGFloat ux = q->hand ? -M_SQRT1_2 : M_SQRT1_2, uy = -M_SQRT1_2, nx = -uy, ny = ux;
    const CGFloat f1 = q->kind == IOSTOUCH_ICON_GUARD ? q->off1 : q->off0;
    UIBezierPath* p = [UIBezierPath bezierPath];
    [p moveToPoint:CGPointMake(r + ux * q->t0 + nx * q->off0, r + uy * q->t0 + ny * q->off0)];
    [p addLineToPoint:CGPointMake(r + ux * q->t1 + nx * f1, r + uy * q->t1 + ny * f1)];
    return p;
}

// The picture drawn as layers in a new layer, r points round
static CALayer* IOSTouch_MakeSaberIcon(CGFloat r, const iosSaberWheelIcon* ic)
{
    CALayer* L = [CALayer layer];
    L.frame = CGRectMake(0, 0, r * 2, r * 2);
    iosTouchIconPart a[IOSTOUCH_ICON_MAX_PARTS];
    const int n = IOSTouch_SaberIconParts(r, ic, a);
    const CGFloat cw = MAX(r * 0.06, 1.2);
    for (int hand = 1; hand >= 0; hand--) {
        // each saber in turn (the left's first): its blades and guard with
        // their glow, their white middles, then its hilts and hinge over them
        for (int pass = 0; pass < 3; pass++) {
            for (int i = 0; i < n; i++) {
                const iosTouchIconPart* q = &a[i];
                if (q->hand != hand) continue;
                const int bLit = q->kind == IOSTOUCH_ICON_BLADE || q->kind == IOSTOUCH_ICON_GUARD;
                if ((pass < 2) != bLit) continue;
                CAShapeLayer* s = [CAShapeLayer layer];
                s.frame = L.bounds;
                s.fillColor = [UIColor clearColor].CGColor;
                if (q->kind == IOSTOUCH_ICON_HINGE) {
                    s.path = [UIBezierPath bezierPathWithArcCenter:CGPointMake(r, r) radius:q->w * 0.5 startAngle:0.0 endAngle:2.0 * M_PI clockwise:YES].CGPath;
                    s.fillColor = [UIColor colorWithRed:120.0 / 255.0 green:120.0 / 255.0 blue:124.0 / 255.0 alpha:1.0].CGColor;
                    s.strokeColor = [UIColor colorWithWhite:0.9 alpha:1.0].CGColor;
                    s.lineWidth = 0.6;
                }
                else if (bLit) {
                    unsigned char cr, cg, cb;
                    iosSaber_IconRGB(q->colour, &cr, &cg, &cb);
                    UIColor* col = [UIColor colorWithRed:cr / 255.0 green:cg / 255.0 blue:cb / 255.0 alpha:1.0];
                    s.path = IOSTouch_SaberIconLine(r, q).CGPath;
                    s.lineCap = kCALineCapRound;
                    if (pass == 0) {
                        s.strokeColor = col.CGColor;
                        s.lineWidth = q->w;
                        s.shadowColor = col.CGColor;
                        s.shadowOffset = CGSizeZero;
                        s.shadowRadius = 3.0;
                        s.shadowOpacity = 0.9;
                    }
                    else {
                        s.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.9].CGColor;
                        s.lineWidth = q->kind == IOSTOUCH_ICON_GUARD ? q->w * 0.38 : MIN(cw, q->w * 0.4);
                    }
                }
                else {
                    s.path = IOSTouch_SaberIconLine(r, q).CGPath; // (a hilt: square ends)
                    s.strokeColor = [UIColor colorWithWhite:0.78 alpha:1.0].CGColor;
                    s.lineWidth = q->w;
                }
                [L addSublayer:s];
            }
        }
    }
    return L;
}

// The wheel's labels are in the condensed system font, so the long names fit
static UIFont* IOSTouch_WheelFont(CGFloat size)
{
    if (@available(iOS 16.0, *)) {
        return [UIFont systemFontOfSize:size weight:UIFontWeightBold width:UIFontWidthCondensed];
    }
    return [UIFont boldSystemFontOfSize:size];
}

// A round button's label as big as it fits the round, not the square: the
// largest size, from size down a quarter point at a time to
// IOSTOUCH_LABEL_MIN, at which its widest line's ends are inside the circle
// of radius R round its middle. (The label's own shrinking fits the square,
// so a long line ran into the edge either side: FORCE's "SABER THROW".) One
// that doesn't fit at the smallest goes in the condensed font (the wheel's),
// as big as that fits; a label already condensed starts there.
static void IOSTouch_FitRound(UILabel* l, CGFloat size, CGFloat R, int bCondensed)
{
    // (the system font's lines are 1.19 of its size apart, its descent 0.24:
    // the top line's cap tops and the bottom line's foot that far from the middle)
    const CGFloat lines = (CGFloat)[[l.text componentsSeparatedByString:@"\n"] count];
    for (int pass = bCondensed ? 1 : 0; pass < 2; pass++) {
        for (CGFloat s = size; s >= IOSTOUCH_LABEL_MIN; s -= 0.25) {
            l.font = pass ? IOSTouch_WheelFont(s) : [UIFont boldSystemFontOfSize:s];
            const CGFloat w = [l sizeThatFits:CGSizeMake(1000.0, 1000.0)].width, far = s * (lines * 0.595 - 0.24);
            if (w * w * 0.25 + far * far <= R * R) return;
        }
    }
    // (none fits: the smallest, condensed)
}

// A label as big as fits room across (its widest line): at size; else in the
// condensed font, as big as that fits, down to IOSTOUCH_LABEL_MIN (a
// switch's long name, as the shared overlay condenses one)
static void IOSTouch_FitWidth(UILabel* l, CGFloat size, CGFloat room)
{
    l.font = [UIFont boldSystemFontOfSize:size];
    if ([l sizeThatFits:CGSizeMake(1000.0, 1000.0)].width <= room) return;
    for (CGFloat s = size; s >= IOSTOUCH_LABEL_MIN; s -= 0.25) {
        l.font = IOSTouch_WheelFont(s);
        if ([l sizeThatFits:CGSizeMake(1000.0, 1000.0)].width <= room) return;
    }
}

// A wheel group's colour, mixed k of the way to it from the wheel's dark grey
static UIColor* IOSTouch_WheelColour(const iosTouchWheelGroup* g, CGFloat k)
{
    return [UIColor colorWithRed:(g->r * k + 32.0 * (1.0 - k)) / 255.0
                           green:(g->g * k + 32.0 * (1.0 - k)) / 255.0
                            blue:(g->b * k + 32.0 * (1.0 - k)) / 255.0
                           alpha:1.0];
}

// A slice's shape: from deg0 round to deg1 (counter-clockwise), radius r0 to r1
static UIBezierPath* IOSTouch_WedgePath(CGPoint c, CGFloat deg0, CGFloat deg1, CGFloat r0, CGFloat r1)
{
    // UIKit's angles go clockwise (y points down)
    CGFloat a0 = -deg1 * M_PI / 180.0, a1 = -deg0 * M_PI / 180.0;
    UIBezierPath* p = [UIBezierPath bezierPathWithArcCenter:c radius:r1 startAngle:a0 endAngle:a1 clockwise:YES];
    [p addArcWithCenter:c radius:r0 startAngle:a1 endAngle:a0 clockwise:NO];
    [p closePath];
    return p;
}

// Adds a five-pointed star to p, point up, centred in its cell at c, at a
// fraction k of full size
static void IOSTouch_AddStar(UIBezierPath* p, CGPoint c, CGFloat k)
{
    // the points reach R above the middle but only R cos 36 below it: nudged
    // down by half the difference, so the star sits in the middle of its cell
    CGFloat R = IOSTOUCH_WHEEL_STAR_R * k, y = c.y + R * (1.0 - cos(M_PI / 5.0)) * 0.5;
    for (int j = 0; j < 10; j++) {
        CGFloat r = (j & 1) ? R * IOSTOUCH_WHEEL_STAR_INNER : R;
        CGFloat a = (-90.0 + 36.0 * j) * M_PI / 180.0;
        CGPoint q = CGPointMake(c.x + r * cos(a), y + r * sin(a));
        if (j == 0) [p moveToPoint:q];
        else [p addLineToPoint:q];
    }
    [p closePath];
}

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.multipleTouchEnabled = YES;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        for (int i = 0; i < IOSTOUCH_NUM_BUTTONS; i++) {
            iosTouchButton* b = &iosTouch_aButtons[i];
            UILabel* l = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, b->radius * 2, b->radius * 2)];
            l.text = [NSString stringWithUTF8String:b->label];
            l.textAlignment = NSTextAlignmentCenter;
            l.textColor = [UIColor colorWithWhite:1.0 alpha:0.85];
            l.font = [UIFont boldSystemFontOfSize:IOSTouch_FontSize(b->label, b->radius)];
            l.numberOfLines = 2;
            l.adjustsFontSizeToFitWidth = YES;
            l.minimumScaleFactor = 0.6;
            l.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.22];
            l.layer.cornerRadius = b->radius;
            l.layer.borderWidth = 1.5;
            l.layer.borderColor = (i == BTN_FIRE) ? [UIColor colorWithRed:1.0 green:0.55 blue:0.45 alpha:0.6].CGColor
                                                  : [UIColor colorWithWhite:1.0 alpha:0.4].CGColor;
            l.clipsToBounds = YES;
            l.userInteractionEnabled = NO;
            aButtonViews[i] = l;
            [self addSubview:l];
        }
        // FORCE WHEEL says POWERS (FORCE, by it, shows the power it uses):
        // one word, as big as fits its small round, inside its border, up to
        // the size of the other one-line labels
        IOSTouch_FitRound(aButtonViews[BTN_WHEEL], IOSTouch_FontSize("POWERS", IOSTOUCH_WHEEL_BTN_R),
                          IOSTOUCH_WHEEL_BTN_R - 1.5 - IOSTOUCH_LABEL_MARGIN, 0);

        // Rings that fill while SAVE, LOAD and MENU are held. SAVE's and
        // LOAD's look the same.
        saveRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_QUICKSAVE].radius);
        [aButtonViews[BTN_QUICKSAVE].layer addSublayer:saveRing];
        loadRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_QUICKLOAD].radius);
        [aButtonViews[BTN_QUICKLOAD].layer addSublayer:loadRing];
        menuRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_MENU].radius);
        [aButtonViews[BTN_MENU].layer addSublayer:menuRing];
        // ...and FORCE WHEEL, NEXT WPN and LAST WPN, held to open their wheels to tap
        wheelRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_WHEEL].radius);
        [aButtonViews[BTN_WHEEL].layer addSublayer:wheelRing];
        weaponRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_NEXTWPN].radius);
        [aButtonViews[BTN_NEXTWPN].layer addSublayer:weaponRing];
        lastRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_LASTWPN].radius);
        [aButtonViews[BTN_LASTWPN].layer addSublayer:lastRing];
        saberRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_SABER].radius);
        [aButtonViews[BTN_SABER].layer addSublayer:saberRing];

        // SABER: the saber's picture; shown once the game says so (tick);
        // the colours picked, from last time
        saberIcon = nil;
        bSaberIconSet = 0;
        iosTouch_SetupSaberWheel();
        [self loadSaberChoices];
        iosTouch_bShowSaber = 0;
        aButtonViews[BTN_SABER].hidden = YES;
        [self refreshSaberIcons];

        // CHEAT: the Sith emblem alone, no round behind it and no edge (the
        // touch area the button's round, as before), in the white of the
        // other buttons' labels with a soft dark shadow (red with a soft red
        // glow while the cheat is on: -refreshButtonLooks), under the hold's
        // ring; its tray switch just says CHEAT
        {
            const CGFloat r = iosTouch_aButtons[BTN_CHEAT].radius;
            UILabel* l = aButtonViews[BTN_CHEAT];
            l.layer.borderWidth = 0.0;
            l.backgroundColor = [UIColor clearColor];
            l.clipsToBounds = NO; // (the glow goes past the round)
            cheatEmblem = [CAShapeLayer layer];
            cheatEmblem.frame = CGRectMake(0, 0, 2 * r, 2 * r);
            cheatEmblem.path = IOSTouch_SithEmblemPath(CGPointMake(r, r), r * IOSTOUCH_SITH_SIZE).CGPath;
            cheatEmblem.fillColor = [UIColor colorWithWhite:1.0 alpha:0.85].CGColor;
            cheatEmblem.shadowPath = cheatEmblem.path;
            cheatEmblem.shadowOffset = CGSizeZero;
            [aButtonViews[BTN_CHEAT].layer addSublayer:cheatEmblem];
        }
        // LIGHT's, IR's and BACTA's pictures, and BACTA's badge (hidden until
        // the pictures are made: -prepareItemPics, at the first tick)
        for (int k = 0; k < 3; k++) {
            const int btn = k == IOSITEMICONS_LIGHT ? BTN_LIGHT : k == IOSITEMICONS_IR ? BTN_IR : BTN_BACTA;
            const CGFloat r = iosTouch_aButtons[btn].radius, pt = iosTouch_ItemPt(k, r), side = IOSITEMICONS_GRID * pt;
            float cx = 12.0f, cy = 12.0f;
            iosItemIcons_Centre(k, &cx, &cy);
            CALayer* pic = [CALayer layer];
            pic.frame = CGRectMake(r - cx * pt, r - cy * pt, side, side);
            pic.shadowColor = [UIColor blackColor].CGColor;
            pic.shadowOpacity = 0.5;
            pic.shadowOffset = CGSizeMake(0.0, 0.8);
            pic.shadowRadius = 1.6;
            pic.hidden = YES;
            aItemPic[k] = pic;
            [aButtonViews[btn].layer addSublayer:pic];
        }
        {
            // (a box round the glass's middle big enough for two figures and
            // their edges: a label's text is only drawn inside its own bounds)
            const CGFloat r = iosTouch_aButtons[BTN_BACTA].radius;
            float cx = 12.0f, cy = 12.0f;
            iosItemIcons_Centre(IOSITEMICONS_BACTA, &cx, &cy);
            for (int k = 0; k < 2; k++) {
                UILabel* l = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 2.0 * r, 2.0 * r)];
                const CGFloat pt = iosTouch_ItemPt(IOSITEMICONS_BACTA, r);
                l.center = CGPointMake(r + (IOSTOUCH_BACTA_GLASS_X - cx) * pt, r + (IOSTOUCH_BACTA_GLASS_Y - cy) * pt);
                l.textAlignment = NSTextAlignmentCenter;
                l.numberOfLines = 1;
                l.backgroundColor = [UIColor clearColor];
                l.clipsToBounds = NO;
                l.userInteractionEnabled = NO;
                if (k == 0) {
                    l.layer.shadowColor = [UIColor blackColor].CGColor;
                    l.layer.shadowOpacity = 0.55;
                    l.layer.shadowOffset = CGSizeMake(0.0, 0.6);
                    l.layer.shadowRadius = 1.2;
                }
                l.hidden = YES;
                aBactaNum[k] = l;
                [aButtonViews[BTN_BACTA] addSubview:l];
            }
            // (the digits' picture: BACTA's picture's own place, over it and the labels)
            bactaCountPic = [CALayer layer];
            bactaCountPic.frame = aItemPic[IOSITEMICONS_BACTA].frame;
            bactaCountPic.hidden = YES;
            [aButtonViews[BTN_BACTA].layer addSublayer:bactaCountPic];
        }
        bactaPicTanks = bactaPicGlow = bactaPicCount = -1;
        cheatRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_CHEAT].radius);
        [aButtonViews[BTN_CHEAT].layer addSublayer:cheatRing];
        {
            // Force Jump's charge, gold, just inside the force meter's ring
            const CGFloat r = iosTouch_aButtons[BTN_FORCE].radius;
            fjumpRing = IOSTouch_MakeHoldRing(r);
            fjumpRing.path = [UIBezierPath bezierPathWithArcCenter:CGPointMake(r, r) radius:r - 7.5
                                                       startAngle:-M_PI_2 endAngle:3 * M_PI_2 clockwise:YES].CGPath;
            fjumpRing.strokeColor = [UIColor colorWithRed:1.0 green:0.82 blue:0.3 alpha:0.95].CGColor;
            [aButtonViews[BTN_FORCE].layer addSublayer:fjumpRing];
        }
        aButtonViews[BTN_TRAYCHEAT].text = @"CHEAT";
        aButtonViews[BTN_TRAYCHEAT].font = [UIFont boldSystemFontOfSize:IOSTouch_FontSize("CHEAT", iosTouch_aButtons[BTN_TRAYCHEAT].radius)];
        iosTouch_bShowCheat = [[NSUserDefaults standardUserDefaults] boolForKey:IOSTOUCH_CHEAT_DEFAULTS_KEY] ? 1 : 0;
        aButtonViews[BTN_CHEAT].hidden = !iosTouch_bShowCheat;
        iosGame_SetCheatShown(iosTouch_bShowCheat);
        iosTouch_bCheatOn = iosGame_IsSithEwokOn();
        // VIEW and its tray switch; the view picked, as remembered
        iosTouch_bShowView = [[NSUserDefaults standardUserDefaults] boolForKey:IOSTOUCH_VIEW_DEFAULTS_KEY] ? 1 : 0;
        aButtonViews[BTN_VIEW].hidden = !iosTouch_bShowView;
        iosTouch_bThirdPerson = [[NSUserDefaults standardUserDefaults] boolForKey:IOSTOUCH_THIRDPERSON_DEFAULTS_KEY] ? 1 : 0;
        iosGame_SetThirdPerson(iosTouch_bThirdPerson);
        aButtonViews[BTN_VIEW].text = iosTouch_bThirdPerson ? @"3P" : @"1P";

        // Around FORCE: the force meter, a ring that empties as the meter does
        // (LOAD's ring the other way round) and glows when full
        CGFloat fr = iosTouch_aButtons[BTN_FORCE].radius;
        forceRing = [CAShapeLayer layer];
        forceRing.frame = CGRectMake(0, 0, fr * 2, fr * 2);
        forceRing.path = [UIBezierPath bezierPathWithArcCenter:CGPointMake(fr, fr) radius:fr - 2.5
                                                    startAngle:-M_PI_2 endAngle:3 * M_PI_2 clockwise:YES].CGPath;
        forceRing.fillColor = [UIColor clearColor].CGColor;
        forceRing.strokeColor = [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:0.95].CGColor;
        forceRing.lineWidth = 3.0;
        forceRing.lineCap = kCALineCapRound;
        forceRing.strokeEnd = 0.0;
        forceRing.shadowColor = [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:1.0].CGColor;
        forceRing.shadowOffset = CGSizeZero;
        forceRing.shadowRadius = 7.0;
        forceRing.shadowOpacity = 0.0;
        forceRing.hidden = YES;
        [self.layer insertSublayer:forceRing above:aButtonViews[BTN_FORCE].layer];
        forceRingFrac = -1.0f;
        bForceRingFull = 0;

        // MENU's tray: its buttons on a dark backing, hidden until a hold on
        // MENU opens it. The gyro's two say what they are set to; the
        // keyboard button shows the keyboard symbol.
        trayBack = [[UIView alloc] initWithFrame:CGRectZero];
        trayBack.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.55];
        trayBack.layer.cornerRadius = 26.0;
        trayBack.layer.borderWidth = 1.5;
        trayBack.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.4].CGColor;
        trayBack.userInteractionEnabled = NO;
        trayBack.hidden = YES;
        [self insertSubview:trayBack belowSubview:aButtonViews[BTN_TRAY_FIRST]];
        trayBack2 = [[UIView alloc] initWithFrame:CGRectZero]; // (its second row's, the same)
        trayBack2.backgroundColor = trayBack.backgroundColor;
        trayBack2.layer.cornerRadius = 26.0;
        trayBack2.layer.borderWidth = 1.5;
        trayBack2.layer.borderColor = trayBack.layer.borderColor;
        trayBack2.userInteractionEnabled = NO;
        trayBack2.hidden = YES;
        [self insertSubview:trayBack2 belowSubview:aButtonViews[BTN_TRAY_FIRST]];
        // Under the tray, with it: which build this is, read from the app's
        // Info.plist (the same in OpenMoTS, a copy of this app). Only text,
        // not a button: it takes no touches, and OPACITY doesn't dim it.
        {
            NSDictionary* info = [[NSBundle mainBundle] infoDictionary];
            const char* aValue[2] = { NULL, NULL };
            NSString* aKey[2] = { @"SWBuildNumber", @"SWBuildDate" };
            for (int k = 0; k < 2; k++) {
                id v = info[aKey[k]];
                if ([v isKindOfClass:[NSString class]]) aValue[k] = [(NSString*)v UTF8String];
            }
            char text[96];
            iosTouch_VersionText(text, sizeof(text), aValue[0], aValue[1]);
            versionLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 200, IOSTOUCH_VERSION_H)];
            versionLabel.textAlignment = NSTextAlignmentCenter;
            versionLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.5];
            versionLabel.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.8];
            versionLabel.shadowOffset = CGSizeMake(0, 1);
            versionLabel.font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightMedium];
            versionLabel.text = [NSString stringWithUTF8String:text];
            versionLabel.userInteractionEnabled = NO;
            versionLabel.hidden = YES;
            [self insertSubview:versionLabel belowSubview:aButtonViews[BTN_TRAY_FIRST]];
        }
        for (int i = BTN_TRAY_FIRST; i <= BTN_TRAY_LAST; i++) aButtonViews[i].hidden = YES;
        iosTouch_GyroSetup();
        [self refreshGyroLabels]; // (and their fonts)
        UIImageSymbolConfiguration* cfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightSemibold];
        UIImage* kb = [UIImage systemImageNamed:@"keyboard" withConfiguration:cfg];
        if (kb) {
            NSTextAttachment* att = [[NSTextAttachment alloc] init];
            att.image = [kb imageWithTintColor:[UIColor colorWithWhite:1.0 alpha:0.85] renderingMode:UIImageRenderingModeAlwaysOriginal];
            aButtonViews[BTN_TRAYKEYS].attributedText = [NSAttributedString attributedStringWithAttachment:att];
        }
        else {
            aButtonViews[BTN_TRAYKEYS].text = @"TYPE";
        }
        // The CAMERA button and its switch in the tray: the camera symbol
        // (filled on the button, an outline on the switch)
        UIImageSymbolConfiguration* camCfg = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
        const int aCamBtn[2] = { BTN_CAMERA, BTN_TRAYCAM };
        NSString* aCamSym[2] = { @"camera.fill", @"camera" };
        for (int c = 0; c < 2; c++) {
            UIImage* cam = [UIImage systemImageNamed:aCamSym[c] withConfiguration:(c ? cfg : camCfg)];
            if (cam) {
                NSTextAttachment* att = [[NSTextAttachment alloc] init];
                att.image = [cam imageWithTintColor:[UIColor colorWithWhite:1.0 alpha:0.85] renderingMode:UIImageRenderingModeAlwaysOriginal];
                aButtonViews[aCamBtn[c]].attributedText = [NSAttributedString attributedStringWithAttachment:att];
            }
            else {
                aButtonViews[aCamBtn[c]].text = c ? @"CAM" : @"PHOTO";
            }
        }
        // (shown unless the player has switched it off)
        iosTouch_bShowCamera = [[NSUserDefaults standardUserDefaults] objectForKey:IOSTOUCH_CAMERA_DEFAULTS_KEY]
                               ? ([[NSUserDefaults standardUserDefaults] boolForKey:IOSTOUCH_CAMERA_DEFAULTS_KEY] ? 1 : 0) : 1;
        aButtonViews[BTN_CAMERA].hidden = !iosTouch_bShowCamera;
        // (shown from the start: Photos access asked now, as switching it on
        // asks, before any play; the game holds still while the question is up)
        if (iosTouch_bShowCamera && iosPhotos_AskAccess(iosTouch_PhotosAsked)) {
            iosGame_SetHoldReason(IOSGAME_HOLD_PHOTOS, 1);
            iosTouch_bPhotosAsking = 1;
        }
        NSInteger kinds = [[NSUserDefaults standardUserDefaults] integerForKey:IOSTOUCH_CAMKINDS_DEFAULTS_KEY];
        iosTouch_cameraKinds = (kinds & IOSCAPTURE_ALL) ? (int)(kinds & IOSCAPTURE_ALL) : IOSCAPTURE_CLEAN;

        // The camera options: a row like the tray's, under it, hidden until a
        // hold on the tray's camera switch opens it
        camOptBack = [[UIView alloc] initWithFrame:CGRectZero];
        camOptBack.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.55];
        camOptBack.layer.cornerRadius = 26.0;
        camOptBack.layer.borderWidth = 1.5;
        camOptBack.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.4].CGColor;
        camOptBack.userInteractionEnabled = NO;
        camOptBack.hidden = YES;
        [self insertSubview:camOptBack belowSubview:aButtonViews[BTN_CAMOPT_FIRST]];
        for (int i = BTN_CAMOPT_FIRST; i <= BTN_CAMOPT_LAST; i++) aButtonViews[i].hidden = YES;
        camOptRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_TRAYCAM].radius);
        [aButtonViews[BTN_TRAYCAM].layer addSublayer:camOptRing];
        // ...and the camera options and the gyro options, rows like it
        UIView** aBack[2] = { &camRowBack, &gyroOptBack }; // (manual retain and release: the ivars keep the +1 from alloc, as the others)
        const int aBackFirst[2] = { BTN_CAMROW_FIRST, BTN_GYROOPT_FIRST };
        const int aBackLast[2] = { BTN_CAMROW_LAST, BTN_GYROOPT_LAST };
        for (int k = 0; k < 2; k++) {
            UIView* v = [[UIView alloc] initWithFrame:CGRectZero];
            v.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.55];
            v.layer.cornerRadius = 26.0;
            v.layer.borderWidth = 1.5;
            v.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.4].CGColor;
            v.userInteractionEnabled = NO;
            v.hidden = YES;
            [self insertSubview:v belowSubview:aButtonViews[aBackFirst[k]]];
            *aBack[k] = v;
            for (int i = aBackFirst[k]; i <= aBackLast[k]; i++) aButtonViews[i].hidden = YES;
        }
        gyroOptRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_TRAYGYRO].radius);
        [aButtonViews[BTN_TRAYGYRO].layer addSublayer:gyroOptRing];
        // the tray's LEVEL: its hold ring, and the count on a second line
        levelRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_TRAYLEVEL].radius);
        [aButtonViews[BTN_TRAYLEVEL].layer addSublayer:levelRing];
        aButtonViews[BTN_TRAYLEVEL].font = IOSTouch_WheelFont(IOSTouch_FontSize("GYRO\nALWAYS", iosTouch_aButtons[BTN_TRAYLEVEL].radius));
        // the tray's LOOK: its hold ring, and the speed remembered (one
        // that isn't a step, or none, is 1x)
        lookRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_TRAYLOOK].radius);
        [aButtonViews[BTN_TRAYLOOK].layer addSublayer:lookRing];
        if ([[NSUserDefaults standardUserDefaults] objectForKey:IOSTOUCH_LOOKSCALE_DEFAULTS_KEY]) {
            const float k = [[NSUserDefaults standardUserDefaults] floatForKey:IOSTOUCH_LOOKSCALE_DEFAULTS_KEY];
            for (int i = 0; i < IOSTOUCH_COUNT(iosTouch_aLookSteps); i++) {
                if (fabsf(iosTouch_aLookSteps[i] - k) < 0.01f) iosTouch_lookScale = iosTouch_aLookSteps[i];
            }
        }
        // the tray's BUTTONS: its hold ring, the strength kept (100% unless
        // set), and its panel, on a backing like the rows', over the
        // buttons, hidden until a tap on BUTTONS opens it. (The slider and
        // MOVE & SIZE take their own touches; one on the backing beside them
        // comes to the overlay, which lets it be: touchesBegan.)
        opacityRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_TRAYBUTTONS].radius);
        [aButtonViews[BTN_TRAYBUTTONS].layer addSublayer:opacityRing];
        // the tray's HUD: its hold ring, and the look and the pills' font
        // kept (CLASSIC and DIGITAL unless set)
        hudRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_TRAYHUD].radius);
        [aButtonViews[BTN_TRAYHUD].layer addSublayer:hudRing];
        {
            id keptLook = [[NSUserDefaults standardUserDefaults] objectForKey:IOSTOUCH_HUDLOOK_DEFAULTS_KEY];
            iosHudGauge_SetLook(keptLook && [keptLook isKindOfClass:[NSNumber class]] ? [keptLook intValue] : IOSHUDLOOK_DEFAULT);
            iosHudPills_SetFont((int)[[NSUserDefaults standardUserDefaults] integerForKey:IOSTOUCH_HUDFONT_DEFAULTS_KEY]);
        }
        // the tray's FPS: its hold ring, and the frame rate kept (60 unless
        // switched), asked of the screen
        fpsRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_TRAYFPS].radius);
        [aButtonViews[BTN_TRAYFPS].layer addSublayer:fpsRing];
        iosTouch_maxFps = [[NSUserDefaults standardUserDefaults] integerForKey:IOSTOUCH_MAXFPS_DEFAULTS_KEY] == 120 ? 120 : 60;
        [self applyMaxFps];
        {
            id kept = [[NSUserDefaults standardUserDefaults] objectForKey:IOSTOUCH_OPACITY_DEFAULTS_KEY];
            if (kept) iosTouch_opacity = [kept isKindOfClass:[NSNumber class]] ? iosTouch_OpacityStep([kept floatValue]) : 1.0f;
            // (the HUD's strength, likewise: 100% unless set)
            id keptHud = [[NSUserDefaults standardUserDefaults] objectForKey:IOSTOUCH_HUDOPACITY_DEFAULTS_KEY];
            iosHudGauge_SetOpacity(keptHud && [keptHud isKindOfClass:[NSNumber class]] ? [keptHud floatValue] : 1.0f);
        }
        // BUTTONS' panel: OPACITY (its name, the slider, its value), then
        // MOVE & SIZE, a row each (and ICON)
        {
            // (ICON's choices: two or more, and iOS able to change the icon)
            NSArray* a = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"SWIconChoices"];
            if ([a isKindOfClass:[NSArray class]] && a.count >= 2 && [UIApplication sharedApplication].supportsAlternateIcons)
                iosTouch_aIconChoices = [a retain];
        }
        opacityBack = [[UIView alloc] initWithFrame:CGRectMake(0, 0, IOSTOUCH_OPACITY_W, IOSTOUCH_OPACITY_H)];
        opacityBack.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.55];
        opacityBack.layer.cornerRadius = 16.0;
        opacityBack.layer.borderWidth = 1.5;
        opacityBack.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.4].CGColor;
        opacityBack.hidden = YES;
        {
            const CGFloat w = IOSTOUCH_OPACITY_W, row = IOSTOUCH_OPACITY_ROW_H, pad = 4.0;
            UILabel* name = [[UILabel alloc] initWithFrame:CGRectMake(12, pad, 74, row)];
            name.text = @"OPACITY";
            name.font = [UIFont boldSystemFontOfSize:12.0];
            name.textColor = [UIColor colorWithWhite:1.0 alpha:0.85];
            [opacityBack addSubview:name];
            opacityValue = [[UILabel alloc] initWithFrame:CGRectMake(w - 12 - 44, pad, 44, row)];
            opacityValue.font = [UIFont monospacedDigitSystemFontOfSize:13.0 weight:UIFontWeightSemibold];
            opacityValue.textColor = [UIColor whiteColor];
            opacityValue.textAlignment = NSTextAlignmentRight;
            [opacityBack addSubview:opacityValue];
            moveSizeButton = [UIButton buttonWithType:UIButtonTypeCustom];
            moveSizeButton.frame = CGRectMake(12, pad + row + 4, w - 24, row - 8);
            [moveSizeButton setTitle:@"MOVE & SIZE" forState:UIControlStateNormal];
            moveSizeButton.titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
            [moveSizeButton setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.9] forState:UIControlStateNormal];
            moveSizeButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.1];
            moveSizeButton.layer.cornerRadius = (row - 8) * 0.5;
            moveSizeButton.layer.borderWidth = 1.0;
            moveSizeButton.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
            [moveSizeButton addTarget:self action:@selector(moveSizeTapped) forControlEvents:UIControlEventTouchUpInside];
            [opacityBack addSubview:moveSizeButton];
            if (iosTouch_aIconChoices) {
                // ICON: its name (a tap: the default icon), then the pictures
                const CGFloat y = pad + 2 * row;
                UIButton* iconName = [UIButton buttonWithType:UIButtonTypeCustom];
                iconName.frame = CGRectMake(12, y, 70, row);
                [iconName setTitle:@"ICON" forState:UIControlStateNormal];
                iconName.titleLabel.font = [UIFont boldSystemFontOfSize:12.0];
                iconName.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
                [iconName setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.85] forState:UIControlStateNormal];
                [iconName addTarget:self action:@selector(iconNameTapped) forControlEvents:UIControlEventTouchUpInside];
                [opacityBack addSubview:iconName];
                const NSUInteger n = iosTouch_aIconChoices.count;
                const CGFloat x0 = 86, avail = w - x0 - 12, gap = 6.0;
                const CGFloat t = floor(MIN(IOSTOUCH_ICON_THUMB, (avail - gap * (n - 1)) / n));
                const CGFloat step = n > 1 ? MIN(t + 2 * gap, (avail - t) / (n - 1)) : 0;
                iconThumbs = [[NSMutableArray alloc] init];
                for (NSUInteger i = 0; i < n; i++) {
                    UIButton* b = [UIButton buttonWithType:UIButtonTypeCustom];
                    b.frame = CGRectMake(round(x0 + i * step), round(y + (row - t) * 0.5), t, t);
                    NSString* path = [[NSBundle mainBundle] pathForResource:[@"IconChoice-" stringByAppendingString:iosTouch_aIconChoices[i]] ofType:@"png"];
                    UIImage* img = path ? [UIImage imageWithContentsOfFile:path] : nil;
                    if (img) [b setImage:img forState:UIControlStateNormal];
                    else b.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.2];
                    b.imageView.contentMode = UIViewContentModeScaleAspectFill;
                    b.layer.cornerRadius = t * 0.225;
                    b.layer.masksToBounds = YES;
                    b.tag = (NSInteger)i;
                    [b addTarget:self action:@selector(iconChoiceTapped:) forControlEvents:UIControlEventTouchUpInside];
                    [opacityBack addSubview:b];
                    [iconThumbs addObject:b];
                }
                [self refreshIconThumbs];
            }
            opacitySlider = [[UISlider alloc] initWithFrame:CGRectMake(86, pad + 5, w - 86 - 12 - 44 - 8, 30)];
        }
        opacitySlider.minimumValue = IOSTOUCH_OPACITY_MIN;
        opacitySlider.maximumValue = 1.0;
        opacitySlider.value = iosTouch_opacity;
        opacitySlider.minimumTrackTintColor = [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:0.95];
        [opacitySlider addTarget:self action:@selector(opacitySlid:) forControlEvents:UIControlEventValueChanged];
        [opacitySlider addTarget:self action:@selector(opacityLifted:)
                forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
        [opacityBack addSubview:opacitySlider];
        [self insertSubview:opacityBack aboveSubview:aButtonViews[IOSTOUCH_NUM_BUTTONS - 1]];
        [self makeHudPanel];
        // (the HUD's pills, under the buttons and the gauges' outlines)
        iosHudPills_Attach((__bridge void*)self, (__bridge void*)(aGaugeBox[0] ? aGaugeBox[0] : aButtonViews[0]));
        [self insertSubview:hudBack aboveSubview:opacityBack];
        // the tray's RUN: the stick's run marker's "^^", as big as there
        {
            const CGFloat r = iosTouch_aButtons[BTN_TRAYRUN].radius;
            runTrayChevrons = [CAShapeLayer layer];
            runTrayChevrons.frame = CGRectMake(0, 0, r * 2, r * 2);
            UIBezierPath* chev = [UIBezierPath bezierPath];
            for (int i = 0; i < 2; i++) {
                CGFloat tip = r - 5.5 + 5.5 * i; // (as the marker's: two chevrons, 12pt wide, 5.5pt apart, centred)
                [chev moveToPoint:CGPointMake(r - 6.0, tip + 5.0)];
                [chev addLineToPoint:CGPointMake(r, tip)];
                [chev addLineToPoint:CGPointMake(r + 6.0, tip + 5.0)];
            }
            runTrayChevrons.path = chev.CGPath;
            runTrayChevrons.lineWidth = 2.0;
            runTrayChevrons.lineCap = kCALineCapRound;
            runTrayChevrons.lineJoin = kCALineJoinRound;
            runTrayChevrons.fillColor = [UIColor clearColor].CGColor;
            runTrayChevrons.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.85].CGColor;
            [aButtonViews[BTN_TRAYRUN].layer addSublayer:runTrayChevrons];
        }
        if ([[NSUserDefaults standardUserDefaults] objectForKey:IOSTOUCH_SELFIES_DEFAULTS_KEY]) {
            NSInteger n = [[NSUserDefaults standardUserDefaults] integerForKey:IOSTOUCH_SELFIES_DEFAULTS_KEY];
            iosTouch_selfieShots = (n == 1 || n == 5) ? (int)n : 3;
        }
        if ([[NSUserDefaults standardUserDefaults] objectForKey:IOSTOUCH_FREEZE_DEFAULTS_KEY])
            iosTouch_bFreezeOn = [[NSUserDefaults standardUserDefaults] boolForKey:IOSTOUCH_FREEZE_DEFAULTS_KEY] ? 1 : 0;
        {
            const NSInteger js = [[NSUserDefaults standardUserDefaults] integerForKey:IOSTOUCH_JUMPSTYLE_DEFAULTS_KEY];
            // (STEPS, unless one was picked before)
            iosTouch_jumpStyle = [[NSUserDefaults standardUserDefaults] objectForKey:IOSTOUCH_JUMPSTYLE_DEFAULTS_KEY]
                                 && js >= 0 && js < IOSGAME_JUMP_NUM_STYLES ? (int)js : IOSGAME_JUMP_STEPS;
            iosGame_SetForceJumpStyle(iosTouch_jumpStyle);
        }
        iosTouch_bSwapped = [[NSUserDefaults standardUserDefaults] boolForKey:IOSTOUCH_SWAPPED_DEFAULTS_KEY] ? 1 : 0;
        [self refreshGyroLabels]; // (SELFIES and FREEZE, as just read)

        freezeClose = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, IOSTOUCH_FREEZE_CLOSE_RADIUS * 2, IOSTOUCH_FREEZE_CLOSE_RADIUS * 2)];
        freezeClose.text = @"\u2715";
        freezeClose.textAlignment = NSTextAlignmentCenter;
        freezeClose.textColor = [UIColor whiteColor];
        freezeClose.font = [UIFont systemFontOfSize:20 weight:UIFontWeightBold];
        freezeClose.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.45];
        freezeClose.layer.cornerRadius = IOSTOUCH_FREEZE_CLOSE_RADIUS;
        freezeClose.layer.borderWidth = 1.5;
        freezeClose.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.6].CGColor;
        freezeClose.clipsToBounds = YES;
        freezeClose.userInteractionEnabled = NO;
        freezeClose.hidden = YES;
        [self addSubview:freezeClose];

        // A burst's count, beside CAMERA while it goes on
        burstLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 2.0 * IOSTOUCH_BURST_LABEL_HALF, 18)];
        burstLabel.textAlignment = NSTextAlignmentCenter;
        burstLabel.textColor = [UIColor colorWithRed:1.0 green:0.85 blue:0.3 alpha:0.95];
        burstLabel.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightBold];
        burstLabel.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.45];
        burstLabel.layer.cornerRadius = 9.0;
        burstLabel.clipsToBounds = YES;
        burstLabel.userInteractionEnabled = NO;
        burstLabel.hidden = YES;
        [self addSubview:burstLabel];
        cameraRing = IOSTouch_MakeHoldRing(iosTouch_aButtons[BTN_CAMERA].radius);
        [aButtonViews[BTN_CAMERA].layer addSublayer:cameraRing];
        cameraTap = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        NSURL* tickUrl = [[NSBundle mainBundle] URLForResource:@"burst_tick" withExtension:@"wav"];
        if (tickUrl && AudioServicesCreateSystemSoundID((__bridge CFURLRef)tickUrl, &iosTouch_burstSound) != kAudioServicesNoError)
            iosTouch_burstSound = 0;

        // The FPS readout, shown if it was left on
        fpsLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 2.0 * IOSTOUCH_FPS_LABEL_HALF, 18)];
        fpsLabel.textAlignment = NSTextAlignmentCenter;
        fpsLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.85];
        fpsLabel.font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightSemibold];
        fpsLabel.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.35];
        fpsLabel.layer.cornerRadius = 9.0;
        fpsLabel.clipsToBounds = YES;
        fpsLabel.userInteractionEnabled = NO;
        fpsLabel.text = @"-- FPS";
        iosTouch_bShowFps = [[NSUserDefaults standardUserDefaults] boolForKey:IOSTOUCH_FPS_DEFAULTS_KEY] ? 1 : 0;
        fpsLabel.hidden = !iosTouch_bShowFps;
        [self addSubview:fpsLabel];

        // One of the level's scenes: its hint, and the line while it is
        // skipped (shown by -tickScene:)
        for (int k = 0; k < 2; k++) {
            UILabel* l = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 120, 26)];
            l.textAlignment = NSTextAlignmentCenter;
            l.textColor = [UIColor colorWithWhite:1.0 alpha:0.9];
            l.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
            l.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.45];
            l.layer.cornerRadius = 13.0;
            l.clipsToBounds = YES;
            l.userInteractionEnabled = NO;
            l.text = k ? @"Skipping\u2026" : @"Tap to skip";
            l.hidden = YES;
            [self addSubview:l];
            if (k) sceneSkipping = l; else sceneHint = l;
        }

        // The flash after a photo: on top of everything, hidden between photos
        // (so it is never in one)
        cameraFlash = [[UIView alloc] initWithFrame:self.bounds];
        cameraFlash.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        cameraFlash.backgroundColor = [UIColor whiteColor];
        cameraFlash.userInteractionEnabled = NO;
        cameraFlash.hidden = YES;

        // Item buttons appear once the player has the item (see -tick)
        for (int i = 0; i < IOSTOUCH_NUM_BUTTONS; i++) {
            aItemAmount[i] = -1;
            aItemActive[i] = 0;
            if (iosTouch_aButtons[i].kind == KIND_ITEM) aButtonViews[i].hidden = YES;
        }

        stickBase = IOSTouch_MakeCircle(IOSTOUCH_STICK_RADIUS, 0.08);
        stickKnob = IOSTouch_MakeCircle(IOSTOUCH_STICK_KNOB, 0.30);
        stickBase.hidden = YES;
        stickKnob.hidden = YES;
        stickBase.alpha = stickKnob.alpha = iosTouch_opacity; // (OPACITY's)
        [self addSubview:stickBase];
        [self addSubview:stickKnob];

        // The stick's run marker: a small circle in the buttons' style with
        // "^^" in it, above the knob (which sits on it while running), and
        // its line to the stick's ring, under the knob. Shown with the stick.
        runLink = [CAShapeLayer layer];
        runLink.lineWidth = 1.5;
        runLink.lineCap = kCALineCapRound;
        runLink.fillColor = [UIColor clearColor].CGColor;
        runLink.hidden = YES;
        [self.layer insertSublayer:runLink above:stickBase.layer];
        const CGFloat rr = IOSTOUCH_RUN_R;
        runMarker = [[UIView alloc] initWithFrame:CGRectMake(0, 0, rr * 2, rr * 2)];
        runMarker.layer.cornerRadius = rr;
        runMarker.layer.borderWidth = 1.5;
        runMarker.userInteractionEnabled = NO;
        runMarker.hidden = YES;
        runChevrons = [CAShapeLayer layer];
        runChevrons.frame = CGRectMake(0, 0, rr * 2, rr * 2);
        UIBezierPath* chev = [UIBezierPath bezierPath];
        for (int i = 0; i < 2; i++) {
            CGFloat tip = rr - 5.5 + 5.5 * i; // two chevrons, 12pt wide, 5.5pt apart, centred
            [chev moveToPoint:CGPointMake(rr - 6.0, tip + 5.0)];
            [chev addLineToPoint:CGPointMake(rr, tip)];
            [chev addLineToPoint:CGPointMake(rr + 6.0, tip + 5.0)];
        }
        runChevrons.path = chev.CGPath;
        runChevrons.lineWidth = 2.0;
        runChevrons.lineCap = kCALineCapRound;
        runChevrons.lineJoin = kCALineJoinRound;
        runChevrons.fillColor = [UIColor clearColor].CGColor;
        [runMarker.layer addSublayer:runChevrons];
        [self addSubview:runMarker];
        bRunLit = -1;
        [self setRunLit:0];
        runTick = [[UISelectionFeedbackGenerator alloc] init];

        // The force wheel, on top of everything, hidden until opened: a dark
        // disc, the slices on it, and the labels above them (higher up than a
        // popped-out slice, which never covers one)
        wheelView = [[UIView alloc] initWithFrame:self.bounds];
        wheelView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        wheelView.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.45];
        wheelView.userInteractionEnabled = NO; // touches are handled here, by the overlay
        wheelView.hidden = YES;
        wheelDisc = [CAShapeLayer layer];
        wheelDisc.fillColor = [UIColor colorWithWhite:0.0 alpha:0.85].CGColor;
        [wheelView.layer addSublayer:wheelDisc];
        for (int i = 0; i < IOSTOUCH_WHEEL_MAX; i++) {
            CAShapeLayer* sl = [CAShapeLayer layer];
            sl.lineJoin = kCALineJoinRound;
            sl.hidden = YES;
            aSliceLayers[i] = sl;
            aSlicePopped[i] = -1;
            [wheelView.layer addSublayer:sl];
        }
        wheelNeedle = [CAShapeLayer layer];
        wheelNeedle.lineWidth = 3.0;
        wheelNeedle.lineCap = kCALineCapRound;
        wheelNeedle.fillColor = [UIColor clearColor].CGColor;
        wheelNeedle.hidden = YES;
        wheelNeedle.zPosition = 1.6; // (over the weapon wheel's middle disc)
        [wheelView.layer addSublayer:wheelNeedle];
        for (int i = 0; i < IOSTOUCH_WHEEL_MAX; i++) {
            for (int k = 0; k < 2; k++) {
                // up with the labels, above a popped-out slice (line widths: layoutWheel)
                CAShapeLayer* st = [CAShapeLayer layer];
                st.lineJoin = kCALineJoinRound;
                if (k) st.fillColor = [UIColor clearColor].CGColor;
                st.zPosition = 2.0;
                st.hidden = YES;
                aSliceStars[i][k] = st;
                [wheelView.layer addSublayer:st];
            }
        }
        for (int i = 0; i < IOSTOUCH_WHEEL_MAX; i++) {
            // a weapon's ammo count, under its name, up with the labels
            UILabel* r = [[UILabel alloc] initWithFrame:CGRectZero];
            r.textAlignment = NSTextAlignmentCenter;
            r.layer.zPosition = 2.0;
            r.hidden = YES;
            aSliceRows[i] = r;
            [wheelView addSubview:r];
        }
        aSliceRows[0].font = [UIFont monospacedDigitSystemFontOfSize:IOSTOUCH_WHEEL_AMMO_FONT weight:UIFontWeightSemibold];
        aSliceRows[0].text = @"000";
        ammoRowSize = [aSliceRows[0] sizeThatFits:CGSizeMake(300.0, 300.0)];
        for (int i = 0; i < IOSTOUCH_WHEEL_MAX; i++) {
            UILabel* l = [[UILabel alloc] initWithFrame:CGRectZero];
            l.textAlignment = NSTextAlignmentCenter;
            l.numberOfLines = 2;
            l.adjustsFontSizeToFitWidth = YES; // only in case the fit (fitWheelLabels) is a little off
            l.minimumScaleFactor = 0.8;
            l.layer.zPosition = 2.0;
            l.hidden = YES;
            aSliceLabels[i] = l;
            [wheelView addSubview:l];
        }
        for (int i = 0; i < IOSTOUCH_WHEEL_MAX_GROUPS; i++) {
            UILabel* l = [[UILabel alloc] initWithFrame:CGRectZero];
            l.textAlignment = NSTextAlignmentCenter;
            l.font = [UIFont boldSystemFontOfSize:12];
            l.numberOfLines = 2;
            l.layer.zPosition = 2.0;
            l.hidden = YES;
            aGroupLabels[i] = l;
            [wheelView addSubview:l];
        }
        wheelTitle = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 100, 24)];
        wheelTitle.textAlignment = NSTextAlignmentCenter;
        wheelTitle.font = [UIFont boldSystemFontOfSize:17];
        wheelTitle.adjustsFontSizeToFitWidth = YES;
        wheelTitle.minimumScaleFactor = IOSTOUCH_WHEEL_TITLE_MIN; // (longer weapon names: two lines, setWheelTitle)
        wheelTitle.layer.zPosition = 2.0;
        [wheelView addSubview:wheelTitle];
        wheelHint = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 100, 14)];
        wheelHint.textAlignment = NSTextAlignmentCenter;
        wheelHint.font = [UIFont systemFontOfSize:10 weight:UIFontWeightSemibold];
        wheelHint.textColor = [UIColor colorWithWhite:0.8 alpha:1.0];
        wheelHint.adjustsFontSizeToFitWidth = YES;
        wheelHint.minimumScaleFactor = 0.8;
        wheelHint.layer.zPosition = 2.0;
        [wheelView addSubview:wheelHint];
        wheelCancelLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 80, 14)];
        wheelCancelLabel.textAlignment = NSTextAlignmentCenter;
        wheelCancelLabel.font = [UIFont systemFontOfSize:9 weight:UIFontWeightSemibold];
        wheelCancelLabel.textColor = [UIColor colorWithWhite:0.59 alpha:1.0];
        wheelCancelLabel.text = @"cancel";
        wheelCancelLabel.layer.zPosition = 2.0;
        [wheelView addSubview:wheelCancelLabel];
        // The weapon wheel's glass look (shown while it has its pictures:
        // layoutWheel): what is under the disc frosted, a light rim round it,
        // the middle's own darker disc; each slice's picture, the middle's
        // picture and ammo count over the slices
        wheelFrost = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]];
        wheelFrost.frame = wheelView.bounds;
        wheelFrost.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        wheelFrost.userInteractionEnabled = NO;
        wheelFrost.layer.zPosition = -1.0;
        wheelFrost.layer.mask = [CAShapeLayer layer];
        wheelFrost.hidden = YES;
        [wheelView addSubview:wheelFrost];
        wheelRim = [CAShapeLayer layer];
        wheelRim.fillColor = [UIColor clearColor].CGColor;
        wheelRim.hidden = YES;
        [wheelView.layer addSublayer:wheelRim];
        wheelInnerDisc = [CAShapeLayer layer];
        wheelInnerDisc.zPosition = 1.5;
        wheelInnerDisc.hidden = YES;
        [wheelView.layer addSublayer:wheelInnerDisc];
        for (int i = 0; i < IOSTOUCH_WHEEL_MAX; i++) {
            CALayer* pl = [CALayer layer];
            pl.zPosition = 2.0;
            pl.contentsGravity = kCAGravityResize;
            pl.hidden = YES;
            aSlicePic[i] = pl;
            [wheelView.layer addSublayer:pl];
        }
        wheelCentrePic = [CALayer layer];
        wheelCentrePic.zPosition = 2.0;
        wheelCentrePic.contentsGravity = kCAGravityResize;
        wheelCentrePic.hidden = YES;
        [wheelView.layer addSublayer:wheelCentrePic];
        wheelAmmo = [[UILabel alloc] initWithFrame:CGRectZero];
        wheelAmmo.textAlignment = NSTextAlignmentCenter;
        wheelAmmo.layer.zPosition = 2.0;
        wheelAmmo.hidden = YES;
        [wheelView addSubview:wheelAmmo];
        // The saber wheel's parts beside the ring (laid out as it opens: layoutSaberChips)
        for (int i = 0; i < IOSTOUCH_NUM_CHIPS; i++) {
            const int bCard = i == IOSTOUCH_CHIP_CARD_R || i == IOSTOUCH_CHIP_CARD_L || i == IOSTOUCH_CHIP_PLUS;
            const int bWide = bCard || i == IOSTOUCH_CHIP_SAMECOLOUR || i == IOSTOUCH_CHIP_SAMEHILT;
            UILabel* l = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, bWide ? IOSTOUCH_SABER_CARD_W : IOSTOUCH_SABER_CHIP_W,
                                                                   bCard ? IOSTOUCH_SABER_CARD_H : IOSTOUCH_SABER_CHIP_H)];
            l.text = i == IOSTOUCH_CHIP_EQUIP ? @"EQUIP" : i == IOSTOUCH_CHIP_LOOK ? @"REFORGED" : @"";
            l.textAlignment = NSTextAlignmentCenter;
            l.font = [UIFont boldSystemFontOfSize:11];
            l.textColor = [UIColor whiteColor];
            l.backgroundColor = i == IOSTOUCH_CHIP_PLUS ? [UIColor clearColor] : [UIColor colorWithWhite:0.0 alpha:bCard ? 0.59 : 0.55];
            l.layer.cornerRadius = bCard ? 12.0 : IOSTOUCH_SABER_CHIP_H * 0.5;
            l.clipsToBounds = YES;
            l.layer.zPosition = 2.0;
            l.hidden = YES;
            aSaberChips[i] = l;
            [wheelView addSubview:l];
        }
        {
            // the switches: the name on the left, a small on/off switch on the right
            const int aSw[5] = { IOSTOUCH_CHIP_SHAPE, IOSTOUCH_CHIP_AUTO, IOSTOUCH_CHIP_THROW, IOSTOUCH_CHIP_SAMECOLOUR, IOSTOUCH_CHIP_SAMEHILT };
            NSString* aSwText[5] = { @"FILM", @"AUTO\nOPEN", @"SABER\nTHROW", @"SAME COLOR", @"SAME HILT" };
            for (int k = 0; k < 5; k++) {
                UILabel* c = aSaberChips[aSw[k]];
                const CGFloat w = c.bounds.size.width;
                const int bTwoLines = [aSwText[k] rangeOfString:@"\n"].location != NSNotFound;
                const CGFloat x0 = 4.0 + (bTwoLines ? IOSTOUCH_SWITCH_INSET2 : 0.0);
                UILabel* name = [[UILabel alloc] initWithFrame:CGRectMake(x0, 0.0, w - 9.0 - x0 - IOSTOUCH_SWITCH_W, IOSTOUCH_SABER_CHIP_H)];
                name.text = aSwText[k];
                name.numberOfLines = bTwoLines ? 2 : 1;
                name.textAlignment = NSTextAlignmentCenter;
                name.font = [UIFont boldSystemFontOfSize:10];
                name.adjustsFontSizeToFitWidth = YES;
                name.minimumScaleFactor = 0.8;
                if (bTwoLines) IOSTouch_FitWidth(name, 10.0, name.bounds.size.width); // (SABER THROW condensed)
                name.textColor = [UIColor whiteColor];
                [c addSubview:name];
                UIView* track = [[UIView alloc] initWithFrame:CGRectMake(w - 7.0 - IOSTOUCH_SWITCH_W, (IOSTOUCH_SABER_CHIP_H - IOSTOUCH_SWITCH_H) * 0.5,
                                                                         IOSTOUCH_SWITCH_W, IOSTOUCH_SWITCH_H)];
                track.layer.cornerRadius = IOSTOUCH_SWITCH_H * 0.5;
                track.layer.borderWidth = 1.0;
                [c addSubview:track];
                UIView* knob = [[UIView alloc] initWithFrame:CGRectMake(0.0, 0.0, IOSTOUCH_SWITCH_H - 4.0, IOSTOUCH_SWITCH_H - 4.0)];
                knob.layer.cornerRadius = (IOSTOUCH_SWITCH_H - 4.0) * 0.5;
                [track addSubview:knob];
                aSwitchName[aSw[k]] = name;
                aSwitchTrack[aSw[k]] = track;
                aSwitchKnob[aSw[k]] = knob;
            }
        }
        for (int k = 0; k < 2; k++) {
            // a hand's card: its name at the top left; its colours (a dot and
            // a name, or two: laid out with the hilt); its HILT button
            UILabel* c = aSaberChips[k ? IOSTOUCH_CHIP_CARD_L : IOSTOUCH_CHIP_CARD_R];
            UILabel* name = [[UILabel alloc] initWithFrame:CGRectMake(10.0, 5.0, IOSTOUCH_SABER_CARD_W - (k ? IOSTOUCH_SABER_CLOSE_W : 20.0) - 10.0, 14.0)];
            name.text = k ? @"LEFT" : @"RIGHT";
            name.font = [UIFont boldSystemFontOfSize:11];
            name.textColor = [UIColor whiteColor];
            [c addSubview:name];
            aCardName[k] = name;
            UIView* link = [[UIView alloc] initWithFrame:CGRectZero];
            [c addSubview:link];
            aCardLink[k] = link;
            for (int b = 0; b < 2; b++) {
                UIView* dot = [[UIView alloc] initWithFrame:CGRectZero];
                dot.layer.borderWidth = 0.8;
                dot.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.75].CGColor;
                [c addSubview:dot];
                aCardDot[k][b] = dot;
                UILabel* cn = [[UILabel alloc] initWithFrame:CGRectZero];
                cn.adjustsFontSizeToFitWidth = YES;
                [c addSubview:cn];
                aCardColour[k][b] = cn;
            }
            UIView* ring = [[UIView alloc] initWithFrame:CGRectZero];
            ring.layer.borderWidth = 1.6;
            ring.layer.borderColor = [UIColor colorWithRed:1.0 green:0.85 blue:0.3 alpha:1.0].CGColor;
            [c addSubview:ring];
            aCardRing[k] = ring;
            UIView* hilt = [[UIView alloc] initWithFrame:CGRectMake(IOSTOUCH_SABER_HILT_X, IOSTOUCH_SABER_HILT_Y, IOSTOUCH_SABER_HILT_W, IOSTOUCH_SABER_HILT_H)];
            hilt.layer.cornerRadius = IOSTOUCH_SABER_HILT_H * 0.5;
            hilt.layer.borderWidth = 1.5;
            hilt.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.5].CGColor;
            hilt.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.1];
            [c addSubview:hilt];
            aCardHilt[k] = hilt;
            UILabel* hw = [[UILabel alloc] initWithFrame:CGRectZero];
            hw.text = @"HILT";
            hw.font = [UIFont boldSystemFontOfSize:8];
            hw.textColor = [UIColor colorWithRed:190.0 / 255.0 green:196.0 / 255.0 blue:204.0 / 255.0 alpha:1.0];
            [hilt addSubview:hw];
            aCardHiltWord[k] = hw;
            UILabel* hn = [[UILabel alloc] initWithFrame:CGRectZero];
            hn.font = [UIFont boldSystemFontOfSize:11];
            hn.textColor = [UIColor whiteColor];
            [hilt addSubview:hn];
            aCardHiltName[k] = hn;
            CAShapeLayer* arrow = [CAShapeLayer layer];
            arrow.frame = hilt.bounds;
            arrow.fillColor = [UIColor clearColor].CGColor;
            arrow.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.92].CGColor;
            arrow.lineWidth = 1.6;
            arrow.lineCap = kCALineCapRound;
            arrow.lineJoin = kCALineJoinRound;
            [hilt.layer addSublayer:arrow];
            aCardHiltArrow[k] = arrow;
        }
        {
            // the LEFT card's x (back to one saber): a small circle at its top right
            UIView* x = [[UIView alloc] initWithFrame:CGRectMake(IOSTOUCH_SABER_CARD_W - 26.0, 4.0, 20.0, 20.0)];
            x.layer.cornerRadius = 10.0;
            x.layer.borderWidth = 1.0;
            x.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.51].CGColor;
            x.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
            CAShapeLayer* cross = [CAShapeLayer layer];
            cross.frame = x.bounds;
            UIBezierPath* xp = [UIBezierPath bezierPath];
            [xp moveToPoint:CGPointMake(10.0 - 3.6, 10.0 - 3.6)];
            [xp addLineToPoint:CGPointMake(10.0 + 3.6, 10.0 + 3.6)];
            [xp moveToPoint:CGPointMake(10.0 - 3.6, 10.0 + 3.6)];
            [xp addLineToPoint:CGPointMake(10.0 + 3.6, 10.0 - 3.6)];
            cross.path = xp.CGPath;
            cross.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.92].CGColor;
            cross.lineWidth = 1.7;
            cross.lineCap = kCALineCapRound;
            [x.layer addSublayer:cross];
            [aSaberChips[IOSTOUCH_CHIP_CARD_L] addSubview:x];
            cardClose = x;
        }
        {
            // "+ 2ND SABER": a dashed outline, a + and its words
            UILabel* c = aSaberChips[IOSTOUCH_CHIP_PLUS];
            plusEdge = [CAShapeLayer layer];
            plusEdge.frame = c.bounds;
            plusEdge.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(c.bounds, 0.75, 0.75) cornerRadius:12.0].CGPath;
            plusEdge.fillColor = [UIColor colorWithWhite:0.0 alpha:0.32].CGColor;
            plusEdge.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.53].CGColor;
            plusEdge.lineWidth = 1.5;
            plusEdge.lineDashPattern = @[ @5, @4 ];
            [c.layer addSublayer:plusEdge];
            NSString* aText[2] = { @"+", @"2ND SABER" };
            const CGFloat aY[2] = { 28.0, 54.0 }, aPt[2] = { 20.0, 11.0 };
            for (int k = 0; k < 2; k++) {
                UILabel* t = [[UILabel alloc] initWithFrame:CGRectMake(4.0, aY[k] - aPt[k] * 0.75, IOSTOUCH_SABER_CARD_W - 8.0, aPt[k] * 1.5)];
                t.text = aText[k];
                t.textAlignment = NSTextAlignmentCenter;
                t.font = [UIFont boldSystemFontOfSize:aPt[k]];
                t.textColor = [UIColor colorWithWhite:1.0 alpha:0.67];
                [c addSubview:t];
            }
        }
        {
            // RANDOM: a die (three pips, corner to corner) and its name; the
            // hold's ring round its edge, filling clockwise from its top middle
            UILabel* c = aSaberChips[IOSTOUCH_CHIP_RANDOM];
            const CGFloat d = IOSTOUCH_RANDOM_DIE, w = IOSTOUCH_SABER_CHIP_W, h = IOSTOUCH_SABER_CHIP_H;
            UIView* die = [[UIView alloc] initWithFrame:CGRectMake(IOSTOUCH_RANDOM_DIE_X, (h - d) * 0.5, d, d)];
            die.layer.cornerRadius = 3.0;
            die.layer.borderWidth = 1.2;
            die.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.9].CGColor;
            die.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.16];
            for (int k = -1; k <= 1; k++) {
                UIView* pip = [[UIView alloc] initWithFrame:CGRectMake(d * 0.5 + k * 3.2 - 1.3, d * 0.5 - k * 3.2 - 1.3, 2.6, 2.6)];
                pip.layer.cornerRadius = 1.3;
                pip.backgroundColor = [UIColor whiteColor];
                [die addSubview:pip];
            }
            [c addSubview:die];
            const CGFloat x0 = IOSTOUCH_RANDOM_DIE_X + d + 3.0;
            UILabel* name = [[UILabel alloc] initWithFrame:CGRectMake(x0, 0.0, w - x0 - 5.0, h)];
            name.text = @"RANDOM";
            name.textAlignment = NSTextAlignmentCenter;
            name.textColor = [UIColor whiteColor];
            IOSTouch_FitWidth(name, 10.0, name.bounds.size.width); // (condensed where it must be)
            [c addSubview:name];
            const CGFloat r = h * 0.5 - 1.25;
            UIBezierPath* rp = [UIBezierPath bezierPath];
            [rp moveToPoint:CGPointMake(w * 0.5, 1.25)];
            [rp addLineToPoint:CGPointMake(w - h * 0.5, 1.25)];
            [rp addArcWithCenter:CGPointMake(w - h * 0.5, h * 0.5) radius:r startAngle:-M_PI_2 endAngle:M_PI_2 clockwise:YES];
            [rp addLineToPoint:CGPointMake(h * 0.5, h - 1.25)];
            [rp addArcWithCenter:CGPointMake(h * 0.5, h * 0.5) radius:r startAngle:M_PI_2 endAngle:3.0 * M_PI_2 clockwise:YES];
            [rp closePath];
            randomRing = [CAShapeLayer layer];
            randomRing.frame = CGRectMake(0.0, 0.0, w, h);
            randomRing.path = rp.CGPath;
            randomRing.fillColor = [UIColor clearColor].CGColor;
            randomRing.strokeColor = [UIColor colorWithRed:1.0 green:0.85 blue:0.3 alpha:1.0].CGColor;
            randomRing.lineWidth = 2.5;
            randomRing.lineCap = kCALineCapRound;
            randomRing.strokeEnd = 0.0;
            [c.layer addSublayer:randomRing];
        }
        [self addSubview:wheelView];
        wheelLastHot = -1;
        wheelTick = [[UISelectionFeedbackGenerator alloc] init];

        // MOVE BUTTONS: each button's normal radius and size; its ring for
        // the editor (dashed, just inside its edge; picked, solid gold); the
        // bar; the tray's BUTTONS, whole
        moveThump = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
        for (int i = 0; i < BTN_MOVE_COUNT; i++) {
            const CGFloat r = iosTouch_aButtons[i].radius;
            iosTouch_aBaseRadius[i] = (float)r;
            iosTouch_aMoveSize[i] = 1.0f;
            aDrawnSize[i] = 1.0;
            CAShapeLayer* ring = [CAShapeLayer layer];
            ring.frame = CGRectMake(0, 0, 2 * r, 2 * r);
            // (on the button's own edge, the same circle for every button:
            // the pictures with no round of their own too)
            ring.path = [UIBezierPath bezierPathWithArcCenter:CGPointMake(r, r) radius:r - 1.75 startAngle:0.0 endAngle:2.0 * M_PI clockwise:YES].CGPath;
            ring.fillColor = [UIColor clearColor].CGColor;
            ring.hidden = YES;
            [aButtonViews[i].layer addSublayer:ring];
            aMoveRings[i] = ring;
        }
        // (the HUD's gauges: an outline each where the game draws it, its
        // name inside; under the buttons, so one over it is picked first)
        for (int k = 0; k < IOSHUDGAUGE_COUNT; k++) {
            UIView* box = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 60, 60)];
            box.userInteractionEnabled = NO;
            box.backgroundColor = [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:0.10];
            box.layer.cornerRadius = 10.0;
            box.hidden = YES;
            CAShapeLayer* ring = [CAShapeLayer layer];
            ring.fillColor = [UIColor clearColor].CGColor;
            [box.layer addSublayer:ring];
            UILabel* name = IOSTOUCH_AUTORELEASE([[UILabel alloc] initWithFrame:CGRectMake(0, 4, 60, 14)]);
            name.text = [NSString stringWithUTF8String:iosTouch_aGaugeTitles[k]];
            name.font = [UIFont systemFontOfSize:10 weight:UIFontWeightHeavy];
            name.textColor = [UIColor colorWithWhite:1.0 alpha:0.9];
            name.textAlignment = NSTextAlignmentCenter;
            name.autoresizingMask = UIViewAutoresizingFlexibleWidth;
            name.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.7];
            name.shadowOffset = CGSizeMake(0, 1);
            [box addSubview:name];
            [self insertSubview:box belowSubview:aButtonViews[0]];
            aGaugeBox[k] = box;
            aGaugeRing[k] = ring;
        }
        [self refreshMoveRings];
        [self makeMoveBar];
        {
            UILabel* l = aButtonViews[BTN_TRAYBUTTONS];
            const CGFloat r = iosTouch_aButtons[BTN_TRAYBUTTONS].radius;
            CGFloat f = IOSTouch_FontSize(iosTouch_aButtons[BTN_TRAYBUTTONS].label, r);
            const CGFloat w = [@"BUTTONS" sizeWithAttributes:@{ NSFontAttributeName: [UIFont boldSystemFontOfSize:f] }].width;
            if (w > 2.0 * r * 0.84) f = floor(f * 2.0 * r * 0.84 / w * 10.0) / 10.0;
            l.font = [UIFont boldSystemFontOfSize:f];
            l.adjustsFontSizeToFitWidth = NO;
            l.lineBreakMode = NSLineBreakByWordWrapping;
        }
        for (int i = 0; i < IOSGAME_NUM_SWITCHES; i++) aCheatRowShown[i] = -1;

        [self refreshButtonLooks];
    }
    return self;
}

// The gauge the buttons round FIRE keep clear of, as the layout sees it (the
// right one; swapped, the left one mirrored across a screen W wide, as the
// buttons are laid out on the right and then mirrored)
static int iosTouch_LayoutGaugeRect(CGFloat W, float g[4])
{
    if (!iosHudGauge_Shows(IOSHUDGAUGE_RIGHT)) return 0; // (the HUD's pills instead, or none: FIRE keeps clear of them, -layoutSubviews)
    if (!iosTouch_bSwapped) return jkHud_IosGetRightGaugeRectPt(&g[0], &g[1], &g[2], &g[3]);
    float l[4] = { 0, 0, 0, 0 };
    if (!jkHud_IosGetLeftGaugeRectPt(&l[0], &l[1], &l[2], &l[3])) return 0;
    g[0] = (float)W - l[2]; g[1] = l[1]; g[2] = (float)W - l[0]; g[3] = l[3];
    return 1;
}

// The HUD's pills' normal places (iosHudPill_Homes, for the screen as it was
// last laid out: -placePills)
static iosHudGaugeRect_t iosTouch_aPillHome[IOSHUDGAUGE_NUM_PILLS];
static int iosTouch_bPillHomes = 0;

// a HUD piece's normal place (points), 0 if it isn't drawn (the dials only in
// the CLASSIC look, the pills in SPLIT or STRIP)
static int iosTouch_GaugeHome(int k, iosHudGaugeRect_t* pHome)
{
    if (!iosHudGauge_Shows(k)) return 0;
    if (k >= IOSHUDGAUGE_PILL_LEFT) {
        if (!iosTouch_bPillHomes) return 0;
        *pHome = iosTouch_aPillHome[k - IOSHUDGAUGE_PILL_LEFT];
        return 1;
    }
    return k == IOSHUDGAUGE_RIGHT ? jkHud_IosGetRightGaugeRectPt(&pHome->x0, &pHome->y0, &pHome->x1, &pHome->y1)
                                  : jkHud_IosGetLeftGaugeRectPt(&pHome->x0, &pHome->y0, &pHome->x1, &pHome->y1);
}

// where a HUD piece is drawn now (as the game draws it: iosHudGauge_Place), 0 if it isn't
static int iosTouch_GaugeRect(int k, CGRect* pRect)
{
    iosHudGaugeRect_t home, at;
    if (!iosTouch_GaugeHome(k, &home)) return 0;
    iosHudGauge_Place(k, &home, iosTouch_aGaugeSize[k], iosTouch_aGaugeDy[k], iosHudGauge_Top(), &at);
    *pRect = CGRectMake(at.x0, at.y0, at.x1 - at.x0, at.y1 - at.y0);
    return pRect->size.width > 0.0 && pRect->size.height > 0.0;
}

// FIRE and the buttons on its arc (circles at x, y, radius r) kept clear of
// the HUD's pills: lifted until they are 14 pt above the one under them (SPLIT:
// always, the pill on FIRE's side; STRIP: only where they would come over it
// or within 14 pt of it); the lift FIRE needs, 0 none
static CGFloat iosTouch_PillLift(CGFloat W, const CGFloat* x, const CGFloat* y, const CGFloat* r, int n)
{
    const int look = iosHudGauge_Look();
    if (look != IOSHUDLOOK_SPLIT && look != IOSHUDLOOK_STRIP) return 0.0;
    // (laid out on the right and mirrored when swapped: the pill on that side, mirrored too)
    const int piece = look == IOSHUDLOOK_STRIP ? IOSHUDGAUGE_PILL_STRIP : iosTouch_bSwapped ? IOSHUDGAUGE_PILL_LEFT : IOSHUDGAUGE_PILL_RIGHT;
    CGRect p;
    if (!iosTouch_GaugeRect(piece, &p)) return 0.0;
    if (iosTouch_bSwapped) p.origin.x = W - CGRectGetMaxX(p);
    const CGFloat gap = 14.0;
    CGFloat lift = 0.0;
    for (int i = 0; i < n; i++) {
        if (look == IOSHUDLOOK_STRIP && (x[i] + r[i] <= p.origin.x - gap || x[i] - r[i] >= CGRectGetMaxX(p) + gap)) continue;
        lift = MAX(lift, y[i] + r[i] - (p.origin.y - gap));
    }
    return lift;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGRect b = self.bounds;
    CGFloat W = b.size.width, H = b.size.height;
    UIEdgeInsets in = UIEdgeInsetsZero;
    if (@available(iOS 11.0, *)) {
        in = self.safeAreaInsets;
    }
    CGFloat left = MAX(in.left, 8.0);
    CGFloat right = W - MAX(in.right, 8.0);
    CGFloat top = MAX(in.top, 8.0);
    CGFloat bottom = H - MAX(in.bottom, 8.0);

    // (MOVE BUTTONS: laid out at their normal sizes, then moved and sized: -applyMoves)
    for (int i = 0; i < BTN_MOVE_COUNT; i++) {
        if (iosTouch_aBaseRadius[i] > 0.0f) iosTouch_aButtons[i].radius = iosTouch_aBaseRadius[i];
    }

    // Where the HUD's right (ammo/force) gauge is (swapped: the left one,
    // mirrored); iosTouch_Update re-runs this layout whenever it moves
    float g[4] = {0, 0, 0, 0};
    iosTouch_bLayoutGauge = iosTouch_LayoutGaugeRect(W, g);
    memcpy(iosTouch_aLayoutGauge, g, sizeof(g));

    // FIRE in the corner, left of the gauge. right - 76 clears it on notched
    // iPhones; where it is wider in points (no side insets: Home-button
    // iPhones, iPads) FIRE moves left of it.
    const CGFloat FR = iosTouch_aButtons[BTN_FIRE].radius;
    CGFloat fireX = right - 76;
    if (iosTouch_bLayoutGauge && fireX + FR + 4 > g[0]) {
        fireX = g[0] - FR - 4;
    }
    CGPoint fire = CGPointMake(fireX, bottom - 58);
    iosTouch_aButtons[BTN_FIRE].x = fire.x;
    iosTouch_aButtons[BTN_FIRE].y = fire.y;

    // DUCK, ACT and JUMP on an arc around FIRE (angles counter-clockwise from
    // pointing right, so 90 is straight up), 45 degrees apart -- which at this
    // radius leaves about IOSTOUCH_CLUSTER_GAP between them
    const CGFloat arc = 115.0;
    const int aArcBtn[3] = { BTN_DUCK, BTN_ACT, BTN_JUMP };
    const CGFloat aArcDeg[3] = { 180.0f, 135.0f, 90.0f };
    for (int i = 0; i < 3; i++) {
        CGFloat rad = aArcDeg[i] * (CGFloat)M_PI / 180.0;
        iosTouch_aButtons[aArcBtn[i]].x = fire.x + arc * cos(rad);
        iosTouch_aButtons[aArcBtn[i]].y = fire.y - arc * sin(rad);
    }
    // (the HUD's pills: FIRE and its arc lifted clear of them, at their sizes as
    // kept for this screen -- MOVE BUTTONS' are only read in -applyMoves, so
    // they are read here first)
    [self loadMoves];
    [self placePills];
    {
        const int aLift[4] = { BTN_FIRE, BTN_DUCK, BTN_ACT, BTN_JUMP };
        CGFloat lx[4], ly[4], lr[4];
        for (int i = 0; i < 4; i++) {
            const int bi = aLift[i];
            lx[i] = iosTouch_aButtons[bi].x + iosTouch_aMoveX[bi]; // (laid out unswapped: the move as kept)
            ly[i] = iosTouch_aButtons[bi].y + iosTouch_aMoveY[bi];
            lr[i] = iosTouch_aBaseRadius[bi] > 0.0f ? iosTouch_aBaseRadius[bi] * iosTouch_aMoveSize[bi] : iosTouch_aButtons[bi].radius;
        }
        const CGFloat lift = iosTouch_PillLift(W, lx, ly, lr, 4);
        if (lift > 0.0) {
            fire.y -= lift;
            for (int i = 0; i < 4; i++) iosTouch_aButtons[aLift[i]].y -= lift;
        }
    }

    // The camera cutout, when it is on the right, as a capsule along the right
    // edge: the Dynamic Island (side inset ~59-62pt) is ~126x37pt, 11pt in
    // from the edge; a notch (side inset ~44-50pt) is up to ~210x33pt at the
    // edge. The landscape side insets are the same both ways round, so which
    // side it is on comes from the screen's orientation.
    iosTouch_layoutCutoutRight = iosTouch_CutoutMayBeRight(self);
    // (swapped: the buttons round FIRE go on the left, so it's the cutout on
    // the left they keep clear of, mirrored)
    int bCutout = in.right >= 40.0 && (iosTouch_bSwapped ? !iosTouch_layoutCutoutRight : iosTouch_layoutCutoutRight);
    CGFloat cutX = (in.right >= 55.0) ? W - 29.5 : W - 16.5;
    CGFloat cutR = (in.right >= 55.0) ? 18.5 : 16.5;
    CGFloat cutHalf = ((in.right >= 55.0) ? 63.0 : 105.0) - cutR;

    // ALT: up and to the right of FIRE, IOSTOUCH_CLUSTER_GAP from it, as low
    // as it can sit while staying above the ammo gauge, on screen, clear of
    // JUMP and clear of the cutout.
    {
        iosTouchButton* a = &iosTouch_aButtons[BTN_ALT];
        iosTouchButton* j = &iosTouch_aButtons[BTN_JUMP];
        const CGFloat AR = a->radius;
        const CGFloat D = FR + AR + IOSTOUCH_CLUSTER_GAP;
        // If nothing at that distance fits (a short screen with the cutout
        // between the gauge and JUMP, or an iPad's tall gauge), step outwards;
        // failing that, allow ALT closer to JUMP.
        CGPoint best = CGPointMake(fire.x + D * cos(M_PI * 35.0 / 180.0), fire.y - D * sin(M_PI * 35.0 / 180.0));
        int bFound = 0;
        for (int pass = 0; pass < 2 && !bFound; pass++) {
            const CGFloat jumpGap = pass ? 2.0 : 8.0;
            for (int extra = 0; extra <= 80 && !bFound; extra += 2) {
                for (int deg = 10; deg <= 85; deg++) {
                    CGFloat rad = deg * (CGFloat)M_PI / 180.0;
                    CGPoint p = CGPointMake(fire.x + (D + extra) * cos(rad), fire.y - (D + extra) * sin(rad));
                    if (p.x + AR > W - 4 || p.y - AR < top + 60) continue;                    // on screen, below the top row
                    if (iosTouch_bLayoutGauge && p.y + AR > g[1] - 4) continue;               // above the gauge
                    CGFloat dj = sqrt((p.x - j->x) * (p.x - j->x) + (p.y - j->y) * (p.y - j->y));
                    if (dj < AR + j->radius + jumpGap) continue;                               // clear of JUMP
                    if (bCutout && iosTouch_DistToSegment(p, cutX, H * 0.5 - cutHalf, cutX, H * 0.5 + cutHalf) < AR + cutR + 2)
                        continue;                                                              // clear of the cutout
                    best = p;
                    bFound = 1;
                    break;
                }
            }
        }
        // Last resort (e.g. a very large HUD scale on an iPad): never on the
        // gauge's numbers -- lift it above the gauge
        if (!bFound && iosTouch_bLayoutGauge && best.y + AR > g[1] - 4) {
            best.y = MAX(g[1] - 4 - AR, top + 60 + AR);
        }
        a->x = best.x;
        a->y = best.y;
    }

    // Top left: NEXT WPN | LAST WPN | LIGHT, IR, BACTA -- each item keeps its
    // own place whether or not the ones before it are showing
    iosTouch_aButtons[BTN_NEXTWPN].x = left + 24;
    iosTouch_aButtons[BTN_LASTWPN].x = left + 84;
    iosTouch_aButtons[BTN_LIGHT].x = left + 148;
    iosTouch_aButtons[BTN_IR].x = left + 204;
    iosTouch_aButtons[BTN_BACTA].x = left + 260;
    // Top right: SAVE, LOAD, MENU in the corner, 66 pt apart (10 pt
    // between where each takes touches): with both quick holds 0.3 s, that is
    // what keeps a press meant for one off the other (and FORCE, below, keeps
    // at least as far from every top row button)
    iosTouch_aButtons[BTN_QUICKSAVE].x = right - 156;
    iosTouch_aButtons[BTN_QUICKLOAD].x = right - 90;
    iosTouch_aButtons[BTN_MENU].x = right - 24;
    // CAMERA in the middle of the screen (well clear of BACTA and the FPS
    // readout even on the narrowest iPhone, 667 pt)
    iosTouch_aButtons[BTN_CAMERA].x = W * 0.5;
    // SABER, CHEAT and VIEW (those switched on, in that order) between CAMERA
    // and SAVE, evenly: between the burst's count (right of CAMERA) and
    // the FPS readout (left of SAVE), where they leave room (one alone:
    // halfway, at least 4 pt each side; more: at least 8 pt apart). Where
    // they don't: with the burst's count under CAMERA; then with the FPS
    // readout at the bottom of the screen; then both; then with CAMERA
    // moved left. (None switched on: where SABER alone would be.)
    iosTouch_bBurstUnder = 0;
    iosTouch_bFpsBottom = 0;
    {
        iosTouchButton* cam = &iosTouch_aButtons[BTN_CAMERA];
        iosTouchButton* aMid[3] = { &iosTouch_aButtons[BTN_SABER], &iosTouch_aButtons[BTN_CHEAT], &iosTouch_aButtons[BTN_VIEW] };
        const int aShow[3] = { iosTouch_bShowSaber, iosTouch_bShowCheat, iosTouch_bShowView };
        const int n = MAX(aShow[0] + aShow[1] + aShow[2], 1);
        const CGFloat R = aMid[0]->radius, minGap = (n > 1) ? 8.0 : 4.0;
        const CGFloat qsLeft = iosTouch_aButtons[BTN_QUICKSAVE].x - iosTouch_aButtons[BTN_QUICKSAVE].radius;
        // (too many for the room right of CAMERA even with both labels moved,
        // on the narrower screens with all three on: CAMERA moves left as far
        // as it needs, but no nearer the last item button showing, or LAST
        // WPN, than the gap)
        {
            const CGFloat need = n * 2.0 * R + (n + 1) * minGap;
            CGFloat leftRight = iosTouch_aButtons[BTN_LASTWPN].x + iosTouch_aButtons[BTN_LASTWPN].radius;
            const int aItem[3] = { BTN_LIGHT, BTN_IR, BTN_BACTA };
            for (int i = 0; i < 3; i++)
                if (!aButtonViews[aItem[i]].hidden) leftRight = MAX(leftRight, iosTouch_aButtons[aItem[i]].x + iosTouch_aButtons[aItem[i]].radius);
            if (qsLeft - (cam->x + cam->radius) < need)
                cam->x = MAX(qsLeft - need - cam->radius, leftRight + 10.0 + cam->radius);
        }
        const CGFloat camEdge = cam->x + cam->radius;
        const CGFloat burstEdge = camEdge + 20.0 + IOSTOUCH_BURST_LABEL_HALF;
        const CGFloat fpsEdge = right - IOSTOUCH_FPS_LABEL_X - IOSTOUCH_FPS_LABEL_HALF;
        const CGFloat qsEdge = iosTouch_aButtons[BTN_QUICKSAVE].x - iosTouch_aButtons[BTN_QUICKSAVE].radius;
        const CGFloat aLo[4] = { burstEdge, camEdge, burstEdge, camEdge };
        const CGFloat aHi[4] = { fpsEdge, fpsEdge, qsEdge, qsEdge };
        int k = 0;
        while (k < 3 && (aHi[k] - aLo[k] - n * 2.0 * R) / (n + 1) < minGap) k++;
        const int bAny = aShow[0] || aShow[1] || aShow[2];
        iosTouch_bBurstUnder = bAny && (k & 1);
        iosTouch_bFpsBottom = bAny && k >= 2;
        const CGFloat G = (aHi[k] - aLo[k] - n * 2.0 * R) / (n + 1);
        int slot = 0;
        for (int b = 0; b < 3; b++) {
            const int i = aShow[b] ? slot++ : 0; // (one not shown: in the first place, out of the way)
            aMid[b]->x = aLo[k] + G * (i + 1) + R * (2 * i + 1);
        }
    }
    const int aTopRow[] = { BTN_NEXTWPN, BTN_LASTWPN, BTN_LIGHT, BTN_IR, BTN_BACTA,
                            BTN_QUICKSAVE, BTN_QUICKLOAD, BTN_MENU, BTN_CAMERA, BTN_SABER, BTN_CHEAT, BTN_VIEW };
    for (int i = 0; i < IOSTOUCH_COUNT(aTopRow); i++) {
        iosTouch_aButtons[aTopRow[i]].y = top + 26;
    }

    // FORCE: right of JUMP and above ALT, out of the way of aiming -- on the
    // circle IOSTOUCH_CLUSTER_GAP out from JUMP, as far round towards pointing
    // right as it fits on screen, below the top row and clear of ALT, ACT,
    // FIRE, the gauge and the cutout. Where the cutout (or, on smaller
    // screens, ALT) takes that spot it goes higher, over JUMP; failing that,
    // the gaps shrink, and with the smallest it may go on round, over ACT.
    // Wherever it goes, it keeps clear of the top row and of MENU's tray:
    // FORCE is held (Force Jump, Lightning) and SAVE and LOAD go
    // off after a 0.3 s hold, so it is never nearer any top row button than
    // SAVE is to LOAD (10 pt between where each takes touches),
    // and never where MENU's open tray would have to cover it, or come nearer
    // the other buttons round FIRE than it could with FORCE elsewhere
    // (iosTouch_TrayKeysAt).
    {
        iosTouchButton* f = &iosTouch_aButtons[BTN_FORCE];
        iosTouchButton* j = &iosTouch_aButtons[BTN_JUMP];
        iosTouchButton* a = &iosTouch_aButtons[BTN_ALT];
        iosTouchButton* c = &iosTouch_aButtons[BTN_ACT];
        const CGFloat R = f->radius;
        // Pass by pass: the gap (edge to edge) from ALT, ACT, FIRE and JUMP,
        // and how far round from pointing right it looks (180: straight left)
        const CGFloat aGap[] = { IOSTOUCH_CLUSTER_GAP, 20.0, 12.0 };
        const int aMaxDeg[] = { 135, 135, 180 };
        // In every pass, edge to edge from each top row button
        const CGFloat topGap = IOSTOUCH_TOUCH_SLOP + IOSTOUCH_TOUCH_SLOP + 10.0;
        const CGPoint menu = CGPointMake(iosTouch_aButtons[BTN_MENU].x, iosTouch_aButtons[BTN_MENU].y);
        // ...and where MENU's tray can sit as clear of the other buttons round
        // FIRE as it could without FORCE (IOSTOUCH_TRAY_CLEAR, unless they
        // leave it less), and that clear of FORCE
        CGFloat trayFree;
        iosTouch_TrayKeysAt(menu, left, NULL, &trayFree, NULL, IOSTOUCH_TRAY_FORCE_N, IOSTOUCH_TRAY_FORCE_N, 0);
        const CGFloat trayNeed = MIN((CGFloat)IOSTOUCH_TRAY_CLEAR, trayFree);
        // If nothing fits (a very short screen at a large HUD scale, e.g. with
        // Display Zoom): just outside the arc, IOSTOUCH_CLUSTER_GAP from both
        // DUCK and ACT
        iosTouchButton* d = &iosTouch_aButtons[BTN_DUCK];
        CGFloat dist = d->radius + R + IOSTOUCH_CLUSTER_GAP; // DUCK and ACT are the same size
        CGFloat mx = (d->x + c->x) * 0.5, my = (d->y + c->y) * 0.5;
        CGFloat vx = c->x - d->x, vy = c->y - d->y;
        CGFloat L = sqrt(vx * vx + vy * vy);
        CGFloat h = (dist > L * 0.5) ? sqrt(dist * dist - L * L * 0.25) : 0;
        CGFloat px = vy / L, py = -vx / L; // the perpendicular pointing away from FIRE
        if ((mx - fire.x) * px + (my - fire.y) * py < 0) { px = -px; py = -py; }
        CGPoint best = CGPointMake(mx + px * h, my + py * h);
        int bFound = 0;
        for (int pass = 0; pass < IOSTOUCH_COUNT(aGap) && !bFound; pass++) {
            const CGFloat gap = aGap[pass];
            const CGFloat D = j->radius + R + gap;
            for (int deg = 0; deg <= aMaxDeg[pass]; deg++) {
                CGFloat rad = deg * (CGFloat)M_PI / 180.0;
                CGPoint p = CGPointMake(j->x + D * cos(rad), j->y - D * sin(rad));
                if (p.x + R > W - 4 || p.y - R < top + 60) continue;                 // on screen, below the top row
                if (hypot(p.x - a->x, p.y - a->y) < R + a->radius + gap) continue;     // clear of ALT
                if (hypot(p.x - c->x, p.y - c->y) < R + c->radius + gap) continue;     // ACT
                if (hypot(p.x - fire.x, p.y - fire.y) < R + FR + gap) continue;        // FIRE
                if (iosTouch_bLayoutGauge) {                                           // the gauge
                    CGFloat gx = MIN(MAX(p.x, g[0]), g[2]), gy = MIN(MAX(p.y, g[1]), g[3]);
                    if (hypot(p.x - gx, p.y - gy) < R + 4) continue;
                }
                if (bCutout && iosTouch_DistToSegment(p, cutX, H * 0.5 - cutHalf, cutX, H * 0.5 + cutHalf) < R + cutR + 2)
                    continue;                                                          // the cutout
                int bNearTop = 0;                                                      // the top row
                for (int t = 0; t < IOSTOUCH_COUNT(aTopRow); t++) {
                    iosTouchButton* q = &iosTouch_aButtons[aTopRow[t]];
                    const CGFloat qx = iosTouch_bSwapped ? W - q->x : q->x;              // (swapped: the left end, mirrored)
                    if (hypot(p.x - qx, p.y - q->y) < R + q->radius + topGap) bNearTop = 1;
                }
                if (bNearTop) continue;
                if (!iosTouch_bSwapped) {                                              // MENU's tray (swapped: FORCE is on the other side)
                    CGFloat trayClear, trayForce;
                    iosTouch_TrayKeysAt(menu, left, &p, &trayClear, &trayForce, IOSTOUCH_TRAY_FORCE_N, IOSTOUCH_TRAY_FORCE_N, 0);
                    if (trayClear < trayNeed || trayForce < IOSTOUCH_TRAY_CLEAR) continue;
                }
                best = p;
                bFound = 1;
                break;
            }
        }
        f->x = best.x;
        f->y = best.y;
    }
    // Swapped: FIRE and its buttons mirrored to the left, as laid out
    if (iosTouch_bSwapped) {
        for (int i = BTN_FIRE; i <= BTN_FORCE; i++) iosTouch_aButtons[i].x = W - iosTouch_aButtons[i].x;
    }

    // MENU's tray: a row just under the corner -- GYRO, FPS, the camera
    // switch and the keyboard, right below MENU (a held thumb slides straight down onto it).
    // Where the buttons round FIRE reach up into that corner (FORCE, on a
    // smaller screen with the cutout on the right; any of them with Display
    // Zoom or a large HUD scale) the row moves left until its backing is
    // IOSTOUCH_TRAY_CLEAR clear of all of them, never off the left of the
    // screen (iosTouch_TrayKeysAt); FORCE's placement above makes sure FORCE
    // never stops it, unless FORCE fell back to its last resort. (While open,
    // the tray is on top and takes its own touches.) Where one row would run
    // off the left, or can't keep clear of them, it takes two rows
    // (iosTouch_TrayPlace).
    {
        iosTouchButton* m = &iosTouch_aButtons[BTN_MENU];
        iosTouchButton* f = &iosTouch_aButtons[BTN_FORCE];
        int topN;
        CGPoint k = iosTouch_TrayPlace(CGPointMake(m->x, m->y), left, CGPointMake(f->x, f->y), iosTouch_bSwapped, &topN);
        // (LEVEL, while sithewok is on, right of the cheat switch; otherwise
        // the row closes up, from the keyboard leftwards, as it always was)
        // (two rows: the second under the top row's end away from FIRE)
        const int n = iosTouch_TrayFromRight(BTN_TRAY_FIRST) + 1;
        iosTouch_numTrayRows = topN < n ? 2 : 1;
        UIView* aBack[2] = { trayBack, trayBack2 };
        for (int r = 0; r < 2; r++) {
            const CGFloat len = IOSTOUCH_TRAY_STEP * ((r == 0 ? topN : n - topN) - 1);
            const CGFloat len0 = IOSTOUCH_TRAY_STEP * (topN - 1);
            CGFloat* row = iosTouch_aTrayRow[r];
            row[0] = (r == 0 || iosTouch_bSwapped) ? k.x - len : k.x - len0;
            row[1] = row[0] + len;
            row[2] = k.y + 52 * r;
            aBack[r].frame = CGRectMake(row[0] - 26, row[2] - 26, len + 52, 52);
        }
        for (int i = BTN_TRAY_FIRST; i <= BTN_TRAY_LAST; i++) {
            const int place = n - 1 - iosTouch_TrayFromRight(i); // (from the left)
            const int r = place >= topN;
            iosTouch_aButtons[i].x = iosTouch_aTrayRow[r][0] + IOSTOUCH_TRAY_STEP * (r ? place - topN : place);
            iosTouch_aButtons[i].y = iosTouch_aTrayRow[r][2];
        }
        trayBack2.hidden = !iosTouch_bTrayOpen || iosTouch_numTrayRows < 2;
    }
    // The rows under the tray, each centred under the button that opens it
    // (kept on screen): the gyro options under GYRO and the camera options
    // under the camera switch, a row down from the tray (its second row, if
    // it has two); the photo kinds under PHOTO, a row further
    const CGFloat trayLastY = iosTouch_aTrayRow[iosTouch_numTrayRows - 1][2];
    {
        const int aFirst[3] = { BTN_GYROOPT_FIRST, BTN_CAMROW_FIRST, BTN_CAMOPT_FIRST };
        const int aLast[3] = { BTN_GYROOPT_LAST, BTN_CAMROW_LAST, BTN_CAMOPT_LAST };
        const int aUnder[3] = { BTN_TRAYGYRO, BTN_TRAYCAM, BTN_CAMROW_PHOTO };
        UIView* aRowBack[3] = { gyroOptBack, camRowBack, camOptBack };
        for (int k = 0; k < 3; k++) {
            iosTouchButton* c = &iosTouch_aButtons[aUnder[k]]; // (PHOTO is laid out by the time its row is)
            const int num = aLast[k] - aFirst[k] + 1;
            const CGFloat len = IOSTOUCH_TRAY_STEP * (num - 1);
            CGFloat x0 = c->x - len * 0.5;
            x0 = MIN(x0, right - 26 - len);
            x0 = MAX(x0, left + 26);
            CGFloat y = (k < 2 ? trayLastY : c->y) + 52;
            for (int i = aFirst[k]; i <= aLast[k]; i++) {
                iosTouch_aButtons[i].x = x0 + IOSTOUCH_TRAY_STEP * (i - aFirst[k]);
                iosTouch_aButtons[i].y = y;
            }
            aRowBack[k].frame = CGRectMake(x0 - 26, y - 26, len + 52, 52);
        }
    }
    // BUTTONS' panel: centred under BUTTONS (kept on screen), its top where
    // a row under the tray starts
    {
        const CGFloat w = IOSTOUCH_OPACITY_W, h = IOSTOUCH_OPACITY_H;
        const CGFloat cx = MAX(MIN(iosTouch_aButtons[BTN_TRAYBUTTONS].x, right - w * 0.5), left + w * 0.5);
        opacityBack.frame = CGRectMake(round(cx - w * 0.5), round(trayLastY + 52 - 22.0), w, h);
        // (HUD's under HUD, likewise, as tall as its rows shown)
        const CGFloat hw = IOSTOUCH_HUD_W, hh = iosTouch_HudPanelH();
        const CGFloat hx = MAX(MIN(iosTouch_aButtons[BTN_TRAYHUD].x, right - hw * 0.5), left + hw * 0.5);
        hudBack.frame = CGRectMake(round(hx - hw * 0.5), round(trayLastY + 52 - 22.0), hw, hh);
    }
    // FORCE WHEEL by FORCE, under the right thumb with it. Every place round
    // FORCE is weighed (rings out from it, from straight up round towards the
    // middle of the screen and down that side, then round the other way):
    // IOSTOUCH_WHEEL_BTN_FORCE_GAP_ROOMY edge to edge from FORCE at the nearest
    // where that fits comfortably, else IOSTOUCH_WHEEL_BTN_FORCE_GAP (below),
    // IOSTOUCH_WHEEL_BTN_GAP from the other buttons round FIRE; on screen, on
    // the right thumb's half, clear of the top row (as far as FORCE is), the
    // gauge, the cutout and the open wheel (whose slices a thumb dragged onto
    // them picks). Of those, the best is beside FORCE (no further out than
    // IOSTOUCH_WHEEL_BTN_NEAR), then a little further, then anywhere; at the
    // same reach, the one that costs the game's top message line the least
    // width (the band under the top row, as the buttons round FIRE leave it:
    // none, wherever there is such a place; a loss of up to
    // IOSTOUCH_WHEEL_BTN_SMALL_LOSS a side counts as none if it keeps clear of
    // the tray), then one clear of MENU's tray and the rows and slider that
    // open under it (as laid out: they don't move for it; else it hides while
    // the tray is open), then the nearest, then the first in that order.
    // With none (the smallest screens, with Display Zoom), the same allowing
    // the open wheel's place, then the left half; as the last resort, just
    // left of FORCE. (Swapped: worked out as if not, then mirrored, as the
    // buttons round FIRE are.)
    {
        iosTouchButton* w = &iosTouch_aButtons[BTN_WHEEL];
        iosTouchButton* f = &iosTouch_aButtons[BTN_FORCE];
        const CGFloat R = w->radius, topGap = IOSTOUCH_TOUCH_SLOP + IOSTOUCH_TOUCH_SLOP + 10.0;
        UIView* aUnderTray[5] = { gyroOptBack, camRowBack, camOptBack, opacityBack, hudBack };
        CGFloat wheelR1;
        const CGPoint wc = iosTouch_WheelPlace(left, right, top, bottom, &wheelR1);
        // (everything as seen unswapped: x mirrored when swapped)
#define IOSTOUCH_UX(x) (iosTouch_bSwapped ? W - (x) : (x))
        const CGFloat fx = IOSTOUCH_UX(f->x), fy = f->y, wcx = IOSTOUCH_UX(wc.x);
        // (the message line: how far either way from the middle the buttons
        // round FIRE let it reach, in the band it may take under the top row)
        const CGFloat textBand = top + 26 + iosTouch_aButtons[BTN_MENU].radius + IOSTOUCH_TOPTEXT_GAP + IOSTOUCH_TOPTEXT_DEPTH;
        CGFloat textHalf = MIN(W * 0.5 - (left + IOSTOUCH_TOPTEXT_SIDE), (right - IOSTOUCH_TOPTEXT_SIDE) - W * 0.5);
        for (int i = BTN_FIRE; i <= BTN_FORCE; i++) {
            iosTouchButton* q = &iosTouch_aButtons[i];
            if (q->y - q->radius - IOSTOUCH_TOUCH_SLOP <= textBand) textHalf = MIN(textHalf, fabs(q->x - W * 0.5) - q->radius - IOSTOUCH_TOUCH_SLOP);
        }
        // (tried with IOSTOUCH_WHEEL_BTN_FORCE_GAP_ROOMY from FORCE, then with
        // IOSTOUCH_WHEEL_BTN_FORCE_GAP: the roomier one kept where it costs
        // nothing -- below)
        struct { CGPoint at; CGFloat key0, lost; int bFound, bOverTray, relax; } aTry[2];
        for (int n = 0; n < 2; n++) {
            const CGFloat forceGap = n == 0 ? IOSTOUCH_WHEEL_BTN_FORCE_GAP_ROOMY : IOSTOUCH_WHEEL_BTN_FORCE_GAP;
            CGPoint best = CGPointMake(fx - f->radius - R - forceGap, fy);
            CGFloat bestKey[5] = { 0 };
            int bFound = 0, bestOverTray = 1;
            CGFloat bestLost = 0.0;
            int bDone = 0; // (a place that costs nothing, at the nearest reach there is one: none further on is better)
            int relax = 0;
            for (relax = 0; relax < 3 && !bFound; relax++) { // (0: all; 1: over the open wheel; 2: the left half too)
                for (int extra = 0; extra <= 360 && !bDone; extra += 6) {
                    const int reach = extra <= IOSTOUCH_WHEEL_BTN_NEAR ? 0 : extra <= 60 ? 1 : 2;
                    if (bFound && reach > bestKey[0]) break; // (further out than the best yet)
                    const CGFloat D = f->radius + R + forceGap + extra;
                    for (int k = 0; k <= 360 && !bDone; k += 3) {
                        const int deg = k <= 180 ? 90 + k : 90 - (k - 180);
                        const CGFloat rad = deg * (CGFloat)M_PI / 180.0;
                        const CGPoint p = CGPointMake(fx + D * cos(rad), fy - D * sin(rad));
                        if (p.x - R < left || p.x + R > W - 4 || p.y + R > bottom || p.y - R < top + 60) continue; // on screen, below the top row
                        if (n == 0 && MIN(MIN(p.x - R, W - (p.x + R)), H - (p.y + R)) < IOSTOUCH_WHEEL_BTN_EDGE_ROOM) continue; // (roomier: off the edges)
                        if (relax < 2 && p.x < W * 0.5) continue;                                          // the right thumb's half
                        if (relax < 1 && hypot(p.x - wcx, p.y - wc.y) < wheelR1 + IOSTOUCH_WHEEL_POP + 14.0 + R) continue; // the open wheel
                        int bClear = 1;
                        for (int i = BTN_FIRE; i <= BTN_FORCE && bClear; i++) {                               // the buttons round FIRE
                            iosTouchButton* c = &iosTouch_aButtons[i];
                            const CGFloat gap = i == BTN_FORCE ? forceGap : IOSTOUCH_WHEEL_BTN_GAP;
                            if (hypot(p.x - IOSTOUCH_UX(c->x), p.y - c->y) < R + c->radius + gap - 0.01) bClear = 0;
                        }
                        for (int t = 0; t < IOSTOUCH_COUNT(aTopRow) && bClear; t++) {                           // the top row
                            iosTouchButton* q = &iosTouch_aButtons[aTopRow[t]];
                            if (hypot(p.x - IOSTOUCH_UX(q->x), p.y - q->y) < R + q->radius + topGap) bClear = 0;
                        }
                        if (bClear && iosTouch_bLayoutGauge) {                                                 // the gauge
                            const CGFloat gx = MIN(MAX(p.x, g[0]), g[2]), gy = MIN(MAX(p.y, g[1]), g[3]);
                            if (hypot(p.x - gx, p.y - gy) < R + 4) bClear = 0;
                        }
                        if (bClear && bCutout && iosTouch_DistToSegment(p, cutX, H * 0.5 - cutHalf, cutX, H * 0.5 + cutHalf) < R + cutR + 2)
                            bClear = 0;                                                                         // the cutout
                        if (!bClear) continue;
                        int bOverTray = 0;
                        for (int r = 0; r < iosTouch_numTrayRows && !bOverTray; r++) {                        // MENU's tray, as it will open
                            const CGFloat* row = iosTouch_aTrayRow[r];
                            const CGFloat x0 = IOSTOUCH_UX(row[0]), x1 = IOSTOUCH_UX(row[1]);
                            if (iosTouch_DistToSegment(p, MIN(x0, x1), row[2], MAX(x0, x1), row[2]) < 26 + R + IOSTOUCH_TRAY_CLEAR) bOverTray = 1;
                        }
                        for (int u = 0; u < IOSTOUCH_COUNT(aUnderTray) && !bOverTray; u++) {                  // ...the rows under it, OPACITY's slider
                            const CGRect rb = aUnderTray[u].frame;
                            const CGFloat x0 = MIN(IOSTOUCH_UX(CGRectGetMinX(rb)), IOSTOUCH_UX(CGRectGetMaxX(rb)));
                            const CGFloat x1 = MAX(IOSTOUCH_UX(CGRectGetMinX(rb)), IOSTOUCH_UX(CGRectGetMaxX(rb)));
                            const CGFloat qx = MIN(MAX(p.x, x0), x1), qy = MIN(MAX(p.y, CGRectGetMinY(rb)), CGRectGetMaxY(rb));
                            if (hypot(p.x - qx, p.y - qy) < R + IOSTOUCH_TRAY_CLEAR) bOverTray = 1;
                        }
                        const CGFloat lost = (p.y - R - IOSTOUCH_TOUCH_SLOP <= textBand) ? MAX(0.0, textHalf - (fabs(p.x - W * 0.5) - R - IOSTOUCH_TOUCH_SLOP)) : 0.0;
                        // (a loss of IOSTOUCH_WHEEL_BTN_SMALL_LOSS or less weighs less than the tray)
                        const CGFloat key[5] = { reach, lost > IOSTOUCH_WHEEL_BTN_SMALL_LOSS ? round(lost * 0.25) : 0, bOverTray, lost, extra };
                        int bBetter = !bFound;
                        for (int j = 0; j < 5 && !bBetter; j++) {
                            if (key[j] < bestKey[j]) bBetter = 1;
                            if (key[j] != bestKey[j]) break;
                        }
                        if (!bBetter) continue;
                        memcpy(bestKey, key, sizeof bestKey);
                        best = p;
                        bestOverTray = bOverTray;
                        bestLost = lost;
                        bFound = 1;
                        bDone = !key[1] && !key[2] && !key[3];
                    }
                }
            }
            aTry[n].at = best;
            aTry[n].key0 = bestKey[0];
            aTry[n].lost = bestLost;
            aTry[n].bFound = bFound;
            aTry[n].bOverTray = bFound ? bestOverTray : 1;
            aTry[n].relax = relax - 1;
        }
        // The roomier gap where it fits comfortably: beside FORCE with all the
        // rules kept and IOSTOUCH_WHEEL_BTN_EDGE_ROOM or more from the screen's
        // edges (searched so), the message line no narrower and the tray no
        // more in the way than with the closer one; else the closer one
        const int pick = (aTry[0].bFound && aTry[0].relax == 0 && aTry[0].key0 == 0 && aTry[1].bFound
                          && aTry[0].lost <= aTry[1].lost + 0.01 && aTry[0].bOverTray <= aTry[1].bOverTray) ? 0 : 1;
        const CGPoint best = aTry[pick].at;
        iosTouch_wheelBtnTextLost = 2.0 * aTry[pick].lost;
        iosTouch_bWheelBtnUnderTray = aTry[pick].bOverTray;
        w->x = IOSTOUCH_UX(best.x);
        w->y = best.y;
#undef IOSTOUCH_UX
        aButtonViews[BTN_WHEEL].hidden = (iosTouch_bTrayOpen && iosTouch_bWheelBtnUnderTray) && !iosTouch_bMoving;
    }
    // MOVE BUTTONS: the buttons moved and sized from there (MENU's tray, its
    // rows and the places worked out from the others' above stay where the
    // normal places put them); what follows goes by where they are now
    [self applyMoves];
    [self placeVersionLabel];
    burstLabel.center = iosTouch_bBurstUnder
        ? CGPointMake(iosTouch_aButtons[BTN_CAMERA].x, iosTouch_aButtons[BTN_CAMERA].y + iosTouch_aButtons[BTN_CAMERA].radius + 12)
        : CGPointMake(iosTouch_aButtons[BTN_CAMERA].x + iosTouch_aButtons[BTN_CAMERA].radius + 20, iosTouch_aButtons[BTN_CAMERA].y);

    // Action Freeze's X: top right, inside the safe area (clear of the
    // corner and any cutout)
    freezeClose.center = CGPointMake(right - IOSTOUCH_FREEZE_CLOSE_RADIUS - 4, top + IOSTOUCH_FREEZE_CLOSE_RADIUS + 4);

    // The FPS readout where the keyboard button used to be, left of
    // SAVE: the game draws its messages and typing line centred at the top
    fpsLabel.center = iosTouch_bFpsBottom ? CGPointMake(W * 0.5, bottom - 9.0)
                                          : CGPointMake(right - IOSTOUCH_FPS_LABEL_X, top + 26);

    // The game's top message text and typing line (iosTouch_GetTopTextRectPt):
    // just under the top row, centred on the screen, and only as wide as keeps
    // it clear of any other button up near it (FORCE or ALT, on smaller screens)
    // -- and, for while MENU's tray is open, just under the tray (or the row
    // open under it), where the tray doesn't cover it: there, over the
    // widest stretch of game view that no button reaches into, all the way
    // down IOSTOUCH_TOPTEXT_DEPTH (stacked lines too), so that on a short
    // screen it never runs behind FORCE, DUCK or the rest
    for (int k = 0; k < 7; k++) {
        // (k 1..6: just under the tray's backing, or the row's)
        UIView* aUnder[6] = { iosTouch_numTrayRows > 1 ? trayBack2 : trayBack, gyroOptBack, camRowBack, camOptBack, opacityBack, hudBack };
        const CGFloat textTop = k == 0 ? top + 26 + iosTouch_aButtons[BTN_MENU].radius + IOSTOUCH_TOPTEXT_GAP
                                       : CGRectGetMaxY(aUnder[k - 1].frame) + IOSTOUCH_VERSION_H + IOSTOUCH_TOPTEXT_GAP; // (under the version readout)
        CGFloat half = MIN(W * 0.5 - (left + IOSTOUCH_TOPTEXT_SIDE), (right - IOSTOUCH_TOPTEXT_SIDE) - W * 0.5);
        for (int i = 0; i < IOSTOUCH_NUM_BUTTONS; i++) {
            if (iosTouch_IsTrayButton(i) || iosTouch_IsOptButton(i)) continue; // only over the text while open
            int bTopRow = 0;
            for (int t = 0; t < IOSTOUCH_COUNT(aTopRow); t++) {
                if (aTopRow[t] == i) bTopRow = 1;
            }
            if (bTopRow) continue;
            iosTouchButton* q = &iosTouch_aButtons[i];
            if (q->y - q->radius - IOSTOUCH_TOUCH_SLOP > textTop + IOSTOUCH_TOPTEXT_DEPTH) continue;
            half = MIN(half, fabs(q->x - W * 0.5) - q->radius - IOSTOUCH_TOUCH_SLOP);
        }
        half = MAX(half, 60.0);
        CGFloat x0 = W * 0.5 - half, x1 = W * 0.5 + half;
        if (k > 0) {
            // (the free stretches between the buttons reaching into the
            // band; the widest one)
            CGFloat aL[IOSTOUCH_NUM_BUTTONS], aR[IOSTOUCH_NUM_BUTTONS];
            int n = 0;
            for (int i = 0; i < IOSTOUCH_NUM_BUTTONS; i++) {
                if (iosTouch_IsTrayButton(i) || iosTouch_IsOptButton(i)) continue;
                iosTouchButton* q = &iosTouch_aButtons[i];
                const CGFloat reach = q->radius + IOSTOUCH_TOUCH_SLOP;
                if (q->y + reach < textTop || q->y - reach > textTop + IOSTOUCH_TOPTEXT_DEPTH) continue;
                aL[n] = q->x - reach;
                aR[n] = q->x + reach;
                n++;
            }
            const CGFloat lo = left + IOSTOUCH_TOPTEXT_SIDE, hi = right - IOSTOUCH_TOPTEXT_SIDE;
            CGFloat best = -1.0;
            for (int a = -1; a < n; a++) {
                const CGFloat gs = a < 0 ? lo : aR[a]; // a stretch starts at the left edge or a button's right side...
                if (gs < lo || gs > hi) continue;
                CGFloat ge = hi;                      // ...and runs to the nearest button to its right
                int bInside = 0;
                for (int b = 0; b < n; b++) {
                    if (aL[b] < gs + 0.5 && aR[b] > gs + 0.5) bInside = 1;
                    if (aL[b] >= gs) ge = MIN(ge, aL[b]);
                }
                if (bInside || ge - gs <= best) continue;
                best = ge - gs;
                x0 = gs;
                x1 = ge;
            }
        }
        float* pText = k == 0 ? iosTouch_aTopText : iosTouch_aTopTextTray[k - 1];
        pText[0] = textTop;
        pText[1] = x0;
        pText[2] = x1;
        iosTouch_bTopText = 1;
    }

    for (int i = 0; i < IOSTOUCH_NUM_BUTTONS; i++) {
        aButtonViews[i].center = CGPointMake(iosTouch_aButtons[i].x, iosTouch_aButtons[i].y);
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    forceRing.position = CGPointMake(iosTouch_aButtons[BTN_FORCE].x, iosTouch_aButtons[BTN_FORCE].y);
    forceRing.transform = CATransform3DMakeScale(iosTouch_SizeOf(BTN_FORCE), iosTouch_SizeOf(BTN_FORCE), 1.0); // (FORCE's size)
    [CATransaction commit];
    // MOVE BUTTONS' bar: under the top row, in the middle; its line under it
    moveBar.center = CGPointMake(round(W * 0.5), round(top + 26 + 22 + 12 + moveBar.bounds.size.height * 0.5));
    if (iosTouch_bCheatMenu) [self placeCheatMenu]; // (laid out again, under CHEAT)
    if (iosTouch_bWheelOpen) [self layoutWheel];
    if (iosTouch_bPadMasked) [self applyPadMask]; // (the wheel or the FPS readout moved)
}

// Closest button the touch is on (with a little forgiveness), so a touch in the
// gap between two buttons picks the nearer one rather than the first listed.
// The open MENU tray is drawn on top of the rest (on a very short screen it can
// lie over the buttons round FIRE), so its buttons come first: anywhere on its
// backing (which reaches as far round each as that forgiveness does) is on the
// nearest one in that row, the corners between two of them too.
- (int)buttonAt:(CGPoint)p
{
    int best = -1;
    CGFloat bestDist = 0;
    iosTouchButton* l;
    iosTouchButton* r;
    for (int k = 0; k < iosTouch_numTrayRows && iosTouch_bTrayOpen && best < 0; k++) {
        const CGFloat* row = iosTouch_aTrayRow[k];
        if (iosTouch_DistToSegment(p, row[0], row[2], row[1], row[2]) > 26) continue;
        for (int i = BTN_TRAY_FIRST; i <= BTN_TRAY_LAST; i++) {
            if (!iosTouch_TrayShown(i) || fabs(iosTouch_aButtons[i].y - row[2]) > 1.0) continue;
            CGFloat d = fabs(p.x - iosTouch_aButtons[i].x);
            if (best < 0 || d < bestDist) {
                best = i;
                bestDist = d;
            }
        }
    }
    // ...and the rows open under it, likewise
    const int aFirst[3] = { BTN_GYROOPT_FIRST, BTN_CAMROW_FIRST, BTN_CAMOPT_FIRST };
    const int aLast[3] = { BTN_GYROOPT_LAST, BTN_CAMROW_LAST, BTN_CAMOPT_LAST };
    const int aOpen[3] = { iosTouch_optRow == IOSTOUCH_ROW_GYRO, iosTouch_optRow == IOSTOUCH_ROW_CAMERA,
                           iosTouch_optRow == IOSTOUCH_ROW_CAMERA && iosTouch_bKindsOpen };
    for (int k = 0; k < 3 && best < 0; k++) {
        l = &iosTouch_aButtons[aFirst[k]];
        r = &iosTouch_aButtons[aLast[k]];
        if (!aOpen[k] || iosTouch_DistToSegment(p, l->x, l->y, r->x, r->y) > 26) continue;
        for (int i = aFirst[k]; i <= aLast[k]; i++) {
            CGFloat d = fabs(p.x - iosTouch_aButtons[i].x);
            if (best < 0 || d < bestDist) {
                best = i;
                bestDist = d;
            }
        }
    }
    if (best >= 0) return best;
    for (int i = 0; i < IOSTOUCH_NUM_BUTTONS; i++) {
        iosTouchButton* b = &iosTouch_aButtons[i];
        if (aButtonViews[i].hidden) continue; // an item the player doesn't have, or the closed tray
        CGFloat dx = p.x - b->x, dy = p.y - b->y;
        CGFloat d = sqrt(dx * dx + dy * dy);
        if (d <= b->radius + IOSTOUCH_TOUCH_SLOP && (best < 0 || d - b->radius < bestDist)) {
            best = i;
            bestDist = d - b->radius;
        }
    }
    // FORCE WHEEL beside FORCE: a touch near both -- in the gap between them
    // (wider than the two slops, with 16 pt), or on FORCE WHEEL's edge facing
    // FORCE (within the slop of it) -- is FORCE's, so a hurried press on FORCE
    // never changes the power. FORCE WHEEL takes only touches clearly on it
    // there; FORCE's own reach is as ever. (Further apart, as on the smallest
    // screens, each its own.)
    if ((best == BTN_WHEEL || best < 0) && !aButtonViews[BTN_FORCE].hidden && !aButtonViews[BTN_WHEEL].hidden) {
        iosTouchButton* f = &iosTouch_aButtons[BTN_FORCE];
        iosTouchButton* w = &iosTouch_aButtons[BTN_WHEEL];
        const CGFloat gap = hypot(f->x - w->x, f->y - w->y) - f->radius - w->radius;
        const CGFloat dF = hypot(p.x - f->x, p.y - f->y) - f->radius;
        const CGFloat dW = hypot(p.x - w->x, p.y - w->y) - w->radius;
        if (gap <= IOSTOUCH_WHEEL_BTN_FORCE_GAP_ROOMY + IOSTOUCH_WHEEL_BTN_NEAR
            && (best == BTN_WHEEL ? dF <= MAX(gap, 0.0) + IOSTOUCH_TOUCH_SLOP                      // (FORCE WHEEL's near edge)
                                  : dF + dW <= MAX(gap, 0.0) + 2.0 * IOSTOUCH_TOUCH_SLOP)) // (the gap, between their reaches)
            best = BTN_FORCE;
    }
    return best;
}

- (void)hideStick
{
    stickBase.hidden = YES;
    stickKnob.hidden = YES;
    runMarker.hidden = YES;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    runLink.hidden = YES;
    [CATransaction commit];
    iosTouch_bRunMarker = 0;
    iosTouch_bStickRunning = 0;
}

- (void)refreshButtonLooks
{
    int bGyro = iosTouch_GyroAvailable();
    for (int i = 0; i < IOSTOUCH_NUM_BUTTONS; i++) {
        int bHeld = iosTouch_aButtonHeld[i] != 0;
        // A thumb still on MENU after its tray opened lights the tray button it is over
        for (int t = 0; t < IOSTOUCH_MAX_TOUCHES && !bHeld; t++) {
            iosTouchSlot* s = &iosTouch_aSlots[t];
            bHeld = s->touch && s->role == ROLE_BUTTON && s->button == BTN_MENU && s->bFired && s->trayButton == i;
        }
        // (AUTOPLAY's CONTROLS ON: the buttons the autopilot uses, lit)
        if (iosTouch_bAutoplay && i < 32 && (iosTouch_apLit & (1u << i))) bHeld = 1;
        // FORCE WHEEL / NEXT WPN / LAST WPN stays lit above the dimmed screen while its wheel is open
        int bWheel = i == iosTouch_wheelButton && iosTouch_bWheelOpen;
        aButtonViews[i].backgroundColor = bWheel ? [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:0.55]
                                                 : [UIColor colorWithWhite:(bHeld ? 1.0 : 0.0) alpha:(bHeld ? 0.30 : 0.22)];
        // (LIGHT, IR and BACTA as pictures: the item alone, at full strength --
        // off is in the picture itself -- no round behind it, no edge)
        const int bPic = itemPics == 1 && iosTouch_aButtons[i].kind == KIND_ITEM;
        if (bPic || i == BTN_CHEAT) aButtonViews[i].backgroundColor = [UIColor clearColor]; // (CHEAT: the emblem alone)
        // A switched-on item (field light, IR goggles), the open typing line
        // (on MENU and the tray's keyboard), the FPS readout being on (on
        // the tray's FPS) and gyro aiming being on (on the tray's GYRO)
        // stand out in yellow, at full strength
        int bOn = (iosTouch_aButtons[i].kind == KIND_ITEM && aItemActive[i])
                  || ((i == BTN_TRAYKEYS || i == BTN_MENU) && jkHud_bChatOpen)
                  || (i == BTN_TRAYFPS && iosTouch_bShowFps)
                  || (i == BTN_TRAYCAM && iosTouch_bShowCamera)
                  || (i == BTN_TRAYCHEAT && iosTouch_bShowCheat)
                  || (i == BTN_TRAYVIEW && iosTouch_bShowView)
                  || (i == BTN_TRAYRUN && iosGame_IsAlwaysRun())
                  || (i == BTN_TRAYBUTTONS && iosTouch_optRow == IOSTOUCH_ROW_OPACITY)
                  || (i == BTN_TRAYHUD && iosTouch_optRow == IOSTOUCH_ROW_HUD)
                  || (iosTouch_IsCamOptButton(i) && (iosTouch_cameraKinds & iosTouch_aButtons[i].bin))
                  || (i == BTN_CAMROW_PHOTO && iosTouch_bKindsOpen)
                  || (i == BTN_CAMROW_FREEZE && iosTouch_bFreezeOn)
                  || (i == BTN_CAMERA && iosTouch_pBurstTouch)
                  || (i == BTN_TRAYGYRO && bGyro && iosTouch_gyroMode != IOSTOUCH_GYRO_OFF);
        int bTray = iosTouch_IsTrayButton(i) || iosTouch_IsOptButton(i); // only there while open
        CGFloat alpha = (bHeld || bOn || bWheel || bTray || bPic) ? 1.0 : IOSTOUCH_IDLE_ALPHA;
        if (i == BTN_FORCE && bForceLabelSet && !forceLabelName) alpha *= 0.45; // no power to use yet
        if (i == BTN_LASTWPN && !bLastWpnOk && !bHeld && !bWheel) alpha *= 0.45; // no weapon to go back to (lit under a thumb, as its hold opens the wheel)
        if (i == BTN_TRAYGYRO && !bGyro) alpha *= 0.45;                           // no gyro here
        if (i == BTN_TRAYLEVEL && iosGame_NumPickableLevels() <= 0) alpha *= 0.45; // no level can be picked now (multiplayer, not the host)
        if ((i == BTN_GYROOPT_MODE || i == BTN_GYROOPT_SENS) && (!bGyro || iosTouch_gyroMode == IOSTOUCH_GYRO_OFF))
            alpha *= 0.45; // ...or it's off (still set: they apply once it's on)
        // (a selfie shows no buttons; Action Freeze only CAMERA)
        if (iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE || iosTouch_bCinema || (iosTouch_bFreezing && i != BTN_CAMERA)) alpha = 0.0;
        if (iosTouch_SaberWheelHides(i)) alpha = 0.0; // (the saber wheel open: its parts have the room, the top row stays)
        if (i == BTN_TRAYAUTO && iosGame_IsMultiplayer()) alpha *= 0.45; // (single player only)
        if (iosTouch_bAutoplay && (!iosTouch_bApShown || bTray)) alpha = 0.0; // (AUTOPLAY's show: nothing, or the controls as played)
        if (alpha == 0.0 && iosTouch_bAutoplay && [self standsIn:i]) alpha = 1.0; // (...but LIGHT and IR, on, where the game's HUD shows: -standsIn:)
        if (i == BTN_BACTA && bactaGoneAt > 0.0) {
            // (its last tank used: empty a moment, then fading out)
            const CFTimeInterval t = CACurrentMediaTime() - bactaGoneAt - IOSTOUCH_BACTA_EMPTY;
            if (t > 0.0) alpha *= MAX(0.0, 1.0 - t / IOSTOUCH_BACTA_FADE);
        }
        if (!bTray && !bWheel) alpha *= iosTouch_opacity; // (OPACITY: the touch controls; the tray, its rows and an open wheel's button at full)
        if (iosTouch_bMoving && iosTouch_Movable(i)) alpha = iosTouch_bMoveHud ? 0.2 : 1.0; // (MOVE BUTTONS: every button plain to see; the HUD's editor: dimmed, not picked)
        aButtonViews[i].alpha = alpha;
        if (i != BTN_FIRE) {
            aButtonViews[i].layer.borderColor = bOn ? [UIColor colorWithRed:1.0 green:0.85 blue:0.3 alpha:0.95].CGColor
                                                    : [UIColor colorWithWhite:1.0 alpha:0.4].CGColor;
        }
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    forceRing.opacity = iosTouch_SaberWheelHides(BTN_FORCE) ? 0.0 : (bForceRingFull ? 1.0 : (iosTouch_aButtonHeld[BTN_FORCE] ? 1.0 : IOSTOUCH_IDLE_ALPHA)) * iosTouch_opacity;
    if (iosTouch_bAutoplay && !iosTouch_bApShown) forceRing.opacity = 0.0; // (AUTOPLAY's show, nothing shown)
    runTrayChevrons.strokeColor = [UIColor colorWithWhite:1.0 alpha:(iosGame_IsAlwaysRun() ? 1.0 : 0.85)].CGColor;
    // CHEAT's emblem in a quiet red with a soft red glow while the cheat is
    // on; off, white with a soft dark shadow (to stand out on a light
    // scene, as the item pictures do)
    if (iosTouch_bCheatOn) {
        cheatEmblem.fillColor = [UIColor colorWithRed:0.9 green:0.32 blue:0.28 alpha:0.95].CGColor;
        cheatEmblem.shadowColor = [UIColor colorWithRed:0.9 green:0.32 blue:0.28 alpha:1.0].CGColor;
        cheatEmblem.shadowOpacity = 0.85;
        cheatEmblem.shadowRadius = 5.0;
        cheatEmblem.shadowOffset = CGSizeZero;
    }
    else {
        cheatEmblem.fillColor = [UIColor colorWithWhite:1.0 alpha:0.85].CGColor;
        cheatEmblem.shadowColor = [UIColor blackColor].CGColor;
        cheatEmblem.shadowOpacity = 0.5;
        cheatEmblem.shadowRadius = 1.6;
        cheatEmblem.shadowOffset = CGSizeMake(0.0, 0.8);
    }
    [CATransaction commit];
}

// The tray's LEVEL pick over for this finger: LEVEL's own label back
// (unless another finger on it is still counting), and the message line
// saying so
- (void)endLevelPick:(iosTouchSlot*)s
{
    // (the count on the message line: the level going, or none)
    if (s->levelPick > 0) {
        char msg[48];
        if (iosTouch_levelToLoad > 0) snprintf(msg, sizeof(msg), "Loading level %d", iosTouch_levelToLoad);
        else snprintf(msg, sizeof(msg), "No level picked");
        iosGame_ShowMessageInPlace(msg);
    }
    s->levelPick = 0;
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        const iosTouchSlot* o = &iosTouch_aSlots[i];
        if (o != s && o->touch && o->role == ROLE_BUTTON && o->levelPick > 0) return;
    }
    aButtonViews[BTN_TRAYLEVEL].text = @"LEVEL";
}

// The tray's LEVEL in its row or not, as the cheat is now (read as the tray
// opens, and while it is open): the row laid out again to close up or make
// room; a count going on it dropped if it goes
- (void)refreshTrayLevel
{
    const int bLevel = iosTouch_WantsTrayLevel() ? 1 : 0;
    if (bLevel != iosTouch_bTrayLevel) {
        iosTouch_bTrayLevel = bLevel;
        if (!bLevel) {
            for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
                iosTouchSlot* s = &iosTouch_aSlots[i];
                if (!s->touch || s->role != ROLE_BUTTON || s->button != BTN_TRAYLEVEL) continue;
                [self endLevelPick:s];
                if (iosTouch_aButtonHeld[BTN_TRAYLEVEL] > 0) iosTouch_aButtonHeld[BTN_TRAYLEVEL]--;
                s->role = ROLE_IGNORED;
            }
            [self setRing:levelRing progress:0.0];
        }
        [self setNeedsLayout];
        [self layoutIfNeeded]; // (at once: the backing and the row with it)
    }
    aButtonViews[BTN_TRAYLEVEL].hidden = !(iosTouch_bTrayOpen && iosTouch_bTrayLevel);
}

- (void)setRing:(CAShapeLayer*)ring progress:(CGFloat)progress
{
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    ring.strokeEnd = progress;
    [CATransaction commit];
}

- (void)updateStickVisual:(iosTouchSlot*)s
{
    stickBase.center = s->origin;
    // the knob follows the thumb, up to the ring -- or sits on the run marker
    stickKnob.center = iosTouch_bStickRunning ? iosTouch_runMarkerPos
                                              : CGPointMake(s->origin.x + iosTouch_stickX * IOSTOUCH_STICK_RADIUS,
                                                            s->origin.y + iosTouch_stickY * IOSTOUCH_STICK_RADIUS);
    stickBase.hidden = NO;
    stickKnob.hidden = NO;
    [self setRunLit:iosTouch_bStickRunning];
}

// The run marker's look: as an idle button (a little darker inside, like the
// FPS readout, so its "^^" shows over bright walls too), or lit (blue, like
// FORCE WHEEL while its wheel is open) at full strength while the thumb is on
// it -- both times OPACITY's strength, as the buttons
- (void)setRunLit:(int)bLit
{
    bLit = bLit != 0;
    if (bRunLit == bLit) return;
    bRunLit = bLit;
    runMarker.alpha = (bLit ? 1.0 : IOSTOUCH_IDLE_ALPHA) * iosTouch_opacity;
    runMarker.backgroundColor = bLit ? [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:0.55]
                                     : [UIColor colorWithWhite:0.0 alpha:0.35];
    runMarker.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:(bLit ? 0.85 : 0.45)].CGColor;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    runChevrons.strokeColor = [UIColor colorWithWhite:1.0 alpha:(bLit ? 1.0 : 0.85)].CGColor;
    runLink.strokeColor = bLit ? [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:0.95].CGColor
                               : [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
    runLink.opacity = (bLit ? 1.0 : IOSTOUCH_IDLE_ALPHA) * iosTouch_opacity;
    [CATransaction commit];
}

// Puts the run marker in place for a stick centred on o -- if Always Run is
// off (iosTouch_bAlwaysRun). It goes IOSTOUCH_RUN_DIST straight above the
// centre or, where the top of the screen or a button (the top row) is in the
// way, as near that as it fits, 4pt clear of them: no nearer the centre than
// IOSTOUCH_RUN_MIN_DIST, else there is no marker this time. Its edge also
// keeps 4pt right of the safe area's left edge (the camera cutout may be
// there; the knob, on the marker while running, then stays clear of it too),
// so for a thumb down that far left it is a little right of straight above.
- (void)placeRunMarker:(CGPoint)o
{
    iosTouch_bRunMarker = 0;
    iosTouch_bStickRunning = 0;
    iosTouch_runDeg = 90.0;
    const CGFloat R = IOSTOUCH_RUN_R;
    UIEdgeInsets in = self.safeAreaInsets;
    CGFloat x = MAX(o.x, MAX(in.left, 8.0) + 4.0 + R);
    x = MIN(x, self.bounds.size.width - MAX(in.right, 8.0) - 4.0 - R); // (swapped: the stick on the right)
    CGFloat minY = MAX(in.top, 0.0) + 4.0 + R;
    for (CGFloat h = IOSTOUCH_RUN_DIST; h >= IOSTOUCH_RUN_MIN_DIST && iosTouch_bAlwaysRun == 0; h -= 2.0) {
        CGPoint c = CGPointMake(x, o.y - h);
        if (c.y < minY) continue;
        int bClear = 1;
        for (int i = 0; i < IOSTOUCH_NUM_BUTTONS && bClear; i++) {
            iosTouchButton* b = &iosTouch_aButtons[i];
            if (aButtonViews[i].hidden) continue;
            bClear = hypot(c.x - b->x, c.y - b->y) >= b->radius + R + 4.0;
        }
        if (!bClear) continue;
        iosTouch_bRunMarker = 1;
        iosTouch_runMarkerPos = c;
        iosTouch_runDeg = atan2(h, x - o.x) * 180.0 / M_PI;
        break;
    }

    runMarker.hidden = !iosTouch_bRunMarker;
    runMarker.center = iosTouch_runMarkerPos;
    // The line, from the ring to the marker's edge -- none once the marker
    // has come down onto the ring
    CGPoint c = iosTouch_runMarkerPos;
    CGFloat dx = c.x - o.x, dy = c.y - o.y, d = sqrt(dx * dx + dy * dy);
    int bLink = iosTouch_bRunMarker && d - R - IOSTOUCH_STICK_RADIUS > 1.0;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (bLink) {
        UIBezierPath* p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(o.x + dx / d * IOSTOUCH_STICK_RADIUS, o.y + dy / d * IOSTOUCH_STICK_RADIUS)];
        [p addLineToPoint:CGPointMake(o.x + dx / d * (d - R), o.y + dy / d * (d - R))];
        runLink.path = p.CGPath;
    }
    runLink.hidden = !bLink;
    [CATransaction commit];
    if (iosTouch_bRunMarker) [runTick prepare];
}

// The stick's thumb now at p: onto the run marker or off it, with a light
// tick as it starts running
- (void)updateStickRunAt:(CGPoint)p origin:(CGPoint)o
{
    int bRun = iosTouch_StickOnRunMarker(p, o, iosTouch_bStickRunning);
    if (bRun && !iosTouch_bStickRunning) [runTick selectionChanged];
    iosTouch_bStickRunning = bRun;
}

// ------------------------------------------------------------ MENU tray, FPS

// Opens or closes MENU's tray. Closing it lets go of any touch on its buttons.
- (void)setTrayOpen:(int)bOpen
{
    bOpen = bOpen != 0;
    if (iosTouch_bTrayOpen == bOpen) return;
    iosTouch_bTrayOpen = bOpen;
    if (!bOpen) [self setOptRow:IOSTOUCH_ROW_NONE];
    trayBack.hidden = !bOpen;
    trayBack2.hidden = !bOpen || iosTouch_numTrayRows < 2;
    versionLabel.hidden = !bOpen;
    for (int i = BTN_TRAY_FIRST; i <= BTN_TRAY_LAST; i++) aButtonViews[i].hidden = !bOpen;
    aButtonViews[BTN_WHEEL].hidden = bOpen && iosTouch_bWheelBtnUnderTray; // (small screens: where the tray opens)
    [self refreshTrayLevel]; // (LEVEL only while sithewok is on)
    if (!bOpen) {
        for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
            iosTouchSlot* s = &iosTouch_aSlots[i];
            if (!s->touch || s->role != ROLE_BUTTON) continue;
            if (s->button == BTN_TRAYCAM) [self setRing:camOptRing progress:0.0];
            if (s->button == BTN_TRAYGYRO) [self setRing:gyroOptRing progress:0.0];
            if (s->button == BTN_TRAYLOOK) [self setRing:lookRing progress:0.0];
            if (s->button == BTN_TRAYBUTTONS) [self setRing:opacityRing progress:0.0];
            if (s->button == BTN_TRAYHUD) [self setRing:hudRing progress:0.0];
            if (s->button == BTN_TRAYFPS) [self setRing:fpsRing progress:0.0];
            if (s->button == BTN_TRAYLEVEL) {
                [self endLevelPick:s]; // (closing the tray: no level)
                [self setRing:levelRing progress:0.0];
            }
            if (iosTouch_IsTrayButton(s->button)) {
                if (iosTouch_aButtonHeld[s->button] > 0) iosTouch_aButtonHeld[s->button]--;
                s->role = ROLE_IGNORED;
            }
            s->trayButton = -1;
        }
    }
    [self refreshButtonLooks];
}

// The version readout's place: centred under the tray's last row, just
// under whichever is lowest of that row and the row open under the tray (kept
// on screen). The game's text there goes under it (layoutSubviews).
- (void)placeVersionLabel
{
    UIView* aBelow[6] = { iosTouch_numTrayRows > 1 ? trayBack2 : trayBack, gyroOptBack, camRowBack, camOptBack, opacityBack, hudBack };
    CGFloat y = CGRectGetMaxY(aBelow[0].frame);
    for (int k = 1; k < 6; k++) {
        if (!aBelow[k].hidden) y = MAX(y, CGRectGetMaxY(aBelow[k].frame));
    }
    [versionLabel sizeToFit];
    CGRect r = versionLabel.frame;
    r.size.height = IOSTOUCH_VERSION_H;
    const UIEdgeInsets in = self.safeAreaInsets;
    CGFloat x = CGRectGetMidX(aBelow[0].frame) - r.size.width * 0.5;
    x = MIN(x, self.bounds.size.width - MAX(in.right, 8.0) - r.size.width);
    x = MAX(x, MAX(in.left, 8.0));
    r.origin = CGPointMake(round(x), round(y));
    versionLabel.frame = r;
}

- (void)setShowFps:(int)bShow
{
    iosTouch_bShowFps = bShow != 0;
    fpsLabel.hidden = !iosTouch_bShowFps;
    fpsLabel.text = @"-- FPS";
    bFpsBase = 0;
    [[NSUserDefaults standardUserDefaults] setBool:(iosTouch_bShowFps ? YES : NO) forKey:IOSTOUCH_FPS_DEFAULTS_KEY];
    [self refreshButtonLooks];
    if (iosTouch_bPadMasked) [self applyPadMask]; // (shown over the hidden touch controls)
}

static void iosTouch_PhotosAsked(void)
{
    iosGame_SetHoldReason(IOSGAME_HOLD_PHOTOS, 0);
    iosTouch_bPhotosAsking = 0;
}

// CHEAT shown or hidden (the tray's cheat switch), and remembered; the
// cheat itself as it was
- (void)setShowCheat:(int)bShow
{
    iosTouch_bShowCheat = bShow != 0;
    if (!iosTouch_bShowCheat) {
        // (leaving cheat mode: its menu closed, and what its switches turned on, off)
        [self closeCheatMenu];
        iosGame_CheatSwitchesOff();
    }
    aButtonViews[BTN_CHEAT].hidden = !iosTouch_bShowCheat;
    iosGame_SetCheatShown(iosTouch_bShowCheat);
    [[NSUserDefaults standardUserDefaults] setBool:(iosTouch_bShowCheat ? YES : NO) forKey:IOSTOUCH_CHEAT_DEFAULTS_KEY];
    [self setNeedsLayout];
    [self refreshButtonLooks];
}

// VIEW shown or hidden (the tray's switch), and remembered; the view as picked
- (void)setShowView:(int)bShow
{
    iosTouch_bShowView = bShow != 0;
    aButtonViews[BTN_VIEW].hidden = !iosTouch_bShowView;
    [[NSUserDefaults standardUserDefaults] setBool:(iosTouch_bShowView ? YES : NO) forKey:IOSTOUCH_VIEW_DEFAULTS_KEY];
    [self setNeedsLayout];
    [self refreshButtonLooks];
}

// The view picked (VIEW's tap, or a keyboard's camera key), shown and remembered
- (void)setThirdPerson:(int)bThird
{
    iosTouch_bThirdPerson = bThird != 0;
    iosGame_SetThirdPerson(iosTouch_bThirdPerson);
    aButtonViews[BTN_VIEW].text = iosTouch_bThirdPerson ? @"3P" : @"1P";
    [[NSUserDefaults standardUserDefaults] setBool:(iosTouch_bThirdPerson ? YES : NO) forKey:IOSTOUCH_THIRDPERSON_DEFAULTS_KEY];
}

// Cheat mode left (the tray's switch): the cheat off, CHEAT hidden, the
// switch off (remembered). (Where the cheat can't be switched
// off now -- no level -- CHEAT stays, showing it on.)
- (void)leaveCheatMode
{
    if (iosGame_IsSithEwokOn() && iosGame_ToggleSithEwok() < 0) return;
    [self setShowCheat:0];
}

// The saber wheel's choices as last kept (iosSaberWheel: one saber or two,
// each hand's hilt, each blade's colour, the switches; each by its name,
// "iosTouchSaber" + name), and what builds before kept, moved (by name: a
// colour that is no more is the game's own): a player sees what they had.
// The keys builds before kept are left as they were (an older build finds
// them there).
#define IOSTOUCH_SABERKEPT_PREFIX @"iosTouchSaber"
static char iosTouch_aSaberKept[32][IOSSABERWHEEL_KEPT_LEN];

- (void)loadSaberChoices
{
    NSUserDefaults* d = [NSUserDefaults standardUserDefaults];
    iosSaberWheel_BeginLoad();
    for (int i = 0; i < iosSaberWheel_NumOldKept(); i++) {
        NSString* v = [d stringForKey:[NSString stringWithFormat:@"%@%s", IOSTOUCH_SABERKEPT_PREFIX, iosSaberWheel_OldKeptName(i)]];
        if (v) iosSaberWheel_LoadKept(iosSaberWheel_OldKeptName(i), [v UTF8String]);
    }
    for (int i = 0; i < iosSaberWheel_NumKept(); i++) {
        NSString* v = [d stringForKey:[NSString stringWithFormat:@"%@%s", IOSTOUCH_SABERKEPT_PREFIX, iosSaberWheel_KeptName(i)]];
        if (v) iosSaberWheel_LoadKept(iosSaberWheel_KeptName(i), [v UTF8String]);
    }
    iosSaberWheel_EndLoad();
    memset(iosTouch_aSaberKept, 0, sizeof(iosTouch_aSaberKept));
    [self keepSaberChoices];
    NSString* look = [d stringForKey:IOSTOUCH_SABERLOOK_DEFAULTS_KEY];
    const int lk = look ? iosSaber_LookByName([look UTF8String]) : -1;
    iosSaber_SetLook(lk >= 0 ? lk : IOSSABER_LOOK_CLASSIC); // (CLASSIC unless REFORGED was picked: only a pick is kept)
    NSString* shape = [d stringForKey:IOSTOUCH_SABERSHAPE_DEFAULTS_KEY];
    const int sh = shape ? iosSaberShape_ByName([shape UTF8String]) : -1;
    iosSaberShape_Set(sh >= 0 ? sh : IOSSABERSHAPE_DEFAULT);
    iosSaberThrowJk_Set([d boolForKey:IOSTOUCH_SABERTHROW_DEFAULTS_KEY]); // (off unless switched on)
}

// The saber wheel's choices kept, each one that changed since last kept (by
// any input: the wheel, a pad, the keys; a FOLD left open with AUTO off).
// Each tick, and once loaded (every one kept under its own name from then on)
- (void)keepSaberChoices
{
    NSUserDefaults* d = nil;
    char v[IOSSABERWHEEL_KEPT_LEN];
    for (int i = 0; i < iosSaberWheel_NumKept() && i < 32; i++) {
        iosSaberWheel_GetKept(i, v, sizeof(v));
        if (!strcmp(v, iosTouch_aSaberKept[i])) continue;
        if (!d) d = [NSUserDefaults standardUserDefaults];
        [d setObject:[NSString stringWithUTF8String:v] forKey:[NSString stringWithFormat:@"%@%s", IOSTOUCH_SABERKEPT_PREFIX, iosSaberWheel_KeptName(i)]];
        memcpy(iosTouch_aSaberKept[i], v, sizeof(v));
    }
}

// A colour picked on the saber wheel: painted as the cards say (with SAME
// COLOUR every blade of both hands; else the picked hand, or its one picked
// blade: iosSaberWheel_ApplyColour), remembered, and shown on SABER
- (void)setSaberColour:(int)id
{
    iosSaberWheel_ApplyColour(id);
    [self keepSaberChoices];
    [self refreshSaberIcons];
}

// Whether EQUIP can take the saber now: the player has it, and can switch to it
- (int)canEquipSaber
{
    int ammo = 0, bSelectable = 0;
    return iosGame_GetWeapon(iosGame_IsMots() ? 131 : 10, &ammo, &bSelectable) && bSelectable;
}

// The hand a card (or its HILT, or a dot on it) is: 0 the right, 1 the left
static int iosTouch_ChipHand(int chip)
{
    return (chip == IOSTOUCH_CHIP_CARD_L || chip == IOSTOUCH_CHIP_HILT_L || chip == IOSTOUCH_CHIP_CLOSE
            || chip == IOSTOUCH_CHIP_DOT_L0 || chip == IOSTOUCH_CHIP_DOT_L1) ? IOSSABER_HAND_LEFT : IOSSABER_HAND_RIGHT;
}

// Whether a part of the saber wheel (or a touch inside a card) is there to
// use now: the LEFT card and what is under it with two sabers, "+ 2ND
// SABER" with one (where two can be had), a blade's dot on a card with two
// blades, AUTO while a FOLD is in either hand, THROW where it is offered
static int iosTouch_SaberChipUsable(int chip)
{
    const int bTwo = iosSaberWheel_NumSabers() > 1;
    switch (chip) {
    case IOSTOUCH_CHIP_CARD_L: case IOSTOUCH_CHIP_HILT_L: case IOSTOUCH_CHIP_CLOSE:
    case IOSTOUCH_CHIP_SAMECOLOUR: case IOSTOUCH_CHIP_SAMEHILT:
        return bTwo;
    case IOSTOUCH_CHIP_PLUS:
        return !bTwo && iosSaber_StyleAvailable(IOSSABER_STYLE_DUAL);
    case IOSTOUCH_CHIP_DOT_R0: case IOSTOUCH_CHIP_DOT_R1: case IOSTOUCH_CHIP_DOT_L0: case IOSTOUCH_CHIP_DOT_L1: {
        const int hand = iosTouch_ChipHand(chip);
        return (hand == IOSSABER_HAND_RIGHT || bTwo) && iosSaber_HiltNumBlades(iosSaberWheel_GetHilt(hand)) > 1;
    }
    case IOSTOUCH_CHIP_AUTO:
        return iosSaberWheel_ShowAuto();
    case IOSTOUCH_CHIP_THROW:
        return iosSaberThrowJk_Offered();
    default:
        return chip >= 0 && chip <= IOSTOUCH_CHIP_RANDOM_COLOURS;
    }
}

// One of the saber wheel's parts tapped (or picked with a pad or the keys):
// a card picks its hand for the ring to paint, a blade's dot just that blade
// (only picked: a linked pair splits once its second blade is given a colour
// of its own; SAME COLOUR on, a dot is its card's); HILT the hand's next hilt
// (SAME HILT: both hands); "+ 2ND SABER" two sabers, the x one; the switches on or off;
// RANDOM a new hilt and new colours for each saber held (held: the colours only)
// -- each kept at once, the wheel left open with a tick, to tap a colour. Or
// EQUIP: the saber in hand, the wheel closed. (Not there to use: nothing,
// and 0.)
- (int)useSaberChip:(int)chip
{
    if (!iosTouch_SaberChipUsable(chip)) return 0;
    if (chip == IOSTOUCH_CHIP_EQUIP) {
        // (opened from AUTOPLAY's panel: DONE, the wheel closed, back to the panel)
        if (iosTouch_bPanelWheel) {
            [self closeWheelSelecting:-1];
            return 1;
        }
        // the saber in hand, as set (colours, one or two): the wheel closes
        // with nothing else changed, and the game takes it once it runs again
        // (as NEXT WPN's wheel does); not had, nothing
        if (![self canEquipSaber]) return 0;
        const int bin = iosGame_IsMots() ? 131 : 10;
        [self closeWheelSelecting:-1];
        if (bin != iosGame_GetCurWeapon()) iosGame_SelectWeapon(bin);
        return 1;
    }
    NSUserDefaults* d = [NSUserDefaults standardUserDefaults];
    const int hand = iosTouch_ChipHand(chip);
    switch (chip) {
    case IOSTOUCH_CHIP_LOOK:
        // the other look, remembered: the wheel made again in it at once
        // (which colours, their swatches; the blades are drawn in it), open as it was
        iosSaber_ToggleLook();
        [d setObject:[NSString stringWithUTF8String:iosSaber_LookName(iosSaber_GetLook())] forKey:IOSTOUCH_SABERLOOK_DEFAULTS_KEY];
        iosTouch_SetupSaberWheel();
        iosTouch_ReadWheelSlices(IOSTOUCH_WHEEL_SABER);
        for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++)
            if (iosTouch_aSlots[i].touch && iosTouch_aSlots[i].role == ROLE_WHEEL) iosTouch_aSlots[i].wheelSlot = -1; // (the slices are others now)
        iosTouch_padSlot = -1;
        wheelLastHot = -1;
        aWheelFit[IOSTOUCH_WHEEL_SABER].map = NULL; // (the names fitted again)
        [self layoutWheel];
        break;
    case IOSTOUCH_CHIP_SHAPE:
        // the blade's shape, FILM on or off, remembered: the blades drawn in it at once
        iosSaberShape_Toggle();
        [d setObject:[NSString stringWithUTF8String:iosSaberShape_Name(iosSaberShape_Get())] forKey:IOSTOUCH_SABERSHAPE_DEFAULTS_KEY];
        break;
    case IOSTOUCH_CHIP_THROW:
        if (aSaberChips[IOSTOUCH_CHIP_THROW].hidden) return 0; // (no room for it here: not offered)
        // (while sithewok holds it on: a tick, nothing changed -- THROW stays as
        // the player set it, for when the cheat is off)
        if (iosSaberThrowJk_CheatHeld()) break;
        // THROW on or off, remembered: Saber Throw on the Force wheel (or not) from its next opening
        iosSaberThrowJk_Toggle();
        [d setBool:iosSaberThrowJk_Get() ? YES : NO forKey:IOSTOUCH_SABERTHROW_DEFAULTS_KEY];
        break;
    case IOSTOUCH_CHIP_AUTO:
        iosSaberWheel_SetAuto(!iosSaberWheel_GetAuto()); // (kept below, as each of these)
        break;
    case IOSTOUCH_CHIP_SAMECOLOUR:
        iosSaberWheel_SetSameColour(!iosSaberWheel_GetSameColour());
        break;
    case IOSTOUCH_CHIP_SAMEHILT:
        iosSaberWheel_SetSameHilt(!iosSaberWheel_GetSameHilt());
        break;
    case IOSTOUCH_CHIP_PLUS:
        iosSaberWheel_AddSecond();
        break;
    case IOSTOUCH_CHIP_CLOSE:
        iosSaberWheel_RemoveSecond();
        break;
    case IOSTOUCH_CHIP_HILT_R: case IOSTOUCH_CHIP_HILT_L:
        iosSaberWheel_CycleHilt(hand); // (only one hilt to be had: the same one, still a tick)
        break;
    case IOSTOUCH_CHIP_DOT_R0: case IOSTOUCH_CHIP_DOT_L0:
        iosSaberWheel_PickBlade(hand, 0);
        break;
    case IOSTOUCH_CHIP_DOT_R1: case IOSTOUCH_CHIP_DOT_L1:
        iosSaberWheel_PickBlade(hand, 1);
        break;
    case IOSTOUCH_CHIP_RANDOM: case IOSTOUCH_CHIP_RANDOM_COLOURS:
        // (the hilts through HILT's own way: a FOLD new to a hand brings AUTO, a STAFF its stance; drawn at once)
        iosSaberWheel_Random(chip == IOSTOUCH_CHIP_RANDOM_COLOURS);
        break;
    default: // (a card)
        iosSaberWheel_PickHand(hand);
        break;
    }
    [self keepSaberChoices]; // (each choice remembered at once)
    iosTouch_bWheelTapMode = 1;
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        // (a thumb that opened it, still down: lifted, it leaves it open to tap)
        iosTouchSlot* o = &iosTouch_aSlots[i];
        if (o->touch && o->role == ROLE_WHEEL && o->bWheelOpener) o->bWheelHeld = 1;
    }
    [wheelTick selectionChanged];
    [self layoutSaberChips];
    [self refreshWheelLooks];
    [self refreshSaberIcons];
    return 1;
}

// Where a touch inside a card lands (the card's frame r; the hand's blades
// and whether they are linked): its HILT button, the LEFT card's x (its top
// right, 40 by 22: the colours' row, from 22 pt down, is the row's), and on
// a card with two blades each blade's dot -- split,
// each half of the colours' row (the dot and its name); linked (two dots
// joined, one name), the first dot, and the second up to the name (the name
// is both blades': the card's)
static CGRect IOSTouch_CardPartFrame(CGRect r, int part, int bLinked)
{
    const CGFloat x = r.origin.x, y = r.origin.y, w = r.size.width;
    const CGFloat rowY = y + IOSTOUCH_SABER_ROW_Y, rowH = IOSTOUCH_SABER_HILT_Y - IOSTOUCH_SABER_ROW_Y, mid = w * 0.5, split = 18.7, name = 31.0;
    if (part == 0) return CGRectMake(x + IOSTOUCH_SABER_HILT_X, y + IOSTOUCH_SABER_HILT_Y, IOSTOUCH_SABER_HILT_W, IOSTOUCH_SABER_HILT_H);
    if (part == 1) return CGRectMake(x + w - IOSTOUCH_SABER_CLOSE_W, y, IOSTOUCH_SABER_CLOSE_W, IOSTOUCH_SABER_CLOSE_H);
    if (part == 2) return CGRectMake(x, rowY, bLinked ? split : mid, rowH);
    return bLinked ? CGRectMake(x + split, rowY, name - split, rowH) : CGRectMake(x + mid, rowY, w - mid, rowH);
}

// The saber wheel's part (or a touch inside a card: IOSTOUCH_CHIP_HILT_R...)
// under p, or -1. Inside a card, its HILT, x and dots first; else the part
// whose touch takes p (each a little round it), the nearest where two do
- (int)saberChipAt:(CGPoint)p
{
    if (!iosTouch_bWheelOpen || iosTouch_wheelKind != IOSTOUCH_WHEEL_SABER) return -1;
    for (int k = 0; k < 2; k++) {
        UILabel* card = aSaberChips[k ? IOSTOUCH_CHIP_CARD_L : IOSTOUCH_CHIP_CARD_R];
        if (card.hidden || !CGRectContainsPoint(CGRectInset(card.frame, -IOSTOUCH_SABER_PART_TOUCH, -IOSTOUCH_SABER_PART_TOUCH), p)) continue;
        // (a touch just round the card: as at its edge -- under HILT, HILT; beside the x, the x)
        p = CGPointMake(MIN(MAX(p.x, card.frame.origin.x), CGRectGetMaxX(card.frame) - 0.01), MIN(MAX(p.y, card.frame.origin.y), CGRectGetMaxY(card.frame) - 0.01));
        if (CGRectContainsPoint(IOSTouch_CardPartFrame(card.frame, 0, 0), p)) return k ? IOSTOUCH_CHIP_HILT_L : IOSTOUCH_CHIP_HILT_R;
        if (k && CGRectContainsPoint(IOSTouch_CardPartFrame(card.frame, 1, 0), p)) return IOSTOUCH_CHIP_CLOSE;
        const int hand = k ? IOSSABER_HAND_LEFT : IOSSABER_HAND_RIGHT;
        if (iosSaber_HiltNumBlades(iosSaberWheel_GetHilt(hand)) > 1) {
            const int bLinked = iosSaber_GetBladeLinked(hand);
            for (int b = 0; b < 2; b++)
                if (CGRectContainsPoint(IOSTouch_CardPartFrame(card.frame, 2 + b, bLinked), p))
                    return k ? (b ? IOSTOUCH_CHIP_DOT_L1 : IOSTOUCH_CHIP_DOT_L0) : (b ? IOSTOUCH_CHIP_DOT_R1 : IOSTOUCH_CHIP_DOT_R0);
        }
        return k ? IOSTOUCH_CHIP_CARD_L : IOSTOUCH_CHIP_CARD_R;
    }
    int best = -1;
    CGFloat bestD = 0.0;
    for (int i = 0; i < IOSTOUCH_NUM_CHIPS; i++) {
        if (aSaberChips[i].hidden) continue;
        const CGRect f = aSaberChips[i].frame;
        const CGFloat m = (i == IOSTOUCH_CHIP_EQUIP || i == IOSTOUCH_CHIP_LOOK || i == IOSTOUCH_CHIP_THROW) ? IOSTOUCH_SABER_CHIP_TOUCH : IOSTOUCH_SABER_PART_TOUCH;
        if (!CGRectContainsPoint(CGRectInset(f, -m, -m), p)) continue;
        // (the look's switch: only in the middle, stopping short of where a slice takes a touch, R0 - 4)
        if (i == IOSTOUCH_CHIP_LOOK && hypot(p.x - iosTouch_wheelCentre.x, p.y - iosTouch_wheelCentre.y) > iosTouch_wheelR0 - 5.0) continue;
        const CGFloat dx = MAX(MAX(f.origin.x - p.x, p.x - CGRectGetMaxX(f)), 0.0), dy = MAX(MAX(f.origin.y - p.y, p.y - CGRectGetMaxY(f)), 0.0);
        const CGFloat dist = hypot(dx, dy);
        if (best < 0 || dist < bestD) {
            best = i;
            bestD = dist;
        }
    }
    return best;
}

// (a finger held on RANDOM still on it: as near as SAVE's held finger
// stays on its button, IOSTOUCH_TOUCH_SLOP round it, whatever is beside it)
- (int)onRandom:(CGPoint)p
{
    UILabel* c = aSaberChips[IOSTOUCH_CHIP_RANDOM];
    return !c.hidden && CGRectContainsPoint(CGRectInset(c.frame, -IOSTOUCH_TOUCH_SLOP, -IOSTOUCH_TOUCH_SLOP), p);
}

// The saber wheel's parts, laid out (hiltmock's design) for how many sabers
// there are now: each one's frame, and whether it shows. EQUIP and the look
// in the middle; THROW where it was found (throwChipSpot); the RIGHT card
// IOSTOUCH_SABER_CARD_OUT right of the popped ring, FILM under it (AUTO under
// FILM while a FOLD is in either hand), RANDOM under AUTO's spot (AUTO shown
// or not); the LEFT card as far left of it, SAME COLOUR and SAME HILT under
// it -- or with one saber "+ 2ND SABER" where the LEFT card goes. The cards'
// tops level with each other: the column (a card and two switches; RANDOM
// hangs under it, so nothing moved for it) as near the middle of the ring as
// it goes under the top row, and under THROW where THROW is over the RIGHT
// card's column.
- (void)saberParts:(CGRect*)aFrame shown:(int*)aShown
{
    const CGPoint c = iosTouch_wheelCentre;
    const UIEdgeInsets in = self.safeAreaInsets;
    const CGFloat top = MAX(in.top, 8.0) + 52.0, bottom = self.bounds.size.height - MAX(in.bottom, 8.0);
    const CGFloat W = IOSTOUCH_SABER_CARD_W, H = IOSTOUCH_SABER_CARD_H, SW = IOSTOUCH_SABER_CHIP_W, SH = IOSTOUCH_SABER_CHIP_H;
    const int bTwo = iosSaberWheel_NumSabers() > 1;
    for (int i = 0; i < IOSTOUCH_NUM_CHIPS; i++) {
        aFrame[i] = CGRectZero;
        aShown[i] = 0;
    }
    aFrame[IOSTOUCH_CHIP_EQUIP] = CGRectMake(c.x - SW * 0.5, c.y + 34.0 - SH * 0.5, SW, SH);
    aShown[IOSTOUCH_CHIP_EQUIP] = 1;
    CGSize sz;
    CGFloat up;
    iosTouch_LookChipSize(iosTouch_wheelR0, &sz, &up);
    aFrame[IOSTOUCH_CHIP_LOOK] = CGRectMake(c.x - sz.width * 0.5, c.y - up - sz.height * 0.5, sz.width, sz.height);
    aShown[IOSTOUCH_CHIP_LOOK] = 1;
    CGPoint at = CGPointZero;
    aShown[IOSTOUCH_CHIP_THROW] = iosSaberThrowJk_Offered() && [self throwChipSpot:&at];
    aFrame[IOSTOUCH_CHIP_THROW] = CGRectMake(at.x, at.y, SW, SH);
    const CGFloat colH = H + IOSTOUCH_SABER_UNDER_GAP + SH + IOSTOUCH_SABER_SWITCH_GAP + SH;
    const CGFloat out = iosTouch_wheelR1 + IOSTOUCH_WHEEL_POP + IOSTOUCH_SABER_CARD_OUT;
    const CGFloat xr = c.x + out, xl = c.x - out - W;
    CGFloat y = MAX(c.y - colH * 0.5, top);
    if (aShown[IOSTOUCH_CHIP_THROW]) {
        const CGRect th = aFrame[IOSTOUCH_CHIP_THROW];
        if (th.origin.x < xr + W + 6.0 && CGRectGetMaxX(th) > xr - 6.0) y = MAX(y, CGRectGetMaxY(th) + 10.0);
    }
    if (y + colH > bottom) y = MAX(top, bottom - colH); // (on screen, if it ever came to that)
    aFrame[IOSTOUCH_CHIP_CARD_R] = CGRectMake(xr, y, W, H);
    aShown[IOSTOUCH_CHIP_CARD_R] = 1;
    aFrame[IOSTOUCH_CHIP_SHAPE] = CGRectMake(xr + (W - SW) * 0.5, y + H + IOSTOUCH_SABER_UNDER_GAP, SW, SH);
    aShown[IOSTOUCH_CHIP_SHAPE] = 1;
    aFrame[IOSTOUCH_CHIP_AUTO] = CGRectMake(xr + (W - SW) * 0.5, CGRectGetMaxY(aFrame[IOSTOUCH_CHIP_SHAPE]) + IOSTOUCH_SABER_SWITCH_GAP, SW, SH);
    aShown[IOSTOUCH_CHIP_AUTO] = iosSaberWheel_ShowAuto();
    {
        // RANDOM under AUTO's spot (AUTO shown or not: it never moves, and a
        // second tap never lands on an AUTO that a FOLD brought); where that
        // is off the screen (it never has been on a phone or an iPad), right
        // of AUTO's spot; where neither fits, not here to touch (a pad and
        // the keys still have it). (Nothing else moved for it.) A pad's or
        // the keys' wheel: over their prompt along the bottom (two lines at
        // most), as far as it goes (on 320 pt tall screens: not shown, the
        // prompt naming its button and key)
        const CGRect a = aFrame[IOSTOUCH_CHIP_AUTO];
        const CGFloat right = self.bounds.size.width - MAX(in.right, 8.0);
        const CGFloat under = iosTouch_bPadWheel ? bottom - iosPadPanel_PromptReach() - IOSTOUCH_SABER_SWITCH_GAP : bottom;
        CGRect r = CGRectMake(a.origin.x, CGRectGetMaxY(a) + IOSTOUCH_SABER_SWITCH_GAP, SW, SH);
        if (CGRectGetMaxY(r) > under) r = CGRectMake(CGRectGetMaxX(a) + IOSTOUCH_SABER_SWITCH_GAP, a.origin.y, SW, SH);
        aFrame[IOSTOUCH_CHIP_RANDOM] = r;
        aShown[IOSTOUCH_CHIP_RANDOM] = CGRectGetMaxY(r) <= under && CGRectGetMaxX(r) <= right;
    }
    aFrame[IOSTOUCH_CHIP_CARD_L] = aFrame[IOSTOUCH_CHIP_PLUS] = CGRectMake(xl, y, W, H);
    aShown[IOSTOUCH_CHIP_CARD_L] = bTwo;
    aShown[IOSTOUCH_CHIP_PLUS] = iosTouch_SaberChipUsable(IOSTOUCH_CHIP_PLUS);
    aFrame[IOSTOUCH_CHIP_SAMECOLOUR] = CGRectMake(xl, y + H + IOSTOUCH_SABER_UNDER_GAP, W, SH);
    aFrame[IOSTOUCH_CHIP_SAMEHILT] = CGRectMake(xl, CGRectGetMaxY(aFrame[IOSTOUCH_CHIP_SAMECOLOUR]) + IOSTOUCH_SABER_SWITCH_GAP, W, SH);
    aShown[IOSTOUCH_CHIP_SAMECOLOUR] = aShown[IOSTOUCH_CHIP_SAMEHILT] = bTwo;
}

// THROW's spot (its frame's top left): the nearest clear one to the ring's
// upper right (45 degrees, just past the popped slices), on the right half,
// in whole points -- clear by more than 4 pt of every button showing beside
// the wheels (the action buttons too: hidden only while the saber wheel is
// open, they don't move it), by 6 pt of the popped slices, by 12 pt of EQUIP,
// the look and of where the choices beside the ring were before the hand
// cards (formerChips: so it stays where it has always been), and inside the
// safe area under the top row (out of its buttons' reach, so it never moves
// with which of them show). The cards and their switches make room for it
// instead (saberParts). Near ones first, out
// in rings, no further than IOSTOUCH_THROW_REACH; the same distance, the
// higher, then the more to the left. NO if there is none. Found once for a
// screen, a ring and the buttons showing (kept till one of them changes).
#define IOSTOUCH_THROW_REACH 300
static struct { int bValid; CGFloat key[12]; BOOL bFound; CGPoint at; } iosTouch_throwSpot;
// (a button that counts: showing, or only hidden for the saber wheel -- but
// FORCE WHEEL, always hidden then, which THROW's place has never had to keep
// clear of since it moved down by FORCE)
- (int)buttonBesideWheel:(int)k
{
    if (k == BTN_WHEEL) return 0;
    UIView* v = aButtonViews[k];
    return !v.hidden && v.superview && (v.alpha >= 0.01 || iosTouch_SaberWheelHides(k));
}
// Where the choices beside the ring were before the hand cards (64 by 28
// each), with one saber and with two, as they were laid out: SINGLE, DUAL,
// HILT and FILM down the left of the ring and LEFT, BOTH, RIGHT down its
// right (with two), each column moved up or down, as little as it could be,
// until clear of every button not hidden and on screen under the top row;
// where the right had no such place, all seven down the left (closer where
// they didn't fit so). Only for THROW's spot, which was found clear of them.
- (int)formerChips:(CGRect*)aOut
{
    const CGPoint c = iosTouch_wheelCentre;
    const CGFloat W = IOSTOUCH_SABER_CHIP_W, H = IOSTOUCH_SABER_CHIP_H;
    const CGFloat R = iosTouch_wheelR1 + IOSTOUCH_WHEEL_POP + 22.0 + W * 0.5;
    const UIEdgeInsets in = self.safeAreaInsets;
    const CGFloat top = MAX(in.top, 8.0), bottom = self.bounds.size.height - MAX(in.bottom, 8.0);
    // (each: its column, 0 the left, 1 the right; its place in it; shown with one saber)
    static const struct { int col, k, bOne; } aChip[7] = { { 0, 0, 1 }, { 0, 1, 1 }, { 0, 2, 1 }, { 0, 3, 1 }, { 1, 0, 0 }, { 1, 1, 0 }, { 1, 2, 0 } };
    const int aShownToo[7] = { 1, iosSaber_StyleAvailable(IOSSABER_STYLE_DUAL), iosSaber_NextHilt(IOSSABER_HILT_NORMAL) != IOSSABER_HILT_NORMAL, 1, 1, 1, 1 };
    int n = 0;
    for (int bTwo = 0; bTwo < 2; bTwo++) {
        CGFloat step = H + 8.0, kindGap = 8.0;
        CGFloat aShift[2] = { 0.0, 0.0 };
        int bOneColumn = 0;
        for (int col = 0; col < 2; col++) {
            const int nc = col ? 3 : 4;
            const CGFloat x = c.x + (col ? R : -R);
            int bFound = 0;
            for (int k = 0; k <= 24 && !bFound; k++) {
                const CGFloat dy = ((k & 1) ? 6.0 : -6.0) * ((k + 1) / 2);
                const CGFloat y0 = c.y + dy - (nc - 1) * 0.5 * step - H * 0.5, y1 = y0 + (nc - 1) * step + H;
                if (y0 < top + 52.0 || y1 > bottom) continue;
                int bClear = 1;
                for (int j = 0; j < IOSTOUCH_NUM_BUTTONS && bClear; j++) {
                    const iosTouchButton* bt = &iosTouch_aButtons[j];
                    if (aButtonViews[j].hidden || j == iosTouch_wheelButton) continue;
                    const CGFloat ex = MAX(fabs(bt->x - x) - W * 0.5, 0.0), ey = MAX(MAX(y0 - bt->y, bt->y - y1), 0.0);
                    bClear = sqrt(ex * ex + ey * ey) > bt->radius + 4.0;
                }
                if (bClear) {
                    aShift[col] = dy;
                    bFound = 1;
                }
            }
            if (col == 1 && !bFound) bOneColumn = 1;
        }
        if (bOneColumn) {
            const int bFits = 6.0 * step + kindGap + H <= bottom - (top + 52.0) + 0.5;
            const CGFloat tightStep = H + 6.0, tightHalf = 3.0 * tightStep + H * 0.5;
            const CGFloat tightShift = MIN(MAX(0.0, top + 52.0 + tightHalf - c.y), bottom - tightHalf - c.y);
            if (!bFits && bTwo) {
                step = tightStep;
                kindGap = 0.0;
            }
            const CGFloat half = (6.0 * step + kindGap) * 0.5 + H * 0.5;
            aShift[0] = MIN(MAX(0.0, top + 52.0 + half - c.y), bottom - half - c.y);
            if (!bFits && !bTwo) aShift[0] = tightShift - 3.0 * tightStep + (6.0 * step + kindGap) * 0.5;
        }
        for (int i = 0; i < 7; i++) {
            if (!aShownToo[i] || (!bTwo && !aChip[i].bOne)) continue;
            const int col = aChip[i].col, k = aChip[i].k, nc = col ? 3 : 4, slot = k + (col ? 4 : 0);
            CGPoint m;
            if (bOneColumn) m = CGPointMake(c.x - R, c.y + aShift[0] + slot * step + (slot >= 4 ? kindGap : 0.0) - (6.0 * step + kindGap) * 0.5);
            else m = CGPointMake(c.x + (col ? R : -R), c.y + aShift[col] + (k - (nc - 1) * 0.5) * step);
            aOut[n++] = CGRectMake(m.x - W * 0.5, m.y - H * 0.5, W, H);
        }
    }
    return n;
}
- (BOOL)throwChipSpot:(CGPoint*)pOrigin
{
    const CGFloat W = IOSTOUCH_SABER_CHIP_W, H = IOSTOUCH_SABER_CHIP_H;
    const CGPoint c = iosTouch_wheelCentre;
    const UIEdgeInsets in = self.safeAreaInsets;
    CGFloat key[12] = { self.bounds.size.width, self.bounds.size.height, in.left, in.top, in.right, in.bottom, c.x, c.y,
                        iosTouch_wheelR0, iosTouch_wheelR1, (CGFloat)iosTouch_wheelButton, 0.0 };
    for (int k = 0; k < IOSTOUCH_NUM_BUTTONS; k++) {
        if (![self buttonBesideWheel:k]) continue;
        const iosTouchButton* bt = &iosTouch_aButtons[k];
        key[11] += (k + 1) * (bt->x * 1.31 + bt->y * 1.73 + bt->radius * 2.17);
    }
    if (iosTouch_throwSpot.bValid && !memcmp(key, iosTouch_throwSpot.key, sizeof(key))) {
        *pOrigin = iosTouch_throwSpot.at;
        return iosTouch_throwSpot.bFound;
    }
    const CGFloat left = MAX(in.left, 8.0), top = MAX(in.top, 8.0) + 53.0; // (the top row's buttons reach 52: 26 down, 22 round, 4 clear)
    const CGFloat right = self.bounds.size.width - MAX(in.right, 8.0), bottom = self.bounds.size.height - MAX(in.bottom, 8.0);
    const CGFloat ringR = iosTouch_wheelR1 + IOSTOUCH_WHEEL_POP + 6.0;
    // EQUIP and the look, in the middle, and where the choices beside the ring were
    CGRect aOther[2 + 14];
    int nOther = 2;
    {
        CGSize sz;
        CGFloat up;
        iosTouch_LookChipSize(iosTouch_wheelR0, &sz, &up);
        aOther[0] = CGRectMake(c.x - W * 0.5, c.y + 34.0 - H * 0.5, W, H);
        aOther[1] = CGRectMake(c.x - sz.width * 0.5, c.y - up - sz.height * 0.5, sz.width, sz.height);
        nOther += [self formerChips:&aOther[2]];
    }
    const CGFloat d = ringR + hypot(W, H) * 0.5;
    const CGFloat ax = c.x + d * M_SQRT1_2, ay = c.y - d * M_SQRT1_2; // (its middle's aim)
    const CGFloat bx = round(ax - W * 0.5), by = round(ay - H * 0.5);
    const CGFloat x0min = floor(c.x), x0max = right - W, y0min = top, y0max = bottom - H;
    CGFloat bestD = -1.0;
    CGPoint best = CGPointZero;
    for (int r = 0; r <= IOSTOUCH_THROW_REACH; r++) {
        if (bestD >= 0.0 && bestD <= r - M_SQRT1_2) break; // (every spot further out is further away)
        for (int j = -r; j <= r; j++) {
            const int di = (abs(j) == r) ? 1 : (r ? 2 * r : 1); // (this ring only: its top and bottom whole, its sides)
            for (int i = -r; i <= r; i += di) {
                const CGFloat x0 = bx + i, y0 = by + j;
                if (x0 < x0min || x0 > x0max || y0 < y0min || y0 > y0max || x0 < left) continue;
                const CGFloat dist = hypot(x0 + W * 0.5 - ax, y0 + H * 0.5 - ay);
                if (bestD >= 0.0 && (dist > bestD + 1e-6 || (fabs(dist - bestD) <= 1e-6 && (y0 > best.y || (y0 == best.y && x0 > best.x))))) continue;
                // (the ring)
                const CGFloat rx = MAX(MAX(x0 - c.x, c.x - (x0 + W)), 0.0), ry = MAX(MAX(y0 - c.y, c.y - (y0 + H)), 0.0);
                if (hypot(rx, ry) <= ringR) continue;
                // (EQUIP, the look, the choices that were)
                int bClear = 1;
                for (int k = 0; k < nOther && bClear; k++) {
                    const CGRect o = aOther[k];
                    const CGFloat gx = MAX(MAX(o.origin.x - (x0 + W), x0 - CGRectGetMaxX(o)), 0.0);
                    const CGFloat gy = MAX(MAX(o.origin.y - (y0 + H), y0 - CGRectGetMaxY(o)), 0.0);
                    bClear = hypot(gx, gy) >= 12.0;
                }
                // (the buttons, but the wheel's own)
                for (int k = 0; k < IOSTOUCH_NUM_BUTTONS && bClear; k++) {
                    if (![self buttonBesideWheel:k] || k == iosTouch_wheelButton) continue;
                    const iosTouchButton* bt = &iosTouch_aButtons[k];
                    const CGFloat ex = MAX(MAX(x0 - bt->x, bt->x - (x0 + W)), 0.0), ey = MAX(MAX(y0 - bt->y, bt->y - (y0 + H)), 0.0);
                    bClear = hypot(ex, ey) > bt->radius + 4.0;
                }
                if (!bClear) continue;
                bestD = dist;
                best = CGPointMake(x0, y0);
            }
        }
    }
    memcpy(iosTouch_throwSpot.key, key, sizeof(key));
    iosTouch_throwSpot.bValid = 1;
    iosTouch_throwSpot.bFound = bestD >= 0.0;
    iosTouch_throwSpot.at = best;
    *pOrigin = best;
    return iosTouch_throwSpot.bFound;
}

// A switch as it is now: on, its knob to the right and its track gold
- (void)setSwitch:(int)chip on:(int)bOn
{
    UIView* knob = aSwitchKnob[chip];
    UIView* track = aSwitchTrack[chip];
    const CGFloat kd = IOSTOUCH_SWITCH_H - 4.0;
    knob.frame = CGRectMake(bOn ? IOSTOUCH_SWITCH_W - 2.0 - kd : 2.0, 2.0, kd, kd);
    knob.backgroundColor = [UIColor colorWithWhite:1.0 alpha:bOn ? 1.0 : 0.7];
    track.backgroundColor = bOn ? [UIColor colorWithRed:1.0 green:0.85 blue:0.3 alpha:0.55] : [UIColor colorWithWhite:1.0 alpha:0.18];
    track.layer.borderColor = bOn ? [UIColor colorWithRed:1.0 green:0.85 blue:0.3 alpha:0.95].CGColor : [UIColor colorWithWhite:1.0 alpha:0.5].CGColor;
    aSwitchName[chip].alpha = bOn ? 1.0 : 0.75;
    UILabel* l = aSaberChips[chip];
    l.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.4].CGColor;
    l.layer.borderWidth = 1.5;
    l.alpha = bOn ? 1.0 : 0.8;
}

// A colour's dot and its name in a card (the name in the colour, paler)
static void IOSTouch_SetDot(UIView* dot, UILabel* name, int id, CGRect dotFrame)
{
    unsigned char r, g, b;
    iosSaber_ColourRGB(id, &r, &g, &b);
    dot.hidden = NO;
    dot.frame = dotFrame;
    dot.layer.cornerRadius = dotFrame.size.width * 0.5;
    dot.backgroundColor = [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1.0];
    const char* n = iosSaber_ColourName(id);
    name.hidden = NO;
    name.text = [NSString stringWithUTF8String:n ? n : ""];
    name.textColor = [UIColor colorWithRed:(r * 0.7 + 255 * 0.3) / 255.0 green:(g * 0.7 + 255 * 0.3) / 255.0 blue:(b * 0.7 + 255 * 0.3) / 255.0 alpha:1.0];
}

// A hand's card as the hand is now (k 0 the RIGHT card, 1 the LEFT): its
// colours -- one blade, a dot and the colour's name; two linked, two dots
// joined and the name once; two split, the row in two halves, each its
// blade's dot and name (smaller, condensed), a gold ring round the dot of
// the one blade the ring paints -- its HILT ("HILT", the hilt's name, >);
// its edge gold while it is the hand the ring paints (with two sabers)
- (void)layoutCard:(int)k
{
    const int hand = k ? IOSSABER_HAND_LEFT : IOSSABER_HAND_RIGHT;
    iosSaberWheelCard cd;
    iosSaberWheel_GetCard(hand, &cd);
    UILabel* c = aSaberChips[k ? IOSTOUCH_CHIP_CARD_L : IOSTOUCH_CHIP_CARD_R];
    const int bLit = cd.bPicked && iosSaberWheel_NumSabers() > 1;
    c.layer.borderColor = bLit ? [UIColor colorWithRed:1.0 green:0.85 blue:0.3 alpha:0.95].CGColor : [UIColor colorWithWhite:1.0 alpha:0.4].CGColor;
    c.layer.borderWidth = bLit ? 2.0 : 1.5;
    c.alpha = bLit ? 1.0 : 0.85;
    const CGFloat ym = 31.5;
    const int ringBlade = iosSaberWheel_GetSameColour() ? -1 : cd.pickedBlade;
    aCardRing[k].hidden = YES;
    aCardLink[k].hidden = YES;
    for (int b = 0; b < 2; b++) {
        aCardDot[k][b].hidden = YES;
        aCardColour[k][b].hidden = YES;
    }
    if (cd.numBlades > 1 && cd.bLinked) {
        // (two blades, linked: blade 2 follows blade 1 -- two dots joined, the name once)
        const CGFloat d0 = 10.0;
        for (int b = 0; b < 2; b++) IOSTouch_SetDot(aCardDot[k][b], aCardColour[k][0], cd.aColour[0], CGRectMake(d0 + 11.0 * b, ym - 3.2, 6.4, 6.4));
        UIView* link = aCardLink[k];
        link.hidden = NO;
        link.frame = CGRectMake(d0 + 3.0, ym - 1.1, 11.0, 2.2);
        link.backgroundColor = aCardDot[k][0].backgroundColor;
        UILabel* n = aCardColour[k][0];
        n.font = [UIFont boldSystemFontOfSize:10];
        n.minimumScaleFactor = 0.8;
        n.frame = CGRectMake(d0 + 21.5, ym - 7.0, IOSTOUCH_SABER_CARD_W - d0 - 21.5 - 5.0, 14.0);
        if (ringBlade >= 0) {
            // (either dot: blade 2 picked stays linked until given a colour of its own)
            aCardRing[k].hidden = NO;
            aCardRing[k].frame = CGRectMake(d0 + 11.0 * ringBlade - 1.9, ym - 5.1, 10.2, 10.2);
            aCardRing[k].layer.cornerRadius = 5.1;
        }
    }
    else if (cd.numBlades > 1) {
        // (two blades, each its own colour: a half of the row each)
        for (int b = 0; b < 2; b++) {
            const CGFloat dx = 5.0 + b * 47.0 + 2.0;
            IOSTouch_SetDot(aCardDot[k][b], aCardColour[k][b], cd.aColour[b], CGRectMake(dx, ym - 3.0, 6.0, 6.0));
            UILabel* n = aCardColour[k][b];
            n.font = IOSTouch_WheelFont(8.5);
            n.minimumScaleFactor = 7.5 / 8.5;
            n.frame = CGRectMake(dx + 10.0, ym - 6.0, 47.0 - 2.0 - 6.0 - 4.0 - 1.0, 12.0);
            if (ringBlade == b) {
                aCardRing[k].hidden = NO;
                aCardRing[k].frame = CGRectMake(dx - 1.9, ym - 4.9, 9.8, 9.8);
                aCardRing[k].layer.cornerRadius = 4.9;
            }
        }
    }
    else {
        IOSTouch_SetDot(aCardDot[k][0], aCardColour[k][0], cd.aColour[0], CGRectMake(10.0, ym - 3.5, 7.0, 7.0));
        UILabel* n = aCardColour[k][0];
        n.font = [UIFont boldSystemFontOfSize:10];
        n.minimumScaleFactor = 0.8;
        n.frame = CGRectMake(21.0, ym - 7.0, IOSTOUCH_SABER_CARD_W - 21.0 - 5.0, 14.0);
    }
    // HILT  STAFF >, in the middle of its button (dim with only one hilt to be had)
    const char* hn = iosSaber_HiltName(cd.hilt);
    UILabel* word = aCardHiltWord[k];
    UILabel* name = aCardHiltName[k];
    name.text = [NSString stringWithUTF8String:hn ? hn : ""];
    const CGFloat w1 = [word sizeThatFits:CGSizeMake(200.0, 30.0)].width, w2 = [name sizeThatFits:CGSizeMake(200.0, 30.0)].width, wc = 4.0;
    const CGFloat x = round(IOSTOUCH_SABER_HILT_W * 0.5 - (w1 + 4.0 + w2 + 4.0 + wc) * 0.5), ymid = IOSTOUCH_SABER_HILT_H * 0.5;
    word.frame = CGRectMake(x, 0.0, w1, IOSTOUCH_SABER_HILT_H);
    name.frame = CGRectMake(x + w1 + 4.0, 0.0, w2, IOSTOUCH_SABER_HILT_H);
    const CGFloat xc = x + w1 + 4.0 + w2 + 4.0;
    UIBezierPath* p = [UIBezierPath bezierPath];
    [p moveToPoint:CGPointMake(xc, ymid - 3.6)];
    [p addLineToPoint:CGPointMake(xc + wc, ymid)];
    [p addLineToPoint:CGPointMake(xc, ymid + 3.6)];
    aCardHiltArrow[k].path = p.CGPath;
    aCardHilt[k].alpha = iosSaber_NextHilt(cd.hilt) == cd.hilt ? IOSTOUCH_SABER_CHIP_DIM : 1.0;
}

// The saber wheel's parts beside the ring (only on that wheel), laid out
// (saberParts) and each as it is set: the cards, the switches (FILM dim
// while every hilt in use is CROSS), EQUIP (dim while there is no saber to
// take), the look's name
- (void)layoutSaberChips
{
    const int bSaber = iosTouch_bWheelOpen && iosTouch_wheelKind == IOSTOUCH_WHEEL_SABER;
    CGRect aFrame[IOSTOUCH_NUM_CHIPS];
    int aShown[IOSTOUCH_NUM_CHIPS];
    if (bSaber) [self saberParts:aFrame shown:aShown];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (int i = 0; i < IOSTOUCH_NUM_CHIPS; i++) {
        UILabel* l = aSaberChips[i];
        l.hidden = !bSaber || !aShown[i];
        if (l.hidden) continue;
        l.frame = aFrame[i];
        switch (i) {
        case IOSTOUCH_CHIP_EQUIP:
            // (opened from AUTOPLAY's panel: DONE, back to it, always lit)
            l.text = iosTouch_bPanelWheel ? @"DONE" : @"EQUIP";
            l.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.4].CGColor;
            l.layer.borderWidth = 1.5;
            l.alpha = (iosTouch_bPanelWheel || [self canEquipSaber]) ? 1.0 : 0.35;
            break;
        case IOSTOUCH_CHIP_LOOK:
            // at the top of the middle, over the colour's name: the look as it is now, a tap for the other
            l.layer.cornerRadius = aFrame[i].size.height * 0.5;
            l.text = [NSString stringWithUTF8String:iosSaber_LookName(iosSaber_GetLook())];
            l.adjustsFontSizeToFitWidth = YES;
            l.minimumScaleFactor = 0.7;
            l.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.4].CGColor;
            l.layer.borderWidth = 1.5;
            l.alpha = 1.0;
            break;
        case IOSTOUCH_CHIP_SHAPE:
            // (every hilt's blades, CROSS's too)
            [self setSwitch:i on:iosSaberShape_Get() == IOSSABERSHAPE_BEAM];
            break;
        case IOSTOUCH_CHIP_THROW:
            // (on while sithewok holds Saber Throw on the Force wheel, a little dim; else THROW as set)
            [self setSwitch:i on:iosSaberThrowJk_Get() || iosSaberThrowJk_CheatHeld()];
            if (iosSaberThrowJk_CheatHeld()) l.alpha = IOSTOUCH_SABER_CHIP_HELD;
            break;
        case IOSTOUCH_CHIP_AUTO:
            [self setSwitch:i on:iosSaberWheel_GetAuto()];
            break;
        case IOSTOUCH_CHIP_SAMECOLOUR:
            [self setSwitch:i on:iosSaberWheel_GetSameColour()];
            break;
        case IOSTOUCH_CHIP_SAMEHILT:
            [self setSwitch:i on:iosSaberWheel_GetSameHilt()];
            break;
        case IOSTOUCH_CHIP_PLUS:
            l.alpha = 1.0;
            break;
        case IOSTOUCH_CHIP_RANDOM:
            l.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.4].CGColor;
            l.layer.borderWidth = 1.5;
            l.alpha = 1.0;
            break;
        default:
            [self layoutCard:i == IOSTOUCH_CHIP_CARD_L];
            break;
        }
    }
    [CATransaction commit];
    if (iosTouch_bPadMasked) [self applyPadMask]; // (the parts shown over the hidden touch controls)
}

// LIGHT's, IR's and BACTA's pictures made: the three icons read here,
// through the game's file system (its thread's), the pictures made from them
// off the main thread (some tens of milliseconds: no hitch), then put up here
// (-itemPicsMade:). The text buttons meanwhile, and for good if the icons are
// missing or not the game's own (tried again as the overlay next shows: a
// new level, say)
typedef struct {
    unsigned char aBuf[3][IOSITEMICONS_FILE_MAX];
    unsigned char aSft[IOSITEMICONS_FILE_MAX]; // (BACTA's count's digits, the HUD's: iosItemIcons_ReadDigits)
    int aLen[3], s, px, bOk, sftLen, bDigits;
} iosTouchItemPicJob;

- (void)prepareItemPics
{
    CGFloat scale = [UIScreen mainScreen].scale;
    if (scale < 1.0) scale = 2.0;
    iosTouchItemPicJob* job = (iosTouchItemPicJob*)calloc(1, sizeof(iosTouchItemPicJob));
    itemPics = -1;
    if (!job) return;
    // (made a little bigger, then shrunk to the screen's own pixels: 115 on a
    // 3x screen, 77 on a 2x one)
    job->s = MAX(2, MIN(6, (int)ceil(IOSTOUCH_ITEM_PT_MAX * scale - 0.01)));
    job->px = (int)lround(IOSITEMICONS_GRID * IOSTOUCH_ITEM_PT_MAX * scale);
    if (!iosItemIcons_ReadFiles(job->aBuf, job->aLen)) {
        free(job);
        return;
    }
    job->sftLen = iosItemIcons_ReadDigits(job->aSft); // (0: none -- the rounded number)
    itemPics = 2;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        const unsigned char* aBm[3] = { job->aBuf[0], job->aBuf[1], job->aBuf[2] };
        job->bOk = iosItemIcons_PrepareFromSized(aBm, job->aLen, job->s, job->px);
        job->bDigits = job->bOk && job->sftLen > 0 && iosItemIcons_PrepareDigits(job->aSft, job->sftLen);
        dispatch_async(dispatch_get_main_queue(), ^{
            const int bOk = job->bOk;
            bCountDigits = job->bDigits;
            free(job);
            [self itemPicsMade:bOk];
        });
    });
}

// ...made (bOk) or not: put up, the buttons then the items alone -- no
// round, edge or name, and nothing cut off at their round (BACTA's count,
// the shadows, LIGHT's glow); the touch areas as they were
- (void)itemPicsMade:(int)bOk
{
    if (itemPics != 2) return;
    itemPics = -1;
    if (!bOk) return;
    CGFloat scale = [UIScreen mainScreen].scale;
    if (scale < 1.0) scale = 2.0;
    const int n = iosItemIcons_Size();
    for (int i = 0; i < IOSITEMICON_NUM_STILL; i++) {
        aItemStill[i] = IOSTouch_ImageFromRGBA(iosItemIcons_Still(i), n);
        if (!aItemStill[i]) bOk = 0;
    }
    if (!bOk) {
        for (int i = 0; i < IOSITEMICON_NUM_STILL; i++) {
            if (aItemStill[i]) CGImageRelease(aItemStill[i]);
            aItemStill[i] = NULL;
        }
        return;
    }
    // BACTA's count's pictures, if its digits were had (else the rounded number)
    for (int c = 1; c <= 9 && bCountDigits; c++) {
        if (aCountPic[c]) CGImageRelease(aCountPic[c]);
        aCountPic[c] = IOSTouch_ImageFromRGBA(iosItemIcons_Count(c), n);
        if (!aCountPic[c]) bCountDigits = 0;
    }
    if (!bCountDigits) {
        for (int c = 0; c < 10; c++) {
            if (aCountPic[c]) CGImageRelease(aCountPic[c]);
            aCountPic[c] = NULL;
        }
    }
    iosItemIcons_FreeCounts(); // (copied into the pictures: the pixels let go)
    itemPics = 1;
    bactaPicTanks = bactaPicGlow = bactaPicCount = -1;
    for (int k = 0; k < 3; k++) {
        const int btn = k == IOSITEMICONS_LIGHT ? BTN_LIGHT : k == IOSITEMICONS_IR ? BTN_IR : BTN_BACTA;
        aButtonViews[btn].text = @"";
        aButtonViews[btn].layer.borderWidth = 0.0;
        aButtonViews[btn].clipsToBounds = NO;
        aItemPic[k].hidden = NO;
        aItemPic[k].shouldRasterize = YES; // (its shadow drawn once, not each frame)
        aItemPic[k].rasterizationScale = scale;
    }
    [self refreshItemPics];
    [self refreshButtonLooks];
}

// (the icons not to be had: tried again as the overlay next shows)
- (void)retryItemPics
{
    if (itemPics == -1) itemPics = 0;
    if (weaponPics == -1) weaponPics = 0; // (the weapon wheel's likewise)
}

// A w x h premultiplied RGBA picture as an image
static CGImageRef IOSTouch_ImageFromRGBAWH(const unsigned char* px, int w, int h)
{
    if (!px || w <= 0 || h <= 0) return NULL;
    const size_t len = (size_t)w * (size_t)h * 4;
    void* copy = malloc(len);
    if (!copy) return NULL;
    memcpy(copy, px, len);
    CGDataProviderRef dp = CGDataProviderCreateWithData(NULL, copy, len, IOSTouch_FreePixels);
    if (!dp) {
        free(copy);
        return NULL;
    }
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGImageRef img = cs ? CGImageCreate(w, h, 8, 32, (size_t)w * 4, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast | kCGBitmapByteOrderDefault,
                                        dp, NULL, false, kCGRenderingIntentDefault)
                        : NULL;
    if (cs) CGColorSpaceRelease(cs);
    CGDataProviderRelease(dp);
    return img;
}

// The open wheel's ring as layoutWheel lays it out, for this view's size
- (CGFloat)wheelRingR1:(CGFloat*)pR0
{
    CGRect b = self.bounds;
    UIEdgeInsets in = self.safeAreaInsets;
    CGFloat R1;
    iosTouch_WheelPlace(MAX(in.left, 8.0), b.size.width - MAX(in.right, 8.0), MAX(in.top, 8.0), b.size.height - MAX(in.bottom, 8.0), &R1);
    if (pR0) *pR0 = round(R1 * IOSTOUCH_WHEEL_R0_FRAC);
    return R1;
}

// Where each weapon's picture goes in its slice of a ring (R0, R1): kept
// until the ring changes. Made where the pictures are, then here again only
// if the screen's size has changed.
static void iosTouch_FitWeaponPics(iosWeaponPicFit* aFit, int* aOk, CGFloat R0, CGFloat R1)
{
    const iosTouchWheelMap* m = iosGame_IsMots() ? &iosTouch_motsWeaponWheel : &iosTouch_jkWeaponWheel;
    for (int i = 0; i < IOSTOUCH_WHEEL_MAX; i++) {
        aOk[i] = i < m->numSlices && iosWeaponPics_Fit(m->aSlices[i].bin, m->aSlices[i].deg, m->sliceDeg, (float)R0, (float)R1, &aFit[i]);
    }
}

// The weapon wheel's pictures made: the models read here, through the game's
// file system (its thread's), the pictures drawn and fitted off the main
// thread (some hundreds of milliseconds), then put up here. The wheel keeps
// its names meanwhile, and for good if no model could be read (tried again as
// the overlay next shows)
typedef struct {
    iosWeaponPicsFiles* files;
    int px, n;
    CGFloat R0, R1;
    iosWeaponPicFit aFit[IOSTOUCH_WHEEL_MAX];
    int aOk[IOSTOUCH_WHEEL_MAX];
} iosTouchWeaponPicJob;

- (void)prepareWeaponPics
{
    CGFloat scale = [UIScreen mainScreen].scale;
    if (scale < 1.0) scale = 2.0;
    weaponPics = -1;
    iosTouchWeaponPicJob* job = (iosTouchWeaponPicJob*)calloc(1, sizeof(iosTouchWeaponPicJob));
    if (!job) return;
    // (the biggest a picture shows, about 120 pt, in the screen's own pixels)
    job->px = MAX(120, MIN(420, (int)ceil(120.0 * scale)));
    job->R1 = [self wheelRingR1:&job->R0];
    job->files = iosWeaponPics_ReadFiles(iosGame_IsMots());
    if (!job->files) {
        free(job);
        return;
    }
    weaponPics = 2;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        job->n = iosWeaponPics_Make(job->files, job->px);
        iosWeaponPics_FreeFiles(job->files);
        job->files = NULL;
        if (job->n) iosTouch_FitWeaponPics(job->aFit, job->aOk, job->R0, job->R1);
        dispatch_async(dispatch_get_main_queue(), ^{
            [self weaponPicsMade:job];
            free(job);
        });
    });
}

- (void)weaponPicsMade:(iosTouchWeaponPicJob*)job
{
    if (weaponPics != 2) return;
    weaponPics = -1;
    if (!job->n) return;
    const iosTouchWheelMap* m = iosGame_IsMots() ? &iosTouch_motsWeaponWheel : &iosTouch_jkWeaponWheel;
    int nMade = 0;
    for (int i = 0; i < IOSTOUCH_WHEEL_MAX; i++) {
        if (aWeaponPic[i]) CGImageRelease(aWeaponPic[i]);
        aWeaponPic[i] = NULL;
        if (i >= m->numSlices) continue;
        int w = 0, h = 0;
        const unsigned char* px = iosWeaponPics_Pic(m->aSlices[i].bin, &w, &h);
        aWeaponPic[i] = IOSTouch_ImageFromRGBAWH(px, w, h);
        nMade += aWeaponPic[i] != NULL;
    }
    iosWeaponPics_FreePixels(); // (copied into the images)
    if (!nMade) return;
    memcpy(aPicFit, job->aFit, sizeof(aPicFit));
    memcpy(aPicFitOk, job->aOk, sizeof(aPicFitOk));
    picFitR1 = job->R1;
    weaponPics = 1;
    // (the weapon wheel open now: laid out again with them)
    if (iosTouch_bWheelOpen && iosTouch_wheelKind == IOSTOUCH_WHEEL_WEAPONS) [self layoutWheel];
}

// A colour from 0xRRGGBB
static UIColor* IOSTouch_RGB(unsigned int rgb)
{
    return [UIColor colorWithRed:((rgb >> 16) & 0xFF) / 255.0 green:((rgb >> 8) & 0xFF) / 255.0 blue:(rgb & 0xFF) / 255.0 alpha:1.0];
}

// The system's rounded font (SF Pro Rounded) at this size and weight
static UIFont* IOSTouch_RoundedFont(CGFloat size, UIFontWeight weight)
{
    UIFont* f = [UIFont systemFontOfSize:size weight:weight];
    UIFontDescriptor* d = [f.fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
    return d ? [UIFont fontWithDescriptor:d size:size] : f;
}

// BACTA's count on its glass (-refreshItemPics): the HUD's own digits'
// picture where they were had (1-9); else the rounded number, the lilac
// figures over their dark purple edge, a stroke as wide as two edges round
// each (half of it under the lilac), at full size or as big as fits its room
- (void)setBactaCount:(int)count
{
    // (the HUD's digits, 1-9, where they were had)
    const int bDigits = bCountDigits && count >= 1 && count <= 9 && aCountPic[count];
    bactaCountPic.hidden = !bDigits;
    if (bDigits) bactaCountPic.contents = (__bridge id)aCountPic[count];
    for (int k = 0; k < 2; k++) aBactaNum[k].hidden = count <= 0 || bDigits;
    if (count <= 0 || bDigits) return;
    NSString* t = [NSString stringWithFormat:@"%d", count];
    // (its measures were made for 1.6 pt a grid unit: as big as the picture is now)
    const CGFloat k = iosTouch_ItemPt(IOSITEMICONS_BACTA, iosTouch_BaseRadius(BTN_BACTA)) / 1.6, room = IOSTOUCH_BACTA_NUM_ROOM * k;
    CGFloat size = IOSTOUCH_BACTA_NUM_FONT * k;
    const CGFloat w = [t sizeWithAttributes:@{ NSFontAttributeName: IOSTouch_RoundedFont(size, UIFontWeightHeavy) }].width;
    if (w + 2.0 * IOSTOUCH_BACTA_NUM_EDGE > room)
        size = floor(size * (room - 2.0 * IOSTOUCH_BACTA_NUM_EDGE) / w * 4.0) / 4.0;
    UIFont* f = IOSTouch_RoundedFont(size, UIFontWeightHeavy);
    UIColor* edge = IOSTouch_RGB(IOSTOUCH_BACTA_NUM_EDGE_RGB), *fill = IOSTouch_RGB(IOSTOUCH_BACTA_NUM_FILL_RGB);
    // (the stroke's width in hundredths of the size; negative: filled and stroked)
    NSDictionary* aEdge = @{ NSFontAttributeName: f, NSForegroundColorAttributeName: edge, NSStrokeColorAttributeName: edge,
                             NSStrokeWidthAttributeName: @(-200.0 * IOSTOUCH_BACTA_NUM_EDGE / size) };
    NSDictionary* aFill = @{ NSFontAttributeName: f, NSForegroundColorAttributeName: fill };
    aBactaNum[0].attributedText = IOSTOUCH_AUTORELEASE([[NSAttributedString alloc] initWithString:t attributes:aEdge]);
    aBactaNum[1].attributedText = IOSTOUCH_AUTORELEASE([[NSAttributedString alloc] initWithString:t attributes:aFill]);
}

// The pictures as the items are: LIGHT and IR off or on; BACTA's liquid
// for the tanks carried (a fifth each, five full), flashing brighter on a tap
// (bactaGlow), its count on its glass (1 and up)
- (void)refreshItemPics
{
    if (itemPics != 1) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    // (each set only as it changes: a picture set again would be drawn again)
    id light = (__bridge id)aItemStill[aItemActive[BTN_LIGHT] ? IOSITEMICON_LIGHT_ON : IOSITEMICON_LIGHT_OFF];
    id ir = (__bridge id)aItemStill[aItemActive[BTN_IR] ? IOSITEMICON_IR_ON : IOSITEMICON_IR_OFF];
    if (aItemPic[IOSITEMICONS_LIGHT].contents != light) aItemPic[IOSITEMICONS_LIGHT].contents = light;
    if (aItemPic[IOSITEMICONS_IR].contents != ir) aItemPic[IOSITEMICONS_IR].contents = ir;
    const int tanks = MAX(0, MIN(5, aItemAmount[BTN_BACTA])), glow = (int)lround(MAX(0.0, MIN(1.0, bactaGlow)) * 20.0);
    if (tanks != bactaPicTanks || glow != bactaPicGlow) {
        const int n = iosItemIcons_Size();
        unsigned char* px = (unsigned char*)malloc((size_t)n * n * 4);
        if (px && iosItemIcons_BactaFlash(tanks / 5.0f, glow / 20.0f, px)) {
            CGImageRef img = IOSTouch_ImageFromRGBA(px, n);
            if (img) {
                aItemPic[IOSITEMICONS_BACTA].contents = (__bridge id)img;
                CGImageRelease(img);
                bactaPicTanks = tanks;
                bactaPicGlow = glow;
            }
        }
        free(px);
    }
    const int count = aItemAmount[BTN_BACTA];
    if (count != bactaPicCount) {
        bactaPicCount = count;
        [self setBactaCount:count];
    }
    [CATransaction commit];
}

// SABER's picture as the sabers are now (iosSaberWheel_GetIcon: each hand's
// hilt, each blade's colour, a FOLD open or folded), in the look's swatches:
// drawn again whenever one of them changes (each tick; at once on the wheel)
- (void)refreshSaberIcons
{
    iosSaberWheelIcon ic;
    iosSaberWheel_GetIcon(&ic);
    const int look = iosSaber_GetLook();
    // (drawn again when the radius or a blade's colour changes too: the first
    // picture was made as the overlay was, before its radius was kept, at
    // none -- an empty button until the saber's look changed, the owner's
    // "empty until I equip it" -- and the game's own colour, GAME, only
    // becomes the blade's real one once the saber is loaded; until then
    // GAME's own swatch)
    const CGFloat r = iosTouch_BaseRadius(BTN_SABER);
    unsigned rgb = 2166136261u;
    for (int h = 0; h < IOSSABER_NUM_HANDS; h++) {
        for (int b = 0; b < 2; b++) {
            unsigned char cr, cg, cb;
            iosSaber_IconRGB(ic.aHand[h].aColour[b], &cr, &cg, &cb);
            rgb = (rgb ^ (unsigned)((cr << 16) | (cg << 8) | cb)) * 16777619u;
        }
    }
    if (saberIcon && bSaberIconSet && look == saberIconLook && r == saberIconR && rgb == saberIconRGB
        && !memcmp(&ic, &saberIconShown, sizeof(ic)))
        return;
    saberIconShown = ic;
    saberIconLook = look;
    saberIconR = r;
    saberIconRGB = rgb;
    bSaberIconSet = 1;
    saberIconDraws++;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    CALayer* L = IOSTouch_MakeSaberIcon(r, &ic); // (drawn at the normal size: MOVE BUTTONS' size scales the button)
    if (saberIcon) [saberIcon removeFromSuperlayer];
    [aButtonViews[BTN_SABER].layer insertSublayer:L below:saberRing];
    saberIcon = L;
    [CATransaction commit];
}

// The ring a wheel button fills while held still
- (CAShapeLayer*)wheelRingOf:(int)button
{
    if (button == BTN_NEXTWPN) return weaponRing;
    if (button == BTN_LASTWPN) return lastRing;
    if (button == BTN_SABER) return saberRing;
    return wheelRing;
}

- (void)setShowCamera:(int)bShow
{
    iosTouch_bShowCamera = bShow != 0;
    aButtonViews[BTN_CAMERA].hidden = !iosTouch_bShowCamera;
    [[NSUserDefaults standardUserDefaults] setBool:(iosTouch_bShowCamera ? YES : NO) forKey:IOSTOUCH_CAMERA_DEFAULTS_KEY];
    [self refreshButtonLooks];
    // Photos access is asked for now, the first time, never in the middle of
    // play; the game holds still while the question is up
    if (iosTouch_bShowCamera && iosPhotos_AskAccess(iosTouch_PhotosAsked)) {
        iosGame_SetHoldReason(IOSGAME_HOLD_PHOTOS, 1);
        iosTouch_bPhotosAsking = 1;
    }
}

// Lets go of any touch on a row's buttons that is going away
- (void)releaseOptTouches
{
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (s->touch && s->role == ROLE_BUTTON && iosTouch_IsOptButton(s->button) && aButtonViews[s->button].hidden) {
            if (iosTouch_aButtonHeld[s->button] > 0) iosTouch_aButtonHeld[s->button]--;
            s->role = ROLE_IGNORED;
        }
    }
}

// Opens a row under the tray (IOSTOUCH_ROW_*), closing any other: only one
// is open at a time (the photo kinds go with the camera options)
- (void)setOptRow:(int)row
{
    if (iosTouch_optRow == row) return;
    // (OPACITY's slider going away: the strength kept, however it was set)
    if (iosTouch_optRow == IOSTOUCH_ROW_OPACITY)
        [[NSUserDefaults standardUserDefaults] setFloat:iosTouch_opacity forKey:IOSTOUCH_OPACITY_DEFAULTS_KEY];
    // (HUD's slider likewise)
    if (iosTouch_optRow == IOSTOUCH_ROW_HUD)
        [[NSUserDefaults standardUserDefaults] setFloat:iosHudGauge_Opacity() forKey:IOSTOUCH_HUDOPACITY_DEFAULTS_KEY];
    iosTouch_optRow = row;
    if (row != IOSTOUCH_ROW_CAMERA) iosTouch_bKindsOpen = 0;
    gyroOptBack.hidden = row != IOSTOUCH_ROW_GYRO;
    for (int i = BTN_GYROOPT_FIRST; i <= BTN_GYROOPT_LAST; i++) aButtonViews[i].hidden = row != IOSTOUCH_ROW_GYRO;
    camRowBack.hidden = row != IOSTOUCH_ROW_CAMERA;
    for (int i = BTN_CAMROW_FIRST; i <= BTN_CAMROW_LAST; i++) aButtonViews[i].hidden = row != IOSTOUCH_ROW_CAMERA;
    camOptBack.hidden = !iosTouch_bKindsOpen;
    for (int i = BTN_CAMOPT_FIRST; i <= BTN_CAMOPT_LAST; i++) aButtonViews[i].hidden = !iosTouch_bKindsOpen;
    opacityBack.hidden = row != IOSTOUCH_ROW_OPACITY;
    opacitySlider.value = iosTouch_opacity;
    hudBack.hidden = row != IOSTOUCH_ROW_HUD;
    if (row == IOSTOUCH_ROW_HUD) [self layoutHudPanel];
    if (row == IOSTOUCH_ROW_OPACITY) [self refreshIconThumbs];
    [self placeVersionLabel];
    [self releaseOptTouches];
    [self refreshGyroLabels];
    [self refreshButtonLooks];
}

// Opens or closes the photo kinds' row, under the camera options
- (void)setKindsOpen:(int)bOpen
{
    bOpen = bOpen != 0 && iosTouch_optRow == IOSTOUCH_ROW_CAMERA;
    if (iosTouch_bKindsOpen == bOpen) return;
    iosTouch_bKindsOpen = bOpen;
    camOptBack.hidden = !bOpen;
    for (int i = BTN_CAMOPT_FIRST; i <= BTN_CAMOPT_LAST; i++) aButtonViews[i].hidden = !bOpen;
    [self placeVersionLabel];
    [self releaseOptTouches];
    [self refreshButtonLooks];
}

// A row's button tapped. The row stays open for another tap (a touch
// anywhere else closes it).
- (void)useOptButton:(int)button
{
    switch (iosTouch_aButtons[button].kind) {
        case KIND_GYROMODE:
            if (iosTouch_GyroAvailable()) iosTouch_GyroNextMode();
            break;
        case KIND_GYROSENS:
            if (iosTouch_GyroAvailable()) iosTouch_GyroNextSens();
            break;
        case KIND_CAMPHOTO:
            [self setKindsOpen:!iosTouch_bKindsOpen];
            break;
        case KIND_SELFIES:
            iosTouch_selfieShots = iosTouch_selfieShots == 1 ? 3 : (iosTouch_selfieShots == 3 ? 5 : 1);
            [[NSUserDefaults standardUserDefaults] setInteger:iosTouch_selfieShots forKey:IOSTOUCH_SELFIES_DEFAULTS_KEY];
            break;
        case KIND_CAMKIND:
            [self toggleCameraKind:button];
            break;
        case KIND_FREEZEOPT:
            iosTouch_bFreezeOn = !iosTouch_bFreezeOn;
            [[NSUserDefaults standardUserDefaults] setBool:(iosTouch_bFreezeOn ? YES : NO) forKey:IOSTOUCH_FREEZE_DEFAULTS_KEY];
            break;
        default:
            break;
    }
    [self refreshGyroLabels];
    [self refreshButtonLooks];
}

// A camera option tapped: its kind of photo ticked or unticked (the last one
// ticked stays: a tap always takes something)
- (void)toggleCameraKind:(int)button
{
    int bit = iosTouch_aButtons[button].bin;
    if ((iosTouch_cameraKinds & bit) && !(iosTouch_cameraKinds & ~bit)) return;
    iosTouch_cameraKinds ^= bit;
    [[NSUserDefaults standardUserDefaults] setInteger:iosTouch_cameraKinds forKey:IOSTOUCH_CAMKINDS_DEFAULTS_KEY];
    [self refreshButtonLooks];
}

// The CAMERA button tapped: the ticked photos at the next frame drawn
- (void)takePhotos
{
    if (!iosCapture_Request(iosTouch_cameraKinds, IOSCAPTURE_MODE_PHOTO)) return; // the last ones are still being saved
    iosTouch_tCameraAsked = CACurrentMediaTime();
    [cameraTap prepare];
}

// A burst: starts on a finger slid off CAMERA, then a clean shot every
// IOSTOUCH_BURST_GAP (or as soon after as the saving keeps up) until it
// lifts, up to IOSTOUCH_BURST_MAX
- (void)startBurst:(UITouch*)t
{
    iosTouch_pBurstTouch = t;
    iosTouch_burstShots = 0;
    iosTouch_tBurstNext = 0;
    iosPhotos_SetBatch(1);
    burstLabel.text = @"0";
    burstLabel.hidden = NO;
    [self refreshButtonLooks];
}

- (void)tickBurst:(CFTimeInterval)now
{
    if (!iosTouch_pBurstTouch || iosTouch_burstShots >= IOSTOUCH_BURST_MAX || now < iosTouch_tBurstNext) return;
    if (!iosCapture_Request(IOSCAPTURE_CLEAN, IOSCAPTURE_MODE_BURST)) return; // try again next frame
    iosTouch_tCameraAsked = now;
    iosTouch_burstShots++;
    iosTouch_tBurstNext = now + IOSTOUCH_BURST_GAP;
    burstLabel.text = [NSString stringWithFormat:@"%d", iosTouch_burstShots];
}

- (void)endBurst
{
    if (!iosTouch_pBurstTouch) return;
    iosTouch_pBurstTouch = nil;
    burstLabel.hidden = YES;
    iosPhotos_SetBatch(0);
    [self refreshButtonLooks];
}

// The selfie: the CAMERA button held still IOSTOUCH_SELFIE_HOLD. The game
// holds still and everyone near poses for a camera held out at arm's length,
// for one photo or several (the camera options' SELFIES), each posed afresh
// (iosSelfieShots runs it, with iosSelfie and iosCapture); the touch buttons
// go while it is up, and touches are ignored, so nothing can let the game go
// on in the middle of it. Then all as it was.
- (void)startSelfie
{
    if (iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE || iosTouch_bFreezing || iosTouch_bCinema) return;
    // (a burst on another finger ends first: its end would take the selfie's
    // photos out of their batch, and its waiting capture would hold the
    // selfie up)
    [self endBurst];
    int numPeople = 0;
    const int r = iosSelfieShots_Start(iosTouch_selfieShots, enh_Now(), &numPeople);
    if (r != IOSSELFIESHOTS_STARTED) {
        iosGame_ShowMessage(r == IOSSELFIESHOTS_BUSY ? "Still saving the last photo" : "Can't take a selfie here");
        return;
    }
    iosTouch_selfieFlashes = 0;
    iosTouch_selfieStage = IOSTOUCH_SELFIE_POSING;
    [self hideForPhotosKeeping:nil];
    [cameraTap prepare];
}

// A selfie or Action Freeze starting: every touch now down is let go (the
// game sees no buttons held, no stick), the tray closes and everything is
// hidden but `keep` (put back by -showAfterPhotos)
- (void)hideForPhotosKeeping:(UIView*)keep
{
    bactaTaps = 0; // (BACTA's taps not yet sent: dropped -- -tick stands aside while the photos go on)
    [self setTrayOpen:0];
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (s->touch) s->role = ROLE_IGNORED;
    }
    memset(iosTouch_aButtonHeld, 0, sizeof(iosTouch_aButtonHeld));
    iosTouch_bStickActive = 0;
    iosTouch_stickX = iosTouch_stickY = 0.0f;
    [self hideStick];
    iosTouch_RecomputeKeys();
    // (counted without the flash, which moves to the top when it goes off)
    int k = 0;
    for (UIView* v in self.subviews) {
        if (v == cameraFlash || k >= IOSTOUCH_MAX_SUBVIEWS) continue;
        aSelfieAlpha[k++] = v.alpha;
        if (v != keep) v.alpha = 0.0;
    }
    [self refreshButtonLooks];
}

- (void)showAfterPhotos
{
    // (a mouse or trackpad moved meanwhile doesn't turn the view afterwards)
    Window_lastXRel = 0;
    Window_lastYRel = 0;
    int k = 0;
    for (UIView* v in self.subviews) {
        if (v == cameraFlash || k >= IOSTOUCH_MAX_SUBVIEWS) continue;
        v.alpha = aSelfieAlpha[k++];
    }
    [self refreshButtonLooks];
}

// Action Freeze (CAMERA slid down, with FREEZE on): the game stops just as
// it is, and the camera can move round it to take photos; the X goes back
- (void)startFreeze
{
    if (iosTouch_bFreezing || iosTouch_bCinema || iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE) return;
    [self endBurst];
    if (!iosFreeze_Begin()) {
        iosGame_ShowMessage("Can't freeze here");
        return;
    }
    iosTouch_bFreezing = 1;
    memset(iosTouch_aFreezeMove, 0, sizeof(iosTouch_aFreezeMove));
    memset(iosTouch_aFreezeMid, 0, sizeof(iosTouch_aFreezeMid));
    iosFreeze_SetSmooth(1);
    [self hideForPhotosKeeping:aButtonViews[BTN_CAMERA]];
    freezeClose.hidden = NO;
    freezeClose.alpha = 1.0; // (not brought to the front: -showAfterPhotos puts each view back by its place in the order)
    [cameraTap prepare];
}

- (void)endFreeze
{
    if (!iosTouch_bFreezing) return;
    iosTouch_bFreezing = 0;
    // (a photo asked for and not taken yet would be of the game's own view)
    if (iosTouch_tCameraAsked) {
        iosCapture_Cancel();
        iosTouch_tCameraAsked = 0;
    }
    iosFreeze_End(); // (all as it was: the game goes on from the same moment)
    // Its touches are let go (still down, they only lift)
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (s->touch) s->role = ROLE_IGNORED;
    }
    freezeClose.hidden = YES;
    [self showAfterPhotos];
}

// A finger moving the Action Freeze camera: alone, it turns it round what
// it looks at (what is on screen follows the finger); with a second one, the
// two move it across (by their middle) and zoom (by their spread)
- (void)moveFreeze:(iosTouchSlot*)s to:(CGPoint)p
{
    iosTouchSlot* other = NULL;
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES && !other; i++) {
        iosTouchSlot* o = &iosTouch_aSlots[i];
        if (o != s && o->touch && o->role == ROLE_FREEZE) other = o;
    }
    if (!other) {
        iosTouch_aFreezeMove[IOSTOUCH_FZ_YAW] -= (float)(p.x - s->last.x) * IOSTOUCH_FREEZE_ORBIT;
        iosTouch_aFreezeMove[IOSTOUCH_FZ_PITCH] -= (float)(p.y - s->last.y) * IOSTOUCH_FREEZE_ORBIT;
        return;
    }
    const CGFloat h = self.bounds.size.height > 1.0 ? self.bounds.size.height : 1.0;
    const CGPoint o = other->last;
    const CGFloat oldDist = hypot(s->last.x - o.x, s->last.y - o.y), newDist = hypot(p.x - o.x, p.y - o.y);
    // (the middle moves by half of this finger's move)
    iosTouch_aFreezeMove[IOSTOUCH_FZ_PANX] += (float)((p.x - s->last.x) * 0.5 / h);
    iosTouch_aFreezeMove[IOSTOUCH_FZ_PANY] += (float)((p.y - s->last.y) * 0.5 / h);
    if (oldDist > 8.0 && newDist > 8.0) iosTouch_aFreezeMove[IOSTOUCH_FZ_ZOOM] += (float)log(newDist / oldDist);
}

// Once per frame in Action Freeze: the camera follows the fingers' moves so
// far, part of the way (the rest next frame), so each frame moves it about
// as much as the last; it glides to a stop after they lift
- (void)tickFreeze:(CFTimeInterval)dt
{
    if (dt > 0.1) dt = 0.1;
    const float k = (float)(1.0 - exp(-(dt > 0 ? dt : 0.0) / IOSTOUCH_FREEZE_SMOOTH));
    float a[IOSTOUCH_FZ_NUM];
    for (int i = 0; i < IOSTOUCH_FZ_NUM; i++) {
        // (two smoothing steps: what an uneven run of touches leaves
        // uneven after the first, the second evens out)
        const float m = iosTouch_aFreezeMove[i] * k;
        iosTouch_aFreezeMove[i] -= m;
        iosTouch_aFreezeMid[i] += m;
        a[i] = iosTouch_aFreezeMid[i] * k;
        iosTouch_aFreezeMid[i] -= a[i];
        if (fabsf(iosTouch_aFreezeMove[i]) + fabsf(iosTouch_aFreezeMid[i]) < 1e-5f) iosTouch_aFreezeMove[i] = iosTouch_aFreezeMid[i] = 0;
    }
    if ((a[IOSTOUCH_FZ_YAW] != 0 || a[IOSTOUCH_FZ_PITCH] != 0) && !iosFreeze_Orbit(a[IOSTOUCH_FZ_YAW], a[IOSTOUCH_FZ_PITCH])) {
        // (a wall that way: the rest is dropped)
        iosTouch_aFreezeMove[IOSTOUCH_FZ_YAW] = iosTouch_aFreezeMid[IOSTOUCH_FZ_YAW] = 0;
        iosTouch_aFreezeMove[IOSTOUCH_FZ_PITCH] = iosTouch_aFreezeMid[IOSTOUCH_FZ_PITCH] = 0;
    }
    if (a[IOSTOUCH_FZ_PANX] != 0 || a[IOSTOUCH_FZ_PANY] != 0) iosFreeze_Pan(a[IOSTOUCH_FZ_PANX], a[IOSTOUCH_FZ_PANY]);
    if (a[IOSTOUCH_FZ_ZOOM] != 0) iosFreeze_Zoom(expf(a[IOSTOUCH_FZ_ZOOM]));
    // (then the engine's enh_Tick, this same frame: iosFreeze_Frame)
}

// The cinematic burst (CAMERA slid up, with FREEZE on): the action frozen,
// five photos round it (iosCinema), then the game goes on; nothing shown
// and every touch ignored meanwhile, as for a selfie
- (void)startCinema
{
    if (iosTouch_bCinema || iosTouch_bFreezing || iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE) return;
    [self endBurst]; // (its waiting capture would hold it up)
    const int r = iosCinema_Start(enh_Now());
    if (r != IOSCINEMA_STARTED) {
        iosGame_ShowMessage(r == IOSCINEMA_BUSY ? "Still saving the last photo" : "Can't freeze here");
        return;
    }
    iosTouch_bCinema = 1;
    [self hideForPhotosKeeping:nil];
    [cameraTap prepare];
}

- (void)endCinema
{
    if (!iosTouch_bCinema) return;
    iosTouch_bCinema = 0;
    iosCinema_Stop(); // (when ended early: a menu, the overlay going...)
    [self showAfterPhotos];
}

// CAMERA tapped in Action Freeze: one clean photo of the frozen moment (the
// HUD isn't drawn from its camera, so the other kinds would be the same)
- (void)takeFreezePhoto
{
    if (!iosCapture_Request(IOSCAPTURE_CLEAN, IOSCAPTURE_MODE_PHOTO)) {
        iosGame_ShowMessage("Still saving the last photo");
        return;
    }
    iosTouch_tCameraAsked = CACurrentMediaTime();
    [cameraTap prepare];
}

- (void)tickSelfie:(CFTimeInterval)now
{
    if (iosTouch_selfieStage == IOSTOUCH_SELFIE_NONE) return;
    // (the engine runs it, enh_Tick, just after this, and says when it is
    // over: iosTouch_PhotoModeEnded; this only if that was missed)
    if (!iosSelfieShots_IsActive()) [self endSelfie];
}

// Everything as it was; the game goes on
- (void)endSelfie
{
    if (iosTouch_selfieStage == IOSTOUCH_SELFIE_NONE) return;
    iosTouch_selfieStage = IOSTOUCH_SELFIE_NONE;
    iosSelfieShots_Stop(); // (when ended early: the app going to the background...)
    [self showAfterPhotos];
}

// Right after photos were taken (iosPhotos), so none of it is in them; a
// lighter flash for each shot of a burst
- (void)cameraFeedback:(int)mode
{
    // (a selfie's photos come a frame apart: after its first, the lighter
    // flash and click a burst's take)
    const int bBurst = mode == IOSCAPTURE_MODE_BURST || (mode == IOSCAPTURE_MODE_SELFIE && iosTouch_selfieFlashes++ > 0);
    iosTouch_tCameraAsked = 0;
    [cameraFlash.layer removeAllAnimations];
    [self addSubview:cameraFlash]; // on top
    cameraFlash.frame = self.bounds;
    cameraFlash.alpha = bBurst ? 0.35 : 0.85;
    cameraFlash.hidden = NO;
    [UIView animateWithDuration:(bBurst ? 0.12 : 0.3) delay:0 options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction
                     animations:^{ self->cameraFlash.alpha = 0.0; }
                     completion:^(BOOL done) { if (done) self->cameraFlash.hidden = YES; }];
    AudioServicesPlaySystemSound((bBurst && iosTouch_burstSound) ? iosTouch_burstSound : IOSTOUCH_CAMERA_SOUND);
    [cameraTap impactOccurred];
}

// What the tray's GYRO and its options say (the mode it is on in, or OFF;
// the mode it goes on in; the sensitivity), and the camera options' SELFIES
- (void)refreshGyroLabels
{
    static const char* aModeName[IOSTOUCH_GYRO_NUM_MODES] = { "OFF", "TOUCH", "ALWAYS" };
    aButtonViews[BTN_TRAYGYRO].text = iosTouch_GyroAvailable() ? [NSString stringWithFormat:@"GYRO\n%s", aModeName[iosTouch_gyroMode]]
                                                               : @"NO\nGYRO";
    aButtonViews[BTN_GYROOPT_MODE].text = [NSString stringWithFormat:@"MODE\n%s", aModeName[iosTouch_gyroLastMode]];
    aButtonViews[BTN_GYROOPT_SENS].text = [NSString stringWithFormat:@"SENS\n%.1fx", (double)iosTouch_aGyroSens[iosTouch_gyroSens]];
    aButtonViews[BTN_CAMROW_SELFIES].text = [NSString stringWithFormat:@"SELFIES\n%d", iosTouch_selfieShots];
    aButtonViews[BTN_CAMROW_FREEZE].text = iosTouch_bFreezeOn ? @"FREEZE\nON" : @"FREEZE\nOFF";
    static NSString* aJumpName[IOSGAME_JUMP_NUM_STYLES] = { @"JUMP\nSMOOTH", @"JUMP\nSTEPS", @"JUMP\nCLASSIC" };
    aButtonViews[BTN_TRAYJUMP].text = aJumpName[iosTouch_jumpStyle];
    aButtonViews[BTN_TRAYCTRL].text = iosTouch_bSwapped ? @"CONTROLS\nSWAPPED" : @"CONTROLS\nNORMAL";
    aButtonViews[BTN_TRAYLOOK].text = [NSString stringWithFormat:@"LOOK\n%gx", (double)iosTouch_lookScale];
    aButtonViews[BTN_TRAYBUTTONS].text = @"BUTTONS";
    static NSString* aHudName[IOSHUDLOOK_COUNT] = { [IOSHUDLOOK_SPLIT] = @"HUD\nSPLIT", [IOSHUDLOOK_STRIP] = @"HUD\nSTRIP",
                                                    [IOSHUDLOOK_CLASSIC] = @"HUD\nCLASSIC", [IOSHUDLOOK_NONE] = @"HUD\nNONE" };
    aButtonViews[BTN_TRAYHUD].text = aHudName[iosHudGauge_Look()];
    opacityValue.text = [NSString stringWithFormat:@"%d%%", (int)lroundf(iosTouch_opacity * 100.0f)];
    hudOpacityValue.text = [NSString stringWithFormat:@"%d%%", (int)lroundf(iosHudGauge_Opacity() * 100.0f)];
    aButtonViews[BTN_TRAYFPS].text = [NSString stringWithFormat:@"FPS\n%d", iosTouch_maxFps];
    // GYRO and SENS say what they are set to on a second line: at the size
    // of a two-line label, condensed so "ALWAYS" fits a circle this small,
    // and smaller where a line is longer ("CONTROLS"), inside the 1.5 pt border
    static const int aTwoLine[] = { BTN_TRAYGYRO, BTN_TRAYLOOK, BTN_TRAYHUD, BTN_TRAYFPS, BTN_TRAYJUMP, BTN_TRAYCTRL, BTN_GYROOPT_MODE, BTN_GYROOPT_SENS, BTN_CAMROW_SELFIES, BTN_CAMROW_FREEZE };
    for (int k = 0; k < IOSTOUCH_COUNT(aTwoLine); k++) {
        const int i = aTwoLine[k];
        const CGFloat r = iosTouch_aButtons[i].radius;
        IOSTouch_FitRound(aButtonViews[i], IOSTouch_FontSize("GYRO\nALWAYS", r), r - 1.5 - IOSTOUCH_LABEL_MARGIN, 1);
    }
}

// The tray's FPS held: 60 or 120 frames a second, shown, remembered and
// asked of the screen
- (void)setMaxFps:(int)fps
{
    iosTouch_maxFps = fps == 120 ? 120 : 60;
    [[NSUserDefaults standardUserDefaults] setInteger:iosTouch_maxFps forKey:IOSTOUCH_MAXFPS_DEFAULTS_KEY];
    [self applyMaxFps];
    [self refreshGyroLabels];
}

// The frame rate asked of the screen: a display link that draws nothing,
// only says what rate the app wants (a ProMotion screen gives an app 60
// unless it asks; Info.plist's CADisableMinimumFrameDurationOnPhone lets it
// ask 120). The game's frames follow the screen (vsync), kept 1/60 s apart
// at 60 by iosAngle_SwapBuffers.
- (void)applyMaxFps
{
    if (!frameRateLink) {
        frameRateLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(frameRateTick:)];
        [frameRateLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    }
    const float f = (float)iosTouch_maxFps;
    frameRateLink.preferredFrameRateRange = CAFrameRateRangeMake(iosTouch_maxFps == 120 ? 80.0f : 60.0f, f, f);
    // (for the log: what the screen can do, and whether Low Power Mode caps it)
    printf("iOS: asked the screen for %d Hz (it can do %ld; Low Power Mode %s)\n", iosTouch_maxFps,
           (long)[UIScreen mainScreen].maximumFramesPerSecond, [NSProcessInfo processInfo].lowPowerModeEnabled ? "on: 60 at most" : "off");
    fflush(stdout);
    ctRefreshTicks = 0;
    tRefreshStart = 0.0;
}

// (for the log: the rate the screen really runs at, once after each change)
- (void)frameRateTick:(CADisplayLink*)link
{
    if (ctRefreshTicks < 0) return;
    if (tRefreshStart == 0.0) {
        tRefreshStart = link.timestamp;
        return;
    }
    ctRefreshTicks++;
    if (link.timestamp - tRefreshStart >= 5.0) {
        printf("iOS: the screen runs at %.0f Hz\n", ctRefreshTicks / (link.timestamp - tRefreshStart));
        fflush(stdout);
        ctRefreshTicks = -1;
    }
}

// The tray's LOOK set (one of iosTouch_aLookSteps), shown and remembered
- (void)setLookScale:(float)scale
{
    iosTouch_lookScale = scale;
    [[NSUserDefaults standardUserDefaults] setFloat:scale forKey:IOSTOUCH_LOOKSCALE_DEFAULTS_KEY];
    [self refreshGyroLabels];
}

// The touch controls at OPACITY's strength k (to its steps): every button
// but the tray's and its rows' (refreshButtonLooks), the move stick and its
// run marker; the slider and OPACITY's label follow. Remembered with bKeep.
- (void)setOpacity:(float)k keep:(int)bKeep
{
    iosTouch_opacity = iosTouch_OpacityStep(k);
    opacitySlider.value = iosTouch_opacity;
    stickBase.alpha = stickKnob.alpha = iosTouch_opacity;
    const int bLit = bRunLit > 0;
    bRunLit = -1; // (its look made again, at this strength)
    [self setRunLit:bLit];
    [self refreshGyroLabels];
    [self refreshButtonLooks];
    if (bKeep) [[NSUserDefaults standardUserDefaults] setFloat:iosTouch_opacity forKey:IOSTOUCH_OPACITY_DEFAULTS_KEY];
}

// BUTTONS' MOVE & SIZE: the panel and the tray put away, the editor with
// the buttons only
- (void)moveSizeTapped
{
    if (iosTouch_optRow != IOSTOUCH_ROW_OPACITY || !iosTouch_bTrayOpen) return;
    [self setOptRow:IOSTOUCH_ROW_NONE];
    [self setTrayOpen:0];
    [self startMovingHud:0];
}

// HUD's MOVE & SIZE: likewise, the editor with the HUD's pieces only (the
// pills in SPLIT and STRIP, the dials in CLASSIC)
- (void)hudMoveTapped
{
    if (iosTouch_optRow != IOSTOUCH_ROW_HUD || !iosTouch_bTrayOpen || iosHudGauge_Look() == IOSHUDLOOK_NONE) return;
    [self setOptRow:IOSTOUCH_ROW_NONE];
    [self setTrayOpen:0];
    [self startMovingHud:1];
}

// ICON: the one in use (iOS's alternate icon; none = the first) ringed gold,
// the others a thin white edge
// The icon in use: the last one iOS said OK to (remembered, since iOS can
// keep reporting the old one until the phone restarts), else iOS's own.
// nil = the app's first icon.
static NSString* iosTouch_IconInUse(void)
{
    NSString* kept = [[NSUserDefaults standardUserDefaults] stringForKey:@"iosTouchIconChoice"];
    if (kept) return kept.length ? kept : nil;
    return [UIApplication sharedApplication].alternateIconName;
}

- (void)refreshIconThumbs
{
    NSString* cur = iosTouch_IconInUse();
    for (UIButton* b in iconThumbs) {
        NSString* name = iosTouch_aIconChoices[(NSUInteger)b.tag];
        const int bOn = cur ? [cur isEqualToString:name] : b.tag == 0;
        b.layer.borderWidth = bOn ? 2.5 : 1.0;
        b.layer.borderColor = bOn ? [UIColor colorWithRed:1.0 green:0.75 blue:0.24 alpha:1.0].CGColor
                                  : [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
    }
}

// ICON's picture tapped: that icon on the home screen (the first: the app's
// own), a light haptic; iOS shows its notice. Nothing if it's the one in use.
- (void)iconChoiceTapped:(UIButton*)b
{
    if (!iosTouch_aIconChoices || b.tag < 0 || (NSUInteger)b.tag >= iosTouch_aIconChoices.count) return;
    UIApplication* app = [UIApplication sharedApplication];
    NSString* want = b.tag == 0 ? nil : iosTouch_aIconChoices[(NSUInteger)b.tag];
    NSString* cur = iosTouch_IconInUse();
    if ((!want && !cur) || (want && cur && [want isEqualToString:cur])) return;
    static UISelectionFeedbackGenerator* pTick = nil;
    if (!pTick) pTick = [[UISelectionFeedbackGenerator alloc] init];
    [pTick selectionChanged];
    [app setAlternateIconName:want completionHandler:^(NSError* error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error) {
                NSLog(@"iosTouch: icon %@ not set: %@", want ? want : @"(the app's)", error);
                iosGame_ShowMessageInPlace("The icon couldn't be changed");
            } else {
                [[NSUserDefaults standardUserDefaults] setObject:want ? want : @"" forKey:@"iosTouchIconChoice"];
                iosGame_ShowMessageInPlace("Icon change may need a phone restart to show");
            }
            [iosTouch_pOverlay refreshIconThumbs]; // (the overlay: this file isn't ARC)
        });
    }];
}

// ICON's name tapped: back to the default icon (the first)
- (void)iconNameTapped
{
    if (iconThumbs.count) [self iconChoiceTapped:iconThumbs[0]];
}

// BUTTONS held: full strength and every button where the layout puts it, at
// its normal size (MOVE BUTTONS' RESET, on this screen size), the panel
// closed, a word and a success haptic
- (void)buttonsBackToNormal
{
    [self setOpacity:1.0f keep:1];
    [self resetMovesOfHud:0];
    [self setOptRow:IOSTOUCH_ROW_NONE];
    iosGame_ShowMessageInPlace("Buttons back to normal: 100% opacity, every button in its place and size");
    static UINotificationFeedbackGenerator* pDone = nil;
    if (!pDone) pDone = [[UINotificationFeedbackGenerator alloc] init];
    [pDone notificationOccurred:UINotificationFeedbackTypeSuccess];
}

// OPACITY's slider moved (as the finger slides, or VoiceOver's swipe): the
// controls follow at once -- only while it is out (a finger still on it
// after the tray closed under it, a second finger or a game controller,
// moves nothing: the slider stays where the strength is)...
- (void)opacitySlid:(UISlider*)slider
{
    if (iosTouch_optRow != IOSTOUCH_ROW_OPACITY || !iosTouch_bTrayOpen) {
        slider.value = iosTouch_opacity;
        return;
    }
    [self setOpacity:slider.value keep:0];
}

// ...and lifted (or the touch taken by iOS): the strength kept (as it is
// too as the slider goes away: setOptRow)
- (void)opacityLifted:(UISlider*)slider
{
    if (iosTouch_optRow != IOSTOUCH_ROW_OPACITY || !iosTouch_bTrayOpen) {
        slider.value = iosTouch_opacity;
        return;
    }
    [self setOpacity:slider.value keep:1];
}

// ------------------------------------------------------------ HUD's panel

static UIColor* IOSTouch_Gold(CGFloat a); // (with the level list's, below)

// (the panel's chips: the shared standard's, radius 15)
static UIButton* IOSTouch_HudChip(NSString* title, SEL action, id target, NSInteger tag)
{
    UIButton* b = [UIButton buttonWithType:UIButtonTypeCustom];
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:11.0];
    b.titleLabel.adjustsFontSizeToFitWidth = YES;
    b.titleLabel.minimumScaleFactor = 0.7;
    [b setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.92] forState:UIControlStateNormal];
    b.layer.cornerRadius = 15.0;
    b.layer.borderWidth = 1.0;
    b.tag = tag;
    [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

// HUD's panel: LOOK's chips, FONT's, the HUD's slider and its value, each
// row's name a button (its row back), laid out by -layoutHudPanel
- (void)makeHudPanel
{
    hudBack = [[UIView alloc] initWithFrame:CGRectMake(0, 0, IOSTOUCH_HUD_W, IOSTOUCH_HUD_ROWS * IOSTOUCH_OPACITY_ROW_H + 8.0)];
    hudBack.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.55];
    hudBack.layer.cornerRadius = 16.0;
    hudBack.layer.borderWidth = 1.5;
    hudBack.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.4].CGColor;
    hudBack.hidden = YES;
    static NSString* const aRowName[3] = { @"LOOK", @"FONT", @"HUD" };
    for (int r = 0; r < 3; r++) {
        UIButton* b = [UIButton buttonWithType:UIButtonTypeCustom];
        [b setTitle:aRowName[r] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont boldSystemFontOfSize:12.0];
        b.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        [b setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.85] forState:UIControlStateNormal];
        b.tag = r;
        [b addTarget:self action:@selector(hudRowNameTapped:) forControlEvents:UIControlEventTouchUpInside];
        [hudBack addSubview:b];
        aHudRowName[r] = b;
    }
    // (LOOK in the panel's order: SPLIT, STRIP, CLASSIC, NONE; the tag is the look's kept number)
    static const int aLook[IOSHUDLOOK_COUNT] = { IOSHUDLOOK_SPLIT, IOSHUDLOOK_STRIP, IOSHUDLOOK_CLASSIC, IOSHUDLOOK_NONE };
    static NSString* const aLookName[IOSHUDLOOK_COUNT] = { @"SPLIT", @"STRIP", @"CLASSIC", @"NONE" };
    for (int i = 0; i < IOSHUDLOOK_COUNT; i++) {
        aHudLookChip[i] = IOSTouch_HudChip(aLookName[i], @selector(hudLookChipTapped:), self, aLook[i]);
        [hudBack addSubview:aHudLookChip[i]];
    }
    aHudFontChip[0] = IOSTouch_HudChip(@"DIGITAL", @selector(hudFontChipTapped:), self, IOSHUDPILLS_FONT_DIGITAL);
    aHudFontChip[1] = IOSTouch_HudChip(@"MODERN", @selector(hudFontChipTapped:), self, IOSHUDPILLS_FONT_MODERN);
    [hudBack addSubview:aHudFontChip[0]];
    [hudBack addSubview:aHudFontChip[1]];
    hudOpacityValue = [[UILabel alloc] initWithFrame:CGRectZero];
    hudOpacityValue.font = [UIFont monospacedDigitSystemFontOfSize:13.0 weight:UIFontWeightSemibold];
    hudOpacityValue.textColor = [UIColor whiteColor];
    hudOpacityValue.textAlignment = NSTextAlignmentRight;
    [hudBack addSubview:hudOpacityValue];
    hudOpacitySlider = [[UISlider alloc] initWithFrame:CGRectZero];
    hudOpacitySlider.minimumValue = IOSHUDGAUGE_OPACITY_MIN;
    hudOpacitySlider.maximumValue = 1.0;
    hudOpacitySlider.value = iosHudGauge_Opacity();
    hudOpacitySlider.minimumTrackTintColor = [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:0.95];
    [hudOpacitySlider addTarget:self action:@selector(hudOpacitySlid:) forControlEvents:UIControlEventValueChanged];
    [hudOpacitySlider addTarget:self action:@selector(hudOpacityLifted:)
               forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [hudBack addSubview:hudOpacitySlider];
    // (MOVE & SIZE: as BUTTONS' row, the editor with the HUD's pieces)
    hudMoveButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [hudMoveButton setTitle:@"MOVE & SIZE" forState:UIControlStateNormal];
    hudMoveButton.titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
    [hudMoveButton setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.9] forState:UIControlStateNormal];
    hudMoveButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.1];
    hudMoveButton.layer.cornerRadius = (IOSTOUCH_OPACITY_ROW_H - 8) * 0.5;
    hudMoveButton.layer.borderWidth = 1.0;
    hudMoveButton.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
    [hudMoveButton addTarget:self action:@selector(hudMoveTapped) forControlEvents:UIControlEventTouchUpInside];
    [hudBack addSubview:hudMoveButton];
    [self layoutHudPanel];
}

// HUD's panel's height for the rows the look shows
static CGFloat iosTouch_HudPanelH(void)
{
    return iosTouch_HudRows() * IOSTOUCH_OPACITY_ROW_H + 8.0;
}

// HUD's rows as the look has them (hidden ones closed up), the chosen chips
// gold, the others white
- (void)layoutHudPanel
{
    if (!hudBack) return;
    const CGFloat w = IOSTOUCH_HUD_W, row = IOSTOUCH_OPACITY_ROW_H, pad = 4.0, x0 = 90.0, gap = 6.0;
    CGRect f = hudBack.frame;
    f.size = CGSizeMake(w, iosTouch_HudPanelH());
    hudBack.frame = f;
    int k = 0;
    for (int r = 0; r < IOSTOUCH_HUD_ROWS; r++) {
        const int bShown = iosTouch_HudRowShown(r);
        const CGFloat y = pad + k * row;
        if (r < 3) {
            aHudRowName[r].hidden = !bShown;
            aHudRowName[r].frame = CGRectMake(12, y, 74, row);
        }
        if (r == 3) {
            hudMoveButton.frame = CGRectMake(12, y + 4, w - 24, row - 8);
            hudMoveButton.hidden = !bShown;
        }
        else if (r == 0) {
            const CGFloat cw = floor((w - x0 - 12 - gap * (IOSHUDLOOK_COUNT - 1)) / IOSHUDLOOK_COUNT);
            for (int i = 0; i < IOSHUDLOOK_COUNT; i++) aHudLookChip[i].frame = CGRectMake(x0 + i * (cw + gap), y + 5, cw, 30);
        }
        else if (r == 1) {
            const CGFloat cw = floor((w - x0 - 12 - gap) / 2);
            for (int i = 0; i < 2; i++) {
                aHudFontChip[i].frame = CGRectMake(x0 + i * (cw + gap), y + 5, cw, 30);
                aHudFontChip[i].hidden = !bShown;
            }
        }
        else if (r == 2) {
            hudOpacityValue.frame = CGRectMake(w - 12 - 44, y, 44, row);
            hudOpacitySlider.frame = CGRectMake(x0 - 4, y + 5, w - (x0 - 4) - 12 - 44 - 8, 30);
            hudOpacityValue.hidden = hudOpacitySlider.hidden = !bShown;
        }
        if (bShown) k++;
    }
    for (int i = 0; i < IOSHUDLOOK_COUNT; i++) {
        const int bOn = aHudLookChip[i].tag == iosHudGauge_Look();
        aHudLookChip[i].backgroundColor = bOn ? IOSTouch_Gold(0.45) : [UIColor colorWithWhite:1.0 alpha:0.1];
        aHudLookChip[i].layer.borderColor = bOn ? IOSTouch_Gold(1.0).CGColor : [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
    }
    for (int i = 0; i < 2; i++) {
        const int bOn = aHudFontChip[i].tag == iosHudPills_Font();
        aHudFontChip[i].backgroundColor = bOn ? IOSTouch_Gold(0.45) : [UIColor colorWithWhite:1.0 alpha:0.1];
        aHudFontChip[i].layer.borderColor = bOn ? IOSTouch_Gold(1.0).CGColor : [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
    }
    hudOpacitySlider.value = iosHudGauge_Opacity();
}

// The HUD's look: kept, handed to the game, the pills and FIRE's cluster laid
// out for it, the panel's rows and the tray's label following
- (void)setHudLook:(int)look
{
    iosHudGauge_SetLook(look);
    [[NSUserDefaults standardUserDefaults] setInteger:iosHudGauge_Look() forKey:IOSTOUCH_HUDLOOK_DEFAULTS_KEY];
    [self hudChanged];
}

- (void)setHudFont:(int)font
{
    iosHudPills_SetFont(font);
    [[NSUserDefaults standardUserDefaults] setInteger:iosHudPills_Font() forKey:IOSTOUCH_HUDFONT_DEFAULTS_KEY];
    [self hudChanged]; // (the pills' widths follow the font)
}

// (after a change of look or font: everything that goes by them)
- (void)hudChanged
{
    [self layoutHudPanel];
    [self refreshGyroLabels];
    [self setNeedsLayout];
    [self layoutIfNeeded]; // (at once: FIRE and its buttons over the pills, the panel's place)
    [self placeGaugeBoxes];
    [self placeVersionLabel];
    if (iosTouch_bPadMasked) [self applyPadMask];
}

- (void)hudLookChipTapped:(UIButton*)b
{
    if (iosTouch_optRow != IOSTOUCH_ROW_HUD || !iosTouch_bTrayOpen) return;
    if ((int)b.tag == iosHudGauge_Look()) return;
    [runTick selectionChanged];
    [self setHudLook:(int)b.tag];
}

- (void)hudFontChipTapped:(UIButton*)b
{
    if (iosTouch_optRow != IOSTOUCH_ROW_HUD || !iosTouch_bTrayOpen) return;
    if ((int)b.tag == iosHudPills_Font()) return;
    [runTick selectionChanged];
    [self setHudFont:(int)b.tag];
}

// A row's name tapped: that row back to its default, a word and a haptic
- (void)hudRowNameTapped:(UIButton*)b
{
    if (iosTouch_optRow != IOSTOUCH_ROW_HUD || !iosTouch_bTrayOpen) return;
    if (b.tag == 0) {
        [self setHudLook:IOSHUDLOOK_DEFAULT];
        iosGame_ShowMessageInPlace("HUD look back to CLASSIC");
    }
    else if (b.tag == 1) {
        [self setHudFont:IOSHUDPILLS_FONT_DIGITAL];
        iosGame_ShowMessageInPlace("HUD font back to DIGITAL");
    }
    else {
        [self setHudOpacity:1.0f keep:1];
        iosGame_ShowMessageInPlace("HUD opacity back to 100%");
    }
    static UIImpactFeedbackGenerator* pTap = nil;
    if (!pTap) pTap = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [pTap impactOccurred];
}

// HUD held: everything back (CLASSIC, DIGITAL, 100%, the HUD's pieces in
// their places and sizes), the panel closed, a
// word and a success haptic (the lift then doesn't open or close it)
- (void)hudBackToDefaults
{
    [self setHudOpacity:1.0f keep:1];
    iosHudPills_SetFont(IOSHUDPILLS_FONT_DIGITAL);
    [[NSUserDefaults standardUserDefaults] setInteger:IOSHUDPILLS_FONT_DIGITAL forKey:IOSTOUCH_HUDFONT_DEFAULTS_KEY];
    [self setHudLook:IOSHUDLOOK_DEFAULT];
    [self resetMovesOfHud:1]; // (its pieces in their places and sizes too)
    if (iosTouch_optRow == IOSTOUCH_ROW_HUD) [self setOptRow:IOSTOUCH_ROW_NONE];
    iosGame_ShowMessageInPlace("HUD back to the defaults: classic, digital, 100% opacity, in its place and size");
    static UINotificationFeedbackGenerator* pDone = nil;
    if (!pDone) pDone = [[UINotificationFeedbackGenerator alloc] init];
    [pDone notificationOccurred:UINotificationFeedbackTypeSuccess];
}

// The HUD at strength k (to its steps): the game drawing its gauges so from
// the next frame, the pills at once; the slider and HUD's value follow. Kept
// with bKeep.
- (void)setHudOpacity:(float)k keep:(int)bKeep
{
    iosHudGauge_SetOpacity(k);
    hudOpacitySlider.value = iosHudGauge_Opacity();
    [self refreshGyroLabels];
    if (bKeep) [[NSUserDefaults standardUserDefaults] setFloat:iosHudGauge_Opacity() forKey:IOSTOUCH_HUDOPACITY_DEFAULTS_KEY];
}

// HUD's slider moved, and lifted: as OPACITY's (only while the panel is out)
- (void)hudOpacitySlid:(UISlider*)slider
{
    if (iosTouch_optRow != IOSTOUCH_ROW_HUD || !iosTouch_bTrayOpen) {
        slider.value = iosHudGauge_Opacity();
        return;
    }
    [self setHudOpacity:slider.value keep:0];
}

- (void)hudOpacityLifted:(UISlider*)slider
{
    if (iosTouch_optRow != IOSTOUCH_ROW_HUD || !iosTouch_bTrayOpen) {
        slider.value = iosHudGauge_Opacity();
        return;
    }
    [self setHudOpacity:slider.value keep:1];
}

// The hold ring of a tray button with a hold of its own (iosTouch_IsTrayHold)
- (CAShapeLayer*)trayHoldRing:(int)button
{
    return button == BTN_TRAYGYRO ? gyroOptRing : button == BTN_TRAYLOOK ? lookRing : button == BTN_TRAYBUTTONS ? opacityRing
         : button == BTN_TRAYHUD ? hudRing
         : button == BTN_TRAYFPS ? fpsRing : camOptRing;
}

// A tray button picked: it does its thing, and the tray closes -- except
// after GYRO, LOOK, OPACITY, JUMP and CONTROLS, which stay for another tap
- (void)useTrayButton:(int)button
{
    int kind = iosTouch_aButtons[button].kind;
    if (kind == KIND_CHAT) {
        iosGame_ToggleChat();
    }
    else if (kind == KIND_FPS) {
        [self setShowFps:!iosTouch_bShowFps];
    }
    else if (kind == KIND_CAMSWITCH) {
        [self setShowCamera:!iosTouch_bShowCamera];
    }
    else if (kind == KIND_CHEATSWITCH) {
        // cheat mode: on, CHEAT shown and the cheat on; off, left
        if (iosTouch_bShowCheat) {
            [self leaveCheatMode];
        }
        else {
            [self setShowCheat:1];
            // (the Emperor approves, when the cheat does go on; also on CHEAT held, or typing it, to on)
            if (!iosGame_IsSithEwokOn() && iosGame_ToggleSithEwok() > 0) iosCheatLaugh_Play(iosGame_SfxVolume());
        }
    }
    else if (kind == KIND_VIEWSWITCH) {
        [self setShowView:!iosTouch_bShowView];
    }
    else if (kind == KIND_GYRO && iosTouch_GyroAvailable()) {
        iosTouch_GyroToggle();
        [self refreshGyroLabels];
    }
    else if (kind == KIND_CONTROLS) {
        iosTouch_bSwapped = !iosTouch_bSwapped;
        [[NSUserDefaults standardUserDefaults] setBool:(iosTouch_bSwapped ? YES : NO) forKey:IOSTOUCH_SWAPPED_DEFAULTS_KEY];
        [self refreshGyroLabels];
        [self setNeedsLayout];
        [self layoutIfNeeded]; // (at once: the tray stays, laid out with the rest)
    }
    else if (kind == KIND_AUTOPLAY) {
        // AUTOPLAY's panel (single player; it says so otherwise)
        [self setTrayOpen:0];
        iosAutoplayPanel_Open((__bridge void*)self);
        return;
    }
    else if (kind == KIND_LEVEL) {
        // (a tap, or MENU's thumb lifted on it: the level list; the count
        // is a hold of its own, -tick)
        [self setTrayOpen:0];
        [self openLevels];
        return;
    }
    else if (kind == KIND_RUN) {
        // The game's own Always Run (saved as its options screen saves it);
        // the stick's run marker follows it (-tick)
        const int bOn = !iosGame_IsAlwaysRun();
        iosGame_SetAlwaysRun(bOn);
        iosGame_ShowMessageInPlace(bOn ? "Always Run on" : "Run: push the stick onto the marker");
    }
    else if (kind == KIND_LOOKSPEED) {
        // the next step up from the speed now, round to the first
        float next = iosTouch_aLookSteps[0];
        for (int k = 0; k < IOSTOUCH_COUNT(iosTouch_aLookSteps); k++) {
            if (iosTouch_aLookSteps[k] > iosTouch_lookScale + 0.01f) {
                next = iosTouch_aLookSteps[k];
                break;
            }
        }
        [self setLookScale:next];
    }
    else if (kind == KIND_OPACITY) {
        // its panel, under the tray; tapped again, away
        [self setOptRow:(iosTouch_optRow == IOSTOUCH_ROW_OPACITY ? IOSTOUCH_ROW_NONE : IOSTOUCH_ROW_OPACITY)];
    }
    else if (kind == KIND_HUDPANEL) {
        // HUD's panel likewise (opening one closes the other)
        [self setOptRow:(iosTouch_optRow == IOSTOUCH_ROW_HUD ? IOSTOUCH_ROW_NONE : IOSTOUCH_ROW_HUD)];
    }
    else if (kind == KIND_JUMPSTYLE) {
        iosTouch_jumpStyle = (iosTouch_jumpStyle + 1) % IOSGAME_JUMP_NUM_STYLES;
        iosGame_SetForceJumpStyle(iosTouch_jumpStyle);
        [[NSUserDefaults standardUserDefaults] setInteger:iosTouch_jumpStyle forKey:IOSTOUCH_JUMPSTYLE_DEFAULTS_KEY];
        [self refreshGyroLabels];
    }
    if (kind == KIND_GYRO || kind == KIND_JUMPSTYLE || kind == KIND_CONTROLS || kind == KIND_LOOKSPEED || kind == KIND_OPACITY || kind == KIND_HUDPANEL)
        [self refreshButtonLooks]; // (the tray stays, for another tap)
    else [self setTrayOpen:0];
}

// ------------------------------------------------------------ the wheels

// The row under a slice's name at the wheel's row scale: a learned power's
// star row, or a weapon's ammo count (as wide as three digits, as tall as a
// digit)
- (CGSize)wheelRowSize
{
    CGFloat k = aWheelFit[iosTouch_wheelKind].rowScale;
    if (iosTouch_wheelKind == IOSTOUCH_WHEEL_WEAPONS)
        return CGSizeMake(ammoRowSize.width * k, IOSTOUCH_WHEEL_AMMO_FONT * IOSTOUCH_WHEEL_AMMO_INK * k);
    return CGSizeMake(((IOSTOUCH_WHEEL_STARS - 1) * IOSTOUCH_WHEEL_STAR_STEP + IOSTOUCH_WHEEL_STAR_CELL) * k,
                      IOSTOUCH_WHEEL_STAR_CELL * k);
}

// Whether a slice of the open wheel ever has a row under its name: every
// power (once learned); every weapon but the ones with no ammo (group 0); no
// colour
static int iosTouch_WheelSliceHasRow(int i)
{
    if (iosTouch_wheelKind == IOSTOUCH_WHEEL_SABER) return 0;
    return iosTouch_wheelKind != IOSTOUCH_WHEEL_WEAPONS || iosTouch_pWheelMap->aSlices[i].group != 0;
}

// Fits a slice's label inside it: the biggest size (11pt down to 7pt; with its
// row, down to the map's nameMin if it has one) at which it fits somewhere
// along the slice, as near the middle of the band as it can
// go at that size (s11: its size at 11pt; text width goes with font size). With
// bRow, the label and the row under it (wheelRowSize) are fitted as one block,
// so neither crosses the slice's edges. Returns whether it fitted.
- (int)fitWheelLabel:(int)i size:(CGSize)s11 row:(int)bRow
{
    const iosTouchWheelMap* m = iosTouch_pWheelMap;
    iosTouchWheelFit* F = &aWheelFit[iosTouch_wheelKind];
    CGPoint c = iosTouch_wheelCentre;
    CGFloat R0 = iosTouch_wheelR0, R1 = iosTouch_wheelR1;
    CGSize row = [self wheelRowSize];
    CGFloat a = m->aSlices[i].deg * M_PI / 180.0;
    // no room for the row: the label goes on alone
    F->font[i][bRow] = bRow ? 0.0 : 7.0;
    F->labelR[i][bRow] = R0 + (R1 - R0) * 0.58;
    F->labelSize[i][bRow] = CGSizeMake(s11.width * 7.0 / 11.0, s11.height * 7.0 / 11.0);
    int bFound = 0;
    CGFloat sizeMin = (bRow && m->nameMin > 0.0f) ? m->nameMin : 7.0;
    for (CGFloat size = 11.0; size >= sizeMin - 0.001 && !bFound; size -= 0.5) {
        CGFloat w = s11.width * size / 11.0, h = s11.height * size / 11.0;
        CGFloat bw = bRow ? MAX(w, row.width) : w;
        CGFloat bh = bRow ? h + IOSTOUCH_WHEEL_STAR_GAP + row.height : h;
        CGFloat bestOff = 0.0;
        for (int k = 0; k <= 20; k++) {
            CGFloat f = 0.30 + 0.50 * k / 20.0;
            CGFloat rr = R0 + (R1 - R0) * f;
            CGPoint p = CGPointMake(c.x + rr * cos(a), c.y - rr * sin(a));
            int bIn = 1;
            for (int sx = -1; sx <= 1 && bIn; sx++) {
                for (int sy = -1; sy <= 1 && bIn; sy++) {
                    bIn = iosTouch_InWheelSlice(CGPointMake(p.x + sx * bw * 0.5, p.y + sy * bh * 0.5), m->aSlices[i].deg, 2.0);
                }
            }
            if (bIn && (!bFound || fabs(f - 0.58) < bestOff)) {
                bFound = 1;
                bestOff = fabs(f - 0.58);
                F->font[i][bRow] = size;
                F->labelR[i][bRow] = rr;
                F->labelSize[i][bRow] = CGSizeMake(w, h);
            }
        }
    }
    return bFound;
}

// Fits every slice's label, alone and with its row. The row is one size all
// round the wheel: the biggest, in steps of 5% down to IOSTOUCH_WHEEL_STAR_MIN
// of full size for the stars (Jedi Knight's fourteen take them full size on
// most screens, its fifteen with Saber Throw a step or two smaller;
// Mysteries of the Sith's narrower ones need them smaller), or
// IOSTOUCH_WHEEL_AMMO_MIN for the ammo counts, at which every slice's row
// fits. A weapon with no ammo has no row: its label is only fitted alone.
- (void)fitWheelLabels
{
    const iosTouchWheelMap* m = iosTouch_pWheelMap;
    iosTouchWheelFit* F = &aWheelFit[iosTouch_wheelKind];
    CGFloat rowMin = (iosTouch_wheelKind == IOSTOUCH_WHEEL_WEAPONS) ? IOSTOUCH_WHEEL_AMMO_MIN : IOSTOUCH_WHEEL_STAR_MIN;
    CGSize aS11[IOSTOUCH_WHEEL_MAX];
    for (int i = 0; i < m->numSlices; i++) {
        UILabel* l = aSliceLabels[i]; // (its name: layoutWheel)
        l.font = IOSTouch_WheelFont(11.0);
        aS11[i] = [l sizeThatFits:CGSizeMake(300.0, 300.0)];
        [self fitWheelLabel:i size:aS11[i] row:0];
        F->font[i][1] = 0.0; // (a slice with no row: no fit with one)
    }
    for (int n = 0; ; n++) {
        int bAll = 1;
        F->rowScale = 1.0 - 0.05 * n;
        int bLast = F->rowScale <= rowMin + 0.001;
        // (one that doesn't fit: on to the next size, but at the last, every slice)
        for (int i = 0; i < m->numSlices && (bAll || bLast); i++) {
            if (iosTouch_WheelSliceHasRow(i) && ![self fitWheelLabel:i size:aS11[i] row:1]) bAll = 0;
        }
        if (bAll || bLast) break; // else the ones that don't fit go without
    }
    // (a map that keeps every row, nameMin: one that still doesn't fit at the
    // smallest has its name at its smallest, in the middle of the band, and its
    // row under it all the same)
    for (int i = 0; i < m->numSlices && m->nameMin > 0.0f; i++) {
        if (!iosTouch_WheelSliceHasRow(i) || F->font[i][1] > 0.0) continue;
        F->font[i][1] = m->nameMin;
        F->labelR[i][1] = iosTouch_wheelR0 + (iosTouch_wheelR1 - iosTouch_wheelR0) * 0.58;
        F->labelSize[i][1] = CGSizeMake(aS11[i].width * m->nameMin / 11.0, aS11[i].height * m->nameMin / 11.0);
    }
}

// Lays the wheel out round the middle of the safe area, as big as fits with
// room for a slice to pop out, every power or weapon in its place on the map
- (void)layoutWheel
{
    const iosTouchWheelMap* m = iosTouch_pWheelMap;
    if (!m) return;
    iosTouchWheelFit* F = &aWheelFit[iosTouch_wheelKind];
    int bWeapons = iosTouch_wheelKind == IOSTOUCH_WHEEL_WEAPONS;
    CGRect b = self.bounds;
    UIEdgeInsets in = self.safeAreaInsets;
    CGFloat left = MAX(in.left, 8.0), right = b.size.width - MAX(in.right, 8.0);
    CGFloat top = MAX(in.top, 8.0), bottom = b.size.height - MAX(in.bottom, 8.0);
    CGFloat R1;
    CGPoint c = iosTouch_WheelPlace(left, right, top, bottom, &R1);
    CGFloat R0 = round(R1 * IOSTOUCH_WHEEL_R0_FRAC);
    iosTouch_wheelCentre = c;
    iosTouch_wheelR0 = R0;
    iosTouch_wheelR1 = R1;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    wheelDisc.path = [UIBezierPath bezierPathWithArcCenter:c radius:R1 + 14.0 startAngle:0.0 endAngle:2.0 * M_PI clockwise:YES].CGPath;
    for (int i = 0; i < IOSTOUCH_WHEEL_MAX; i++) {
        aSliceLayers[i].hidden = i >= m->numSlices;
        aSlicePopped[i] = -1; // shapes made again by refreshWheelLooks
    }
    [CATransaction commit];

    // Each slice's name (two-word names on two lines; "BOW- CASTER" and
    // Mysteries of the Sith's "LIGHT- SABER" break after their hyphen), then
    // the fits -- kept for each wheel, until the screen size changes
    for (int i = 0; i < m->numSlices; i++) {
        const char* name = iosTouch_WheelSlotName(m->aSlices[i].bin);
        aSliceLabels[i].text = [[NSString stringWithUTF8String:(name ? name : "?")] stringByReplacingOccurrencesOfString:@" " withString:@"\n"];
    }
    if (m != F->map || R1 != F->R1) {
        F->map = m;
        F->R1 = R1;
        [self fitWheelLabels];
    }
    // Each name in its slice. Under a learned power's, its level: that many
    // filled stars, then empty ones; under a weapon's the player has, its
    // ammo count (made again at every opening, as the levels and counts are
    // read then; refreshWheelLooks only colours them).
    CGSize row = [self wheelRowSize];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (int i = 0; i < IOSTOUCH_WHEEL_MAX; i++) {
        UILabel* l = aSliceLabels[i];
        int bRow = i < m->numSlices && F->font[i][1] > 0.0 && iosTouch_WheelSliceHasRow(i)
                   && (bWeapons ? iosTouch_aWheelAmmo[i] >= 0 : iosTouch_aWheelEarned[i]);
        int bStars = bRow && !bWeapons;
        aSliceStars[i][0].hidden = !bStars;
        aSliceStars[i][1].hidden = !bStars;
        aSliceRows[i].hidden = !(bRow && bWeapons);
        if (i >= m->numSlices) {
            l.hidden = YES;
            continue;
        }
        CGFloat a = m->aSlices[i].deg * M_PI / 180.0;
        CGSize ts = F->labelSize[i][bRow];
        CGPoint p = CGPointMake(c.x + F->labelR[i][bRow] * cos(a), c.y - F->labelR[i][bRow] * sin(a));
        l.font = IOSTouch_WheelFont(F->font[i][bRow]);
        l.bounds = CGRectMake(0, 0, ceil(ts.width) + 4.0, ceil(ts.height) + 2.0);
        // with the row, p is the middle of the name and the row under it
        l.center = bRow ? CGPointMake(p.x, p.y - (IOSTOUCH_WHEEL_STAR_GAP + row.height) * 0.5) : p;
        l.hidden = NO;
        CGPoint rc = CGPointMake(p.x, p.y + (ts.height + IOSTOUCH_WHEEL_STAR_GAP) * 0.5); // the row's middle
        if (bStars) {
            CGFloat k = F->rowScale;
            UIBezierPath* aPath[2] = { [UIBezierPath bezierPath], [UIBezierPath bezierPath] }; // filled, empty
            for (int j = 0; j < IOSTOUCH_WHEEL_STARS; j++) {
                CGFloat x = p.x + (j - (IOSTOUCH_WHEEL_STARS - 1) * 0.5) * IOSTOUCH_WHEEL_STAR_STEP * k;
                IOSTouch_AddStar(aPath[j >= iosTouch_aWheelLevel[i]], CGPointMake(x, rc.y), k);
            }
            aSliceStars[i][0].path = aPath[0].CGPath;
            aSliceStars[i][1].path = aPath[1].CGPath;
            aSliceStars[i][0].lineWidth = IOSTOUCH_WHEEL_STAR_EDGE * k;
            aSliceStars[i][1].lineWidth = IOSTOUCH_WHEEL_STAR_LINE * k;
        }
        else if (bRow) {
            // the count, as the HUD shows it (at most three digits fit)
            UILabel* r = aSliceRows[i];
            r.text = [NSString stringWithFormat:@"%d", MIN(iosTouch_aWheelAmmo[i], 999)];
            r.font = [UIFont monospacedDigitSystemFontOfSize:IOSTOUCH_WHEEL_AMMO_FONT * F->rowScale weight:UIFontWeightSemibold];
            r.bounds = CGRectMake(0, 0, ceil(row.width) + 4.0, ceil(ammoRowSize.height * F->rowScale)); // (a whole line)
            r.center = rc; // (the digits about centred on the row)
        }
    }
    [CATransaction commit];
    [self layoutWheelPictures];

    // Group names beside the ring: at about their angle, pushed out until
    // clear of it, then turned a little either way until clear of the screen
    // edges, the top row and every button showing (they are dimmed, but a
    // name over one is hard to read); left out if nothing fits
    for (int i = 0; i < IOSTOUCH_WHEEL_MAX_GROUPS; i++) {
        UILabel* l = aGroupLabels[i];
        const iosTouchWheelGroup* grp = (i < m->numGroups) ? &m->aGroups[i] : NULL;
        l.hidden = YES;
        if (!grp || !grp->title) continue;
        l.text = [NSString stringWithUTF8String:grp->title];
        l.textColor = IOSTouch_WheelColour(grp, 1.0);
        CGSize ts = [l sizeThatFits:CGSizeMake(200.0, 100.0)];
        l.bounds = CGRectMake(0, 0, ts.width, ts.height);
        for (int k = 0; k <= 30 && l.hidden; k++) {
            CGFloat a = (grp->titleDeg + ((k & 1) ? 2.0 : -2.0) * ((k + 1) / 2)) * M_PI / 180.0;
            CGPoint pos = c;
            for (CGFloat r = R1 + 20.0; r < R1 + 140.0; r += 2.0) {
                pos = CGPointMake(c.x + r * cos(a), c.y - r * sin(a));
                CGFloat ex = MAX(fabs(pos.x - c.x) - ts.width * 0.5, 0.0);
                CGFloat ey = MAX(fabs(pos.y - c.y) - ts.height * 0.5, 0.0);
                if (sqrt(ex * ex + ey * ey) >= R1 + 20.0) break;
            }
            if (pos.x - ts.width * 0.5 < left || pos.x + ts.width * 0.5 > right
                || pos.y - ts.height * 0.5 < top + 52.0 || pos.y + ts.height * 0.5 > bottom)
                continue;
            int bClear = 1;
            for (int j = 0; j < IOSTOUCH_NUM_BUTTONS && bClear; j++) {
                iosTouchButton* bt = &iosTouch_aButtons[j];
                if (aButtonViews[j].hidden || j == iosTouch_wheelButton) continue;
                CGFloat ex = MAX(fabs(bt->x - pos.x) - ts.width * 0.5, 0.0);
                CGFloat ey = MAX(fabs(bt->y - pos.y) - ts.height * 0.5, 0.0);
                bClear = sqrt(ex * ex + ey * ey) > bt->radius + 4.0;
            }
            if (!bClear) continue;
            l.center = pos;
            l.hidden = NO;
        }
    }

    // The middle: the name (setWheelTitle, from refreshWheelLooks), what
    // lifting does under it, "cancel" in the gap
    bWheelTitleSet = 0;
    wheelHint.bounds = CGRectMake(0, 0, 2.0 * R0, 14.0);
    wheelHint.center = CGPointMake(c.x, c.y + 13.0);
    wheelCancelLabel.center = CGPointMake(c.x, c.y + R1 - 22.0);
    if (bPicWheel) {
        // (the glass look's: a little bigger and lighter, higher in the gap)
        const CGFloat u = R1 / IOSTOUCH_PICWHEEL_UNITS;
        wheelCancelLabel.font = [UIFont systemFontOfSize:MAX(9.0, round(30.0 * u * 2.0) / 2.0) weight:UIFontWeightSemibold];
        wheelCancelLabel.textColor = [UIColor colorWithRed:220.0 / 255.0 green:222.0 / 255.0 blue:228.0 / 255.0 alpha:0.86];
        wheelCancelLabel.center = CGPointMake(c.x, c.y + R1 - 88.0 * u);
    }
    else {
        wheelCancelLabel.font = [UIFont systemFontOfSize:9 weight:UIFontWeightSemibold];
        wheelCancelLabel.textColor = [UIColor colorWithWhite:0.59 alpha:1.0];
    }
    [self layoutSaberChips];
    bWheelLayingOut = 1;
    [self refreshWheelLooks];
    bWheelLayingOut = 0;
}

// The weapon wheel with its pictures (iosWeaponPics, once made: the glass
// look, the owner's approved previews): a frosted dark disc with a light rim,
// each slice's picture where it fits best (iosWeaponPics_Fit) instead of its
// name, its ammo count in the HUD's green near the inner edge, the middle's
// own darker disc. Any other wheel, or a weapon with no picture: as before.
- (void)layoutWheelPictures
{
    const iosTouchWheelMap* m = iosTouch_pWheelMap;
    const CGPoint c = iosTouch_wheelCentre;
    const CGFloat R0 = iosTouch_wheelR0, R1 = iosTouch_wheelR1;
    bPicWheel = m && iosTouch_wheelKind == IOSTOUCH_WHEEL_WEAPONS && weaponPics == 1 && iosWeaponPics_Game() == (iosGame_IsMots() ? 1 : 0);
    if (bPicWheel && fabs(picFitR1 - R1) > 0.01) {
        // (the screen's size has changed since they were fitted)
        iosTouch_FitWeaponPics(aPicFit, aPicFitOk, R0, R1);
        picFitR1 = R1;
    }
    const CGFloat u = R1 / IOSTOUCH_PICWHEEL_UNITS;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    wheelFrost.hidden = !bPicWheel;
    wheelRim.hidden = !bPicWheel;
    wheelInnerDisc.hidden = !bPicWheel;
    wheelCentrePic.hidden = YES;
    wheelAmmo.hidden = YES;
    wheelDisc.fillColor = bPicWheel ? [UIColor colorWithRed:8.0 / 255.0 green:10.0 / 255.0 blue:14.0 / 255.0 alpha:0.72].CGColor
                                    : [UIColor colorWithWhite:0.0 alpha:0.85].CGColor;
    for (int i = 0; i < IOSTOUCH_WHEEL_MAX; i++) {
        aSlicePic[i].hidden = YES;
        aSliceLayers[i].shadowOpacity = 0.0;
    }
    if (!bPicWheel) {
        [CATransaction commit];
        return;
    }
    const CGFloat RG = R1 + 14.0; // (the disc's edge: room for a slice to pop out)
    ((CAShapeLayer*)wheelFrost.layer.mask).path = [UIBezierPath bezierPathWithArcCenter:c radius:RG startAngle:0.0 endAngle:2.0 * M_PI clockwise:YES].CGPath;
    UIBezierPath* rim = [UIBezierPath bezierPathWithArcCenter:c radius:RG - 0.5 startAngle:0.0 endAngle:2.0 * M_PI clockwise:YES];
    wheelRim.path = rim.CGPath;
    wheelRim.strokeColor = [UIColor colorWithRed:225.0 / 255.0 green:232.0 / 255.0 blue:245.0 / 255.0 alpha:0.37].CGColor;
    wheelRim.lineWidth = 1.0;
    const CGFloat RC = R0 - 10.0 * u;
    wheelInnerDisc.path = [UIBezierPath bezierPathWithArcCenter:c radius:RC startAngle:0.0 endAngle:2.0 * M_PI clockwise:YES].CGPath;
    wheelInnerDisc.fillColor = [UIColor colorWithRed:6.0 / 255.0 green:7.0 / 255.0 blue:10.0 / 255.0 alpha:0.6].CGColor;
    wheelInnerDisc.strokeColor = [UIColor colorWithRed:225.0 / 255.0 green:232.0 / 255.0 blue:245.0 / 255.0 alpha:0.27].CGColor;
    wheelInnerDisc.lineWidth = 0.75;
    UIColor* green = [UIColor colorWithRed:120.0 / 255.0 green:1.0 blue:150.0 / 255.0 alpha:1.0];
    for (int i = 0; i < m->numSlices; i++) {
        if (!aWeaponPic[i] || !aPicFitOk[i]) continue; // (no picture: its name, as before)
        const iosWeaponPicFit* f = &aPicFit[i];
        CALayer* pl = aSlicePic[i];
        pl.contents = (__bridge id)aWeaponPic[i];
        pl.transform = CATransform3DIdentity;
        pl.bounds = CGRectMake(0, 0, CGImageGetWidth(aWeaponPic[i]) * f->scale, CGImageGetHeight(aWeaponPic[i]) * f->scale);
        pl.position = CGPointMake(c.x + f->x, c.y + f->y);
        pl.transform = CATransform3DMakeRotation(-f->rotDeg * M_PI / 180.0, 0.0, 0.0, 1.0); // (anticlockwise on screen)
        pl.hidden = NO;
        aSliceLabels[i].hidden = YES;
        // its ammo count, as the HUD shows it (at most three digits)
        UILabel* r = aSliceRows[i];
        const int bRow = iosWeaponPics_HasAmmo(m->aSlices[i].bin) && iosTouch_aWheelAmmo[i] >= 0;
        r.hidden = !bRow;
        if (bRow) {
            const CGFloat a = m->aSlices[i].deg * M_PI / 180.0;
            r.text = [NSString stringWithFormat:@"%d", MIN(iosTouch_aWheelAmmo[i], 999)];
            r.font = [UIFont monospacedDigitSystemFontOfSize:f->ammoPt weight:UIFontWeightBold];
            r.textColor = green;
            r.bounds = CGRectMake(0, 0, ceil(f->ammoPt * 2.4), ceil(f->ammoPt * 1.3));
            r.center = CGPointMake(c.x + f->ammoR * cos(a), c.y - f->ammoR * sin(a));
        }
    }
    [CATransaction commit];
}

// The middle of the weapon wheel with its pictures: the weapon shown (slice
// i: the one pointed at, else the one in hand) big, its name in its group's
// colour under it, its ammo in the HUD's green, then the hint; no weapon
// (cancel, or none in hand): the name and the hint alone
- (void)layoutWheelCentre:(int)i
{
    const iosTouchWheelMap* m = iosTouch_pWheelMap;
    const CGPoint c = iosTouch_wheelCentre;
    const CGFloat R0 = iosTouch_wheelR0, R1 = iosTouch_wheelR1, u = R1 / IOSTOUCH_PICWHEEL_UNITS;
    const int bPic = i >= 0 && i < m->numSlices && aWeaponPic[i];
    const CGFloat full = MAX(12.0, round(40.0 * u * 2.0) / 2.0); // (the name's size: setWheelTitle)
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    wheelCentrePic.hidden = !bPic;
    if (bPic) {
        const CGFloat w = CGImageGetWidth(aWeaponPic[i]), h = CGImageGetHeight(aWeaponPic[i]);
        const CGFloat k = MIN(250.0 * u / w, 120.0 * u / h) * 1.15; // (its shadow's margin round it)
        wheelCentrePic.contents = (__bridge id)aWeaponPic[i];
        wheelCentrePic.bounds = CGRectMake(0, 0, w * k, h * k);
        wheelCentrePic.position = CGPointMake(c.x, c.y - 68.0 * u);
        wheelCentrePic.opacity = iosTouch_aWheelEarned[i] ? 1.0 : 0.4;
    }
    [CATransaction commit];
    // the name (one line, or two for a long one), the ammo, the hint under them
    CGFloat y = c.y + (bPic ? 30.0 * u : 0.0);
    CGRect tb = wheelTitle.bounds;
    wheelTitle.center = CGPointMake(c.x, y + (wheelTitle.numberOfLines > 1 ? tb.size.height * 0.5 - full * 0.6 : 0.0));
    CGFloat bottom = wheelTitle.center.y + tb.size.height * 0.5;
    const int bAmmo = bPic && iosWeaponPics_HasAmmo(m->aSlices[i].bin) && iosTouch_aWheelAmmo[i] >= 0;
    wheelAmmo.hidden = !bAmmo;
    if (bAmmo) {
        const CGFloat pt = MAX(11.0, round(40.0 * u * 2.0) / 2.0);
        wheelAmmo.text = [NSString stringWithFormat:@"%d", iosTouch_aWheelAmmo[i]];
        wheelAmmo.font = [UIFont monospacedDigitSystemFontOfSize:pt weight:UIFontWeightBold];
        wheelAmmo.textColor = [UIColor colorWithRed:120.0 / 255.0 green:1.0 blue:150.0 / 255.0 alpha:(iosTouch_aWheelEarned[i] ? 1.0 : 0.55)];
        wheelAmmo.bounds = CGRectMake(0, 0, 2.0 * R0 * 0.8, ceil(pt * 1.25));
        wheelAmmo.center = CGPointMake(c.x, bottom + pt * 0.6);
        bottom += pt * 1.25;
    }
    wheelHint.bounds = CGRectMake(0, 0, 2.0 * R0 * 0.72, 14.0);
    wheelHint.center = CGPointMake(c.x, MIN(bottom + 8.0, c.y + R0 - 18.0));
}

// The opener's slide: the direction from where it went down picks the slice.
// Inside the dead zone nothing is picked (once it has been out, lifting there
// cancels); the point it is measured from trails behind the thumb. Dragged
// onto the wheel itself, the slice under the thumb is picked instead (as
// dragging onto a power always did): none in the middle, the gap cancels.
// Back where it went down, nothing is picked, however far it went.
- (void)aimWheel:(iosTouchSlot*)s at:(CGPoint)p
{
    CGFloat dx = p.x - s->wheelOrigin.x, dy = p.y - s->wheelOrigin.y;
    CGFloat r = sqrt(dx * dx + dy * dy);
    if (r > IOSTOUCH_WHEEL_LEASH) {
        CGFloat k = (r - IOSTOUCH_WHEEL_LEASH) / r;
        s->wheelOrigin.x += dx * k;
        s->wheelOrigin.y += dy * k;
        dx = p.x - s->wheelOrigin.x;
        dy = p.y - s->wheelOrigin.y;
        r = IOSTOUCH_WHEEL_LEASH;
    }
    CGFloat cx = p.x - iosTouch_wheelCentre.x, cy = iosTouch_wheelCentre.y - p.y;
    if (sqrt(cx * cx + cy * cy) <= iosTouch_wheelR1 + IOSTOUCH_WHEEL_POP + 14.0) {
        s->bArmed = 1;
        s->wheelAim = atan2(cy, cx) * 180.0 / M_PI;
        s->wheelSlot = iosTouch_WheelSliceAt(p, s->wheelSlot);
        return;
    }
    if (s->bArmed && hypot(p.x - s->origin.x, p.y - s->origin.y) < IOSTOUCH_WHEEL_DEAD) {
        s->wheelOrigin = s->origin;
        s->wheelSlot = -1;
        return;
    }
    if (r < IOSTOUCH_WHEEL_DEAD) {
        s->wheelSlot = -1;
        return;
    }
    s->bArmed = 1;
    s->wheelAim = atan2(-dy, dx) * 180.0 / M_PI;
    s->wheelSlot = iosTouch_WheelSliceForAngle(s->wheelAim, s->wheelSlot);
}

// Each slice in its look: the ones that can be picked in their group's
// colour, the selected power / the weapon in hand edged in white, the one
// pointed at popped out in full colour; the powers not learned yet and the
// weapons not found yet dark; a weapon the player has but can't switch to
// (no ammo for it) in a darker shade of its colour. The middle names what
// lifting would pick, or says what to do.
- (void)refreshWheelLooks
{
    const iosTouchWheelMap* m = iosTouch_pWheelMap;
    if (!m) return;
    int bWeapons = iosTouch_wheelKind == IOSTOUCH_WHEEL_WEAPONS;
    CGPoint c = iosTouch_wheelCentre;
    CGFloat R0 = iosTouch_wheelR0, R1 = iosTouch_wheelR1;

    // What is pointed at: by the opener once it has slid, else by the latest
    // other finger on the wheel. Off every slice (back in the middle, in the
    // gap, or a finger off the ring), lifting cancels. An opener that opened
    // it by holding still points at nothing until it slides.
    iosTouchSlot* pSlide = NULL;
    iosTouchSlot* pFinger = NULL;
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (!s->touch || s->role != ROLE_WHEEL) continue;
        if (s->bWheelOpener && s->bWheelHeld) continue;
        if (!s->bWheelOpener && [self saberChipAt:[s->touch locationInView:self]] >= 0) continue; // (on a choice beside the saber wheel: not cancelling)
        if (s->bWheelOpener && !iosTouch_bWheelTapMode) pSlide = s;
        else pFinger = s;
    }
    int hot = -1, bCancel = 0;
    if (pSlide && pSlide->bArmed) {
        hot = pSlide->wheelSlot;
        bCancel = hot < 0;
    }
    else if (pFinger) {
        hot = pFinger->wheelSlot;
        bCancel = hot < 0;
    }
    // (a game controller's stick, while no finger points)
    const int bPadPoints = iosTouch_bPadWheel && !pSlide && !pFinger;
    if (bPadPoints && iosTouch_padSlot != -1) {
        hot = iosTouch_padSlot;
        bCancel = hot < 0;
    }

    const int bSaber = iosTouch_wheelKind == IOSTOUCH_WHEEL_SABER;
    int cur = bSaber ? iosSaberWheel_PaintColour() : bWeapons ? iosGame_GetCurWeapon() : iosGame_GetCurPower(); // (the saber's: the colour the ring paints)
    int curSlice = -1, bAnyEarned = 0;
    for (int i = 0; i < m->numSlices; i++) {
        if (iosTouch_aWheelEarned[i]) bAnyEarned = 1;
        if (m->aSlices[i].bin == cur) curSlice = i;
    }

    // A slice pops out quickly (shape layers animate changes, 0.25s by default)
    [CATransaction begin];
    if (bWheelLayingOut) [CATransaction setDisableActions:YES];
    else [CATransaction setAnimationDuration:0.08];
    for (int i = 0; i < m->numSlices; i++) {
        const iosTouchWheelSlice* sl = &m->aSlices[i];
        const iosTouchWheelGroup* g = &m->aGroups[sl->group];
        CAShapeLayer* L = aSliceLayers[i];
        int bEarned = iosTouch_aWheelEarned[i];
        int bHot = i == hot;
        int bPop = bHot && bEarned;
        if (aSlicePopped[i] != bPop) {
            aSlicePopped[i] = bPop;
            CGFloat half = m->sliceDeg * 0.5 - 1.0; // a degree in from each edge
            L.path = IOSTouch_WedgePath(c, sl->deg - half, sl->deg + half, R0, R1 + (bPop ? IOSTOUCH_WHEEL_POP : 0.0)).CGPath;
            // the stars: gold, or dark like the name on a popped-out slice
            CGFloat sr = bPop ? 25.0 / 255.0 : 1.0, sg = bPop ? 20.0 / 255.0 : 204.0 / 255.0, sb = bPop ? 10.0 / 255.0 : 64.0 / 255.0;
            aSliceStars[i][0].fillColor = [UIColor colorWithRed:sr green:sg blue:sb alpha:1.0].CGColor;
            aSliceStars[i][0].strokeColor = bPop ? [UIColor clearColor].CGColor : [UIColor colorWithWhite:0.0 alpha:0.78].CGColor;
            aSliceStars[i][1].strokeColor = [UIColor colorWithRed:sr green:sg blue:sb alpha:(bPop ? 0.47 : 0.43)].CGColor;
        }
        if (bPicWheel) {
            // The glass look: dark glass in its group's colour, a thin edge in
            // it; the one pointed at (else the one in hand) filled with it, a
            // brighter edge and a soft glow; one the player has with no ammo
            // fainter, one not found yet fainter still, its picture faded
            const int bLit = i == (hot >= 0 ? hot : bCancel ? -1 : curSlice);
            const int bOwned = iosTouch_aWheelOwned[i];
            CGFloat fillA, edgeA, lineW = 1.0, picA;
            if (bEarned) { fillA = bLit ? 0.45 : 0.07; edgeA = bLit ? 1.0 : 0.69; picA = 1.0; }
            else if (bOwned) { fillA = bLit ? 0.2 : 0.04; edgeA = bLit ? 0.75 : 0.45; picA = 0.55; }
            else { fillA = bLit ? 0.12 : 0.03; edgeA = bLit ? 0.6 : 0.3; picA = 0.25; }
            if (bLit) lineW = 1.75;
            const CGFloat r = g->r / 255.0, gg = g->g / 255.0, b = g->b / 255.0;
            const CGFloat lift = (bLit && bEarned) ? 60.0 / 255.0 : 0.0; // (the lit edge brighter)
            L.fillColor = [UIColor colorWithRed:r green:gg blue:b alpha:fillA].CGColor;
            if (i == curSlice && !bLit) {
                L.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.9].CGColor; // (the one in hand)
                lineW = 1.5;
            }
            else L.strokeColor = [UIColor colorWithRed:MIN(1.0, r + lift) green:MIN(1.0, gg + lift) blue:MIN(1.0, b + lift) alpha:edgeA].CGColor;
            L.lineWidth = lineW;
            L.shadowColor = [UIColor colorWithRed:r green:gg blue:b alpha:1.0].CGColor;
            L.shadowOffset = CGSizeZero;
            L.shadowRadius = 7.0;
            L.shadowOpacity = (bLit && bEarned) ? 0.75 : 0.0;
            L.shadowPath = L.path;
            L.zPosition = bPop ? 1.0 : 0.0;
            aSlicePic[i].opacity = picA;
            aSliceLabels[i].textColor = bEarned ? [UIColor whiteColor] : [UIColor colorWithWhite:0.6 alpha:1.0];
            aSliceRows[i].alpha = bEarned ? 1.0 : 0.55;
            continue;
        }
        aSliceRows[i].alpha = 1.0;
        UIColor* text;
        if (bWeapons && !bEarned && iosTouch_aWheelOwned[i]) {
            // has it, can't switch to it: no ammo for it
            L.fillColor = IOSTouch_WheelColour(g, 0.22).CGColor;
            L.strokeColor = (i == curSlice) ? [UIColor whiteColor].CGColor : IOSTouch_WheelColour(g, bHot ? 0.8 : 0.55).CGColor;
            L.lineWidth = (bHot || i == curSlice) ? 2.5 : 2.0;
            text = [UIColor colorWithWhite:1.0 alpha:0.75];
        }
        else if (!bEarned) {
            L.fillColor = [UIColor colorWithWhite:(bHot ? 0.24 : 0.18) alpha:0.92].CGColor;
            L.strokeColor = IOSTouch_WheelColour(g, bHot ? 0.7 : 0.45).CGColor;
            L.lineWidth = bHot ? 2.5 : 2.0;
            text = [UIColor colorWithWhite:(bHot ? 0.75 : 0.59) alpha:1.0];
        }
        else if (bPop) {
            L.fillColor = IOSTouch_WheelColour(g, 1.0).CGColor;
            L.strokeColor = [UIColor whiteColor].CGColor;
            L.lineWidth = 2.5;
            text = [UIColor colorWithWhite:0.08 alpha:1.0];
        }
        else {
            L.fillColor = IOSTouch_WheelColour(g, 0.42).CGColor;
            L.strokeColor = (i == curSlice) ? [UIColor whiteColor].CGColor : IOSTouch_WheelColour(g, 0.8).CGColor;
            L.lineWidth = (i == curSlice) ? 2.5 : 2.0;
            text = [UIColor whiteColor];
        }
        L.zPosition = bPop ? 1.0 : 0.0;
        aSliceLabels[i].textColor = text;
        aSliceRows[i].textColor = text; // (shown on the weapon wheel only)
    }

    // A short needle at the edge of the middle, the way the sliding thumb
    // (or the pad's stick) points
    if ((pSlide && pSlide->bArmed && hot != -1) || (bPadPoints && hot != -1)) {
        CGFloat a = (bPadPoints ? iosTouch_padAim : pSlide->wheelAim) * M_PI / 180.0;
        UIBezierPath* p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(c.x + (R0 - 14.0) * cos(a), c.y - (R0 - 14.0) * sin(a))];
        [p addLineToPoint:CGPointMake(c.x + (R0 - 3.0) * cos(a), c.y - (R0 - 3.0) * sin(a))];
        wheelNeedle.path = p.CGPath;
        wheelNeedle.strokeColor = (hot >= 0 && iosTouch_aWheelEarned[hot]) ? IOSTouch_WheelColour(&m->aGroups[m->aSlices[hot].group], 1.0).CGColor
                                                                          : [UIColor colorWithWhite:0.6 alpha:1.0].CGColor;
        wheelNeedle.hidden = NO;
    }
    else {
        wheelNeedle.hidden = YES;
    }
    [CATransaction commit];

    UIColor* grey = [UIColor colorWithWhite:0.6 alpha:1.0];
    const char* name = NULL;
    if (hot >= 0) {
        name = iosTouch_WheelSlotName(m->aSlices[hot].bin);
        wheelTitle.textColor = iosTouch_aWheelEarned[hot] ? IOSTouch_WheelColour(&m->aGroups[m->aSlices[hot].group], 1.0) : grey;
        if (iosTouch_aWheelEarned[hot]) wheelHint.text = @"lift to select";
        else if (!bWeapons) wheelHint.text = @"not learned yet";
        else wheelHint.text = iosTouch_aWheelOwned[hot] ? @"no ammo" : @"not found yet";
    }
    else if (bCancel) {
        name = "CANCEL";
        wheelTitle.textColor = grey;
        wheelHint.text = @"lift to cancel";
    }
    else if (!bAnyEarned && !bWeapons) {
        name = "NO POWERS";
        wheelTitle.textColor = grey;
        wheelHint.text = @"none learned yet";
    }
    else {
        name = (curSlice >= 0) ? iosTouch_WheelSlotName(cur) : (bSaber ? "SABER" : bWeapons ? "WEAPONS" : "FORCE");
        wheelTitle.textColor = (curSlice >= 0) ? IOSTouch_WheelColour(&m->aGroups[m->aSlices[curSlice].group], 1.0) : [UIColor whiteColor];
        if (bSaber) wheelHint.text = [NSString stringWithUTF8String:iosSaberWheel_HubText(iosTouch_bWheelTapMode)]; // (what the ring paints)
        else if (bWeapons) wheelHint.text = iosTouch_bWheelTapMode ? @"tap a weapon" : @"slide toward a weapon";
        else wheelHint.text = iosTouch_bWheelTapMode ? @"tap a power" : @"slide toward a power";
    }
    // (on the saber wheel pointing at nothing, what the ring paints, where
    // there is more than one thing it could: two sabers, or a blade picked --
    // as inputWheel.c's)
    const int bPaintSaid = bSaber && hot == -1 && !bCancel && (iosSaberWheel_NumSabers() > 1 || iosSaberWheel_GetPickedBlade() >= 0);
    if (bPadPoints && !bPaintSaid) {
        // what letting go of the pad's button (or A) does, in its words --
        // or the keyboard's (why a slice can't be picked stays as it is)
        const int bPickable = hot >= 0 && iosTouch_aWheelEarned[hot];
        const char* h = (hot >= 0 && !bPickable) ? NULL
                      : iosTouch_bKbmWheel ? iosKbMouse_WheelHint(bPickable, bCancel) : iosPad_WheelHint(bPickable, bCancel);
        if (h) wheelHint.text = [NSString stringWithUTF8String:h];
    }
    if (!bWheelTitleSet || name != wheelTitleName) [self setWheelTitle:name];
    if (bPicWheel) [self layoutWheelCentre:(hot >= 0 ? hot : bCancel ? -1 : curSlice)];

    // A light tick each time the thumb moves onto another slice (or the gap)
    // -- and on a pad, a short rumble
    if (hot != wheelLastHot) {
        if (hot != -1) [wheelTick selectionChanged];
        if (hot != -1 && bPadPoints && !iosTouch_bKbmWheel) iosPad_OnWheelSlice();
        wheelLastHot = hot;
    }
}

// The name in the middle of the wheel, on one line ("BOW- CASTER" and
// "LIGHT- SABER", which break after their hyphen in their slices, are
// BOWCASTER and LIGHTSABER here), shrunk to fit if need be. A weapon's name
// that would have to shrink below IOSTOUCH_WHEEL_TITLE_MIN of its size goes
// on two lines instead, as big as they fit (17 pt at most), its foot where
// the one line's is: above the hint, inside the hole.
- (void)setWheelTitle:(const char*)name
{
    CGPoint c = iosTouch_wheelCentre;
    CGFloat R0 = iosTouch_wheelR0, W = 2.0 * R0 * 0.8;
    NSString* text = [[NSString stringWithUTF8String:(name ? name : "")] stringByReplacingOccurrencesOfString:@"- " withString:@""];
    wheelTitleName = name;
    bWheelTitleSet = 1;
    wheelTitle.numberOfLines = 1;
    // (the weapon wheel's glass look: a little smaller, under its picture)
    const CGFloat full = bPicWheel ? MAX(12.0, round(40.0 * iosTouch_wheelR1 / IOSTOUCH_PICWHEEL_UNITS * 2.0) / 2.0) : 17.0;
    wheelTitle.font = [UIFont boldSystemFontOfSize:full];
    wheelTitle.text = text;
    CGFloat w1 = [wheelTitle sizeThatFits:CGSizeMake(1000.0, 1000.0)].width;
    if (iosTouch_wheelKind == IOSTOUCH_WHEEL_WEAPONS && name && strchr(name, ' ') && w1 * IOSTOUCH_WHEEL_TITLE_MIN > W) {
        wheelTitle.numberOfLines = 2;
        wheelTitle.text = [text stringByReplacingOccurrencesOfString:@" " withString:@"\n"];
        CGSize s2 = [wheelTitle sizeThatFits:CGSizeMake(1000.0, 1000.0)];
        // as wide as the one line may be, and its top corners inside the hole
        CGFloat k = MIN(1.0, MIN(W / s2.width, (0.6 * R0 + 5.0) / s2.height));
        CGFloat size = floor(full * k * 2.0) / 2.0;
        wheelTitle.font = [UIFont boldSystemFontOfSize:size];
        CGFloat h = ceil(s2.height * size / full);
        wheelTitle.bounds = CGRectMake(0, 0, W, h);
        wheelTitle.center = CGPointMake(c.x, c.y + 5.0 - h * 0.5);
    }
    else {
        wheelTitle.bounds = CGRectMake(0, 0, W, 24.0);
        wheelTitle.center = CGPointMake(c.x, c.y - 7.0);
    }
}

// Opens a wheel (kind), for the button that opened it: every power or weapon
// of this game in its place, the ones that can be picked lit -- a learned
// power with its level, a weapon the player has with its ammo count. Open to
// slide to a slice, or (bTapMode) to tap one. Every other touch lets go of
// what it was holding and is ignored until it lifts (so a press waiting on
// the other wheel button is dropped), and the game holds still
// (iosGame_SetHold) until the wheel closes.
// The open wheel's slices, each as it is now: whether it can be picked, a
// power's level, a weapon's ammo (the saber wheel's colours all can be)
static void iosTouch_ReadWheelSlices(int kind)
{
    for (int i = 0; i < iosTouch_pWheelMap->numSlices; i++) {
        int bin = iosTouch_pWheelMap->aSlices[i].bin;
        if (kind == IOSTOUCH_WHEEL_SABER) {
            // (every colour can be picked, saber or not: it is only how it looks)
            iosTouch_aWheelEarned[i] = iosTouch_aWheelOwned[i] = 1;
            iosTouch_aWheelAmmo[i] = -1;
            iosTouch_aWheelLevel[i] = 0;
        }
        else if (kind == IOSTOUCH_WHEEL_WEAPONS) {
            int ammo = -1, bSelectable = 0;
            iosTouch_aWheelOwned[i] = iosGame_GetWeapon(bin, &ammo, &bSelectable) != 0;
            iosTouch_aWheelEarned[i] = iosTouch_aWheelOwned[i] && bSelectable;
            iosTouch_aWheelAmmo[i] = iosTouch_aWheelOwned[i] ? ammo : -1;
            iosTouch_aWheelLevel[i] = 0;
        }
        else {
            iosTouch_aWheelEarned[i] = iosGame_IsPowerAvailable(bin);
            iosTouch_aWheelLevel[i] = iosGame_GetPowerLevel(bin);
            iosTouch_aWheelOwned[i] = iosTouch_aWheelEarned[i];
            iosTouch_aWheelAmmo[i] = -1;
        }
    }
}

- (void)openWheel:(int)kind button:(int)button tapMode:(int)bTapMode
{
    [self setTrayOpen:0];
    iosTouch_tSaberTapUp = -1.0; // (a SABER tap after it is no second tap)
    int bMots = iosGame_IsMots();
    iosTouch_wheelKind = kind;
    iosTouch_wheelButton = button;
    if (kind == IOSTOUCH_WHEEL_WEAPONS) iosTouch_pWheelMap = bMots ? &iosTouch_motsWeaponWheel : &iosTouch_jkWeaponWheel;
    else if (kind == IOSTOUCH_WHEEL_SABER) {
        iosTouch_SetupSaberWheel(); // (the game's own colour, as it is now)
        iosTouch_pWheelMap = &iosTouch_saberWheel;
    }
    else iosTouch_pWheelMap = bMots ? &iosTouch_motsWheel : iosSaberThrowJk_OnWheel() ? &iosTouch_jkThrowWheel : &iosTouch_jkWheel;
    iosTouch_ReadWheelSlices(kind);
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (!s->touch) continue;
        if (s->role == ROLE_BUTTON && iosTouch_aButtonHeld[s->button] > 0) iosTouch_aButtonHeld[s->button]--;
        if (s->role == ROLE_BUTTON && s->button == BTN_QUICKSAVE) [self setRing:saveRing progress:0.0];
        if (s->role == ROLE_BUTTON && s->button == BTN_QUICKLOAD) [self setRing:loadRing progress:0.0];
        if (s->role == ROLE_BUTTON && s->button == BTN_MENU) [self setRing:menuRing progress:0.0];
        if (s->role == ROLE_BUTTON && s->button == BTN_TRAYCAM) [self setRing:camOptRing progress:0.0];
        if (s->role == ROLE_BUTTON && s->button == BTN_TRAYLOOK) [self setRing:lookRing progress:0.0];
        if (s->role == ROLE_BUTTON && s->button == BTN_TRAYBUTTONS) [self setRing:opacityRing progress:0.0];
        if (s->role == ROLE_BUTTON && s->button == BTN_TRAYHUD) [self setRing:hudRing progress:0.0];
        if (s->role == ROLE_BUTTON && s->button == BTN_TRAYFPS) [self setRing:fpsRing progress:0.0];
        if (s->role == ROLE_STICK) {
            iosTouch_bStickActive = 0;
            iosTouch_stickX = iosTouch_stickY = 0.0f;
            [self hideStick];
        }
        s->role = ROLE_IGNORED;
    }
    [self setRing:wheelRing progress:0.0];
    [self setRing:weaponRing progress:0.0];
    [self setRing:lastRing progress:0.0];
    [self setRing:saberRing progress:0.0];
    // A tap on either wheel button the game hasn't read yet (a slow frame:
    // it is only read by a gameplay update, which the hold now skips) would
    // go off after the wheel closes and undo its pick: the wheel is the newer
    // choice, so the tap is dropped. (A press the game has started reading
    // is left to finish.)
    iosTouch_aPulseQueue[iosTouch_aButtons[BTN_WHEEL].scancode] = 0;
    iosTouch_aPulseQueue[iosTouch_aButtons[BTN_NEXTWPN].scancode] = 0;
    iosTouch_bWheelOpen = 1;
    iosTouch_bWheelTapMode = bTapMode != 0;
    wheelLastHot = -1;
    iosGame_SetHold(1);
    [self layoutWheel];
    wheelView.hidden = NO;
    [self bringSubviewToFront:wheelView];
    [self insertSubview:aButtonViews[button] aboveSubview:wheelView];
    [wheelTick prepare];
    iosTouch_RecomputeKeys();
    [self refreshButtonLooks];
    [self refreshWheelLooks];
    [self applyPadMask];
}

// FORCE WHEEL, NEXT WPN or LAST WPN (the press s, still waiting to see which gesture
// it is) opens its wheel: slid (to slide to a slice, measured from where it
// went down) or held still (to tap one). It goes on as the wheel's opener.
// The typing line closes first: its keyboard would cover the lower half of
// the wheel.
- (void)openWheelFrom:(iosTouchSlot*)s held:(int)bHeld
{
    int button = s->button;
    [self endBurst]; // the game holds still: no more shots
    if (jkHud_bChatOpen) iosGame_ToggleChat();
    [self openWheel:iosTouch_WheelKindOf(button) button:button tapMode:bHeld];
    s->role = ROLE_WHEEL;
    s->button = button;
    s->bWheelOpener = 1;
    s->bWheelHeld = bHeld != 0;
    s->bArmed = 0;
    s->wheelSlot = -1;
    s->wheelOrigin = s->origin;
}

// Closes the wheel, selecting what is in slice (if it is one that can be
// picked): the power, the weapon (unless it is the one in hand already), or
// the blade colour
- (void)closeWheelSelecting:(int)slice
{
    const iosTouchWheelMap* m = iosTouch_pWheelMap;
    if (m && iosTouch_wheelKind == IOSTOUCH_WHEEL_SABER && slice >= 0 && slice < m->numSlices) {
        // The saber wheel stays open on a colour: set now, and open to tap
        // more (the other blade, another colour) until the gap, a tap off
        // the ring or EQUIP closes it
        [self setSaberColour:m->aSlices[slice].bin];
        iosTouch_bWheelTapMode = 1;
        iosTouch_padSlot = -1;
        for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
            iosTouchSlot* o = &iosTouch_aSlots[i];
            if (o->touch && o->role == ROLE_WHEEL) {
                if (o->bWheelOpener) o->bWheelHeld = 1; // (lifted, it leaves the wheel open)
                o->wheelSlot = -1;
            }
        }
        [wheelTick selectionChanged];
        [self layoutSaberChips];
        [self refreshWheelLooks];
        return;
    }
    if (m && slice >= 0 && slice < m->numSlices && iosTouch_aWheelEarned[slice]) {
        int bin = m->aSlices[slice].bin;
        if (iosTouch_wheelKind == IOSTOUCH_WHEEL_SABER) [self setSaberColour:bin];
        else if (iosTouch_wheelKind != IOSTOUCH_WHEEL_WEAPONS) iosGame_SelectPower(bin);
        else if (bin != iosGame_GetCurWeapon()) iosGame_SelectWeapon(bin); // the game takes it once it is running again
        else if (bin == (iosGame_IsMots() ? 131 : 10) && iosSaberWheel_TapFlips()) iosSaberWheel_Flip(); // (the saber in hand picked again: a FOLD flips)
    }
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        // fingers still on the wheel are ignored until they lift
        if (iosTouch_aSlots[i].touch && iosTouch_aSlots[i].role == ROLE_WHEEL) iosTouch_aSlots[i].role = ROLE_IGNORED;
    }
    iosTouch_bWheelOpen = 0;
    iosTouch_bWheelTapMode = 0;
    iosTouch_bPadWheel = 0;
    iosTouch_bKbmWheel = 0;
    iosTouch_bPanelWheel = 0;
    iosTouch_padSlot = -1;
    iosGame_SetHold(0);
    wheelView.hidden = YES;
    [self layoutSaberChips];
    iosTouch_RecomputeKeys();
    [self refreshButtonLooks];
    [self applyPadMask];
}

// ------------------------------------------------------------ touches

- (int)isPoint:(CGPoint)p onButton:(int)button
{
    // (an open tray's button: anywhere on its backing that -buttonAt: puts on it)
    if (iosTouch_bTrayOpen && iosTouch_IsTrayButton(button)) return [self buttonAt:p] == button;
    iosTouchButton* b = &iosTouch_aButtons[button];
    return hypot(p.x - b->x, p.y - b->y) <= b->radius + IOSTOUCH_TOUCH_SLOP;
}

// A mouse or trackpad's click (a pointer touch: iPadOS, or an iPhone with a
// mouse through AssistiveTouch) in play is the mouse's button -- SDL has it
// from the mouse itself (GCMouse) -- not a finger on the touch controls:
// passed on to SDL's view, the overlay's next responder. Only while the game
// lets go of the pointer (iosTouch_WantsPointer: a photo mode, MENU's tray)
// does a click work the touch controls, as a tap.
static int iosTouch_IsPointerTouch(UITouch* t)
{
    return t.type == UITouchTypeIndirectPointer;
}

// The clicks among these the overlay didn't take, if any
static NSSet* iosTouch_PointerTouchesPassed(NSSet<UITouch*>* touches)
{
    NSMutableSet* pPass = nil;
    for (UITouch* t in touches) {
        if (!iosTouch_IsPointerTouch(t)) continue;
        int bTaken = 0;
        for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
            if (iosTouch_aSlots[i].touch == t) bTaken = 1;
        }
        if (bTaken) continue;
        if (!pPass) pPass = [NSMutableSet set];
        [pPass addObject:t];
    }
    return pPass;
}

// A touch's role from what it went down on (s->button, the button at p, or
// none): a button, a wheel button's press, the stick, or looking
- (void)takeTouch:(iosTouchSlot*)s at:(CGPoint)p
{
    if (s->button >= 0 && iosTouch_aButtons[s->button].kind == KIND_WHEEL) {
        // FORCE WHEEL, NEXT WPN, LAST WPN: nothing yet -- a tap, a slide or a hold
        // (touchesMoved, -tick, endTouches). A second finger on the same
        // button is ignored.
        int bOther = 0;
        for (int k = 0; k < IOSTOUCH_MAX_TOUCHES; k++) {
            iosTouchSlot* o = &iosTouch_aSlots[k];
            if (o != s && iosTouch_IsWheelPress(o) && o->button == s->button) bOther = 1;
        }
        if (bOther) {
            s->role = ROLE_IGNORED;
        }
        else {
            s->role = ROLE_BUTTON;
            iosTouch_aButtonHeld[s->button]++;
            if (s->button == BTN_SABER) {
                // (a second tap only straight after one that flipped: a slide, a hold, a wheel between, none)
                s->bSaberAgain = iosTouch_tSaberTapUp >= 0.0 && s->tDownTouch - iosTouch_tSaberTapUp < IOSSABERWHEEL_TAP_AGAIN_SECS;
                iosTouch_tSaberTapUp = -1.0;
            }
        }
    }
    else if (s->button >= 0) {
        s->role = ROLE_BUTTON;
        iosTouch_aButtonHeld[s->button]++;
    }
    else if ((iosTouch_bSwapped ? p.x > self.bounds.size.width * (1.0f - IOSTOUCH_STICK_ZONE)
                                : p.x < self.bounds.size.width * IOSTOUCH_STICK_ZONE) && !iosTouch_bStickActive) {
        s->role = ROLE_STICK;
        iosTouch_bStickActive = 1;
        iosTouch_stickX = iosTouch_stickY = 0.0f;
        iosTouch_bAlwaysRun = iosGame_IsAlwaysRun();
        [self placeRunMarker:p];
        [self updateStickVisual:s];
    }
    else {
        s->role = ROLE_LOOK;
    }
}

- (void)touchesBegan:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event
{
    if (iosTouch_bMoving) {
        // MOVE BUTTONS has the screen: pick, drag, double tap
        [self moveTouchesBegan:touches];
        return;
    }
    if (iosTouch_bCheatMenu) {
        // the cheat menu open (its rows take their own touches): a touch
        // anywhere else closes it, and does nothing more (it is ignored
        // until it lifts)
        [self closeCheatMenu];
        for (UITouch* t in touches) {
            for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
                iosTouchSlot* s = &iosTouch_aSlots[i];
                if (s->touch) continue;
                memset(s, 0, sizeof(*s));
                s->touch = t;
                s->origin = s->last = [t locationInView:self];
                s->button = s->trayButton = s->wheelSlot = -1;
                s->role = ROLE_IGNORED;
                break;
            }
        }
        return;
    }
    if ([self levelsOpen]) {
        // The level list has the screen (its rows and X take their own
        // touches): one off its card closes it, and does nothing else
        for (UITouch* t in touches) {
            if (![t.view isDescendantOfView:levelCard]) {
                [self closeLevels];
                break;
            }
        }
        return;
    }
    int bPadTouch = 0; // (the touch controls hidden for a game controller: back now)
    int bFinger = 0;   // (a finger among them, not only clicks)
    int bSceneOnly = 1; // (only taps on one of the level's scenes: the controls a pad hid stay hidden)
    NSMutableSet* pPass = nil;
    for (UITouch* t in touches) {
        const int bPointer = iosTouch_IsPointerTouch(t);
        iosKbMouse_NoteTouchKind(bPointer);
        if (bPointer && !iosTouch_WantsPointer()) {
            if (!pPass) pPass = [NSMutableSet set];
            [pPass addObject:t];
            continue;
        }
        if (!bPointer) bFinger = 1;
        if (!bPointer && !((iosSceneSkip_CanSkip() || iosSceneSkip_IsSkipping()) && iosTouch_bPadMasked && !iosTouch_bWheelOpen)) bSceneOnly = 0;
        int slot = -1;
        for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
            if (iosTouch_aSlots[i].touch == nil) { slot = i; break; }
        }
        if (slot < 0) continue;

        CGPoint p = [t locationInView:self];
        iosTouchSlot* s = &iosTouch_aSlots[slot];
        memset(s, 0, sizeof(*s));
        s->touch = t;
        s->origin = p;
        s->last = p;
        s->tDown = CACurrentMediaTime();
        s->tDownTouch = t.timestamp;
        s->button = -1;
        s->trayButton = -1;
        s->wheelSlot = -1;

        if (iosTouch_bAutoplay) {
            // AUTOPLAY's show: a gesture of its own, and nothing else
            const CGSize sz = self.bounds.size;
            s->role = ROLE_AUTOPLAY;
            s->bApEdge = p.x < IOSTOUCH_AP_EDGE || p.y < IOSTOUCH_AP_EDGE || p.x > sz.width - IOSTOUCH_AP_EDGE || p.y > sz.height - IOSTOUCH_AP_EDGE;
            continue;
        }
        if (iosTouch_bPadMasked && !iosTouch_bWheelOpen && (iosSceneSkip_CanSkip() || iosSceneSkip_IsSkipping())) {
            // ...hidden for a game controller in one of the level's scenes: a tap
            // skips it (its hint shows through), and they stay hidden
            s->role = ROLE_SCENESKIP;
            continue;
        }
        if (iosTouch_bPadMasked) {
            // The touch controls were hidden for a game controller (or the
            // keyboard and mouse): they come back, and this touch does
            // nothing else (it couldn't see what it touched) -- but on a
            // wheel the pad opened it works the wheel. (A click doesn't
            // bring them back.)
            if (!bPointer) bPadTouch = 1;
            if (!iosTouch_bWheelOpen) {
                s->role = ROLE_IGNORED;
                continue;
            }
        }
        if (iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE || iosTouch_bCinema) {
            s->role = ROLE_IGNORED; // nothing during a selfie or the cinematic burst
            continue;
        }
        if (iosTouch_bFreezing) {
            // Action Freeze: its X, CAMERA, or moving the camera
            if (hypot(p.x - freezeClose.center.x, p.y - freezeClose.center.y) <= IOSTOUCH_FREEZE_CLOSE_RADIUS + IOSTOUCH_TOUCH_SLOP)
                s->role = ROLE_FREEZECLOSE;
            else if ([self isPoint:p onButton:BTN_CAMERA])
                s->role = ROLE_FREEZESHOT;
            else
                s->role = ROLE_FREEZE;
            continue;
        }
        if (iosTouch_bWheelOpen) {
            s->role = ROLE_WHEEL;
            s->wheelSlot = iosTouch_WheelSliceAt(p, -1);
            if ([self saberChipAt:p] == IOSTOUCH_CHIP_RANDOM) s->randomHold = 1; // (a tap, or held: -tick)
            continue;
        }

        // OPACITY's slider open: a touch on its backing, beside the slider
        // (which takes its own touches), does nothing
        if (iosTouch_optRow == IOSTOUCH_ROW_OPACITY && CGRectContainsPoint(opacityBack.frame, p)) {
            s->role = ROLE_IGNORED;
            continue;
        }
        // (HUD's likewise, beside its chips and slider)
        if (iosTouch_optRow == IOSTOUCH_ROW_HUD && CGRectContainsPoint(hudBack.frame, p)) {
            s->role = ROLE_IGNORED;
            continue;
        }
        s->button = [self buttonAt:p];
        // An open tray closes at a touch anywhere else, which then does what
        // it would anyway -- except on MENU, where it only closes the tray
        // ...and a row open under it at a touch anywhere but on the rows
        // (on the tray, the tray stays: holding GYRO or the camera switch
        // there opens its row instead; OPACITY's own button leaves its
        // slider for the lift, which closes it, or the hold)
        if (iosTouch_optRow != IOSTOUCH_ROW_NONE && !iosTouch_IsOptButton(s->button)
            && !(iosTouch_optRow == IOSTOUCH_ROW_OPACITY && s->button == BTN_TRAYBUTTONS)
            && !(iosTouch_optRow == IOSTOUCH_ROW_HUD && s->button == BTN_TRAYHUD))
            [self setOptRow:IOSTOUCH_ROW_NONE];
        if (iosTouch_bTrayOpen && !iosTouch_IsTrayButton(s->button) && !iosTouch_IsOptButton(s->button)) {
            [self setTrayOpen:0];
            if (s->button == BTN_MENU) {
                s->role = ROLE_IGNORED;
                continue;
            }
        }
        // One of the level's scenes (iosSceneSkip): a touch anywhere but
        // SAVE, LOAD, MENU and the tray is a tap to skip it, and nothing
        // else -- no button, no look (the game takes no controls then anyway)
        if ((iosSceneSkip_CanSkip() || iosSceneSkip_IsSkipping()) && !iosTouch_KeptInScene(s->button)) {
            s->role = ROLE_SCENESKIP;
            continue;
        }
        [self takeTouch:s at:p];
    }
    if (bPadTouch || (iosTouch_bPadHud && bFinger && !bSceneOnly)) {
        iosTouch_bPadHud = 0;
        iosPad_NoteTouch();
        iosKbMouse_NoteTouch();
        [self applyPadMask];
    }
    iosTouch_RecomputeKeys();
    [self refreshButtonLooks];
    if (iosTouch_bWheelOpen) [self refreshWheelLooks];
    if (pPass) [super touchesBegan:pPass withEvent:event];
}

- (void)touchesMoved:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event
{
    NSSet* pPass = iosTouch_PointerTouchesPassed(touches);
    if (pPass) [super touchesMoved:pPass withEvent:event];
    int bLooksChanged = 0;
    for (UITouch* t in touches) {
        for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
            iosTouchSlot* s = &iosTouch_aSlots[i];
            if (s->touch != t) continue;
            CGPoint p = [t locationInView:self];

            if (s->role == ROLE_MOVE) {
                s->last = p;
                [self dragMove:s];
                continue;
            }
            if (s->role == ROLE_GAUGE) {
                s->last = p;
                [self dragGauge:s];
                continue;
            }
            if (s->role == ROLE_FREEZE) {
                [self moveFreeze:s to:p];
                s->last = p;
                continue;
            }
            if (s->role == ROLE_AUTOPLAY) {
                // (slid: neither a tap nor a long press)
                if (hypot(p.x - s->origin.x, p.y - s->origin.y) >= IOSTOUCH_AP_STILL) s->bFired = 1;
                s->last = p;
                continue;
            }
            if (s->role == ROLE_SCENESKIP) {
                // (slid: no tap)
                if (hypot(p.x - s->origin.x, p.y - s->origin.y) >= IOSTOUCH_SCENE_STILL) s->bFired = 1;
                s->last = p;
                continue;
            }

            // SAVE, LOAD: a finger that leaves the button, even
            // between two frames, doesn't save or load, even if it comes back
            // on -- so the places UIKit merged into this move count too (the
            // last of them is p). -tick checks as well, for a button laid out
            // again away from a finger keeping still.
            if (s->role == ROLE_BUTTON && iosTouch_IsQuickHold(s->button) && !s->bFired) {
                for (UITouch* c in [event coalescedTouchesForTouch:t]) {
                    if (![self isPoint:[c locationInView:self] onButton:s->button]) s->bFired = 1;
                }
                if (![self isPoint:p onButton:s->button]) s->bFired = 1;
            }

            // FORCE WHEEL, NEXT WPN, LAST WPN: slid IOSTOUCH_WHEEL_OPEN_SLIDE from where
            // it went down (at any of the places UIKit merged into this move,
            // too), the wheel opens at once, to slide to a slice
            // CAMERA: slid IOSTOUCH_WHEEL_OPEN_SLIDE (anywhere), before its hold
            // was up, starts a burst that goes on until this finger lifts.
            // The tray's camera switch, GYRO or LOOK slid off isn't held any more.
            if (s->role == ROLE_BUTTON && !s->bFired && (s->button == BTN_CAMERA || iosTouch_IsTrayHold(s->button))) {
                int bOut = hypot(p.x - s->origin.x, p.y - s->origin.y) >= IOSTOUCH_WHEEL_OPEN_SLIDE;
                for (UITouch* c in [event coalescedTouchesForTouch:t]) {
                    CGPoint q = [c locationInView:self];
                    if (hypot(q.x - s->origin.x, q.y - s->origin.y) >= IOSTOUCH_WHEEL_OPEN_SLIDE) bOut = 1;
                }
                // With FREEZE on, a slide mostly up or down waits for the
                // longer IOSTOUCH_FREEZE_SWIPE, then stops the action: down,
                // Action Freeze; up, the cinematic burst. Sideways, it is
                // the burst as ever.
                // (CAMERA is at the top of the screen: slid up, the finger
                // meets the edge first -- far enough is up to near it)
                const CGFloat dx = p.x - s->origin.x, dy = p.y - s->origin.y;
                const int bDown = s->button == BTN_CAMERA && iosTouch_bFreezeOn && fabs(dy) >= fabs(dx) && dy != 0;
                const CGFloat upFar = MIN(IOSTOUCH_FREEZE_SWIPE, MAX(s->origin.y - IOSTOUCH_FREEZE_EDGE, IOSTOUCH_FREEZE_SWIPE_MIN));
                if (bDown && (dy > 0 ? dy : -dy) >= (dy > 0 ? IOSTOUCH_FREEZE_SWIPE : upFar)) {
                    s->bFired = 1;
                    [self setRing:cameraRing progress:0.0];
                    if (!jkHud_bChatOpen && t.timestamp - s->tDownTouch < IOSTOUCH_SELFIE_HOLD) {
                        if (dy > 0) [self startFreeze];
                        else [self startCinema];
                        if (iosTouch_bFreezing || iosTouch_bCinema) return; // (every touch now belongs to it)
                    }
                }
                else if (bDown && bOut) {
                    s->bSwipe = 1; // (on its way: not a tap, nor a hold)
                    [self setRing:cameraRing progress:0.0];
                }
                else if (bOut && s->button == BTN_CAMERA) {
                    s->bFired = 1;
                    [self setRing:cameraRing progress:0.0];
                    // (not a finger already held long enough for the selfie,
                    // by its own clock, that a frame hasn't seen yet)
                    if (!iosTouch_pBurstTouch && !jkHud_bChatOpen && t.timestamp - s->tDownTouch < IOSTOUCH_SELFIE_HOLD)
                        [self startBurst:t];
                }
                else if (bOut) {
                    s->bFired = 1;
                    [self setRing:[self trayHoldRing:s->button] progress:0.0];
                }
            }

            if (iosTouch_IsWheelPress(s)) {
                int bOut = hypot(p.x - s->origin.x, p.y - s->origin.y) >= IOSTOUCH_WHEEL_OPEN_SLIDE;
                for (UITouch* c in [event coalescedTouchesForTouch:t]) {
                    CGPoint q = [c locationInView:self];
                    if (hypot(q.x - s->origin.x, q.y - s->origin.y) >= IOSTOUCH_WHEEL_OPEN_SLIDE) bOut = 1;
                }
                if (bOut) [self openWheelFrom:s held:0];
            }

            // RANDOM slid off (at any of the places UIKit merged into this
            // move, too): nothing, not even back on, as SAVE
            if (s->role == ROLE_WHEEL && s->randomHold == 1) {
                int bOff = ![self onRandom:p];
                for (UITouch* c in [event coalescedTouchesForTouch:t]) {
                    if (![self onRandom:[c locationInView:self]]) bOff = 1;
                }
                if (bOff) s->randomHold = 2;
            }
            if (s->role == ROLE_WHEEL) {
                if (s->bWheelOpener && s->bWheelHeld) {
                    // Opened by holding still: open to tap, until it slides
                    // out of the dead zone -- then it picks by sliding
                    if (hypot(p.x - s->origin.x, p.y - s->origin.y) >= IOSTOUCH_WHEEL_DEAD) {
                        iosTouch_bWheelTapMode = 0;
                        s->bWheelHeld = 0;
                        [self aimWheel:s at:p];
                    }
                }
                else if (s->bWheelOpener && !iosTouch_bWheelTapMode) [self aimWheel:s at:p];
                else s->wheelSlot = iosTouch_WheelSliceAt(p, s->wheelSlot);
            }
            else if (s->role == ROLE_BUTTON && s->button == BTN_MENU && s->bFired && iosTouch_bTrayOpen) {
                // Held until the tray opened: the tray button under the thumb lights up
                int tb = [self buttonAt:p];
                tb = iosTouch_IsTrayButton(tb) ? tb : -1;
                if (tb != s->trayButton) {
                    s->trayButton = tb;
                    bLooksChanged = 1;
                }
            }
            else if (s->role == ROLE_STICK) {
                float dx = (p.x - s->origin.x) / IOSTOUCH_STICK_RADIUS;
                float dy = (p.y - s->origin.y) / IOSTOUCH_STICK_RADIUS;
                float len = sqrtf(dx * dx + dy * dy);
                if (len > 1.0f) { dx /= len; dy /= len; }
                iosTouch_stickX = dx;
                iosTouch_stickY = dy;
                [self updateStickRunAt:p origin:s->origin];
                [self updateStickVisual:s];
            }
            else if (s->role == ROLE_LOOK ||
                     (s->role == ROLE_BUTTON && iosTouch_aButtons[s->button].bLookWhileHeld)) {
                iosTouch_lookX += (float)(p.x - s->last.x) * IOSTOUCH_LOOK_SCALE_X * iosTouch_lookScale;
                iosTouch_lookY += (float)(p.y - s->last.y) * IOSTOUCH_LOOK_SCALE_Y * iosTouch_lookScale;
            }
            s->last = p;
        }
    }
    iosTouch_RecomputeKeys();
    if (bLooksChanged) [self refreshButtonLooks];
    if (iosTouch_bWheelOpen) [self refreshWheelLooks];
}

// bCancelled: iOS took the touch away (a call, a system gesture...) -- release
// whatever it held, but don't treat it as a finished tap
- (void)endTouches:(NSSet<UITouch*>*)touches cancelled:(int)bCancelled
{
    int bEndFreeze = 0;
    for (UITouch* t in touches) {
        for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
            iosTouchSlot* s = &iosTouch_aSlots[i];
            if (s->touch != t) continue;
            CGPoint p = [t locationInView:self];
            if (t == iosTouch_pBurstTouch) [self endBurst];
            if (s->role == ROLE_MOVE) {
                s->last = p;
                [self dropMove:s];
                memset(s, 0, sizeof(*s));
                continue;
            }
            if (s->role == ROLE_GAUGE) {
                // (let go: it stays where it was dragged to, as far as it may go)
                s->last = p;
                [self dragGauge:s];
                [moveThump impactOccurred];
                const int bPill = s->button >= IOSHUDGAUGE_PILL_LEFT;
                memset(s, 0, sizeof(*s));
                if (bPill) [self pillsMoved]; // (FIRE follows it)
                continue;
            }
            if (s->role == ROLE_AUTOPLAY) {
                [self autoplayLifted:s at:p cancelled:bCancelled time:t.timestamp];
                memset(s, 0, sizeof(*s));
                continue;
            }
            if (s->role == ROLE_SCENESKIP) {
                // a tap: the scene skipped (a light tap of the phone)
                if (!bCancelled && !s->bFired && t.timestamp - s->tDownTouch <= IOSTOUCH_SCENE_TAP
                    && hypot(p.x - s->origin.x, p.y - s->origin.y) < IOSTOUCH_SCENE_STILL && iosSceneSkip_Skip()) {
                    static UIImpactFeedbackGenerator* pSkip = nil;
                    if (!pSkip) pSkip = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
                    [pSkip impactOccurred];
                }
                memset(s, 0, sizeof(*s));
                continue;
            }
            if (s->role == ROLE_FREEZE || s->role == ROLE_FREEZESHOT || s->role == ROLE_FREEZECLOSE) {
                // Action Freeze: lifted on its X, back to the game; a tap on
                // CAMERA, a photo
                if (!bCancelled && s->role == ROLE_FREEZECLOSE
                    && hypot(p.x - freezeClose.center.x, p.y - freezeClose.center.y) <= IOSTOUCH_FREEZE_CLOSE_RADIUS + IOSTOUCH_TOUCH_SLOP)
                    bEndFreeze = 1;
                if (!bCancelled && s->role == ROLE_FREEZESHOT && [self isPoint:p onButton:BTN_CAMERA]
                    && t.timestamp - s->tDownTouch < IOSTOUCH_SELFIE_HOLD)
                    [self takeFreezePhoto];
                memset(s, 0, sizeof(*s));
                continue;
            }
            if (s->role == ROLE_WHEEL && iosTouch_bWheelOpen && !s->bWheelOpener && (s->randomHold || [self saberChipAt:p] == IOSTOUCH_CHIP_RANDOM)) {
                // RANDOM: lifted on it before its hold was up, the tap -- or
                // held that long (by the touch's own clock, a slow frame not
                // having seen it yet), the hold's; went off already, slid
                // off, or slid on from elsewhere, nothing (nor anything under
                // it now: the wheel stays as it is)
                if (s->randomHold == 1 && !bCancelled && [self onRandom:p])
                    [self useSaberChip:(t.timestamp - s->tDownTouch >= IOSTOUCH_RANDOM_HOLD ? IOSTOUCH_CHIP_RANDOM_COLOURS : IOSTOUCH_CHIP_RANDOM)];
            }
            else if (s->role == ROLE_WHEEL && iosTouch_bWheelOpen && bCancelled) {
                // the opener taken away: the wheel stays open, for tapping
                if (s->bWheelOpener) iosTouch_bWheelTapMode = 1;
            }
            else if (s->role == ROLE_WHEEL && iosTouch_bWheelOpen && s->bWheelOpener && s->bWheelHeld) {
                // opened by holding still, lifted without sliding: open to tap
            }
            else if (s->role == ROLE_WHEEL && iosTouch_bWheelOpen && s->bWheelOpener && !iosTouch_bWheelTapMode
                     && [self saberChipAt:p] == IOSTOUCH_CHIP_EQUIP) {
                // slid onto EQUIP and lifted there
                [self useSaberChip:IOSTOUCH_CHIP_EQUIP];
            }
            else if (s->role == ROLE_WHEEL && iosTouch_bWheelOpen && s->bWheelOpener && !iosTouch_bWheelTapMode) {
                [self aimWheel:s at:p];
                if (!s->bArmed) iosTouch_bWheelTapMode = 1; // never slid out of the dead zone: open to tap
                else [self closeWheelSelecting:s->wheelSlot]; // what it points at, or no change
            }
            else if (s->role == ROLE_WHEEL && iosTouch_bWheelOpen && !bCancelled && [self saberChipAt:p] >= 0) {
                // the saber wheel's choices beside the ring: set, the wheel open
                [self useSaberChip:[self saberChipAt:p]];
            }
            else if (s->role == ROLE_WHEEL && iosTouch_bWheelOpen) {
                // A tap: on a learned power or a weapon it can switch to picks
                // it; on one it can't the wheel stays open; anywhere else (the
                // middle, the gap, off the ring, FORCE WHEEL, NEXT WPN) it
                // closes with no change --
                // except off the ring while the opener is still sliding and
                // pointing: that finger is only resting, the slide goes on
                int slice = iosTouch_WheelSliceAt(p, s->wheelSlot);
                int bSliding = 0;
                for (int k = 0; k < IOSTOUCH_MAX_TOUCHES; k++) {
                    iosTouchSlot* o = &iosTouch_aSlots[k];
                    if (o != s && o->touch && o->role == ROLE_WHEEL && o->bWheelOpener && o->bArmed && !iosTouch_bWheelTapMode)
                        bSliding = 1;
                }
                if (!(slice == -1 && bSliding) && !(slice >= 0 && !iosTouch_aWheelEarned[slice])) {
                    [self closeWheelSelecting:slice];
                }
            }
            else if (iosTouch_IsWheelPress(s)) {
                // FORCE WHEEL, NEXT WPN, LAST WPN lifted before its wheel opened
                iosTouchButton* b = &iosTouch_aButtons[s->button];
                if (iosTouch_aButtonHeld[s->button] > 0) iosTouch_aButtonHeld[s->button]--;
                [self setRing:[self wheelRingOf:s->button] progress:0.0];
                if (bCancelled) {
                    // iOS took it: nothing
                }
                else if (hypot(p.x - s->origin.x, p.y - s->origin.y) >= IOSTOUCH_WHEEL_OPEN_SLIDE) {
                    // a flick, with no move in between: as a slide, then its lift
                    [self openWheelFrom:s held:0];
                    [self aimWheel:s at:p];
                    if (s->bArmed) [self closeWheelSelecting:s->wheelSlot];
                    else iosTouch_bWheelTapMode = 1;
                }
                else if (t.timestamp - s->tDownTouch < IOSTOUCH_WHEEL_HOLD && s->button == BTN_SABER) {
                    // SABER: with a FOLD lit in hand, a tap flips it (folded or
                    // open, its sounds with its snap; a slide or a hold still
                    // opens the wheel): with one in each hand the right one, and
                    // a second tap soon after (down within
                    // IOSSABERWHEEL_TAP_AGAIN_SECS of this one's lift, nothing
                    // else on SABER between) the left one too; else, having no
                    // key, a tap opens its wheel, to tap a colour
                    if (iosSaberWheel_TapFlips()) {
                        const int r = iosSaberWheel_TapFlip(s->bSaberAgain);
                        if (r) [cameraTap impactOccurred];
                        iosTouch_tSaberTapUp = r == 2 ? t.timestamp : -1.0;
                        [self refreshSaberIcons];
                    }
                    else [self openWheelFrom:s held:1];
                }
                else if (t.timestamp - s->tDownTouch < IOSTOUCH_WHEEL_HOLD) {
                    // A quick tap (by the touch's own clock, so a slow frame
                    // between the two doesn't make it long): the next learned
                    // power (E) or weapon (G) -- the newer choice over a weapon
                    // picked on the wheel still waiting. Not while typing: the
                    // game isn't reading the controls.
                    if (!jkHud_bChatOpen && s->button == BTN_LASTWPN) {
                        // LAST WPN: back to the weapon held before (through the
                        // game's own pick, as the weapon wheel's: the saber drawn
                        // and put away as ever); none to go back to (dimmed),
                        // nothing
                        const int bin = iosGame_GetLastWeapon();
                        if (bin >= 0) iosGame_SelectWeapon(bin);
                    }
                    else if (!jkHud_bChatOpen) {
                        if (s->button == BTN_NEXTWPN) iosGame_CancelWeaponPick();
                        iosTouch_QueuePress(b->scancode);
                    }
                }
                else {
                    // held long enough, but lifted before a frame could see it
                    // (a slow one): the hold, the wheel open to tap
                    [self openWheelFrom:s held:1];
                }
            }
            else if (s->role == ROLE_BUTTON) {
                iosTouchButton* b = &iosTouch_aButtons[s->button];
                if (iosTouch_aButtonHeld[s->button] > 0) iosTouch_aButtonHeld[s->button]--;
                // The tray's LEVEL lifted with a level on show: that level (at
                // the next tick), and the tray closes; lifted before the count
                // began (not moved): a tap, which only says how (useTrayButton)
                int bNoTap = 0;
                if (s->button == BTN_TRAYLEVEL) [self setRing:levelRing progress:0.0];
                if (s->button == BTN_TRAYLEVEL && s->levelPick > 0) {
                    if (!bCancelled) iosTouch_levelToLoad = s->levelPick;
                    [self endLevelPick:s];
                    if (!bCancelled) [self setTrayOpen:0];
                    bNoTap = 1;
                }
                else if (s->button == BTN_TRAYLEVEL && s->bFlyDone) bNoTap = 1; // (slid, or the count dropped: no tap either)
                // A tap so quick that it began and ended between two reads of
                // the controls (a slow frame) still counts as one press
                if (!bCancelled && !jkHud_bChatOpen && b->kind == KIND_KEY && b->scancode >= 0 && !s->bSeen) {
                    iosTouch_QueuePress(b->scancode);
                }
                // These act when the finger lifts on the button, so a slip onto
                // one can be dragged off again. While typing, only MENU and
                // the tray's buttons (MENU and the keyboard close the line):
                // the game isn't reading the controls then, so the rest would
                // only go off later.
                int bWhileTyping = b->kind == KIND_MENU || iosTouch_IsTrayButton(s->button) || iosTouch_IsOptButton(s->button);
                if (!bCancelled && !bNoTap && [self isPoint:p onButton:s->button] && (!jkHud_bChatOpen || bWhileTyping)) {
                    if (s->button == BTN_BACTA) {
                        // BACTA: a tap uses a tank (one a tap; not slid off it)
                        if (!s->bFlyDone && !aButtonViews[BTN_BACTA].hidden && aItemAmount[BTN_BACTA] > 0) {
                            if (bactaTaps < IOSTOUCH_BACTA_MAX_TAPS) aBactaTapAt[bactaTaps++] = CACurrentMediaTime();
                            bactaFlashAt = CACurrentMediaTime();
                        }
                    }
                    else if (b->kind == KIND_ITEM && !aButtonViews[s->button].hidden
                             // one item at a time: the use key acts on whichever item is selected when it is read
                             && !iosTouch_aPulseQueue[b->scancode] && !iosTouch_aPulseReads[b->scancode]
                             && !iosTouch_aPulseGap[b->scancode]) {
                        iosGame_SelectItem(b->bin);
                        iosTouch_QueuePress(b->scancode);
                    }
                    else if (iosTouch_IsTrayButton(s->button) && !(iosTouch_IsTrayHold(s->button) && s->bFired)) {
                        // (GYRO or the camera switch held until its row opened,
                        // LOOK held back to 1x, or slid off: not a tap)
                        [self useTrayButton:s->button];
                    }
                    else if (iosTouch_IsOptButton(s->button) && !aButtonViews[s->button].hidden) {
                        [self useOptButton:s->button];
                    }
                    else if (b->kind == KIND_CAMERA && !aButtonViews[s->button].hidden && !s->bFired && !s->bSwipe
                             && t.timestamp - s->tDownTouch < IOSTOUCH_SELFIE_HOLD) {
                        // A tap (by the touch's own clock); not after a burst or a hold
                        [self takePhotos];
                    }
                    else if (b->kind == KIND_CHEAT && !aButtonViews[s->button].hidden && !s->bFlyDone
                             && t.timestamp - s->tDownTouch < IOSTOUCH_CHEAT_HOLD) {
                        // A tap (not the hold, not slid): the cheat menu
                        [self openCheatMenu];
                    }
                    else if (b->kind == KIND_VIEW && !aButtonViews[s->button].hidden) {
                        [self setThirdPerson:!iosTouch_bThirdPerson];
                    }
                    else if (b->kind == KIND_MENU && !s->bFired) {
                        // A tap: Escape (the menu, or closing the typing line)
                        iosTouch_menuPulse = IOSTOUCH_MENU_PULSE_UPDATES;
                    }
                    else if (iosTouch_IsQuickHold(s->button) && !s->bFired
                             && t.timestamp - s->tDownTouch < (s->button == BTN_QUICKSAVE ? IOSTOUCH_QUICKSAVE_HOLD : IOSTOUCH_QUICKLOAD_HOLD)) {
                        // SAVE, LOAD: a tap (lifted before the hold was up, by
                        // the touch's own clock; not slid off, not after a save
                        // or load went off): the game's own Save or Load screen,
                        // as the game menu opens it. It ends every other hold
                        // on either, as a quick save or load does. Where the
                        // game can't save or load now (multiplayer, one of the
                        // level's scenes, a Mysteries of the Sith cutscene,
                        // dead for Save: iosGame_OpenSaveLoad), nothing, as before.
                        for (int k = 0; k < IOSTOUCH_MAX_TOUCHES; k++) {
                            iosTouchSlot* o = &iosTouch_aSlots[k];
                            if (o->touch && o->role == ROLE_BUTTON && iosTouch_IsQuickHold(o->button)) o->bFired = 1;
                        }
                        iosGame_OpenSaveLoad(s->button == BTN_QUICKSAVE);
                    }
                    else if (iosTouch_IsQuickHold(s->button) && !s->bFired) {
                        // ...held that long by the touch's own clock, but lifted
                        // before a frame saw the hold done (a slow frame): the
                        // hold's quick save or load, now -- SAVE's if a finger
                        // on SAVE has been held as long too (SAVE wins a tie)
                        int done = s->button;
                        for (int k = 0; k < IOSTOUCH_MAX_TOUCHES; k++) {
                            const iosTouchSlot* o = &iosTouch_aSlots[k];
                            if (o != s && o->touch && o->role == ROLE_BUTTON && o->button == BTN_QUICKSAVE && !o->bFired
                                && [self isPoint:o->last onButton:BTN_QUICKSAVE] && t.timestamp - o->tDownTouch >= IOSTOUCH_QUICKSAVE_HOLD)
                                done = BTN_QUICKSAVE;
                        }
                        iosTouch_QuickHoldDone(done, 0);
                    }
                }
                // MENU held until its tray opened, then slid onto one of its buttons
                if (!bCancelled && s->button == BTN_MENU && s->bFired && iosTouch_bTrayOpen) {
                    int tb = [self buttonAt:p];
                    if (iosTouch_IsTrayButton(tb)) [self useTrayButton:tb];
                }
                if (s->button == BTN_QUICKSAVE) [self setRing:saveRing progress:0.0];
                if (s->button == BTN_QUICKLOAD) [self setRing:loadRing progress:0.0];
                if (s->button == BTN_MENU) [self setRing:menuRing progress:0.0];
                if (s->button == BTN_TRAYCAM) [self setRing:camOptRing progress:0.0];
                if (s->button == BTN_TRAYGYRO) [self setRing:gyroOptRing progress:0.0];
                if (s->button == BTN_TRAYLOOK) [self setRing:lookRing progress:0.0];
                if (s->button == BTN_TRAYBUTTONS) [self setRing:opacityRing progress:0.0];
                if (s->button == BTN_TRAYHUD) [self setRing:hudRing progress:0.0];
                if (s->button == BTN_TRAYFPS) [self setRing:fpsRing progress:0.0];
                if (s->button == BTN_CAMERA) [self setRing:cameraRing progress:0.0];
            }
            else if (s->role == ROLE_STICK) {
                iosTouch_bStickActive = 0;
                iosTouch_stickX = iosTouch_stickY = 0.0f;
                [self hideStick];
            }
            memset(s, 0, sizeof(*s));
        }
    }
    if (bEndFreeze) [self endFreeze];
    iosTouch_RecomputeKeys();
    [self refreshButtonLooks];
    if (iosTouch_bWheelOpen) [self refreshWheelLooks];
}

- (void)touchesEnded:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event
{
    NSSet* pPass = iosTouch_PointerTouchesPassed(touches);
    if (pPass) [super touchesEnded:pPass withEvent:event];
    [self endTouches:touches cancelled:0];
}
- (void)touchesCancelled:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event
{
    NSSet* pPass = iosTouch_PointerTouchesPassed(touches);
    if (pPass) [super touchesCancelled:pPass withEvent:event];
    [self endTouches:touches cancelled:1];
}

// A full force meter glows, gently pulsing
- (void)setForceRingGlow:(int)bGlow
{
    [forceRing removeAnimationForKey:@"glow"];
    if (bGlow) {
        forceRing.shadowOpacity = 0.9;
        CABasicAnimation* a = [CABasicAnimation animationWithKeyPath:@"shadowOpacity"];
        a.fromValue = @(0.35);
        a.toValue = @(1.0);
        a.duration = 0.9;
        a.autoreverses = YES;
        a.repeatCount = HUGE_VALF;
        a.removedOnCompletion = NO; // keep it when the app comes back from the background
        a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        [forceRing addAnimation:a forKey:@"glow"];
    }
    else {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        forceRing.shadowOpacity = 0.0;
        [CATransaction commit];
    }
}

// Once per frame (while shown, and through AUTOPLAY's show): which item
// buttons show, what they say, LIGHT and IR on or off, BACTA's tanks. 1 if
// one came or went; *pLooks set if the buttons' looks need refreshing.
- (int)tickItems:(CFTimeInterval)now looks:(int*)pLooks
{
    // An item button shows while the player has some of it; bacta says how many
    // (the game's own icons for them, once: made now, the first time)
    if (!itemPics) [self prepareItemPics];
    if (!weaponPics) [self prepareWeaponPics]; // (and the weapon wheel's pictures)
    int bItemsChanged = 0;
    for (int i = 0; i < IOSTOUCH_NUM_BUTTONS; i++) {
        if (iosTouch_aButtons[i].kind != KIND_ITEM) continue;
        int amount = 0, bActive = 0;
        int bHave = iosGame_GetItem(iosTouch_aButtons[i].bin, &amount, &bActive);
        if (!bHave) { amount = 0; bActive = 0; }
        int bShow = bHave;
        if (i == BTN_BACTA && itemPics == 1) {
            // BACTA's last tank gone (shown, now none): empty a moment, then
            // fading out; one picked up meanwhile, back at once
            if (!bHave && !aButtonViews[i].hidden && aItemAmount[i] > 0) bactaGoneAt = now;
            if (bHave && bactaGoneAt > 0.0) {
                bactaGoneAt = 0.0;
                *pLooks = 1; // (back at full at once)
            }
            if (bactaGoneAt > 0.0 && now - bactaGoneAt >= IOSTOUCH_BACTA_EMPTY + IOSTOUCH_BACTA_FADE) bactaGoneAt = 0.0;
            if (bactaGoneAt > 0.0) {
                bShow = 1;
                if (now - bactaGoneAt >= IOSTOUCH_BACTA_EMPTY) *pLooks = 1; // (its fade, each frame: -refreshButtonLooks)
            }
        }
        if ((int)aButtonViews[i].hidden == bShow) {
            aButtonViews[i].hidden = !bShow;
            *pLooks = 1;
            bItemsChanged = 1;
        }
        if (amount != aItemAmount[i]) {
            aItemAmount[i] = amount;
            if (i == BTN_BACTA && itemPics != 1) {
                aButtonViews[i].text = amount > 1 ? [NSString stringWithFormat:@"BACTA\n%d", amount] : @"BACTA";
                aButtonViews[i].font = [UIFont boldSystemFontOfSize:(amount > 1 ? 9 : 10)];
            }
        }
        if (bActive != aItemActive[i]) {
            aItemActive[i] = bActive;
            *pLooks = 1;
        }
    }
    // (a tank asked for and taken: the light tick, one for each tank used;
    // not taken in time -- full health -- none. Tanks picked up meanwhile
    // raise what a use is counted from, so the next one used still ticks)
    if (bactaUseUntil > 0.0 && aItemAmount[BTN_BACTA] > bactaUseFrom) bactaUseFrom = aItemAmount[BTN_BACTA];
    if (bactaUseUntil > 0.0) {
        if (aItemAmount[BTN_BACTA] < bactaUseFrom) {
            [cameraTap impactOccurred];
            bactaAsked -= bactaUseFrom - aItemAmount[BTN_BACTA];
            bactaUseFrom = aItemAmount[BTN_BACTA];
            if (bactaAsked <= 0) {
                bactaAsked = 0;
                bactaUseUntil = 0.0;
            }
        }
        else if (now > bactaUseUntil) {
            bactaAsked = 0;
            bactaUseUntil = 0.0;
        }
    }
    [self refreshItemPics];
    return bItemsChanged;
}

// LIGHT or IR (button i) standing in for the game's own tile for the item,
// down the HUD's top right (iosItemIcons_SetHudStandIn): its picture up, the
// item switched on, and the game's HUD up (not AUTOPLAY's HUD OFF; a selfie,
// Action Freeze and the cinematic burst show neither). With the touch
// controls shown it is the button as ever; with them hidden for a game
// controller (or the keyboard and mouse) the picture alone shows through the
// pad mask (-applyPadMask), and in AUTOPLAY's show with its controls hidden
// on its own (-refreshButtonLooks): lit, to see, at OPACITY's strength; off,
// gone, as the game's tile would be. A touch on it is the pad mask's or the
// show's, as anywhere else.
- (int)standsIn:(int)i
{
    return itemPics == 1 && (i == BTN_LIGHT || i == BTN_IR) && aItemActive[i] && !aButtonViews[i].hidden
           && !(iosTouch_bAutoplay && iosAutoplay_HidesHud())
           && iosTouch_selfieStage == IOSTOUCH_SELFIE_NONE && !iosTouch_bFreezing && !iosTouch_bCinema;
}

// ...as they are now: laid into the pad mask afresh as one comes or goes
- (void)keepStandIns
{
    const int m = ([self standsIn:BTN_LIGHT] ? 1 : 0) | ([self standsIn:BTN_IR] ? 2 : 0);
    if (m == standInMask) return;
    standInMask = m;
    if (iosTouch_bPadMasked) [self applyPadMask];
    if (iosTouch_bAutoplay) [self refreshButtonLooks];
}

// Whether LIGHT's, IR's and BACTA's pictures are up (else the text buttons)
- (int)itemPicsUp
{
    return itemPics == 1;
}

// Where LIGHT and IR, standing in, are on the screen and how strong, for
// CAMERA's HUD photo (iosItemIcons_DrawStandIns): their pictures' places
- (void)tellStandInPlaces:(int)bShown
{
    const CGSize sz = self.bounds.size;
    for (int k = 0; k < 2; k++) {
        const int b = k ? BTN_IR : BTN_LIGHT, item = k ? IOSITEMICONS_IR : IOSITEMICONS_LIGHT;
        if (!bShown || ![self standsIn:b]) {
            iosItemIcons_SetStandInPlace(item, 0.0f, 0.0f, 0.0f, 0.0f, (float)sz.width, (float)sz.height);
            continue;
        }
        const CGRect pf = [self itemPic:item onButton:b];
        iosItemIcons_SetStandInPlace(item, (float)pf.origin.x, (float)pf.origin.y, (float)pf.size.width,
                                     (float)aButtonViews[b].alpha, (float)sz.width, (float)sz.height);
    }
}

// Once per frame while shown: the SAVE, LOAD, MENU, FORCE WHEEL,
// NEXT WPN and LAST WPN holds, the
// FORCE label and its force meter ring, which item buttons show and what they
// say, and the FPS readout
- (void)tick
{
    // The holds go off only once the finger is known to have stayed down long
    // enough: this runs before the frame's touches are delivered, so a lift
    // during a slow frame hasn't arrived yet -- but every one made before the
    // last tick has
    CFTimeInterval now = CACurrentMediaTime();
    CFTimeInterval known = lastTickTime;
    lastTickTime = now;
    // AUTOPLAY's show: on or off; while it plays, nothing else goes on here
    // (but for one of the level's scenes' hint, put away)
    if ((iosAutoplay_IsOn() ? 1 : 0) != iosTouch_bAutoplay) [self setAutoplay:iosAutoplay_IsOn()];
    [self tickScene:now];
    if (iosTouch_bAutoplay) {
        [self tickAutoplay:now];
        // (the items as they are, through the show: LIGHT and IR, on, stand
        // in for the game's own tiles; with CONTROLS ON, all as played)
        int bItemLooks = 0;
        if ([self tickItems:now looks:&bItemLooks] && iosTouch_bShowView) [self setNeedsLayout];
        [self keepStandIns];
        if (bItemLooks) [self refreshButtonLooks];
        return;
    }
    iosAutoplayPanel_Tick();
    // The touch controls hidden for a game controller come back for a
    // selfie, Action Freeze or the cinematic burst (worked by touch)
    if ((iosTouch_bPadHud && iosTouch_selfieStage == IOSTOUCH_SELFIE_NONE && !iosTouch_bFreezing && !iosTouch_bCinema) != iosTouch_bPadMasked)
        [self applyPadMask];
    // MOVE BUTTONS: the game held, nothing else here (a game controller
    // taking over ends it)
    if (iosTouch_bMoving) {
        if (!iosTouch_bPadMasked) return;
        [self stopMoving];
    }
    // the cheat menu: its rows as the switches are (a level's start turns
    // them off); closed once it can't be used (out of single player, the
    // player gone) or CHEAT went away
    if (iosTouch_bCheatMenu) {
        if (!iosGame_CheatSwitchesUsable() || aButtonViews[BTN_CHEAT].hidden || iosTouch_bPadMasked || jkHud_bChatOpen)
            [self closeCheatMenu];
        else
            [self refreshCheatMenu];
    }
    // SABER's picture in the blade's colour (the game's own one can change:
    // a new level, a cutscene, Mysteries of the Sith's own)
    // SABER shown once the saber is had for real, or while sithewok is on
    // (not hidden from under a finger or its open wheel)
    {
        const int bSaber = iosGame_IsSaberButtonShown() ? 1 : 0;
        if (bSaber != iosTouch_bShowSaber && !iosTouch_aButtonHeld[BTN_SABER]
            && !(iosTouch_bWheelOpen && iosTouch_wheelButton == BTN_SABER)) {
            iosTouch_bShowSaber = bSaber;
            aButtonViews[BTN_SABER].hidden = !bSaber;
            [self setNeedsLayout]; // (the burst's count makes room for it on the narrowest screens)
            [self refreshButtonLooks];
        }
    }
    if (iosTouch_bShowSaber) [self refreshSaberIcons];
    [self keepSaberChoices]; // (the saber's choices, however they were made)
    // VIEW: the view picked by a keyboard's camera key, shown and remembered
    if (iosGame_IsThirdPerson() != iosTouch_bThirdPerson) [self setThirdPerson:iosGame_IsThirdPerson()];
    // The tray's LEVEL there while sithewok is on, in multiplayer only for the co-op host (gone
    // if it goes off while the tray is open, or back)
    if (iosTouch_bTrayOpen && (iosTouch_WantsTrayLevel() ? 1 : 0) != iosTouch_bTrayLevel) [self refreshTrayLevel];
    // The tray's level pick: dropped (LEVEL's label back) once its finger is
    // no longer a button press -- the tray closed, a wheel, Action Freeze,
    // the burst or a selfie took every touch; and a level lifted for loads
    // only when none of those is going on
    int bPicking = 0;
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (s->levelPick > 0 && s->touch && s->role == ROLE_BUTTON) bPicking = 1;
        else s->levelPick = 0;
    }
    if (!bPicking && ![aButtonViews[BTN_TRAYLEVEL].text isEqualToString:@"LEVEL"]) aButtonViews[BTN_TRAYLEVEL].text = @"LEVEL";
    if (iosTouch_levelToLoad > 0) {
        const int level = iosTouch_levelToLoad;
        iosTouch_levelToLoad = 0;
        if (iosTouch_selfieStage == IOSTOUCH_SELFIE_NONE && !iosTouch_bCinema && !iosTouch_bFreezing
            && !iosTouch_bWheelOpen && !jkHud_bChatOpen)
            iosGame_GoToLevel(level);
    }
    if (iosTouch_levelRowToLoad > 0) {
        const int row = iosTouch_levelRowToLoad - 1;
        iosTouch_levelRowToLoad = 0;
        if (iosTouch_selfieStage == IOSTOUCH_SELFIE_NONE && !iosTouch_bCinema && !iosTouch_bFreezing
            && !iosTouch_bWheelOpen && !jkHud_bChatOpen)
            iosGame_GoToLevelRow(row);
    }
    // During a selfie nothing else goes on here
    if (iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE) {
        [self tickSelfie:now];
        return;
    }
    // ...or the cinematic burst...
    if (iosTouch_bCinema) {
        if (!iosCinema_IsActive()) [self endCinema]; // (run by enh_Tick, as a selfie)
        return;
    }
    // ...or Action Freeze (its camera moves with the touches themselves)
    if (iosTouch_bFreezing) {
        if (!iosFreeze_IsActive()) [self endFreeze];
        else [self tickFreeze:now - known];
        return;
    }
    // FORCE WHEEL, NEXT WPN and LAST WPN held still (they haven't slid, or the wheel
    // would be open): known to be held IOSTOUCH_WHEEL_HOLD, the wheel opens to
    // tap a slice; until then the ring fills. The first to get there opens
    // its wheel (which drops the other). This comes before the SAVE,
    // LOAD and MENU holds: one that completes in the same tick (touched
    // with a wheel button at about the same time) is then dropped by the
    // wheel opening, which ignores every other touch, rather than saving or
    // loading under the wheel.
    CGFloat wheelProgress = 0.0, weaponProgress = 0.0, lastProgress = 0.0, saberProgress = 0.0;
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (!iosTouch_IsWheelPress(s)) continue;
        if (known - s->tDown >= IOSTOUCH_WHEEL_HOLD) {
            [self openWheelFrom:s held:1];
            wheelProgress = weaponProgress = lastProgress = saberProgress = 0.0;
            break; // (every other touch is ignored now)
        }
        CGFloat progress = MIN((CGFloat)((now - s->tDown) / IOSTOUCH_WHEEL_HOLD), 1.0);
        if (s->button == BTN_NEXTWPN) weaponProgress = progress;
        else if (s->button == BTN_LASTWPN) lastProgress = progress;
        else if (s->button == BTN_SABER) saberProgress = progress;
        else wheelProgress = progress;
    }
    if (!iosTouch_bWheelOpen) {
        [self setRing:wheelRing progress:wheelProgress];
        [self setRing:weaponRing progress:weaponProgress];
        [self setRing:lastRing progress:lastProgress];
        [self setRing:saberRing progress:saberProgress];
    }
    // RANDOM on the saber wheel held still (not slid off): known to be held
    // IOSTOUCH_RANDOM_HOLD, new colours only (the hilts kept); until then its
    // ring fills (a pad's View or the keys' R held fill it too)
    {
        const int bSaberWheel = iosTouch_bWheelOpen && iosTouch_wheelKind == IOSTOUCH_WHEEL_SABER;
        CGFloat randomProgress = bSaberWheel ? iosTouch_padRandomHold : 0.0;
        for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
            iosTouchSlot* s = &iosTouch_aSlots[i];
            if (!s->touch || s->role != ROLE_WHEEL || s->randomHold != 1) continue;
            if (!bSaberWheel) s->randomHold = 2;
            else if (known - s->tDown >= IOSTOUCH_RANDOM_HOLD) {
                s->randomHold = 2;
                [self useSaberChip:IOSTOUCH_CHIP_RANDOM_COLOURS];
            }
            else randomProgress = MAX(randomProgress, MIN((CGFloat)((now - s->tDown) / IOSTOUCH_RANDOM_HOLD), 1.0));
        }
        randomRing.hidden = randomProgress <= 0.0;
        [self setRing:randomRing progress:randomProgress];
    }

    // The tray's LEVEL held still, for the level pick: from IOSTOUCH_FLY_HOLD
    // the number on show counts up (a tick each); lifted, that level
    // (endTouches). (JUMP, ACT and DUCK have no holds: only ever a jump, a
    // use, a crouch.)
    CGFloat levelProgress = 0.0;
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (!s->touch || s->role != ROLE_BUTTON || s->button != BTN_TRAYLEVEL || s->bFlyDone) continue;
        CGPoint q = [s->touch locationInView:self];
        if (hypot(q.x - s->origin.x, q.y - s->origin.y) >= IOSTOUCH_FLY_STILL) {
            s->bFlyDone = 1; // (a drag, turning the view)
            [self endLevelPick:s];
            continue;
        }
        {
            const int numLevels = (jkHud_bChatOpen || !iosTouch_bTrayOpen || !iosTouch_bTrayLevel) ? 0 : iosGame_NumPickableLevels();
            if (numLevels <= 0) {
                if (s->levelPick) {
                    s->bFlyDone = 1; // (sithewok went off, or typing: no pick)
                    [self endLevelPick:s];
                }
                continue;
            }
            const CFTimeInterval held = known - s->tDown;
            if (held >= IOSTOUCH_FLY_HOLD) {
                // (after the last, round to 1 again, for as long as it is held)
                int n = 1 + (int)((held - IOSTOUCH_FLY_HOLD) / IOSTOUCH_LEVEL_STEP) % numLevels;
                if (n != s->levelPick) {
                    s->levelPick = n;
                    aButtonViews[BTN_TRAYLEVEL].text = [NSString stringWithFormat:@"LEVEL\n%d", n];
                    // (and on the message line, where the thumb isn't)
                    char msg[48];
                    snprintf(msg, sizeof(msg), "Level %d of %d", n, numLevels);
                    iosGame_ShowMessageInPlace(msg);
                    [cameraTap impactOccurred];
                }
                continue;
            }
            levelProgress = MAX(levelProgress, MIN((CGFloat)((now - s->tDown) / IOSTOUCH_FLY_HOLD), 1.0));
        }
    }
    [self setRing:levelRing progress:levelProgress];

    // CHEAT held still IOSTOUCH_CHEAT_HOLD: the cheat on or off, once per
    // press (the ring fills meanwhile; moved IOSTOUCH_FLY_STILL, no), and on,
    // the Emperor, as the tray's switch gives; and its red following the
    // cheat however it was switched (typed too)
    CGFloat cheatProgress = 0.0;
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (!s->touch || s->role != ROLE_BUTTON || s->button != BTN_CHEAT || s->bFlyDone) continue;
        CGPoint q = [s->touch locationInView:self];
        if (hypot(q.x - s->origin.x, q.y - s->origin.y) >= IOSTOUCH_FLY_STILL || jkHud_bChatOpen || iosTouch_bWheelOpen
            || iosTouch_bFreezing || iosTouch_bCinema || iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE) {
            s->bFlyDone = 1; // (slid off, typing, or a wheel or the photos took over)
            continue;
        }
        if (known - s->tDown >= IOSTOUCH_CHEAT_HOLD) {
            s->bFlyDone = 1;
            const int bCheatNow = iosGame_ToggleSithEwok();
            if (bCheatNow >= 0) [cameraTap impactOccurred];
            if (bCheatNow > 0) iosCheatLaugh_Play(iosGame_SfxVolume());
            continue;
        }
        cheatProgress = MAX(cheatProgress, MIN((CGFloat)((now - s->tDown) / IOSTOUCH_CHEAT_HOLD), 1.0));
    }
    [self setRing:cheatRing progress:cheatProgress];

    // BACTA under a finger: slid off it, or it gone, typing, or a wheel or
    // the photos taking over -- that press is no tap any more (the lift uses
    // nothing)
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (!s->touch || s->role != ROLE_BUTTON || s->button != BTN_BACTA || s->bFlyDone) continue;
        if (![self isPoint:[s->touch locationInView:self] onButton:BTN_BACTA] || aButtonViews[BTN_BACTA].hidden || aItemAmount[BTN_BACTA] <= 0 || jkHud_bChatOpen
            || iosTouch_bWheelOpen || iosTouch_bFreezing || iosTouch_bCinema || iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE)
            s->bFlyDone = 1;
    }
    // BACTA's taps, a bacta tank each, in turn (as a tap on another item:
    // selected, then the use key -- once that key is free, so another item's
    // press still being read isn't turned into this one, and each tap is a
    // press of its own); the tick once the game has used a tank (-tickItems)
    while (bactaTaps > 0 && now - aBactaTapAt[0] > IOSTOUCH_BACTA_TAP_WAIT) { // (waited too long: dropped)
        bactaTaps--;
        memmove(aBactaTapAt, aBactaTapAt + 1, sizeof(aBactaTapAt[0]) * bactaTaps);
    }
    if (bactaTaps > 0) {
        iosTouchButton* b = &iosTouch_aButtons[BTN_BACTA];
        if (aButtonViews[BTN_BACTA].hidden || aItemAmount[BTN_BACTA] <= 0 || jkHud_bChatOpen)
            bactaTaps = 0; // (none left, or typing: nothing more)
        else if (!iosTouch_aPulseQueue[b->scancode] && !iosTouch_aPulseReads[b->scancode] && !iosTouch_aPulseGap[b->scancode]) {
            bactaTaps--;
            memmove(aBactaTapAt, aBactaTapAt + 1, sizeof(aBactaTapAt[0]) * bactaTaps);
            iosGame_SelectItem(b->bin);
            iosTouch_QueuePress(b->scancode);
            if (bactaAsked <= 0) bactaUseFrom = aItemAmount[BTN_BACTA];
            bactaAsked++;
            bactaUseUntil = now + IOSTOUCH_BACTA_TAKEN;
        }
    }
    // (with its picture, the liquid flashes on a tap and fades: -refreshItemPics)
    {
        const CGFloat flash = bactaFlashAt > 0.0 ? 1.0 - (now - bactaFlashAt) / IOSTOUCH_BACTA_FLASH : 0.0;
        if (flash <= 0.0) bactaFlashAt = 0.0;
        bactaGlow = itemPics == 1 ? MAX(0.0, MIN(1.0, flash)) : 0.0;
    }

    // FORCE held with Force Jump selected (SMOOTH or STEPS): how high it will
    // go when lifted, as iosGame_ForceJumpHeld will make it, filling the gold
    // ring (STEPS: a step a star, a tick at each; SMOOTH: a tick at the highest)
    CGFloat fjumpProgress = 0.0;
    const int jumpRank = iosGame_GetForceJumpRank();
    if (iosTouch_jumpStyle != IOSGAME_JUMP_CLASSIC && jumpRank >= 1 && iosGame_GetCurPower() == IOSTOUCH_FORCEJUMP_BIN
        && !jkHud_bChatOpen && !iosTouch_bWheelOpen && !iosTouch_bFreezing && !iosTouch_bCinema && iosTouch_selfieStage == IOSTOUCH_SELFIE_NONE) {
        for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
            iosTouchSlot* s = &iosTouch_aSlots[i];
            if (!s->touch || s->role != ROLE_BUTTON || s->button != BTN_FORCE) continue;
            const double held = now - s->tDown, longest = jumpRank * IOSGAME_JUMP_STEP_SECS;
            int ticks;
            if (iosTouch_jumpStyle == IOSGAME_JUMP_STEPS) {
                const int step = MIN(jumpRank, 1 + (int)(held / IOSGAME_JUMP_STEP_SECS));
                fjumpProgress = MAX(fjumpProgress, (CGFloat)step / jumpRank);
                ticks = step - 1;
            }
            else {
                fjumpProgress = MAX(fjumpProgress, (CGFloat)MIN(held / longest, 1.0));
                ticks = held >= longest ? 1 : 0;
            }
            if (ticks > iosTouch_jumpTicked) [cameraTap impactOccurred];
            iosTouch_jumpTicked = ticks;
        }
    }
    if (fjumpProgress <= 0.0) iosTouch_jumpTicked = 0;
    [self setRing:fjumpRing progress:fjumpProgress];
    // (typed on -- "sithewok" -- the Emperor's laugh, CHEAT shown or not, as the tray's
    // switch and CHEAT's hold give; AUTOPLAY's cheat, put on for its show, says nothing:
    // its own switching clears the mark, and the first frame after the show takes any left)
    const int bCheatTypedOn = iosGame_TakeSithEwokTypedOn();
    if (iosGame_IsSithEwokOn() != iosTouch_bCheatOn) {
        iosTouch_bCheatOn = iosGame_IsSithEwokOn();
        // (switched on some other way -- typed "sithewok" -- with CHEAT hidden: shown, as the
        // tray's switch does)
        if (iosTouch_bCheatOn && !iosTouch_bShowCheat) [self setShowCheat:1];
        if (iosTouch_bCheatOn && bCheatTypedOn) iosCheatLaugh_Play(iosGame_SfxVolume());
        // (typed off -- "sithewok" again -- CHEAT goes too, as the tray's switch
        // hides it; CHEAT's own hold leaves it showing, grey)
        if (iosGame_TakeSithEwokTypedOff() && !iosTouch_bCheatOn && iosTouch_bShowCheat) [self setShowCheat:0];
        [self refreshButtonLooks];
    }

    // How far SAVE's and LOAD's rings have filled (the furthest
    // along of each one's holds), and the one whose hold completed
    CGFloat saveProgress = 0.0, loadProgress = 0.0;
    int done = -1;
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (!s->touch || s->role != ROLE_BUTTON) continue;
        if (iosTouch_IsQuickHold(s->button) && !s->bFired) {
            if (![self isPoint:s->last onButton:s->button] || jkHud_bChatOpen) {
                // off the button as this frame sees it (a finger that slid
                // off is already done, in touchesMoved; this is the button
                // laid out again away from a finger keeping still), or the
                // typing line is open (the game would only read the key once
                // it closes): this touch doesn't save or load, even if it
                // comes back on or the line closes
                s->bFired = 1;
                continue;
            }
            CFTimeInterval hold = (s->button == BTN_QUICKSAVE) ? IOSTOUCH_QUICKSAVE_HOLD : IOSTOUCH_QUICKLOAD_HOLD;
            if (known - s->tDown >= hold) {
                // the ring is full, with the finger still on it. SAVE
                // and LOAD both found done in the same tick (one long
                // frame can cover both, whichever was touched first):
                // SAVE, as only a load throws away the game being played
                if (done != BTN_QUICKSAVE) done = s->button;
            }
            else {
                CGFloat progress = MIN((CGFloat)((now - s->tDown) / hold), 1.0);
                if (s->button == BTN_QUICKSAVE) saveProgress = MAX(saveProgress, progress);
                else loadProgress = MAX(loadProgress, progress);
            }
        }
        else if (s->button == BTN_TRAYLOOK && !s->bFired && iosTouch_bTrayOpen) {
            // The tray's LOOK held still: back to 1x, with a word and a
            // tick (the lift then doesn't step it)
            if (known - s->tDown >= IOSTOUCH_MENU_HOLD) {
                s->bFired = 1;
                [self setRing:lookRing progress:0.0];
                [self setLookScale:1.0f];
                iosGame_ShowMessageInPlace("Look sensitivity back to the default, 1x");
                [cameraTap impactOccurred];
            }
            else {
                [self setRing:lookRing progress:MIN((CGFloat)((now - s->tDown) / IOSTOUCH_MENU_HOLD), 1.0)];
            }
        }
        else if (s->button == BTN_TRAYFPS && !s->bFired && iosTouch_bTrayOpen) {
            // The tray's FPS held still: 60 <-> 120 frames a second, with a
            // word and a tick (the lift then doesn't show or hide the readout)
            if (known - s->tDown >= IOSTOUCH_MENU_HOLD) {
                s->bFired = 1;
                [self setRing:fpsRing progress:0.0];
                [self setMaxFps:iosTouch_maxFps == 120 ? 60 : 120];
                iosGame_ShowMessageInPlace(iosTouch_maxFps == 120 ? "120 FPS: smoother, uses more battery" : "60 FPS: cooler, uses less battery");
                [cameraTap impactOccurred];
            }
            else {
                [self setRing:fpsRing progress:MIN((CGFloat)((now - s->tDown) / IOSTOUCH_MENU_HOLD), 1.0)];
            }
        }
        else if (s->button == BTN_TRAYBUTTONS && !s->bFired && iosTouch_bTrayOpen) {
            // The tray's BUTTONS held still: everything back, 100% and
            // every button in its place and size, with a word and a success
            // haptic, the panel closed (the lift then doesn't open or close
            // it)
            if (known - s->tDown >= IOSTOUCH_MENU_HOLD) {
                s->bFired = 1;
                [self setRing:opacityRing progress:0.0];
                [self buttonsBackToNormal];
            }
            else {
                [self setRing:opacityRing progress:MIN((CGFloat)((now - s->tDown) / IOSTOUCH_MENU_HOLD), 1.0)];
            }
        }
        else if (s->button == BTN_TRAYHUD && !s->bFired && iosTouch_bTrayOpen) {
            // The tray's HUD held still: the HUD back to its defaults (the
            // lift then doesn't open or close its panel)
            if (known - s->tDown >= IOSTOUCH_MENU_HOLD) {
                s->bFired = 1;
                [self setRing:hudRing progress:0.0];
                [self hudBackToDefaults];
            }
            else {
                [self setRing:hudRing progress:MIN((CGFloat)((now - s->tDown) / IOSTOUCH_MENU_HOLD), 1.0)];
            }
        }
        else if (iosTouch_IsRowOpener(s->button) && !s->bFired && iosTouch_bTrayOpen
                 && (s->button != BTN_TRAYGYRO || iosTouch_GyroAvailable())) {
            // The tray's camera switch or GYRO held still: its row opens (the
            // lift then doesn't switch it)
            CAShapeLayer* ring = s->button == BTN_TRAYGYRO ? gyroOptRing : camOptRing;
            CGFloat progress = (CGFloat)((now - s->tDown) / IOSTOUCH_MENU_HOLD);
            if (known - s->tDown >= IOSTOUCH_MENU_HOLD) {
                s->bFired = 1;
                [self setRing:ring progress:0.0];
                [self setOptRow:(s->button == BTN_TRAYGYRO ? IOSTOUCH_ROW_GYRO : IOSTOUCH_ROW_CAMERA)];
            }
            else {
                [self setRing:ring progress:MIN(progress, 1.0)];
            }
        }
        else if (s->button == BTN_CAMERA && !s->bFired && !s->bSwipe && !jkHud_bChatOpen) {
            // Held still: the ring fills, then the selfie (the lift takes no
            // photos). Not while typing.
            if (known - s->tDown >= IOSTOUCH_SELFIE_HOLD) {
                s->bFired = 1;
                [self setRing:cameraRing progress:0.0];
                [self startSelfie];
                return; // everything else waits for the selfie to end
            }
            [self setRing:cameraRing progress:MIN((CGFloat)((now - s->tDown) / IOSTOUCH_SELFIE_HOLD), 1.0)];
        }
        else if (s->button == BTN_MENU && !s->bFired) {
            if (![self isPoint:s->last onButton:BTN_MENU]) {
                // slid off: no tray, and no menu either
                s->bFired = 1;
                [self setRing:menuRing progress:0.0];
                continue;
            }
            CGFloat progress = (CGFloat)((now - s->tDown) / IOSTOUCH_MENU_HOLD);
            if (known - s->tDown >= IOSTOUCH_MENU_HOLD) {
                s->bFired = 1;
                [self setRing:menuRing progress:0.0];
                [self setTrayOpen:1];
            }
            else {
                [self setRing:menuRing progress:MIN(progress, 1.0)];
            }
        }
    }

    [self tickBurst:now];

    if (iosTouch_bQuickLoadDue) {
        // (LOAD's hold done as it lifted: iosTouch_QuickHoldDone)
        iosTouch_bQuickLoadDue = 0;
        iosGame_QuickLoad();
    }
    if (done >= 0) {
        // One save or load, once (iosTouch_QuickHoldDone)
        saveProgress = loadProgress = 0.0;
        iosTouch_QuickHoldDone(done, 1);
    }
    [self setRing:saveRing progress:saveProgress];
    [self setRing:loadRing progress:loadProgress];

    int bLooksChanged = 0;

    // FORCE shows the power it uses, by its name alone ("PULL"; a two-word
    // one on two lines, "DEADLY" over "SIGHT"), as big as it fits up to
    // IOSTOUCH_FORCE_NAME_MAX; until there is one, FORCE, dimmed
    const char* name = iosGame_GetForcePowerName();
    if (!bForceLabelSet || name != forceLabelName) {
        bForceLabelSet = 1;
        forceLabelName = name;
        UILabel* l = aButtonViews[BTN_FORCE];
        l.text = name ? [[NSString stringWithUTF8String:name] stringByReplacingOccurrencesOfString:@" " withString:@"\n"] : @"FORCE";
        // (inside the force meter's ring, whose inside is 4 pt in)
        IOSTouch_FitRound(l, name ? IOSTOUCH_FORCE_NAME_MAX : 13, iosTouch_BaseRadius(BTN_FORCE) - 4.0 - IOSTOUCH_LABEL_MARGIN, 0);
        bLooksChanged = 1;
    }
    // LAST WPN dimmed while there's no weapon to go back to (none held
    // before this one yet, or it's gone, or out of ammo)
    if ((iosGame_HasLastWeapon() ? 1 : 0) != bLastWpnOk) {
        bLastWpnOk = !bLastWpnOk;
        bLooksChanged = 1;
    }

    int bItemsChanged = [self tickItems:now looks:&bLooksChanged];
    [self keepStandIns];

    // The game's Always Run option can change (in its options menu): the
    // stick has its run marker only while it is off. The marker also moves
    // out of the way of an item button that has just appeared.
    if (bItemsChanged && iosTouch_bShowView) [self setNeedsLayout]; // (CAMERA's room on the narrowest screens: iosTouch_aButtons[BTN_CAMERA])
    int bAlwaysRun = iosGame_IsAlwaysRun();
    if (bAlwaysRun != iosTouch_bAlwaysRun || bItemsChanged) {
        iosTouch_bAlwaysRun = bAlwaysRun;
        for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
            iosTouchSlot* s = &iosTouch_aSlots[i];
            if (!s->touch || s->role != ROLE_STICK) continue;
            int bWasRunning = iosTouch_bStickRunning;
            [self placeRunMarker:s->origin];
            iosTouch_bStickRunning = bWasRunning && iosTouch_bRunMarker; // still on it, unless it's gone
            [self updateStickRunAt:s->last origin:s->origin];
            [self updateStickVisual:s];
        }
        iosTouch_RecomputeKeys();
    }

    // MENU (and the tray's keyboard) light up while the typing line is open.
    // Presses queued while it opens or closes are dropped: the game isn't
    // reading the controls while it is open, so they would go off much later.
    static int bChatWasOpen = 0;
    if ((jkHud_bChatOpen != 0) != bChatWasOpen) {
        bChatWasOpen = jkHud_bChatOpen != 0;
        memset(iosTouch_aPulseQueue, 0, sizeof(iosTouch_aPulseQueue));
        memset(iosTouch_aPulseReads, 0, sizeof(iosTouch_aPulseReads));
        memset(iosTouch_aPulseGap, 0, sizeof(iosTouch_aPulseGap));
        bLooksChanged = 1;
    }

    // The force meter around FORCE (hidden when empty: a round-capped stroke
    // of no length would still show as a dot)
    int bFull = 0;
    float frac = iosGame_GetForceMana(&bFull);
    if (fabsf(frac - forceRingFrac) >= 0.004f || bFull != bForceRingFull) {
        forceRingFrac = frac;
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        forceRing.hidden = frac < 0.005f;
        forceRing.strokeEnd = frac < 0.0f ? 0.0 : frac;
        [CATransaction commit];
        if (bFull != bForceRingFull) {
            bForceRingFull = bFull;
            [self setForceRingGlow:bFull];
            bLooksChanged = 1;
        }
    }

    // The FPS readout: the frames the game drew in the last
    // IOSTOUCH_FPS_PERIOD or so (counting starts over whenever the game's
    // count does)
    if (iosTouch_bShowFps) {
        unsigned int frames = iosGame_GetFrameCount();
        if (!bFpsBase || frames < fpsBaseFrames) {
            bFpsBase = 1;
            fpsBaseFrames = frames;
            fpsBaseTime = now;
        }
        else if (now - fpsBaseTime >= IOSTOUCH_FPS_PERIOD) {
            double fps = (double)(frames - fpsBaseFrames) / (now - fpsBaseTime);
            fpsLabel.text = [NSString stringWithFormat:@"%d FPS", (int)lround(fps)];
            fpsBaseFrames = frames;
            fpsBaseTime = now;
        }
    }

    if (bLooksChanged) [self refreshButtonLooks];
}

- (void)resetAll
{
    [self stopMoving];
    [self closeCheatMenu];
    iosGame_CancelWeaponPick(); // a weapon picked on the wheel, still waiting
    if (iosTouch_bWheelOpen) {
        iosTouch_bWheelOpen = 0;
        iosTouch_bWheelTapMode = 0;
        iosGame_SetHold(0);
        wheelView.hidden = YES;
    }
    iosTouch_bPadWheel = 0;
    iosTouch_bKbmWheel = 0;
    iosTouch_bPanelWheel = 0;
    iosTouch_padSlot = -1;
    [self endSelfie]; // (all put back: the overlay is going, a menu or the background)
    [self endFreeze];
    [self endCinema];
    [self setTrayOpen:0];
    [self closeLevels];
    iosAutoplayPanel_Close(); // (AUTOPLAY's panel too)
    [self endBurst];
    memset(iosTouch_aSlots, 0, sizeof(iosTouch_aSlots));
    iosTouch_tApTap = -1.0;
    memset(iosTouch_aButtonHeld, 0, sizeof(iosTouch_aButtonHeld));
    memset(iosTouch_aPulseQueue, 0, sizeof(iosTouch_aPulseQueue));
    memset(iosTouch_aPulseReads, 0, sizeof(iosTouch_aPulseReads));
    memset(iosTouch_aPulseGap, 0, sizeof(iosTouch_aPulseGap));
    iosTouch_bStickActive = 0;
    iosTouch_stickX = iosTouch_stickY = 0.0f;
    iosTouch_lookX = iosTouch_lookY = 0.0f;
    iosTouch_bGyroWasOk = 0; // the gyro starts over too
    iosTouch_gyroCountX = iosTouch_gyroCountY = 0.0f;
    iosTouch_menuPulse = 0;
    bFpsBase = 0; // time spent in a menu doesn't count
    [self hideStick];
    [self setRing:saveRing progress:0.0];
    [self setRing:levelRing progress:0.0];
    [self setRing:cheatRing progress:0.0];
    aButtonViews[BTN_TRAYLEVEL].text = @"LEVEL"; // (a level pick on show, dropped)
    iosTouch_levelToLoad = 0;
    iosTouch_levelRowToLoad = 0;
    iosTouch_bQuickLoadDue = 0;
    bactaGoneAt = 0.0;
    bactaUseUntil = 0.0;
    bactaTaps = bactaAsked = 0;
    bactaFlashAt = 0.0;
    bactaGlow = 0.0;
    [self setRing:loadRing progress:0.0];
    [self setRing:menuRing progress:0.0];
    [self setRing:camOptRing progress:0.0];
    [self setRing:lookRing progress:0.0];
    [self setRing:opacityRing progress:0.0];
    [self setRing:hudRing progress:0.0];
    [self setRing:fpsRing progress:0.0];
    [self setRing:cameraRing progress:0.0];
    [self setRing:wheelRing progress:0.0];
    [self setRing:weaponRing progress:0.0];
    [self setRing:lastRing progress:0.0];
    [self setRing:saberRing progress:0.0];
    iosTouch_RecomputeKeys();
    stdControl_bControllerEscapeKey = 0;
    [self refreshButtonLooks];
    [self applyPadMask];
}

// ------------------------------------------------------------ AUTOPLAY's show

// The show on: every finger let go of, everything put away (kept to put
// back as it was), the stick's place for CONTROLS ON picked; off: all back
- (void)setAutoplay:(int)bOn
{
    bOn = bOn != 0;
    if (bOn == iosTouch_bAutoplay) return;
    if (bOn) {
        [self resetAll];
        iosTouch_bAutoplay = 1;
        iosTouch_bApShown = 0;
        iosTouch_apLit = 0;
        iosTouch_numApViews = 0;
        for (UIView* v in self.subviews) {
            if (iosTouch_numApViews >= IOSTOUCH_AP_MAX_VIEWS) break;
            iosTouch_aApView[iosTouch_numApViews] = v;
            iosTouch_aApAlpha[iosTouch_numApViews++] = v.alpha;
            v.alpha = 0.0;
        }
        const CGSize sz = self.bounds.size;
        const UIEdgeInsets in = self.safeAreaInsets;
        // (where a left thumb rests: a little different each show)
        const CGFloat fx = 0.15 + 0.06 * (CGFloat)arc4random_uniform(1000) / 1000.0;
        const CGFloat fy = 0.62 + 0.10 * (CGFloat)arc4random_uniform(1000) / 1000.0;
        iosTouch_apStick = CGPointMake(MAX(in.left + IOSTOUCH_STICK_RADIUS + 16.0, sz.width * fx),
                                       MIN(sz.height - in.bottom - IOSTOUCH_STICK_RADIUS - 8.0, sz.height * fy));
        if (iosTouch_bSwapped) iosTouch_apStick.x = sz.width - iosTouch_apStick.x;
    }
    else {
        iosTouch_bAutoplay = 0;
        iosTouch_bApShown = 0;
        iosTouch_apLit = 0;
        for (int k = 0; k < iosTouch_numApViews; k++) {
            UIView* v = iosTouch_aApView[k];
            if (v.superview == self) v.alpha = iosTouch_aApAlpha[k];
        }
        iosTouch_numApViews = 0;
        [self resetAll];
        // (a mouse or trackpad moved meanwhile doesn't turn the view afterwards)
        Window_lastXRel = 0;
        Window_lastYRel = 0;
    }
    [self refreshButtonLooks];
}

// Once a frame while the show plays: a long press; CONTROLS ON's display
- (void)tickAutoplay:(CFTimeInterval)now
{
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (!s->touch || s->role != ROLE_AUTOPLAY || s->bFired || s->bApEdge || now - s->tDown < IOSTOUCH_AP_HOLD) continue;
        s->bFired = 1;
        iosTouch_tApTap = -1.0;
        static UINotificationFeedbackGenerator* pDone = nil;
        if (!pDone) pDone = [[UINotificationFeedbackGenerator alloc] init];
        [pDone notificationOccurred:UINotificationFeedbackTypeSuccess];
        iosAutoplay_Stop();
        return; // (the game is loading back: -setAutoplay: next tick)
    }
    iosAutoplayDisplay d;
    iosAutoplay_GetDisplay(&d);
    const int bShow = d.bOn != 0;
    if (bShow != iosTouch_bApShown) {
        iosTouch_bApShown = bShow;
        for (int k = 0; k < iosTouch_numApViews; k++) {
            UIView* v = iosTouch_aApView[k];
            if (v.superview == self) v.alpha = bShow ? iosTouch_aApAlpha[k] : 0.0;
        }
        if (!bShow) [self hideStick];
        [self refreshButtonLooks];
    }
    if (!bShow) return;
    // the stick, under a left thumb; its knob a little behind the autopilot's
    // stick, as a thumb is
    const CGFloat R = IOSTOUCH_STICK_RADIUS;
    const CGFloat kx = fmax(-1.0, fmin(1.0, d.moveX)), ky = fmax(-1.0, fmin(1.0, -d.moveY));
    const CGPoint o = iosTouch_apStick;
    const CGPoint was = stickKnob.center;
    CGPoint want = CGPointMake(o.x + kx * R, o.y + ky * R);
    if (!stickBase.hidden) want = CGPointMake(was.x + (want.x - was.x) * 0.35, was.y + (want.y - was.y) * 0.35);
    stickBase.center = o;
    stickKnob.center = want;
    stickBase.hidden = NO;
    stickKnob.hidden = NO;
    stickBase.alpha = stickKnob.alpha = iosTouch_opacity; // (as a player's, at OPACITY's strength)
    [self setRunLit:0];
    // the buttons it uses, lit as a thumb on them would
    unsigned int lit = 0;
    if (d.buttons & IOSAUTOPLAY_BTN_FIRE) lit |= 1u << BTN_FIRE;
    if (d.buttons & IOSAUTOPLAY_BTN_ALT) lit |= 1u << BTN_ALT;
    if (d.buttons & IOSAUTOPLAY_BTN_DUCK) lit |= 1u << BTN_DUCK;
    if (d.buttons & IOSAUTOPLAY_BTN_JUMP) lit |= 1u << BTN_JUMP;
    if (d.buttons & IOSAUTOPLAY_BTN_FORCE) lit |= 1u << BTN_FORCE;
    if (d.buttons & IOSAUTOPLAY_BTN_NEXTWPN) lit |= 1u << BTN_NEXTWPN;
    if (d.buttons & IOSAUTOPLAY_BTN_WHEEL) lit |= 1u << BTN_WHEEL;
    if (lit != iosTouch_apLit) {
        iosTouch_apLit = lit;
        [self refreshButtonLooks];
    }
}

// One of the level's scenes (iosSceneSkip): "Tap to skip" for a while as
// each one starts, low in the middle, and "Skipping..." in the middle while
// one is skipped (the game unseen: a black frame). Neither in AUTOPLAY's
// show, which shows nothing and skips them by itself.
- (void)tickScene:(CFTimeInterval)now
{
    const int bCan = iosSceneSkip_CanSkip();
    const unsigned int serial = iosSceneSkip_Serial();
    if (serial != iosTouch_sceneSerial) {
        iosTouch_sceneSerial = serial;
        iosTouch_tSceneHint = bCan ? now : -1.0;
    }
    const CGSize sz = self.bounds.size;
    const UIEdgeInsets in = self.safeAreaInsets;
    double a = 0.0;
    if (!iosTouch_bAutoplay && bCan && iosTouch_tSceneHint >= 0.0 && now - iosTouch_tSceneHint < IOSTOUCH_SCENE_HINT)
        a = fmin(1.0, (IOSTOUCH_SCENE_HINT - (now - iosTouch_tSceneHint)) / IOSTOUCH_SCENE_HINT_FADE);
    const BOOL bWasHint = sceneHint.hidden, bWasSkipping = sceneSkipping.hidden;
    [self showSceneLabel:sceneHint width:104.0 alpha:a at:CGPointMake(sz.width * 0.5, sz.height - in.bottom - IOSTOUCH_SCENE_HINT_LIFT)];
    [self showSceneLabel:sceneSkipping width:96.0 alpha:(!iosTouch_bAutoplay && iosSceneSkip_IsSkipping()) ? 1.0 : 0.0
                      at:CGPointMake(sz.width * 0.5, sz.height * 0.5)];
    if (iosTouch_bPadMasked && (bWasHint != sceneHint.hidden || bWasSkipping != sceneSkipping.hidden)) [self applyPadMask]; // (shown through it)
    // the scene over (ended, or given up on; not only paused a moment -- a
    // save being written, a wheel or panel holding the game): a finger that
    // came down during it (a tap still on the glass, a thumb waiting for the
    // fight) works from now on as the stick where a left thumb starts it, or
    // looking -- never a button, which needs a press of its own
    if ((iosSceneSkip_InScene() && !iosSceneSkip_IsGivenUp()) || iosSceneSkip_IsSkipping()) return;
    int bTaken = 0;
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (!s->touch || s->role != ROLE_SCENESKIP) continue;
        UITouch* t = s->touch;
        const CGPoint p = s->last;
        const double tTouch = s->tDownTouch + (now - s->tDown); // (now, by the touch's own clock)
        memset(s, 0, sizeof(*s));
        s->touch = t;
        s->origin = s->last = p;
        s->tDown = now;
        s->tDownTouch = tTouch;
        s->button = -1;
        s->trayButton = -1;
        s->wheelSlot = -1;
        if (iosTouch_bAutoplay || iosTouch_bPadMasked || iosTouch_bWheelOpen || iosTouch_bTrayOpen || iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE
            || iosTouch_bFreezing || iosTouch_bCinema || [self levelsOpen] || iosAutoplayPanel_IsOpen())
            s->role = ROLE_IGNORED; // (something else has the screen: left alone until it lifts)
        else
            [self takeTouch:s at:p]; // (s->button -1: the stick or looking, whatever is under it)
        bTaken = 1;
    }
    if (bTaken) {
        iosTouch_RecomputeKeys();
        [self refreshButtonLooks];
    }
}

- (void)showSceneLabel:(UILabel*)l width:(CGFloat)w alpha:(double)a at:(CGPoint)c
{
    if (a <= 0.0) {
        if (!l.hidden) l.hidden = YES;
        return;
    }
    l.frame = CGRectMake(c.x - w * 0.5, c.y - 13.0, w, 26.0);
    l.alpha = a;
    l.hidden = NO;
}

// A finger lifted during the show: a tap -- the second of two quick ones
// close together, a new fight (ignored while a level loads); a slide, a
// long press, or a touch iOS took, nothing
- (void)autoplayLifted:(iosTouchSlot*)s at:(CGPoint)p cancelled:(int)bCancelled time:(NSTimeInterval)t
{
    if (bCancelled || s->bFired) return;
    if (t - s->tDownTouch > IOSTOUCH_AP_TAP || hypot(p.x - s->origin.x, p.y - s->origin.y) >= IOSTOUCH_AP_STILL) {
        iosTouch_tApTap = -1.0;
        return;
    }
    if (iosTouch_tApTap >= 0.0 && s->tDownTouch - iosTouch_tApTap <= IOSTOUCH_AP_DOUBLE
        && hypot(p.x - iosTouch_apTapAt.x, p.y - iosTouch_apTapAt.y) <= IOSTOUCH_AP_DOUBLE_NEAR) {
        iosTouch_tApTap = -1.0;
        if (iosAutoplay_Next()) {
            static UIImpactFeedbackGenerator* pNext = nil;
            if (!pNext) pNext = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
            [pNext impactOccurred];
        }
        return;
    }
    iosTouch_tApTap = t;
    iosTouch_apTapAt = p;
}

// ------------------------------------------------------------ game controllers

// The touch controls hidden for a game controller (iosTouch_bPadHud), as far
// as they can be: not while a selfie, Action Freeze or the cinematic burst is
// up. Hidden, the overlay is masked down to the open wheel (and the saber
// wheel's choices), the FPS readout and LIGHT and IR while they stand in for
// the game's own tiles (-standsIn:); it still takes touches, the first of
// which brings the rest back (touchesBegan).
- (void)applyPadMask
{
    const int bMask = iosTouch_bPadHud && iosTouch_selfieStage == IOSTOUCH_SELFIE_NONE && !iosTouch_bFreezing && !iosTouch_bCinema;
    iosTouch_bPadMasked = bMask;
    if (!bMask) {
        if (self.layer.mask) self.layer.mask = nil;
        return;
    }
    if (!iosTouch_pPadMask) {
        iosTouch_pPadMask = [[CAShapeLayer alloc] init];
        iosTouch_pPadMask.fillColor = [UIColor blackColor].CGColor;
    }
    UIBezierPath* p = [UIBezierPath bezierPath];
    if (iosTouch_bWheelOpen) {
        [p appendPath:[UIBezierPath bezierPathWithArcCenter:iosTouch_wheelCentre radius:iosTouch_wheelR1 + IOSTOUCH_WHEEL_POP + 18.0
                                                 startAngle:0.0 endAngle:2.0 * M_PI clockwise:YES]];
        for (int i = 0; i < IOSTOUCH_NUM_CHIPS; i++) {
            if (!aSaberChips[i].hidden) [p appendPath:[UIBezierPath bezierPathWithRect:CGRectInset(aSaberChips[i].frame, -4.0, -4.0)]];
        }
    }
    if (!fpsLabel.hidden) [p appendPath:[UIBezierPath bezierPathWithRect:fpsLabel.frame]];
    for (int k = 0; k < 2 && !iosTouch_bWheelOpen; k++) {
        // LIGHT and IR, on, standing in for the game's own tiles (-standsIn:): the picture, its shadow and glow
        // (not while a wheel is open: the dim behind it would show round them, a dark square)
        const int b = k ? BTN_IR : BTN_LIGHT;
        if (![self standsIn:b]) continue;
        const CGRect pf = [self itemPic:(k ? IOSITEMICONS_IR : IOSITEMICONS_LIGHT) onButton:b];
        [p appendPath:[UIBezierPath bezierPathWithRect:CGRectInset(pf, -4.0, -4.0)]];
    }
    for (int k = IOSHUDGAUGE_PILL_LEFT; k < IOSHUDGAUGE_COUNT; k++) {
        // (the HUD's pills, as the game's own HUD shows through)
        float x0, y0, x1, y1;
        if (iosHudPills_ShownRect(k, &x0, &y0, &x1, &y1)) [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(x0, y0, x1 - x0, y1 - y0)]];
    }
    if (!sceneHint.hidden) [p appendPath:[UIBezierPath bezierPathWithRect:sceneHint.frame]];         // (one of the level's scenes:
    if (!sceneSkipping.hidden) [p appendPath:[UIBezierPath bezierPathWithRect:sceneSkipping.frame]]; // its hint, "Skipping...")
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    iosTouch_pPadMask.frame = self.bounds;
    iosTouch_pPadMask.path = p.CGPath;
    [CATransaction commit];
    if (self.layer.mask != iosTouch_pPadMask) self.layer.mask = iosTouch_pPadMask;
}

- (void)padHudChanged
{
    if (iosTouch_bPadHud) {
        // (nothing left open that can't be seen)
        [self setOptRow:IOSTOUCH_ROW_NONE];
        [self setTrayOpen:0];
        [self closeLevels];
    }
    [self applyPadMask];
    [self refreshButtonLooks];
}

// ------------------------------------------------------------ MOVE BUTTONS

static UIColor* IOSTouch_Gold(CGFloat a); // (with the level list's, below)

// where a button may be (IOSTouchLayout.c), for the screen as it is now: in
// the safe area by 2 pt (the top row's normal places sit 2 pt in); level
// with the camera cutout (the Dynamic Island's band, or a notch's), inside
// the safe area; elsewhere as near the sides as ALT and FORCE may go (4 pt)
- (iosTouchArea_t)moveArea
{
    UIEdgeInsets in = self.safeAreaInsets;
    iosTouchArea_t a;
    a.w = (float)self.bounds.size.width;
    a.h = (float)self.bounds.size.height;
    a.insL = (float)MAX(in.left, 0.0);
    a.insR = (float)MAX(in.right, 0.0);
    a.insT = (float)MAX(in.top, 0.0);
    a.insB = (float)MAX(in.bottom, 0.0);
    a.margin = 2.0f;
    a.edge = 4.0f;
    a.island = MAX(in.left, in.right) >= 55.0 ? 70.0f : MAX(in.left, in.right) >= 40.0 ? 110.0f : 0.0f;
    a.cornerZone = (float)IOSTOUCH_MOVE_CORNER;
    return a;
}

// a move as kept (the buttons round FIRE as if not swapped) and as drawn
static CGFloat iosTouch_MoveDx(int b)
{
    return (iosTouch_bSwapped && iosTouch_InCluster(b)) ? -iosTouch_aMoveX[b] : iosTouch_aMoveX[b];
}

// the moves kept for this screen's size, read when it changes
- (void)loadMoves
{
    char key[sizeof(iosTouch_moveKey)];
    IOSTouchLayout_Key(IOSTOUCH_MOVE_DEFAULTS_KEY, (float)self.bounds.size.width, (float)self.bounds.size.height, key, sizeof(key));
    if (strcmp(key, iosTouch_moveKey) == 0) return;
    strcpy(iosTouch_moveKey, key);
    NSString* text = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithUTF8String:key]];
    float all = 1.0f;
    const int version = IOSTouchLayout_Parse(text.UTF8String, iosTouch_aMoveNames, BTN_MOVE_COUNT, iosTouch_aMoveX, iosTouch_aMoveY,
                                             iosTouch_aMoveSize, &all);
    // (nothing older to make today's here: Jedi Knight's first kept text is
    // version 2, every button on its own; a "*" size, all, is taken in)
    IOSTouchLayout_Upgrade(version, NULL, NULL, BTN_MOVE_COUNT, iosTouch_aMoveX, iosTouch_aMoveY, iosTouch_aMoveSize, &all);
    iosTouch_movePicked = -1;
    // (the gauges', beside them: the same text, under a key of their own)
    char gaugeKey[sizeof(iosTouch_moveKey)];
    IOSTouchLayout_Key(IOSTOUCH_GAUGE_DEFAULTS_KEY, (float)self.bounds.size.width, (float)self.bounds.size.height, gaugeKey, sizeof(gaugeKey));
    NSString* gaugeText = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithUTF8String:gaugeKey]];
    IOSTouchLayout_Parse(gaugeText.UTF8String, iosTouch_aGaugeNames, IOSHUDGAUGE_COUNT, iosTouch_aGaugeDx, iosTouch_aGaugeDy,
                         iosTouch_aGaugeSize, NULL);
    for (int k = 0; k < IOSHUDGAUGE_COUNT; k++) {
        iosTouch_aGaugeDx[k] = 0.0f;
        if (iosTouch_aGaugeDy[k] > 0.0f) iosTouch_aGaugeDy[k] = 0.0f;
        iosHudGauge_Set(k, iosTouch_aGaugeDy[k], iosTouch_aGaugeSize[k]);
    }
    iosTouch_gaugePicked = -1;
    [self showMoveSize];
}

- (void)saveMoves
{
    if (!iosTouch_moveKey[0]) return;
    char text[1024];
    const int len = IOSTouchLayout_Format(iosTouch_aMoveNames, BTN_MOVE_COUNT, iosTouch_aMoveX, iosTouch_aMoveY,
                                          iosTouch_aMoveSize, text, sizeof(text));
    NSString* key = [NSString stringWithUTF8String:iosTouch_moveKey];
    if (len > 0) [[NSUserDefaults standardUserDefaults] setObject:[NSString stringWithUTF8String:text] forKey:key];
    else [[NSUserDefaults standardUserDefaults] removeObjectForKey:key];
    // (for the screen size the buttons' were read for: "_<w>x<h>")
    char gaugeKey[sizeof(iosTouch_moveKey)];
    snprintf(gaugeKey, sizeof(gaugeKey), "%s%s", IOSTOUCH_GAUGE_DEFAULTS_KEY, iosTouch_moveKey + strlen(IOSTOUCH_MOVE_DEFAULTS_KEY));
    const int gaugeLen = IOSTouchLayout_Format(iosTouch_aGaugeNames, IOSHUDGAUGE_COUNT, iosTouch_aGaugeDx, iosTouch_aGaugeDy,
                                               iosTouch_aGaugeSize, text, sizeof(text));
    NSString* gk = [NSString stringWithUTF8String:gaugeKey];
    if (gaugeLen > 0) [[NSUserDefaults standardUserDefaults] setObject:[NSString stringWithUTF8String:text] forKey:gk];
    else [[NSUserDefaults standardUserDefaults] removeObjectForKey:gk];
}

// (the editor shows every button in play: the items, SABER and POWERS too,
// to place them; CAMERA, CHEAT and VIEW only where the tray has them on)
static int iosTouch_MoveShows(int b)
{
    if (b == BTN_CAMERA) return iosTouch_bShowCamera;
    if (b == BTN_CHEAT) return iosTouch_bShowCheat;
    if (b == BTN_VIEW) return iosTouch_bShowView;
    return iosTouch_Movable(b);
}

// After the normal layout: each button moved as kept and drawn at its size;
// then those moved or sized kept in the screen's safe area as it is now and
// clear of each other, nudged the least it takes; the others stay exactly
// where the layout put them (laid out on its own rules: a button not moved
// keeps every fallback the layout has for it)
- (void)applyMoves
{
    [self loadMoves];
    iosTouchArea_t area = [self moveArea];
    iosTouchCircle_t aCircles[BTN_MOVE_COUNT];
    int aShown[BTN_MOVE_COUNT], aFree[BTN_MOVE_COUNT];
    for (int i = 0; i < BTN_MOVE_COUNT; i++) {
        aNormalCentres[i] = CGPointMake(iosTouch_aButtons[i].x, iosTouch_aButtons[i].y);
        const CGFloat dx = iosTouch_MoveDx(i), dy = iosTouch_aMoveY[i];
        aCircles[i].x = (float)(aNormalCentres[i].x + dx);
        aCircles[i].y = (float)(aNormalCentres[i].y + dy);
        aCircles[i].r = (float)(iosTouch_aBaseRadius[i] * iosTouch_aMoveSize[i]);
        aShown[i] = (iosTouch_bMoving && !iosTouch_bMoveHud) ? iosTouch_MoveShows(i) : !aButtonViews[i].hidden; // (the HUD's editor: as in play)
        aFree[i] = dx != 0.0 || dy != 0.0 || iosTouch_aMoveSize[i] != 1.0f;
    }
    // (the buttons round FIRE, then the top row from MENU outwards)
    static const int aOrder[BTN_MOVE_COUNT] = { BTN_FIRE, BTN_ALT, BTN_DUCK, BTN_ACT, BTN_JUMP, BTN_FORCE, BTN_WHEEL,
                                                BTN_MENU, BTN_QUICKLOAD, BTN_QUICKSAVE, BTN_VIEW, BTN_CHEAT, BTN_SABER, BTN_CAMERA,
                                                BTN_BACTA, BTN_IR, BTN_LIGHT, BTN_LASTWPN, BTN_NEXTWPN };
    IOSTouchLayout_Resolve(aCircles, aShown, aFree, aOrder, BTN_MOVE_COUNT, &area, IOSTOUCHLAYOUT_GAP);
    for (int i = 0; i < BTN_MOVE_COUNT; i++) {
        iosTouch_aButtons[i].x = aCircles[i].x;
        iosTouch_aButtons[i].y = aCircles[i].y;
        iosTouch_aButtons[i].radius = aCircles[i].r; // (as touches find it, and the rest keeps clear of it)
        [self drawAtSize:i];
    }
    // (the gauges: how high they may go, then where they are, for the game
    // and the editor's outlines)
    UIEdgeInsets in = UIEdgeInsetsZero;
    if (@available(iOS 11.0, *)) in = self.safeAreaInsets;
    iosHudGauge_SetTop((float)MAX(in.top, 0.0));
    for (int k = 0; k < IOSHUDGAUGE_COUNT; k++) iosHudGauge_Set(k, iosTouch_aGaugeDy[k], iosTouch_aGaugeSize[k]);
    [self placePills];
    [self placeGaugeBoxes];
    // (a drag under way when the screen changed: let go of)
    for (int k = 0; k < IOSTOUCH_MAX_TOUCHES; k++) {
        iosTouchSlot* s = &iosTouch_aSlots[k];
        if (s->touch && (s->role == ROLE_MOVE || s->role == ROLE_GAUGE)) s->role = ROLE_IGNORED;
    }
}

// The HUD's pills where they go (their homes for this screen, moved and sized
// as kept), shown while the look has them
- (void)placePills
{
    const CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    UIEdgeInsets in = UIEdgeInsetsZero;
    if (@available(iOS 11.0, *)) in = self.safeAreaInsets;
    iosHudGauge_SetTop((float)MAX(in.top, 0.0));
    iosHudPill_Homes((float)W, (float)H, (float)in.left, (float)in.top, (float)in.right, (float)in.bottom,
                     iosHudPills_NumberWidth(iosHudPills_Font()), iosTouch_aPillHome);
    iosTouch_bPillHomes = W > 0.0 && H > 0.0;
    for (int k = IOSHUDGAUGE_PILL_LEFT; k <= IOSHUDGAUGE_PILL_STRIP; k++) {
        CGRect r = CGRectZero;
        const int bShown = iosTouch_GaugeRect(k, &r);
        iosHudPills_Place(k, (float)r.origin.x, (float)r.origin.y, (float)CGRectGetMaxX(r), (float)CGRectGetMaxY(r), bShown);
    }
    if (iosTouch_bPadMasked) [self applyPadMask];
}

// The gauges' outlines while editing: each where the game draws it (gold
// and solid while picked, else dashed blue, as the buttons' rings)
- (void)placeGaugeBoxes
{
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (int k = 0; k < IOSHUDGAUGE_COUNT; k++) {
        UIView* box = aGaugeBox[k];
        if (!box) continue;
        CGRect r = CGRectZero;
        const int bShown = iosTouch_bMoving && iosTouch_bMoveHud && iosTouch_GaugeRect(k, &r); // (the HUD's editor only)
        box.hidden = !bShown;
        if (!bShown) continue;
        box.frame = r;
        CAShapeLayer* ring = aGaugeRing[k];
        ring.frame = box.bounds;
        ring.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(box.bounds, 1.5, 1.5) cornerRadius:9.0].CGPath;
        const int bPicked = k == iosTouch_gaugePicked;
        ring.strokeColor = bPicked ? IOSTouch_Gold(1.0).CGColor : [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:0.9].CGColor;
        ring.lineWidth = bPicked ? 3.5 : 1.5;
        ring.lineDashPattern = bPicked ? nil : @[ @4, @3 ];
    }
    [CATransaction commit];
}

// the gauge a finger is on (its outline, a little round it), -1 none
- (int)gaugeAt:(CGPoint)p
{
    for (int k = 0; k < IOSHUDGAUGE_COUNT; k++) {
        CGRect r;
        if (aGaugeBox[k] && !aGaugeBox[k].hidden && iosTouch_GaugeRect(k, &r)
            && CGRectContainsPoint(CGRectInset(r, -IOSTOUCH_TOUCH_SLOP, -IOSTOUCH_TOUCH_SLOP), p))
            return k;
    }
    return -1;
}

// the gauge a finger holds (being dragged), -1 none
- (int)heldGauge
{
    for (int k = 0; k < IOSTOUCH_MAX_TOUCHES; k++) {
        const iosTouchSlot* s = &iosTouch_aSlots[k];
        if (s->touch && s->role == ROLE_GAUGE) return s->button;
    }
    return -1;
}

// a gauge picked (SIZE sizes it alone): no button picked
- (void)pickGauge:(int)k
{
    if (k != iosTouch_gaugePicked || iosTouch_movePicked >= 0) [runTick selectionChanged];
    iosTouch_movePicked = -1;
    iosTouch_gaugePicked = k;
    [self refreshMoveRings];
    [self showMoveSize];
}

// a gauge's move and size, as kept, handed to the game, its outline there
- (void)setGauge:(int)k dy:(float)dy size:(float)size
{
    iosTouch_aGaugeDx[k] = 0.0f;
    iosHudGauge_Set(k, dy, size);
    iosTouch_aGaugeDy[k] = iosHudGauge_Dy(k);
    iosTouch_aGaugeSize[k] = iosHudGauge_Size(k);
    // (kept as where it is drawn: no further than the screen lets it go)
    iosHudGaugeRect_t home, at;
    if (iosTouch_GaugeHome(k, &home)) {
        iosTouch_aGaugeDy[k] = iosHudGauge_Place(k, &home, iosTouch_aGaugeSize[k], iosTouch_aGaugeDy[k], iosHudGauge_Top(), &at);
        iosHudGauge_Set(k, iosTouch_aGaugeDy[k], iosTouch_aGaugeSize[k]);
    }
    if (k >= IOSHUDGAUGE_PILL_LEFT) {
        [self placePills];
        // (FIRE follows a pill: laid out again, but not while one is being
        // dragged -- a layout lets go of drags; it is when let go)
        if ([self heldGauge] < 0) [self pillsMoved];
    }
    [self placeGaugeBoxes];
}

// a pill moved or sized: the buttons round FIRE laid out again over it
- (void)pillsMoved
{
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [self setNeedsLayout];
    [self layoutIfNeeded];
    [CATransaction commit];
}

// A button drawn at its size: the whole button scaled (its round, edge,
// rings, picture and label), drawn at its normal size inside; its text
// fitted for it
- (void)drawAtSize:(int)i
{
    if (!iosTouch_Movable(i)) return;
    const CGFloat k = iosTouch_SizeOf(i);
    if (k != aDrawnSize[i]) {
        aDrawnSize[i] = k;
        aButtonViews[i].transform = k == 1.0 ? CGAffineTransformIdentity : CGAffineTransformMakeScale(k, k);
    }
    [self fitLabel:i];
}

// A button's text at its size: every word whole on its own line. Smaller,
// the text grows inside (up to 1.3x) so it stays readable; then, if a word
// is too wide for the round, the font comes down until every word fits on
// its line whole. Only the buttons with fixed words (the pictures -- CAMERA,
// SABER, CHEAT, LIGHT, IR and BACTA's -- have none; FORCE's power name and
// POWERS are fitted to their round already, and are scaled with it)
- (void)fitLabel:(int)i
{
    if (!iosTouch_Movable(i) || i == BTN_CAMERA || i == BTN_SABER || i == BTN_CHEAT || i == BTN_FORCE || i == BTN_WHEEL
        || iosTouch_aButtons[i].kind == KIND_ITEM)
        return;
    UILabel* l = aButtonViews[i];
    const CGFloat k = iosTouch_SizeOf(i);
    if (l.text.length == 0 || (aFitSize[i] == k && aFitHash[i] == l.text.hash)) return;
    aFitSize[i] = k;
    aFitHash[i] = l.text.hash;
    const CGFloat r = iosTouch_aBaseRadius[i];
    CGFloat f = IOSTouch_FontSize(iosTouch_aButtons[i].label, r) * (k < 1.0 ? MIN(1.0 / k, 1.3) : 1.0);
    const CGFloat room = 2.0 * r * 0.82;
    CGFloat widest = 0.0;
    UIFont* font = [UIFont boldSystemFontOfSize:f];
    for (NSString* w in [l.text componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]])
        widest = MAX(widest, [w sizeWithAttributes:@{ NSFontAttributeName: font }].width);
    if (widest > room) f = floor(f * room / widest * 10.0) / 10.0;
    l.font = [UIFont boldSystemFontOfSize:f];
    l.adjustsFontSizeToFitWidth = NO;
    l.lineBreakMode = NSLineBreakByWordWrapping;
}

// A button moved to c: where touches find it, and drawn there
- (void)placeMoved:(int)i at:(CGPoint)c
{
    iosTouch_aButtons[i].x = c.x;
    iosTouch_aButtons[i].y = c.y;
    aButtonViews[i].center = c;
    if (i == BTN_FORCE) forceRing.position = c;
}

// LIGHT's or IR's picture (item) on its button b, where it is on the screen
// (the button scaled to its size)
- (CGRect)itemPic:(int)item onButton:(int)b
{
    return [aButtonViews[b].layer convertRect:aItemPic[item].frame toLayer:self.layer];
}

// the button a finger is on, of those that move (shown)
- (int)movableAt:(CGPoint)p
{
    if (iosTouch_bMoving && iosTouch_bMoveHud) return -1; // (the HUD's editor: the buttons stay)
    int best = -1;
    CGFloat bestD = 0.0;
    for (int i = 0; i < BTN_MOVE_COUNT; i++) {
        if (aButtonViews[i].hidden) continue;
        const CGFloat d = hypot(p.x - iosTouch_aButtons[i].x, p.y - iosTouch_aButtons[i].y);
        if (d <= iosTouch_aButtons[i].radius + IOSTOUCH_TOUCH_SLOP && (best < 0 || d < bestD)) {
            best = i;
            bestD = d;
        }
    }
    return best;
}

// the button a finger holds (being dragged), -1 none
- (int)heldForMove
{
    for (int k = 0; k < IOSTOUCH_MAX_TOUCHES; k++) {
        const iosTouchSlot* s = &iosTouch_aSlots[k];
        if (s->touch && s->role == ROLE_MOVE) return s->button;
    }
    return -1;
}

// the button SIZE sizes (-1: ALL), its gold ring and the slider
- (void)pickForSize:(int)b
{
    if (b != iosTouch_movePicked || iosTouch_gaugePicked >= 0) [runTick selectionChanged];
    iosTouch_movePicked = iosTouch_Movable(b) ? b : -1;
    iosTouch_gaugePicked = -1;
    [self refreshMoveRings];
    [self showMoveSize];
}

// A finger down while editing: on a button, it picks it (SIZE sizes it
// alone) and drags it (a double tap: that button back); off the buttons,
// none picked (SIZE sizes them all). One button dragged at a time.
- (void)moveTouchesBegan:(NSSet<UITouch*>*)touches
{
    for (UITouch* t in touches) {
        int slot = -1;
        for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
            if (iosTouch_aSlots[i].touch == nil) { slot = i; break; }
        }
        if (slot < 0) continue;
        iosTouchSlot* s = &iosTouch_aSlots[slot];
        memset(s, 0, sizeof(*s));
        const CGPoint p = [t locationInView:self];
        s->touch = t;
        s->origin = s->last = p;
        s->tDown = CACurrentMediaTime();
        s->tDownTouch = t.timestamp;
        s->button = -1;
        s->trayButton = -1;
        s->wheelSlot = -1;
        s->role = ROLE_IGNORED;
        if ([self heldForMove] >= 0 || [self heldGauge] >= 0) continue;
        const int b = [self movableAt:p];
        // (off the buttons: one of the HUD's gauges, picked and dragged up
        // or down; a double tap: back)
        const int gauge = b < 0 ? [self gaugeAt:p] : -1;
        if (gauge >= 0) {
            [self pickGauge:gauge];
            if (t.tapCount >= 2) {
                [self setGauge:gauge dy:0.0f size:1.0f];
                [self showMoveSize];
                [moveThump impactOccurred];
                continue;
            }
            s->role = ROLE_GAUGE;
            s->button = gauge;
            aGaugeFrom[gauge] = iosTouch_aGaugeDy[gauge];
            [moveThump impactOccurred];
            continue;
        }
        if (b < 0) {
            [self pickForSize:-1];
            continue;
        }
        [self pickForSize:b];
        if (t.tapCount >= 2) {
            [self resetButton:b];
            continue;
        }
        s->role = ROLE_MOVE;
        s->button = b;
        aMoveFrom[b] = CGPointMake(iosTouch_aButtons[b].x, iosTouch_aButtons[b].y);
        [self bringSubviewToFront:aButtonViews[b]];
        [moveThump impactOccurred];
    }
}

// the buttons' rings while editing: the picked one gold and solid, the
// others dashed blue
- (void)refreshMoveRings
{
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (int i = 0; i < BTN_MOVE_COUNT; i++) {
        CAShapeLayer* ring = aMoveRings[i];
        if (!ring) continue;
        ring.hidden = !iosTouch_bMoving || iosTouch_bMoveHud || aButtonViews[i].hidden;
        const int bPicked = i == iosTouch_movePicked;
        ring.strokeColor = bPicked ? IOSTouch_Gold(1.0).CGColor : [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:0.9].CGColor;
        ring.lineWidth = bPicked ? 3.5 : 1.5;
        ring.lineDashPattern = bPicked ? nil : @[ @4, @3 ];
    }
    [CATransaction commit];
    [self placeGaugeBoxes];
}

// laid out again now, gently (a button back, or every one)
- (void)relayoutAnimated
{
    [UIView animateWithDuration:0.2 animations:^{
        [self setNeedsLayout];
        [self layoutIfNeeded];
    }];
}

// a double tap: just this button back to its place and size
- (void)resetButton:(int)b
{
    if (!iosTouch_Movable(b)) return;
    iosTouch_aMoveX[b] = iosTouch_aMoveY[b] = 0.0f;
    iosTouch_aMoveSize[b] = 1.0f;
    [self showMoveSize];
    [self relayoutAnimated];
    [moveThump impactOccurred];
}

// a button being dragged follows the finger
- (void)dragMove:(iosTouchSlot*)s
{
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [self placeMoved:s->button at:CGPointMake(aMoveFrom[s->button].x + s->last.x - s->origin.x, aMoveFrom[s->button].y + s->last.y - s->origin.y)];
    [CATransaction commit];
}

// a gauge being dragged follows the finger up and down (the game drawing
// it there at once), as far as it may go; let go, it stays where it is
- (void)dragGauge:(iosTouchSlot*)s
{
    const int k = s->button;
    if (k < 0 || k >= IOSHUDGAUGE_COUNT) return;
    [self setGauge:k dy:(float)(aGaugeFrom[k] + s->last.y - s->origin.y) size:iosTouch_aGaugeSize[k]];
}

// how many circles stand for the bar's ALL, RESET and DONE as a drop keeps
// clear of them: each pill as three, along it
#define IOSTOUCH_MOVE_BAR_CIRCLES 9

// Let go: kept in the safe area and clear of the others (and of the bar's
// ALL, RESET and DONE, so they stay usable), as near as can be to where it
// was dropped, and the move kept
- (void)dropMove:(iosTouchSlot*)s
{
    enum { N = BTN_MOVE_COUNT + IOSTOUCH_MOVE_BAR_CIRCLES };
    const int g = s->button;
    iosTouchCircle_t aCircles[N];
    int aMoving[N], aFixed[N];
    for (int i = 0; i < BTN_MOVE_COUNT; i++) {
        aMoving[i] = i == g;
        aFixed[i] = !aMoving[i] && !aButtonViews[i].hidden; // (the others shown, where they are now)
        const CGPoint c = aMoving[i] ? aMoveFrom[i] : CGPointMake(iosTouch_aButtons[i].x, iosTouch_aButtons[i].y);
        aCircles[i].x = (float)c.x;
        aCircles[i].y = (float)c.y;
        aCircles[i].r = (float)iosTouch_aButtons[i].radius;
    }
    UIButton* aBar[3] = { moveAllButton, moveResetButton, moveDoneButton };
    for (int k = 0; k < IOSTOUCH_MOVE_BAR_CIRCLES; k++) {
        const CGRect f = [moveBar convertRect:aBar[k / 3].frame toView:self];
        const CGFloat r = f.size.height * 0.5;
        const int i = BTN_MOVE_COUNT + k;
        aMoving[i] = 0;
        aFixed[i] = !moveBar.hidden;
        aCircles[i].x = (float)(CGRectGetMinX(f) + r + (k % 3) * (f.size.width - 2.0 * r) * 0.5);
        aCircles[i].y = (float)CGRectGetMidY(f);
        aCircles[i].r = (float)r;
    }
    iosTouchArea_t area = [self moveArea];
    float dx = (float)(s->last.x - s->origin.x), dy = (float)(s->last.y - s->origin.y);
    IOSTouchLayout_Settle(aCircles, aMoving, aFixed, N, &area, IOSTOUCHLAYOUT_GAP, &dx, &dy);
    // (the move kept as where it lands now; the buttons round FIRE as if not swapped)
    const float mx = (float)(aMoveFrom[g].x + dx - aNormalCentres[g].x);
    iosTouch_aMoveX[g] = (iosTouch_bSwapped && iosTouch_InCluster(g)) ? -mx : mx;
    iosTouch_aMoveY[g] = (float)(aMoveFrom[g].y + dy - aNormalCentres[g].y);
    const CGPoint to = CGPointMake(aMoveFrom[g].x + dx, aMoveFrom[g].y + dy);
    [UIView animateWithDuration:0.15 animations:^{
        [self placeMoved:g at:to];
    }];
    s->role = ROLE_IGNORED;
    [moveThump impactOccurred];
}

// Every finger let go of: keys up, holds and rings dropped, the stick away
// (as a wheel opening does), each touch ignored until it lifts
- (void)letGoOfTouches
{
    for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
        iosTouchSlot* s = &iosTouch_aSlots[i];
        if (!s->touch) continue;
        if (s->role == ROLE_BUTTON && iosTouch_aButtonHeld[s->button] > 0) iosTouch_aButtonHeld[s->button]--;
        if (s->role == ROLE_STICK) {
            iosTouch_bStickActive = 0;
            iosTouch_stickX = iosTouch_stickY = 0.0f;
            [self hideStick];
        }
        if (s->role == ROLE_BUTTON && s->button == BTN_TRAYLEVEL) [self endLevelPick:s];
        s->role = ROLE_IGNORED;
    }
    if (iosTouch_pBurstTouch) [self endBurst];
    CAShapeLayer* aRing[] = { saveRing, loadRing, menuRing, wheelRing, weaponRing, lastRing, saberRing, cheatRing, cameraRing,
                              levelRing, camOptRing, gyroOptRing, lookRing, opacityRing, hudRing, fpsRing };
    for (int k = 0; k < IOSTOUCH_COUNT(aRing); k++) [self setRing:aRing[k] progress:0.0];
    iosTouch_RecomputeKeys();
}

// MOVE BUTTONS: the game held, every button in play shown and ringed, the
// bar out; bHud (from HUD's panel): the HUD's pieces outlined instead, the
// buttons dimmed and left as they are
- (void)startMovingHud:(int)bHud
{
    if (iosTouch_bMoving || iosTouch_bAutoplay || iosTouch_bWheelOpen || iosTouch_bFreezing || iosTouch_bCinema
        || iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE || iosTouch_bPadMasked)
        return;
    [self setTrayOpen:0];
    [self closeCheatMenu];
    [self letGoOfTouches];
    iosTouch_bMoving = 1;
    iosTouch_bMoveHud = bHud != 0;
    iosGame_SetHoldReason(IOSGAME_HOLD_MOVE, 1);
    [self loadMoves];
    iosTouch_movePicked = -1;
    if (!iosTouch_bMoveHud)
        for (int i = 0; i < BTN_MOVE_COUNT; i++) aButtonViews[i].hidden = !iosTouch_MoveShows(i);
    moveBar.hidden = NO;
    [self bringSubviewToFront:moveBar];
    for (int i = 0; i < BTN_MOVE_COUNT; i++) [self bringSubviewToFront:aButtonViews[i]];
    iosTouch_gaugePicked = -1;
    [self showMoveSize];
    [self setNeedsLayout];
    [self layoutIfNeeded];
    [self refreshMoveRings]; // (the gauges' outlines shown too: -placeGaugeBoxes)
    [self refreshButtonLooks];
    [moveThump impactOccurred];
}

// DONE (or the game left play): the moves kept, the buttons back to what
// the game shows, the game going again
- (void)stopMoving
{
    if (!iosTouch_bMoving) return;
    [self moveResetCancel];
    [self saveMoves];
    iosTouch_bMoving = 0;
    iosTouch_bMoveHud = 0;
    iosTouch_movePicked = -1;
    iosTouch_gaugePicked = -1;
    for (int k = 0; k < IOSTOUCH_MAX_TOUCHES; k++) {
        iosTouchSlot* s = &iosTouch_aSlots[k];
        if (s->touch) s->role = ROLE_IGNORED;
    }
    iosGame_SetHoldReason(IOSGAME_HOLD_MOVE, 0);
    moveBar.hidden = YES;
    moveToast.hidden = YES;
    // (what shows as ever: the items the player has -- -tickItems, each
    // frame -- SABER once had, CAMERA, CHEAT and VIEW as switched)
    aButtonViews[BTN_SABER].hidden = !iosTouch_bShowSaber;
    for (int i = 0; i < BTN_MOVE_COUNT; i++) {
        if (iosTouch_aButtons[i].kind == KIND_ITEM) aButtonViews[i].hidden = aItemAmount[i] <= 0;
    }
    [self refreshMoveRings];
    [self setNeedsLayout];
    [self refreshButtonLooks];
}

- (void)moveDoneTapped
{
    [self stopMoving];
    [runTick selectionChanged];
}

// a line under the bar for a moment
- (void)showMoveToast:(NSString*)text
{
    moveToast.text = text;
    const CGSize ts = [moveToast sizeThatFits:CGSizeMake(self.bounds.size.width - 40.0, 40.0)];
    moveToast.bounds = CGRectMake(0, 0, ts.width + 28.0, 28.0);
    moveToast.center = CGPointMake(moveBar.center.x, CGRectGetMaxY(moveBar.frame) + 22.0);
    moveToast.hidden = NO;
    [self bringSubviewToFront:moveToast];
    [moveToast.layer removeAllAnimations];
    moveToast.alpha = 1.0;
    [UIView animateWithDuration:0.4 delay:1.6 options:0 animations:^{ self->moveToast.alpha = 0.0; } completion:nil];
}

// RESET held IOSTOUCH_MOVE_RESET_HOLD, its ring filling: every button back
// where the layout puts it, at its normal size (on this screen size). A tap
// only says to hold it; sliding off cancels.
- (void)moveResetDown
{
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(moveResetFire) object:nil];
    bMoveResetFired = NO;
    [moveResetRing removeAllAnimations];
    CABasicAnimation* fill = [CABasicAnimation animationWithKeyPath:@"strokeEnd"];
    fill.fromValue = @0.0;
    fill.toValue = @1.0;
    fill.duration = IOSTOUCH_MOVE_RESET_HOLD;
    moveResetRing.hidden = NO;
    moveResetRing.strokeEnd = 1.0;
    [moveResetRing addAnimation:fill forKey:@"fill"];
    [self performSelector:@selector(moveResetFire) withObject:nil afterDelay:IOSTOUCH_MOVE_RESET_HOLD];
}

// let go (or slid off) before the hold was done: nothing, the ring gone
- (void)moveResetCancel
{
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(moveResetFire) object:nil];
    [moveResetRing removeAllAnimations];
    moveResetRing.strokeEnd = 0.0;
    moveResetRing.hidden = YES;
}

- (void)moveResetUp
{
    const BOOL bFired = bMoveResetFired;
    [self moveResetCancel];
    if (!bFired) {
        [self showMoveToast:iosTouch_bMoveHud ? @"Hold RESET to put the HUD back" : @"Hold RESET to put every button back"];
        [runTick selectionChanged];
    }
}

- (void)moveResetFire
{
    bMoveResetFired = YES;
    moveResetRing.hidden = YES;
    if (!iosTouch_bMoving) return;
    [self resetMovesOfHud:iosTouch_bMoveHud];
    [self showMoveToast:iosTouch_bMoveHud ? @"HUD back where it started, at its normal size"
                                          : @"Buttons back where they started, at their normal size"];
    static UINotificationFeedbackGenerator* pDone = nil;
    if (!pDone) pDone = [[UINotificationFeedbackGenerator alloc] init];
    [pDone notificationOccurred:UINotificationFeedbackTypeSuccess];
}

// every button (bHud: every piece of the HUD, the dials and the pills) back
// where the layout puts it, at its normal size (on this screen size), kept:
// RESET, and the tray's BUTTONS or HUD held
- (void)resetMovesOfHud:(int)bHud
{
    [self loadMoves];
    if (!bHud) {
        memset(iosTouch_aMoveX, 0, sizeof(iosTouch_aMoveX));
        memset(iosTouch_aMoveY, 0, sizeof(iosTouch_aMoveY));
        for (int i = 0; i < BTN_MOVE_COUNT; i++) iosTouch_aMoveSize[i] = 1.0f;
        iosTouch_movePicked = -1;
    }
    else {
        iosTouch_gaugePicked = -1;
        for (int k = 0; k < IOSHUDGAUGE_COUNT; k++) {
            iosTouch_aGaugeDx[k] = iosTouch_aGaugeDy[k] = 0.0f;
            iosTouch_aGaugeSize[k] = 1.0f;
            iosHudGauge_Set(k, 0.0f, 1.0f);
        }
        [self placePills];
    }
    [self refreshMoveRings];
    [self showMoveSize];
    for (int k = 0; k < IOSTOUCH_MAX_TOUCHES; k++) {
        iosTouchSlot* s = &iosTouch_aSlots[k];
        if (s->touch && (s->role == ROLE_MOVE || s->role == ROLE_GAUGE)) s->role = ROLE_IGNORED;
    }
    [self saveMoves];
    [self relayoutAnimated];
}

// the HUD's editor's ALL: the size the pieces shown share, 0 if they differ
// (1 with none shown)
static float iosTouch_HudCommonSize(void)
{
    float k = -1.0f;
    for (int g = 0; g < IOSHUDGAUGE_COUNT; g++) {
        CGRect r;
        if (!iosTouch_GaugeRect(g, &r)) continue;
        if (k < 0.0f) k = iosTouch_aGaugeSize[g];
        else if (k != iosTouch_aGaugeSize[g]) return 0.0f;
    }
    return k < 0.0f ? 1.0f : k;
}

// ALL: none picked, SIZE sizes every button (the HUD's editor: every piece shown)
- (void)moveAllTapped
{
    [self pickForSize:-1];
}

// the SIZE slider and its label as they are now: the picked button's size
// ("FIRE\n120%"), or ALL's (every button's, when they share one)
- (void)showMoveSize
{
    if (!moveSizeLabel) return;
    const int b = iosTouch_movePicked;
    const int gauge = iosTouch_gaugePicked;
    if (gauge >= 0) {
        const float k = iosTouch_aGaugeSize[gauge];
        moveSizeSlider.value = k;
        moveSizeLabel.text = [NSString stringWithFormat:@"%s\n%d%%", iosTouch_aGaugeTitles[gauge], (int)lroundf(k * 100.0f)];
    }
    else if (b >= 0) {
        const float k = iosTouch_aMoveSize[b];
        moveSizeSlider.value = k;
        moveSizeLabel.text = [NSString stringWithFormat:@"%s\n%d%%", iosTouch_aMoveTitles[b], (int)lroundf(k * 100.0f)];
    }
    else {
        const float k = iosTouch_bMoveHud ? iosTouch_HudCommonSize() : IOSTouchLayout_CommonSize(iosTouch_aMoveSize, NULL, BTN_MOVE_COUNT);
        if (k > 0.0f) moveSizeSlider.value = k;
        moveSizeLabel.text = k > 0.0f ? [NSString stringWithFormat:@"ALL\n%d%%", (int)lroundf(k * 100.0f)] : @"ALL\nMIXED";
    }
    moveSizeLabel.textColor = (b >= 0 || gauge >= 0) ? IOSTouch_Gold(1.0) : [UIColor colorWithWhite:1.0 alpha:0.9];
    const BOOL bAll = b < 0 && gauge < 0;
    moveAllButton.backgroundColor = bAll ? IOSTouch_Gold(0.45) : [UIColor colorWithWhite:1.0 alpha:0.1];
    moveAllButton.layer.borderColor = bAll ? IOSTouch_Gold(1.0).CGColor : [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
}

// SIZE moved: the picked button's size, or (ALL) every button's set to it,
// in 5% steps, live (a light tick each step)
- (void)moveSizeChanged
{
    const float k = IOSTouchLayout_StepSize(moveSizeSlider.value);
    const int gauge = iosTouch_gaugePicked;
    if (gauge >= 0) {
        // (a gauge picked: its size, the game drawing it so at once)
        if (k == iosTouch_aGaugeSize[gauge]) return;
        [self setGauge:gauge dy:iosTouch_aGaugeDy[gauge] size:k];
        [self showMoveSize];
        [runTick selectionChanged];
        return;
    }
    if (iosTouch_bMoveHud) {
        // (the HUD's editor's ALL: every piece the look shows, each kept on screen)
        if (k == iosTouch_HudCommonSize()) return;
        for (int g = 0; g < IOSHUDGAUGE_COUNT; g++) {
            CGRect r;
            if (iosTouch_GaugeRect(g, &r)) [self setGauge:g dy:iosTouch_aGaugeDy[g] size:k];
        }
        [self showMoveSize];
        [runTick selectionChanged];
        return;
    }
    const int b = iosTouch_movePicked;
    const float was = b >= 0 ? iosTouch_aMoveSize[b] : IOSTouchLayout_CommonSize(iosTouch_aMoveSize, NULL, BTN_MOVE_COUNT);
    if (k == was) return;
    IOSTouchLayout_SetSize(iosTouch_aMoveSize, NULL, BTN_MOVE_COUNT, b, k);
    [self showMoveSize];
    [runTick selectionChanged];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [self setNeedsLayout];
    [self layoutIfNeeded];
    [CATransaction commit];
}

// SIZE let go: the slider on its step
- (void)moveSizeLifted
{
    [self showMoveSize];
}

// the bar under the top row, in the middle: a hint, the size, SIZE, ALL,
// RESET and DONE (under the buttons, so one over it can still be picked up);
// and the line under it
- (void)makeMoveBar
{
    moveBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 540, 44)];
    moveBar.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.6];
    moveBar.layer.cornerRadius = 22.0;
    moveBar.layer.borderWidth = 1.0;
    moveBar.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.3].CGColor;
    moveBar.hidden = YES;
    UILabel* hint = IOSTOUCH_AUTORELEASE([[UILabel alloc] initWithFrame:CGRectMake(14, 0, 96, 44)]);
    hint.text = @"Drag to move\nTap one to size";
    hint.numberOfLines = 2;
    hint.adjustsFontSizeToFitWidth = YES;
    hint.minimumScaleFactor = 0.8;
    hint.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
    hint.textColor = [UIColor colorWithWhite:1.0 alpha:0.75];
    hint.userInteractionEnabled = NO;
    [moveBar addSubview:hint];
    moveSizeLabel = [[UILabel alloc] initWithFrame:CGRectMake(110, 0, 64, 44)];
    moveSizeLabel.numberOfLines = 2;
    moveSizeLabel.textAlignment = NSTextAlignmentCenter;
    moveSizeLabel.adjustsFontSizeToFitWidth = YES;
    moveSizeLabel.minimumScaleFactor = 0.75;
    moveSizeLabel.font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightHeavy];
    moveSizeLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.9];
    moveSizeLabel.userInteractionEnabled = NO;
    [moveBar addSubview:moveSizeLabel];
    moveSizeSlider = [[UISlider alloc] initWithFrame:CGRectMake(176, 6, 140, 32)];
    moveSizeSlider.minimumValue = IOSTOUCHLAYOUT_SIZE_MIN;
    moveSizeSlider.maximumValue = IOSTOUCHLAYOUT_SIZE_MAX;
    moveSizeSlider.continuous = YES;
    moveSizeSlider.minimumTrackTintColor = [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:1.0];
    [moveSizeSlider addTarget:self action:@selector(moveSizeChanged) forControlEvents:UIControlEventValueChanged];
    [moveSizeSlider addTarget:self action:@selector(moveSizeLifted)
             forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [moveBar addSubview:moveSizeSlider];
    moveAllButton = [[UIButton buttonWithType:UIButtonTypeCustom] retain];
    moveAllButton.frame = CGRectMake(322, 6, 50, 32);
    [moveAllButton setTitle:@"ALL" forState:UIControlStateNormal];
    moveResetButton = [[UIButton buttonWithType:UIButtonTypeCustom] retain];
    moveResetButton.frame = CGRectMake(378, 6, 76, 32);
    [moveResetButton setTitle:@"RESET" forState:UIControlStateNormal];
    moveDoneButton = [[UIButton buttonWithType:UIButtonTypeCustom] retain];
    moveDoneButton.frame = CGRectMake(458, 6, 76, 32);
    [moveDoneButton setTitle:@"DONE" forState:UIControlStateNormal];
    UIButton* aBar[3] = { moveAllButton, moveResetButton, moveDoneButton };
    for (int k = 0; k < 3; k++) {
        aBar[k].titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightHeavy];
        aBar[k].layer.cornerRadius = 16.0;
        aBar[k].layer.borderWidth = 1.5;
        [moveBar addSubview:aBar[k]];
    }
    [moveAllButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [moveResetButton setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.9] forState:UIControlStateNormal];
    moveResetButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.1];
    moveResetButton.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
    // RESET's hold ring, round its edge, filling clockwise from the top
    moveResetRing = [[CAShapeLayer alloc] init];
    moveResetRing.frame = moveResetButton.bounds;
    {
        const CGFloat w = moveResetButton.bounds.size.width, h = moveResetButton.bounds.size.height, r = h * 0.5;
        UIBezierPath* path = [UIBezierPath bezierPath];
        [path moveToPoint:CGPointMake(w * 0.5, 0.0)];
        [path addLineToPoint:CGPointMake(w - r, 0.0)];
        [path addArcWithCenter:CGPointMake(w - r, r) radius:r startAngle:-M_PI_2 endAngle:M_PI_2 clockwise:YES];
        [path addLineToPoint:CGPointMake(r, h)];
        [path addArcWithCenter:CGPointMake(r, r) radius:r startAngle:M_PI_2 endAngle:1.5 * M_PI clockwise:YES];
        [path closePath];
        moveResetRing.path = path.CGPath;
    }
    moveResetRing.fillColor = [UIColor clearColor].CGColor;
    moveResetRing.strokeColor = IOSTouch_Gold(0.95).CGColor;
    moveResetRing.lineWidth = 3.0;
    moveResetRing.strokeEnd = 0.0;
    moveResetRing.hidden = YES;
    [moveResetButton.layer addSublayer:moveResetRing];
    [moveDoneButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    moveDoneButton.backgroundColor = [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:0.45];
    moveDoneButton.layer.borderColor = [UIColor colorWithRed:0.47 green:0.78 blue:1.0 alpha:1.0].CGColor;
    [moveAllButton addTarget:self action:@selector(moveAllTapped) forControlEvents:UIControlEventTouchUpInside];
    [moveResetButton addTarget:self action:@selector(moveResetDown) forControlEvents:UIControlEventTouchDown];
    [moveResetButton addTarget:self action:@selector(moveResetUp) forControlEvents:UIControlEventTouchUpInside];
    [moveResetButton addTarget:self action:@selector(moveResetCancel)
              forControlEvents:UIControlEventTouchUpOutside | UIControlEventTouchCancel | UIControlEventTouchDragExit];
    [moveDoneButton addTarget:self action:@selector(moveDoneTapped) forControlEvents:UIControlEventTouchUpInside];
    [self insertSubview:moveBar belowSubview:aButtonViews[0]];
    moveToast = [[UILabel alloc] init];
    moveToast.textAlignment = NSTextAlignmentCenter;
    moveToast.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    moveToast.textColor = [UIColor whiteColor];
    moveToast.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.7];
    moveToast.layer.cornerRadius = 14.0;
    moveToast.clipsToBounds = YES;
    moveToast.userInteractionEnabled = NO;
    moveToast.hidden = YES;
    [self addSubview:moveToast];
    [self showMoveSize];
}

// While editing: the bar's ALL, RESET and DONE always take their own
// touches (DONE stays usable, whatever is dropped over it); else a button is
// dragged even over the bar, and the SIZE slider takes its own. Otherwise as
// ever (the overlay, or the panels' own controls).
- (UIView*)hitTest:(CGPoint)p withEvent:(UIEvent*)event
{
    UIView* v = [super hitTest:p withEvent:event];
    if (iosTouch_bMoving && v) {
        if (v == moveResetButton || v == moveDoneButton || v == moveAllButton) return v;
        if ([self movableAt:p] >= 0 || [self heldForMove] >= 0) return self;
        return [v isDescendantOfView:moveSizeSlider] ? v : self;
    }
    return v;
}

// ------------------------------------------------------------ the cheat menu

// Its card, made the first time it opens: dark glass with the cheat's red
// edge, CHEATS in red, a row for each switch
- (void)makeCheatMenu
{
    if (cheatMenu) return;
    cheatMenu = [[UIView alloc] initWithFrame:CGRectZero];
    cheatMenu.backgroundColor = [UIColor colorWithWhite:0.05 alpha:0.88];
    cheatMenu.layer.cornerRadius = 14.0;
    cheatMenu.layer.borderWidth = 1.5;
    cheatMenu.layer.borderColor = [UIColor colorWithRed:0.9 green:0.32 blue:0.28 alpha:0.7].CGColor;
    cheatMenu.clipsToBounds = YES;
    cheatMenu.hidden = YES;
    UILabel* title = IOSTOUCH_AUTORELEASE([[UILabel alloc] initWithFrame:CGRectMake(16, 8, IOSTOUCH_CHEATMENU_W - 32, 22)]);
    title.text = @"CHEATS";
    title.font = [UIFont systemFontOfSize:15 weight:UIFontWeightHeavy];
    title.textColor = [UIColor colorWithRed:0.95 green:0.4 blue:0.35 alpha:1.0];
    title.userInteractionEnabled = NO;
    [cheatMenu addSubview:title];
    for (int i = 0; i < IOSGAME_NUM_SWITCHES; i++) {
        UIButton* row = [[UIButton buttonWithType:UIButtonTypeCustom] retain];
        row.frame = CGRectMake(0, IOSTOUCH_CHEATMENU_TITLE + i * IOSTOUCH_CHEATMENU_ROW, IOSTOUCH_CHEATMENU_W, IOSTOUCH_CHEATMENU_ROW);
        row.tag = 100 + i; // (no subview has a tag: viewWithTag is never used on it)
        [row addTarget:self action:@selector(cheatRowTapped:) forControlEvents:UIControlEventTouchUpInside];
        UILabel* name = [[UILabel alloc] initWithFrame:CGRectMake(16, 5, IOSTOUCH_CHEATMENU_W - 84, 20)];
        name.text = [NSString stringWithUTF8String:iosTouch_aCheatRowName[i]];
        name.font = [UIFont systemFontOfSize:15 weight:UIFontWeightHeavy];
        UILabel* about = IOSTOUCH_AUTORELEASE([[UILabel alloc] initWithFrame:CGRectMake(16, 25, IOSTOUCH_CHEATMENU_W - 84, 15)]);
        about.text = [NSString stringWithUTF8String:iosTouch_aCheatRowAbout[i]];
        about.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
        about.textColor = [UIColor colorWithWhite:1.0 alpha:0.55];
        about.adjustsFontSizeToFitWidth = YES;
        about.minimumScaleFactor = 0.8;
        UILabel* state = [[UILabel alloc] initWithFrame:CGRectMake(IOSTOUCH_CHEATMENU_W - 64, 0, 48, IOSTOUCH_CHEATMENU_ROW)];
        state.font = [UIFont systemFontOfSize:13 weight:UIFontWeightHeavy];
        state.textAlignment = NSTextAlignmentRight;
        UILabel* aParts[3] = { name, about, state };
        for (int k = 0; k < 3; k++) {
            aParts[k].userInteractionEnabled = NO;
            [row addSubview:aParts[k]];
        }
        if (i > 0) {
            UIView* line = IOSTOUCH_AUTORELEASE([[UIView alloc] initWithFrame:CGRectMake(16, 0, IOSTOUCH_CHEATMENU_W - 32, 0.5)]);
            line.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
            line.userInteractionEnabled = NO;
            [row addSubview:line];
        }
        aCheatRow[i] = row;
        aCheatRowName[i] = name;
        aCheatRowState[i] = state;
        [cheatMenu addSubview:row];
    }
    [self addSubview:cheatMenu];
}

// under CHEAT (where it is, moved or not), inside the safe area; over it
// where there is no room under it
- (void)placeCheatMenu
{
    if (!cheatMenu) return;
    UIEdgeInsets in = self.safeAreaInsets;
    const CGSize sz = self.bounds.size;
    const CGFloat w = IOSTOUCH_CHEATMENU_W, h = IOSTOUCH_CHEATMENU_TITLE + IOSGAME_NUM_SWITCHES * IOSTOUCH_CHEATMENU_ROW + 6.0;
    const iosTouchButton* c = &iosTouch_aButtons[BTN_CHEAT];
    CGFloat x = c->x - w * 0.5, y = c->y + c->radius + 8.0;
    const CGFloat lo = MAX(in.top, 8.0), hi = sz.height - MAX(in.bottom, 8.0);
    if (y + h > hi && c->y - c->radius - 8.0 - h >= lo) y = c->y - c->radius - 8.0 - h;
    x = MAX(MAX(in.left, 8.0), MIN(x, sz.width - MAX(in.right, 8.0) - w));
    y = MAX(lo, MIN(y, hi - h));
    cheatMenu.frame = CGRectMake(round(x), round(y), w, h);
}

// each row as its switch is now (gold while on)
- (void)refreshCheatMenu
{
    for (int i = 0; i < IOSGAME_NUM_SWITCHES; i++) {
        const int bOn = iosGame_CheatSwitchIsOn(i) ? 1 : 0;
        if (bOn == aCheatRowShown[i]) continue;
        aCheatRowShown[i] = bOn;
        aCheatRow[i].backgroundColor = bOn ? IOSTouch_Gold(0.2) : [UIColor clearColor];
        aCheatRowName[i].textColor = bOn ? IOSTouch_Gold(1.0) : [UIColor colorWithWhite:1.0 alpha:0.92];
        aCheatRowState[i].text = bOn ? @"ON" : @"OFF";
        aCheatRowState[i].textColor = bOn ? IOSTouch_Gold(1.0) : [UIColor colorWithWhite:1.0 alpha:0.4];
    }
}

// CHEAT tapped: the menu, in single player (nothing otherwise); every
// finger let go of, the game held
- (void)openCheatMenu
{
    if (iosTouch_bCheatMenu || !iosGame_CheatSwitchesUsable() || iosTouch_bMoving || iosTouch_bAutoplay) return;
    [self setTrayOpen:0];
    [self letGoOfTouches];
    [self makeCheatMenu];
    iosTouch_bCheatMenu = 1;
    iosGame_SetHoldReason(IOSGAME_HOLD_CHEATMENU, 1);
    for (int i = 0; i < IOSGAME_NUM_SWITCHES; i++) aCheatRowShown[i] = -1;
    [self refreshCheatMenu];
    [self placeCheatMenu];
    cheatMenu.hidden = NO;
    [self bringSubviewToFront:cheatMenu];
    [runTick selectionChanged];
}

- (void)closeCheatMenu
{
    if (!iosTouch_bCheatMenu) return;
    iosTouch_bCheatMenu = 0;
    cheatMenu.hidden = YES;
    iosGame_SetHoldReason(IOSGAME_HOLD_CHEATMENU, 0);
}

// a row tapped: its switch, the other way (the menu stays, for another)
- (void)cheatRowTapped:(UIButton*)row
{
    const int i = (int)row.tag - 100;
    if (!iosTouch_bCheatMenu || i < 0 || i >= IOSGAME_NUM_SWITCHES) return;
    if (iosGame_SetCheatSwitch(i, !iosGame_CheatSwitchIsOn(i)) >= 0) [cameraTap impactOccurred];
    [self refreshCheatMenu];
}

// ------------------------------------------------------------ the level list

// The port's gold (the tray's lit edges, the saber cards, the Force stars)
static UIColor* IOSTouch_Gold(CGFloat a)
{
    return [UIColor colorWithRed:1.0 green:0.85 blue:0.3 alpha:a];
}

// The list's views, made the first time it opens: the game dimmed behind a
// card (as a game controller's options are, iosPadPanel), the title in gold,
// the X, and a row for each level
- (void)makeLevelList
{
    levelBack = [[UIView alloc] initWithFrame:self.bounds];
    levelBack.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.45];
    levelBack.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    levelBack.hidden = YES;
    levelCard = [[UIView alloc] initWithFrame:CGRectZero];
    levelCard.backgroundColor = [UIColor colorWithWhite:0.06 alpha:0.92];
    levelCard.layer.cornerRadius = 16.0;
    levelCard.layer.borderWidth = 1.5;
    levelCard.layer.borderColor = IOSTouch_Gold(0.7).CGColor;
    levelCard.clipsToBounds = YES;
    levelCard.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin
                                 | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    [levelBack addSubview:levelCard];
    levelTitle = [[UILabel alloc] initWithFrame:CGRectZero];
    levelTitle.text = @"LEVEL";
    levelTitle.textColor = IOSTouch_Gold(1.0);
    levelTitle.font = IOSTouch_WheelFont(17.0);
    levelTitle.adjustsFontSizeToFitWidth = YES;
    levelTitle.minimumScaleFactor = 0.6;
    [levelCard addSubview:levelTitle];
    // (the X: as Action Freeze's, a little smaller)
    UIButton* close = [UIButton buttonWithType:UIButtonTypeCustom];
    [close setTitle:@"\u2715" forState:UIControlStateNormal];
    [close setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    close.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightBold];
    close.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.45];
    close.layer.cornerRadius = 15.0;
    close.layer.borderWidth = 1.5;
    close.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.6].CGColor;
    close.tag = 1;
    [close addTarget:self action:@selector(closeLevels) forControlEvents:UIControlEventTouchUpInside];
    [levelCard addSubview:close];
    levelTable = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    levelTable.backgroundColor = [UIColor clearColor];
    levelTable.separatorColor = [UIColor colorWithWhite:1.0 alpha:0.12];
    levelTable.rowHeight = IOSTOUCH_LEVELS_ROW;
    levelTable.indicatorStyle = UIScrollViewIndicatorStyleWhite;
    levelTable.dataSource = self;
    levelTable.delegate = self;
    [levelCard addSubview:levelTable];
    [self addSubview:levelBack];
}

// The tray's LEVEL tapped: the levels of the episode being played (the
// player's own game data, read now), to pick one; the game holds still
// meanwhile (single player). In multiplayer only for a co-op host who may
// pick the level (iosGame_NumPickableLevels is 0 for anyone else); not with
// cheat mode off.
- (void)openLevels
{
    numListRows = iosGame_IsSithEwokOn() ? iosGame_NumLevelRows() : 0;
    if (numListRows <= 0) {
        iosGame_ShowMessageInPlace("No level to pick here");
        return;
    }
    [self resetAll]; // (every finger let go of: the list has the screen)
    if (!levelBack) [self makeLevelList];
    const CGRect b = self.bounds;
    const UIEdgeInsets in = self.safeAreaInsets;
    const CGFloat left = MAX(in.left, 8.0), right = b.size.width - MAX(in.right, 8.0);
    const CGFloat top = MAX(in.top, 8.0), bottom = b.size.height - MAX(in.bottom, 8.0);
    const CGFloat w = MIN((CGFloat)IOSTOUCH_LEVELS_W, right - left);
    const CGFloat h = MIN(bottom - top, IOSTOUCH_LEVELS_TITLE_H + IOSTOUCH_LEVELS_ROW * numListRows + 8.0);
    levelBack.frame = b;
    levelCard.frame = CGRectMake(round((left + right - w) * 0.5), round((top + bottom - h) * 0.5), w, h);
    levelTitle.frame = CGRectMake(16.0, 8.0, w - 64.0, IOSTOUCH_LEVELS_TITLE_H - 12.0);
    [levelCard viewWithTag:1].frame = CGRectMake(w - 40.0, 6.0, 30.0, 30.0);
    levelTable.frame = CGRectMake(0.0, IOSTOUCH_LEVELS_TITLE_H, w, h - IOSTOUCH_LEVELS_TITLE_H);
    [levelTable reloadData];
    [levelTable setContentOffset:CGPointZero animated:NO];
    levelBack.hidden = NO;
    [self bringSubviewToFront:levelBack];
    iosGame_SetHoldReason(IOSGAME_HOLD_LEVELS, 1);
}

- (void)closeLevels
{
    if (!levelBack || levelBack.hidden) return;
    levelBack.hidden = YES;
    iosGame_SetHoldReason(IOSGAME_HOLD_LEVELS, 0);
}

- (BOOL)levelsOpen
{
    return levelBack && !levelBack.hidden;
}

- (NSInteger)tableView:(UITableView*)tableView numberOfRowsInSection:(NSInteger)section
{
    return numListRows;
}

// A level's row: its number (gold; "Bonus" for the secret level) and title,
// its file under them
- (UITableViewCell*)tableView:(UITableView*)tableView cellForRowAtIndexPath:(NSIndexPath*)indexPath
{
    UITableViewCell* cell = [tableView dequeueReusableCellWithIdentifier:@"level"];
    if (!cell) {
        cell = IOSTOUCH_AUTORELEASE([[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"level"]);
        cell.backgroundColor = [UIColor clearColor];
        cell.textLabel.textColor = [UIColor whiteColor];
        cell.textLabel.adjustsFontSizeToFitWidth = YES;
        cell.textLabel.minimumScaleFactor = 0.7;
        cell.detailTextLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.55];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:11.0];
        UIView* sel = IOSTOUCH_AUTORELEASE([[UIView alloc] init]);
        sel.backgroundColor = IOSTouch_Gold(0.25);
        cell.selectedBackgroundView = sel;
    }
    int level = 0;
    char title[128], file[64];
    if (!iosGame_LevelRowInfo((int)indexPath.row, &level, title, sizeof(title), file, sizeof(file))) title[0] = file[0] = 0;
    NSString* pFile = [NSString stringWithUTF8String:file];
    NSString* pTitle = title[0] ? [NSString stringWithUTF8String:title] : nil;
    if (!pTitle) pTitle = pFile.stringByDeletingPathExtension; // (no title in the game's strings: its file's name)
    // (made first: no comma can go in a macro's argument)
    NSDictionary* numAttrs = @{ NSForegroundColorAttributeName: IOSTouch_Gold(1.0), NSFontAttributeName: IOSTouch_WheelFont(16.0) };
    NSDictionary* nameAttrs = @{ NSForegroundColorAttributeName: [UIColor whiteColor], NSFontAttributeName: IOSTouch_WheelFont(16.0) };
    NSString* num = level > 0 ? [NSString stringWithFormat:@"%d", level] : (file[0] ? @"Bonus" : @"");
    NSMutableAttributedString* text = IOSTOUCH_AUTORELEASE([[NSMutableAttributedString alloc] initWithString:num attributes:numAttrs]);
    NSString* name = [NSString stringWithFormat:@"   %@", pTitle ? pTitle : @""];
    [text appendAttributedString:IOSTOUCH_AUTORELEASE([[NSAttributedString alloc] initWithString:name attributes:nameAttrs])];
    cell.textLabel.attributedText = text;
    cell.detailTextLabel.text = pFile;
    return cell;
}

// A level tapped: the list closes and it loads (at the next tick, as the
// tray's level pick)
- (void)tableView:(UITableView*)tableView didSelectRowAtIndexPath:(NSIndexPath*)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:NO];
    [self closeLevels];
    iosTouch_levelRowToLoad = (int)indexPath.row + 1;
}

@end

// ---------------------------------------------------------------- C API

static IOSTouchOverlay* iosTouch_pOverlay = nil;

static UIView* iosTouch_GetHostView(void)
{
    if (!displayWindow) return nil;
    SDL_PropertiesID props = SDL_GetWindowProperties(displayWindow);
    UIWindow* w = (__bridge UIWindow*)SDL_GetPointerProperty(props, SDL_PROP_WINDOW_UIKIT_WINDOW_POINTER, NULL);
    if (!w) return nil;
    return w.rootViewController.view ? w.rootViewController.view : w;
}

// Whether the overlay is wanted: gameplay controls active and no cutscene
// playing -- and not over a GUI menu either, e.g. the objectives screen at
// level start waits for Ok while gameplay controls are already active.
// The HUD's pills, each frame: shown while the game draws its HUD (it counts
// the frames it would draw the dials in: jkHud_IosDialFrames; not in a menu,
// CAMERA's photo views, AUTOPLAY with HUD OFF), what they show from the game
static void iosTouch_TickPills(int bWant)
{
    static unsigned int lastFrames = 0;
    static int stale = 99;
    const unsigned int n = jkHud_IosDialFrames();
    if (n != lastFrames) {
        lastFrames = n;
        stale = 0;
    }
    else if (stale < 99) stale++;
    const int bWas = iosHudPills_ShownRect(IOSHUDGAUGE_PILL_LEFT, NULL, NULL, NULL, NULL)
                     | iosHudPills_ShownRect(IOSHUDGAUGE_PILL_RIGHT, NULL, NULL, NULL, NULL)
                     | iosHudPills_ShownRect(IOSHUDGAUGE_PILL_STRIP, NULL, NULL, NULL, NULL);
    iosGameHud hud;
    const int bHud = bWant && stale <= 2 && iosTouch_selfieStage == IOSTOUCH_SELFIE_NONE && !iosTouch_bFreezing && !iosTouch_bCinema
                     && iosGame_GetHud(&hud);
    iosHudPills_Update(bHud ? &hud : NULL, iosHudGauge_StepOpacity(iosHudGauge_Opacity()));
    const int bNow = iosHudPills_ShownRect(IOSHUDGAUGE_PILL_LEFT, NULL, NULL, NULL, NULL)
                     | iosHudPills_ShownRect(IOSHUDGAUGE_PILL_RIGHT, NULL, NULL, NULL, NULL)
                     | iosHudPills_ShownRect(IOSHUDGAUGE_PILL_STRIP, NULL, NULL, NULL, NULL);
    if (bNow != bWas && iosTouch_bPadMasked) [iosTouch_pOverlay applyPadMask];
}

// CAMERA's HUD + buttons photo: the pills are drawn into the frame itself
// (iosCapture_pfnDrawOverHud), so left out of the overlay's drawing over it
void iosTouch_HidePillsForPhoto(int bHide)
{
    iosHudPills_HideForPhoto(bHide);
}

static int iosTouch_WantOverlay(void)
{
    return stdControl_bControlsActive && !jkCutscene_isRendering && !jkGuiRend_IsMenuActive();
}

static void iosTouch_UpdateInPool(void)
{
    // A MENU tap holds Escape down for a couple of updates -- the game acts on
    // it once, when it first sees it (Window_SdlUpdate) -- then lets it go
    if (iosTouch_menuPulse > 0 && --iosTouch_menuPulse == 0) stdControl_bControllerEscapeKey = 0;

    int bWant = iosTouch_WantOverlay();

    if (!iosTouch_pOverlay) {
        if (!bWant) return;
        UIView* host = iosTouch_GetHostView();
        if (!host) return;
        iosTouch_pOverlay = [[IOSTouchOverlay alloc] initWithFrame:host.bounds];
        [host addSubview:iosTouch_pOverlay];
    }
    else {
        // If the SDL window was ever recreated, the overlay is still sitting in
        // the old, no longer shown one: move it across.
        UIView* host = iosTouch_GetHostView();
        if (host && iosTouch_pOverlay.superview != host) {
            [iosTouch_pOverlay removeFromSuperview];
            iosTouch_pOverlay.frame = host.bounds;
            [host addSubview:iosTouch_pOverlay];
            [iosTouch_pOverlay resetAll];
        }
    }

    // keep it on top of anything SDL adds later -- but under a game
    // controller's options, hold ring and prompts (iosPadPanel)
    if (iosTouch_pOverlay.superview) {
        UIView* top = nil;
        for (UIView* v in [iosTouch_pOverlay.superview.subviews reverseObjectEnumerator]) {
            if (!iosPadPanel_IsOwnView((__bridge const void*)v)) {
                top = v;
                break;
            }
        }
        if (top != iosTouch_pOverlay) {
            [iosTouch_pOverlay.superview bringSubviewToFront:iosTouch_pOverlay];
            iosPadPanel_KeepOnTop();
        }
    }

    if (bWant == iosTouch_pOverlay.hidden) {
        iosTouch_pOverlay.hidden = !bWant;
        [iosTouch_pOverlay resetAll]; // touches on a hidden view never end; start clean
        if (!bWant) [iosTouch_pOverlay retryItemPics]; // (icons not to be had: tried again as it next shows)
    }
    iosTouch_TickPills(bWant);

    // The game's own tiles for the field light and the IR goggles left to
    // LIGHT and IR while their pictures are up (-standsIn:); the text
    // buttons, or the overlay hidden, the game's own
    iosItemIcons_SetHudStandIn(bWant && [iosTouch_pOverlay itemPicsUp]);
    [iosTouch_pOverlay tellStandInPlaces:bWant];

    // Photos asked for but not taken yet: dropped once the overlay goes (a
    // menu, a cutscene), or if no frame took them in time
    if (iosTouch_tCameraAsked && (!bWant || CACurrentMediaTime() - iosTouch_tCameraAsked > IOSTOUCH_CAMERA_TIMEOUT)) {
        iosCapture_Cancel();
        iosTouch_tCameraAsked = 0;
    }

    if (bWant) {
        // The HUD is laid out again on level start, resize and HUD scale
        // changes; FIRE and ALT follow the right gauge. Turning the phone the
        // other way up changes neither the size nor the insets, but moves the
        // cutout to the other side.
        float g[4] = {0, 0, 0, 0};
        int bGauge = iosTouch_LayoutGaugeRect(iosTouch_pOverlay.bounds.size.width, g);
        if (bGauge != iosTouch_bLayoutGauge || memcmp(g, iosTouch_aLayoutGauge, sizeof(g)) != 0
            || iosTouch_CutoutMayBeRight(iosTouch_pOverlay) != iosTouch_layoutCutoutRight) {
            [iosTouch_pOverlay setNeedsLayout];
        }

        [iosTouch_pOverlay tick];

        int dx = (int)iosTouch_lookX;
        int dy = (int)iosTouch_lookY;
        iosTouch_lookX -= (float)dx;
        iosTouch_lookY -= (float)dy;
        Window_lastXRel += dx;
        Window_lastYRel += dy;
    }
}

// platServices_PhotoModeEnded: a selfie or the cinematic burst, run by the
// engine (enh_Tick, just after iosTouch_Update), is over: all put back
void iosTouch_PhotoModeEnded(int mode)
{
    @autoreleasepool {
        if (mode == PLATSERVICES_MODE_SELFIE) [iosTouch_pOverlay endSelfie];
        else if (mode == PLATSERVICES_MODE_CINEMA) [iosTouch_pOverlay endCinema];
    }
}

void iosTouch_Update(void)
{
    // This runs in the game's loop, outside any autorelease pool that ever
    // drains (SDL calls the game's main from its app delegate and never
    // returns): without one of its own, what the overlay autoreleases here
    // (labels' strings, colours, subviews arrays) would pile up all game long
    @autoreleasepool {
        iosTouch_UpdateInPool();
    }
}

void iosTouch_UpdateGyro(void)
{
    @autoreleasepool { // (as iosTouch_Update)
        if (!iosTouch_pOverlay) return;
        // Not while the overlay is hidden -- nor if this frame's events just
        // left gameplay, which hides it next frame
        int bHadGyro = iosTouch_GyroAvailable();
        iosTouch_GyroUpdate(!iosTouch_pOverlay.hidden && iosTouch_WantOverlay() && !iosTouch_bPadMasked && !iosTouch_bAutoplay, iosTouch_pOverlay);
        if (iosTouch_GyroAvailable() != bHadGyro) {
            // iOS refused the motion data: the tray's GYRO says NO GYRO
            [iosTouch_pOverlay refreshGyroLabels];
            [iosTouch_pOverlay refreshButtonLooks];
        }
    }
}

// The frame rate asked for in the tray (FPS held): 60 or 120
int iosTouch_MaxFps(void)
{
    return iosTouch_maxFps;
}

// iosPhotos: whether the FPS readout is on (photo timings go with it)
int iosTouch_IsFpsShown(void)
{
    return iosTouch_bShowFps;
}

UIView* iosTouch_OverlayView(void)
{
    return iosTouch_pOverlay;
}

void iosTouch_CameraFeedback(int mode)
{
    if (iosTouch_pOverlay) [iosTouch_pOverlay cameraFeedback:mode];
}

int iosTouch_GetTopTextRectPt(float* pTop, float* pLeft, float* pRight)
{
    if (!iosTouch_bTopText) return 0;
    const float* pText = iosTouch_aTopText;
    if (iosTouch_bTrayOpen && iosTouch_pOverlay && !iosTouch_pOverlay.hidden) {
        const int k = iosTouch_optRow == IOSTOUCH_ROW_CAMERA ? (iosTouch_bKindsOpen ? 3 : 2) : iosTouch_optRow == IOSTOUCH_ROW_GYRO ? 1
                    : iosTouch_optRow == IOSTOUCH_ROW_OPACITY ? 4 : iosTouch_optRow == IOSTOUCH_ROW_HUD ? 5 : 0;
        pText = iosTouch_aTopTextTray[k];
    }
    *pTop = pText[0];
    *pLeft = pText[1];
    *pRight = pText[2];
    return 1;
}

// ---------------------------------------------------------------- game controllers (iosPad)

static void iosTouch_SetOutsideHud(int who, int bHidden)
{
    const int was = iosTouch_bPadHud;
    iosTouch_bPadHud = bHidden ? (was | who) : (was & ~who);
    if ((iosTouch_bPadHud != 0) != (was != 0) && iosTouch_pOverlay) [iosTouch_pOverlay padHudChanged];
}

void iosTouch_SetPadHud(int bHidden)
{
    iosTouch_SetOutsideHud(IOSTOUCH_HUD_PAD, bHidden);
}

// A wheel opened from a pad or (bKbm) the keyboard
static int iosTouch_OutsideWheelOpen(int kind, int bTapMode, int bKbm)
{
    static const int aButton[IOSTOUCH_WHEEL_NUM_KINDS] = { BTN_WHEEL, BTN_NEXTWPN, BTN_SABER };
    IOSTouchOverlay* o = iosTouch_pOverlay;
    if (!o || o.hidden || kind < 0 || kind >= IOSTOUCH_WHEEL_NUM_KINDS) return 0;
    if (iosTouch_bAutoplay || iosAutoplayPanel_IsOpen()) return 0; // (AUTOPLAY's show or panel)
    if (iosTouch_bWheelOpen || iosTouch_bFreezing || iosTouch_bCinema || iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE) return 0;
    if (kind == IOSTOUCH_WHEEL_SABER && !iosGame_IsSaberButtonShown()) return 0;
    [o endBurst];
    if (jkHud_bChatOpen) iosGame_ToggleChat(); // (its keyboard would cover the wheel)
    iosTouch_bPadWheel = 1;
    iosTouch_bKbmWheel = bKbm != 0;
    iosTouch_padSlot = -1;
    [o openWheel:kind button:aButton[kind] tapMode:bTapMode];
    return 1;
}

// Whether the wheel a pad or the keyboard opened is open (the calls below work either)
static int iosTouch_OutsideWheelIsOpen(void)
{
    return iosTouch_bWheelOpen && iosTouch_bPadWheel;
}

int iosTouch_PadWheelOpen(int kind, int bTapMode)
{
    return iosTouch_OutsideWheelOpen(kind, bTapMode, 0);
}

int iosTouch_PadWheelIsOpen(void)
{
    return iosTouch_OutsideWheelIsOpen() && !iosTouch_bKbmWheel;
}

void iosTouch_PadWheelSetTapMode(void)
{
    if (!iosTouch_OutsideWheelIsOpen()) return;
    iosTouch_bWheelTapMode = 1;
    [iosTouch_pOverlay refreshWheelLooks];
}

void iosTouch_PadWheelAim(int bAim, float deg)
{
    if (!iosTouch_OutsideWheelIsOpen()) return;
    const int was = iosTouch_padSlot;
    if (bAim) {
        iosTouch_padAim = deg;
        iosTouch_padSlot = iosTouch_WheelSliceForAngle(deg, iosTouch_padSlot);
    }
    else iosTouch_padSlot = -1;
    if (iosTouch_padSlot != was || bAim) [iosTouch_pOverlay refreshWheelLooks];
}

void iosTouch_PadWheelStep(int dir)
{
    const iosTouchWheelMap* m = iosTouch_pWheelMap;
    if (!iosTouch_OutsideWheelIsOpen() || !m || m->numSlices <= 0) return;
    // (the slices go round clockwise in their order)
    int i = iosTouch_padSlot >= 0 ? iosTouch_padSlot + (dir > 0 ? 1 : -1) : (dir > 0 ? 0 : m->numSlices - 1);
    i = (i + m->numSlices) % m->numSlices;
    iosTouch_padSlot = i;
    iosTouch_padAim = m->aSlices[i].deg;
    [iosTouch_pOverlay refreshWheelLooks];
}

int iosTouch_PadWheelHot(int* pbPickable)
{
    const iosTouchWheelMap* m = iosTouch_pWheelMap;
    const int bHot = iosTouch_OutsideWheelIsOpen() && m && iosTouch_padSlot >= 0 && iosTouch_padSlot < m->numSlices;
    if (pbPickable) *pbPickable = bHot && iosTouch_aWheelEarned[iosTouch_padSlot];
    return bHot;
}

int iosTouch_PadWheelClose(int bSelect)
{
    if (!iosTouch_OutsideWheelIsOpen()) return 0;
    const int slice = (bSelect && iosTouch_PadWheelHot(NULL)) ? iosTouch_padSlot : -1;
    if (iosTouch_wheelKind == IOSTOUCH_WHEEL_SABER && slice < 0) {
        // (the saber wheel closes without a colour)
        [iosTouch_pOverlay closeWheelSelecting:-1];
        return 0;
    }
    [iosTouch_pOverlay closeWheelSelecting:slice];
    return iosTouch_OutsideWheelIsOpen();
}

// The cards and blades a pad's Y (the keys' 2) steps through, as they show:
// the RIGHT card, its blades (STAFF, FOLD; not with SAME COLOUR on), the
// LEFT card, its blades
static int iosTouch_SaberPickOrder(int* aChip)
{
    int n = 0;
    for (int k = 0; k < 2; k++) {
        const int hand = k ? IOSSABER_HAND_LEFT : IOSSABER_HAND_RIGHT;
        if (k && iosSaberWheel_NumSabers() < 2) break;
        aChip[n++] = k ? IOSTOUCH_CHIP_CARD_L : IOSTOUCH_CHIP_CARD_R;
        if (!iosSaberWheel_BladesPickable(hand)) continue;
        aChip[n++] = k ? IOSTOUCH_CHIP_DOT_L0 : IOSTOUCH_CHIP_DOT_R0;
        aChip[n++] = k ? IOSTOUCH_CHIP_DOT_L1 : IOSTOUCH_CHIP_DOT_R1;
    }
    return n;
}

// A pad's (or the keys') choice on the saber wheel (IOSPAD_CHIP_*), as the
// part's tap: one saber or two ("+ 2ND SABER", the x), the next card or
// blade, the picked hand's HILT, the switches, EQUIP, the look
void iosTouch_PadSaberChip(int chip)
{
    if (!iosTouch_OutsideWheelIsOpen() || iosTouch_wheelKind != IOSTOUCH_WHEEL_SABER) return;
    int part = -1;
    switch (chip) {
    case IOSPAD_CHIP_STYLE: part = iosSaberWheel_NumSabers() > 1 ? IOSTOUCH_CHIP_CLOSE : IOSTOUCH_CHIP_PLUS; break;
    case IOSPAD_CHIP_TARGET: {
        int aChip[6];
        const int n = iosTouch_SaberPickOrder(aChip);
        const int hand = iosSaberWheel_GetPickedHand(), blade = iosSaberWheel_GetPickedBlade();
        const int cur = hand == IOSSABER_HAND_LEFT ? (blade < 0 ? IOSTOUCH_CHIP_CARD_L : blade ? IOSTOUCH_CHIP_DOT_L1 : IOSTOUCH_CHIP_DOT_L0)
                                                   : (blade < 0 ? IOSTOUCH_CHIP_CARD_R : blade ? IOSTOUCH_CHIP_DOT_R1 : IOSTOUCH_CHIP_DOT_R0);
        int at = -1;
        for (int i = 0; i < n; i++) if (aChip[i] == cur) at = i;
        part = aChip[(at + 1) % n];
        break;
    }
    case IOSPAD_CHIP_HILT: part = iosSaberWheel_GetPickedHand() == IOSSABER_HAND_LEFT ? IOSTOUCH_CHIP_HILT_L : IOSTOUCH_CHIP_HILT_R; break;
    case IOSPAD_CHIP_EQUIP: part = IOSTOUCH_CHIP_EQUIP; break;
    case IOSPAD_CHIP_LOOK: part = IOSTOUCH_CHIP_LOOK; break;
    case IOSPAD_CHIP_SHAPE: part = IOSTOUCH_CHIP_SHAPE; break;
    case IOSPAD_CHIP_THROW: part = IOSTOUCH_CHIP_THROW; break; // (nothing where it isn't offered: hidden)
    case IOSPAD_CHIP_SAMECOLOUR: part = IOSTOUCH_CHIP_SAMECOLOUR; break; // (with two sabers)
    case IOSPAD_CHIP_SAMEHILT: part = IOSTOUCH_CHIP_SAMEHILT; break;
    case IOSPAD_CHIP_AUTO: part = IOSTOUCH_CHIP_AUTO; break; // (while a FOLD is in either hand)
    case IOSPAD_CHIP_RANDOM: part = IOSTOUCH_CHIP_RANDOM; break;
    case IOSPAD_CHIP_RANDOM_COLOURS: part = IOSTOUCH_CHIP_RANDOM_COLOURS; break; // (its button held)
    default: return;
    }
    // (one that can't be made now -- SAME COLOUR with one saber, AUTO with no FOLD, THROW not offered -- does nothing)
    if (![iosTouch_pOverlay useSaberChip:part]) return;
    iosTouch_padSlot = -1;
    if (iosTouch_bWheelOpen) [iosTouch_pOverlay refreshWheelLooks];
}

void iosTouch_PadSaberHold(float progress)
{
    iosTouch_padRandomHold = progress > 0.0f ? MIN(progress, 1.0f) : 0.0; // (shown by -tick, on the saber wheel only)
}

int iosTouch_IsPhotoModeUp(void)
{
    return iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE || iosTouch_bFreezing || iosTouch_bCinema || iosTouch_bPhotosAsking;
}

// ---------------------------------------------------------------- keyboard and mouse (iosKbMouse)

void iosTouch_SetKbmHud(int bHidden)
{
    iosTouch_SetOutsideHud(IOSTOUCH_HUD_KBM, bHidden);
}

int iosTouch_KbmWheelOpen(int kind, int bTapMode)
{
    return iosTouch_OutsideWheelOpen(kind, bTapMode, 1);
}

int iosTouch_KbmWheelIsOpen(void)
{
    return iosTouch_OutsideWheelIsOpen() && iosTouch_bKbmWheel;
}

int iosTouch_IsWheelOpen(void)
{
    return iosTouch_bWheelOpen;
}

int iosTouch_OpenSaberWheelForPanel(void)
{
    IOSTouchOverlay* o = iosTouch_pOverlay;
    if (!o || o.hidden || iosTouch_bAutoplay) return 0;
    if (iosTouch_bWheelOpen || iosTouch_bFreezing || iosTouch_bCinema || iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE) return 0;
    [o endBurst];
    if (jkHud_bChatOpen) iosGame_ToggleChat(); // (its keyboard would cover the wheel)
    // (worked by touch, not a pad's: the panel's own finger is the panel's, the
    // wheel's taps the overlay's; whether or not the player has the saber yet --
    // only its look is set, for AUTOPLAY's show and for when he has it)
    iosTouch_bPadWheel = 0;
    iosTouch_bKbmWheel = 0;
    iosTouch_padSlot = -1;
    iosTouch_bPanelWheel = 1;
    [o openWheel:IOSTOUCH_WHEEL_SABER button:BTN_SABER tapMode:1]; // (its EQUIP laid out as DONE)
    return 1;
}

int iosTouch_WantsPointer(void)
{
    if (!iosTouch_pOverlay || iosTouch_pOverlay.hidden) return 0;
    // (AUTOPLAY's show and panel, and the saber wheel the panel opened: a
    // click is a tap, never the game's button)
    if (iosTouch_bAutoplay || iosAutoplayPanel_IsOpen() || (iosTouch_bWheelOpen && iosTouch_bPanelWheel)) return 1;
    return iosTouch_IsPhotoModeUp() || iosTouch_bTrayOpen || iosTouch_optRow != IOSTOUCH_ROW_NONE;
}

int iosTouch_KbmCamera(int action)
{
    IOSTouchOverlay* o = iosTouch_pOverlay;
    if (!o || o.hidden || jkHud_bChatOpen || iosTouch_bAutoplay) return 0;
    switch (action) {
    case IOSTOUCH_CAM_PHOTO:
        // (in Action Freeze, its photo, as its CAMERA)
        if (iosTouch_bFreezing) {
            [o takeFreezePhoto];
            return 1;
        }
        if (iosTouch_IsPhotoModeUp() || iosTouch_bWheelOpen) return 0;
        [o takePhotos];
        return iosTouch_tCameraAsked != 0;
    case IOSTOUCH_CAM_SELFIE:
        if (iosTouch_bWheelOpen) return 0;
        [o startSelfie];
        return iosTouch_selfieStage != IOSTOUCH_SELFIE_NONE;
    case IOSTOUCH_CAM_FREEZE:
        if (iosTouch_bFreezing) {
            [o endFreeze];
            return 1;
        }
        if (iosTouch_bWheelOpen) return 0;
        [o startFreeze];
        return iosTouch_bFreezing;
    case IOSTOUCH_CAM_FREEZE_END:
        if (!iosTouch_bFreezing) return 0;
        [o endFreeze];
        return 1;
    default:
        return 0;
    }
}

void iosTouch_SetFpsShown(int bShow)
{
    if (iosTouch_pOverlay) [iosTouch_pOverlay setShowFps:bShow];
    else iosTouch_bShowFps = bShow != 0;
}

// Called once per scancode each time the game reads the keyboard. Held
// buttons report down for as long as they're held; a queued one-off press is
// reported down for IOSTOUCH_PULSE_READS reads and then up for one, so the
// game sees each queued press as its own key press.
int iosTouch_IsScancodeDown(int scancode)
{
    if (scancode < 0 || scancode >= IOSTOUCH_NUM_SCANCODES) return 0;
    if (!iosTouch_pOverlay || iosTouch_pOverlay.hidden) return 0;

    int bHeld = iosTouch_aKeyDown[scancode];
    if (bHeld) {
        for (int i = 0; i < IOSTOUCH_MAX_TOUCHES; i++) {
            iosTouchSlot* s = &iosTouch_aSlots[i];
            if (s->touch && s->role == ROLE_BUTTON && iosTouch_aButtons[s->button].scancode == scancode)
                s->bSeen = 1;
        }
    }
    if (iosTouch_aPulseReads[scancode]) {
        if (--iosTouch_aPulseReads[scancode] == 0) iosTouch_aPulseGap[scancode] = 1;
        return 1;
    }
    if (iosTouch_aPulseGap[scancode]) {
        iosTouch_aPulseGap[scancode] = 0;
        return bHeld;
    }
    if (iosTouch_aPulseQueue[scancode]) {
        iosTouch_aPulseQueue[scancode]--;
        iosTouch_aPulseReads[scancode] = IOSTOUCH_PULSE_READS - 1;
        if (!iosTouch_aPulseReads[scancode]) iosTouch_aPulseGap[scancode] = 1;
        return 1;
    }
    return bHeld;
}

#endif // TARGET_IOS

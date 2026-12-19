// Added: entire file. The HUD's two corner gauges (the left one health and
// shields, the right one ammo, the Force and the battery) as the player puts
// them in MOVE BUTTONS' editor (iosTouch.m), and how strongly they show (the
// BUTTONS panel's HUD slider). Plain C, so it can be tested off the phone
// (tests/IOSHudGaugesTest.c).
//
// The overlay sets each gauge's move and size and the strength; the game
// (jkHud.c) reads them as it draws, every frame. Both work out where a gauge
// is drawn with iosHudGauge_Place, so the editor's outline and the game's
// drawing agree. A gauge only moves up and down: sideways it stays against
// its own screen edge, as the art was drawn to be (its straps end in a
// straight cut that only the edge hides). It is never lower than its normal
// place (clear of the home indicator), and its top is kept on screen. Its
// size grows from its outer bottom corner.
//
// The HUD's LOOK (the tray's HUD panel) is kept here too, so the game knows
// whether to draw the gauges: CLASSIC is the game's own corner gauges;
// SPLIT and STRIP are the overlay's pills (iosHudPills.m) instead, two in the
// bottom corners or one in the middle; NONE is neither. The pills are pieces
// of MOVE BUTTONS' editor as the gauges are (up and down, sized on their
// own), placed by the same iosHudGauge_Place: SPLIT's against their own
// screen edges, STRIP's kept in the middle. Their normal places and their
// insides (iosHudPill_Homes, iosHudPill_Layout) are worked out here too.

#ifndef _PLATFORM_IOS_IOSHUDGAUGES_H
#define _PLATFORM_IOS_IOSHUDGAUGES_H

#ifdef __cplusplus
extern "C" {
#endif

#define IOSHUDGAUGE_LEFT 0
#define IOSHUDGAUGE_RIGHT 1
#define IOSHUDGAUGE_PILL_LEFT 2   // SPLIT's left pill: health, shields
#define IOSHUDGAUGE_PILL_RIGHT 3  // SPLIT's right pill: ammo, the Force, the battery
#define IOSHUDGAUGE_PILL_STRIP 4  // STRIP's one pill in the middle: all of them
#define IOSHUDGAUGE_COUNT 5
#define IOSHUDGAUGE_NUM_PILLS 3   // (the pills: IOSHUDGAUGE_PILL_LEFT on)

// the HUD's looks (the numbers the other ports keep, iosTouchHud)
#define IOSHUDLOOK_SPLIT 0
#define IOSHUDLOOK_STRIP 1
#define IOSHUDLOOK_CLASSIC 2
#define IOSHUDLOOK_NONE 3
#define IOSHUDLOOK_COUNT 4
#define IOSHUDLOOK_DEFAULT IOSHUDLOOK_CLASSIC

// sizes, as the buttons' (IOSTouchLayout.h): 70% to 150%, 5% steps
#define IOSHUDGAUGE_SIZE_MIN 0.7f
#define IOSHUDGAUGE_SIZE_MAX 1.5f
#define IOSHUDGAUGE_SIZE_STEP 0.05f
// the strength: 20% to 100%, 5% steps (as OPACITY's)
#define IOSHUDGAUGE_OPACITY_MIN 0.2f
#define IOSHUDGAUGE_OPACITY_STEP 0.05f

// a rectangle in screen points
typedef struct {
	float	x0, y0, x1, y1;
} iosHudGaugeRect_t;

// The settings, as the overlay last set them (none set: in place, at size 1,
// at full strength). dy is the move in points (up is negative); size 1 is
// the normal size. Out-of-range values are kept in range as they are set.
void	iosHudGauge_Set( int side, float dy, float size );
float	iosHudGauge_Dy( int side );
float	iosHudGauge_Size( int side );
// how high a gauge's top may go (points from the screen's top: its safe area)
void	iosHudGauge_SetTop( float top );
float	iosHudGauge_Top( void );
void	iosHudGauge_SetOpacity( float opacity );
float	iosHudGauge_Opacity( void );

// The look (out of range: the default), and whether a piece is shown in it
// (the gauges in CLASSIC, SPLIT's two pills, STRIP's one)
void	iosHudGauge_SetLook( int look );
int		iosHudGauge_Look( void );
int		iosHudGauge_Shows( int piece );

// a size in range, on its step (NaN: 1)
float	iosHudGauge_StepSize( float size );
// a strength in range, on its step (NaN: 1)
float	iosHudGauge_StepOpacity( float opacity );

// Where a gauge whose normal place is home (as the game draws it unmoved,
// at its normal size) is drawn at size, moved by dy, its top kept no higher
// than top: against home's outer edge (left: its left, right: its right;
// STRIP's pill: its middle kept),
// its bottom home's moved by dy, no lower than home's and, if it fits, its
// top no higher than top. Returns the move it gets (0 for a home with no
// size: out is then home).
float	iosHudGauge_Place( int side, const iosHudGaugeRect_t *home, float size, float dy, float top,
						   iosHudGaugeRect_t *out );

// ---- the pills (SPLIT, STRIP)
//
// Their insides in the units of the approved mockup (its pixels, a pill
// IOSHUDPILL_UNITS high): what is where, left to right. A number is numW
// wide (three digits, in the font chosen); the rest is fixed. Left pill:
// the red cross, health | the shield, shields. Right pill: ammo | the Force
// (its badge and bar over the battery's glyph and marks). STRIP: all four.
// SPLIT's two pills come out the same width.
#define IOSHUDPILL_UNITS 75.0f
enum {
	IOSHUDPILL_CROSS = 0,	// the red cross (24 wide)
	IOSHUDPILL_HEALTH,		// health's number
	IOSHUDPILL_DIV_HS,		// a divider (36 wide, its line in the middle)
	IOSHUDPILL_SHIELDICON,	// the green shield (22)
	IOSHUDPILL_SHIELDS,		// the shields' number
	IOSHUDPILL_DIV_SA,		// (STRIP only)
	IOSHUDPILL_AMMO,		// the ammo's number
	IOSHUDPILL_DIV_AF,
	IOSHUDPILL_FORCE,		// the Force and the battery, two rows
	IOSHUDPILL_NUM_PARTS
};
typedef struct {
	float	x[IOSHUDPILL_NUM_PARTS];	// where each starts (-1: not in this pill)
	float	w[IOSHUDPILL_NUM_PARTS];	// how wide
	float	width;						// the whole pill's
} iosHudPillLayout_t;
// piece: IOSHUDGAUGE_PILL_*. Returns 0 for anything else (out cleared).
int		iosHudPill_Layout( int piece, float numW, iosHudPillLayout_t *out );

// how high a pill is on a screen this many points high (the mockup's 40 pt
// on a 393 pt high phone, scaled with the height, 0.8-1.25x)
float	iosHudPill_Height( float screenH );

// The pills' normal places on a W x H point screen with these safe-area
// insets, numW as for iosHudPill_Layout: out[0] SPLIT's left, out[1] its
// right, out[2] STRIP's. The bottoms 16.3 pt above the screen's bottom (8
// with no home indicator), the sides 2.4 pt inside the HUD's frame (clear
// of the screen's rounded corners), as the other ports' pills.
void	iosHudPill_Homes( float W, float H, float inLeft, float inTop, float inRight, float inBottom, float numW,
						  iosHudGaugeRect_t out[IOSHUDGAUGE_NUM_PILLS] );

#ifdef __cplusplus
}
#endif

#endif // _PLATFORM_IOS_IOSHUDGAUGES_H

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

#ifndef _PLATFORM_IOS_IOSHUDGAUGES_H
#define _PLATFORM_IOS_IOSHUDGAUGES_H

#ifdef __cplusplus
extern "C" {
#endif

#define IOSHUDGAUGE_LEFT 0
#define IOSHUDGAUGE_RIGHT 1
#define IOSHUDGAUGE_COUNT 2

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

// a size in range, on its step (NaN: 1)
float	iosHudGauge_StepSize( float size );
// a strength in range, on its step (NaN: 1)
float	iosHudGauge_StepOpacity( float opacity );

// Where a gauge whose normal place is home (as the game draws it unmoved,
// at its normal size) is drawn at size, moved by dy, its top kept no higher
// than top: against home's outer edge (left: its left, right: its right),
// its bottom home's moved by dy, no lower than home's and, if it fits, its
// top no higher than top. Returns the move it gets (0 for a home with no
// size: out is then home).
float	iosHudGauge_Place( int side, const iosHudGaugeRect_t *home, float size, float dy, float top,
						   iosHudGaugeRect_t *out );

#ifdef __cplusplus
}
#endif

#endif // _PLATFORM_IOS_IOSHUDGAUGES_H

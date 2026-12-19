// Added: entire file. The HUD's pills (the tray's HUD panel: LOOK SPLIT or
// STRIP), drawn by the touch overlay in place of the game's corner gauges:
// dark rounded pills with health and shields, the ammo, the Force and the
// battery, in the approved mockups' look (seven-segment DIGITAL digits or a
// MODERN bold sans). Plain C calls into iosHudPills.m (UIKit, ARC); where
// they go and how big comes from iosHudGauges.c (iosHudPill_Homes and
// iosHudGauge_Place), what they show from the game (iosGame_GetHud).

#ifndef _PLATFORM_IOS_IOSHUDPILLS_H
#define _PLATFORM_IOS_IOSHUDPILLS_H

#include "Enhanced/iosGame.h"

#ifdef __cplusplus
extern "C" {
#endif

#define IOSHUDPILLS_FONT_DIGITAL 0
#define IOSHUDPILLS_FONT_MODERN 1

// The pills' views made, in parentView (a UIView*) under belowView, hidden
// until placed. Once; again moves them to a new parent.
void	iosHudPills_Attach( void *parentView, void *belowView );

// The numbers' font (IOSHUDPILLS_FONT_*), and how wide a three digit number
// is in it, in iosHudPill_Layout's units
void	iosHudPills_SetFont( int font );
int		iosHudPills_Font( void );
float	iosHudPills_NumberWidth( int font );

// A pill (IOSHUDGAUGE_PILL_*) at this rectangle (the overlay's points, the
// pill's own outline: what is around it, its shadow, is drawn past it), shown
// or not
void	iosHudPills_Place( int piece, float x0, float y0, float x1, float y1, int bShown );

// What they show, and how strongly (the HUD's opacity), each frame: drawn
// again only when something they show changes
void	iosHudPills_Update( const iosGameHud *pHud, float alpha );

// A shown pill's rectangle with what is drawn round it (for the game
// controller's mask), 0 if it isn't shown
int		iosHudPills_ShownRect( int piece, float *pX0, float *pY0, float *pX1, float *pY1 );

// Left out of a drawing of the overlay a moment (CAMERA's HUD+BTNS photo:
// they are in its frame already, iosCapture_pfnDrawOverHud)
void	iosHudPills_HideForPhoto( int bHide );

#ifdef __cplusplus
}
#endif

#endif // _PLATFORM_IOS_IOSHUDPILLS_H

// Added: entire file. See iosHudGauges.h.

#include "iosHudGauges.h"

#include <math.h>

static float iosHudGauge_aDy[IOSHUDGAUGE_COUNT];
static float iosHudGauge_aSize[IOSHUDGAUGE_COUNT] = { 1.0f, 1.0f };
static float iosHudGauge_top = 0.0f;
static float iosHudGauge_opacity = 1.0f;

static int iosHudGauge_Side( int side )
{
	return side >= 0 && side < IOSHUDGAUGE_COUNT;
}

float iosHudGauge_StepSize( float size )
{
	if ( size != size ) return 1.0f;
	if ( size < IOSHUDGAUGE_SIZE_MIN ) size = IOSHUDGAUGE_SIZE_MIN;
	if ( size > IOSHUDGAUGE_SIZE_MAX ) size = IOSHUDGAUGE_SIZE_MAX;
	return roundf( size / IOSHUDGAUGE_SIZE_STEP ) * IOSHUDGAUGE_SIZE_STEP;
}

float iosHudGauge_StepOpacity( float opacity )
{
	if ( opacity != opacity ) return 1.0f;
	if ( opacity < IOSHUDGAUGE_OPACITY_MIN ) opacity = IOSHUDGAUGE_OPACITY_MIN;
	if ( opacity > 1.0f ) opacity = 1.0f;
	return roundf( opacity / IOSHUDGAUGE_OPACITY_STEP ) * IOSHUDGAUGE_OPACITY_STEP;
}

void iosHudGauge_Set( int side, float dy, float size )
{
	if ( !iosHudGauge_Side( side ) ) return;
	// (never down: below its normal place is the home indicator's)
	iosHudGauge_aDy[side] = ( dy != dy || dy > 0.0f ) ? 0.0f : dy;
	iosHudGauge_aSize[side] = iosHudGauge_StepSize( size );
}

float iosHudGauge_Dy( int side )
{
	return iosHudGauge_Side( side ) ? iosHudGauge_aDy[side] : 0.0f;
}

float iosHudGauge_Size( int side )
{
	return iosHudGauge_Side( side ) ? iosHudGauge_aSize[side] : 1.0f;
}

void iosHudGauge_SetTop( float top )
{
	iosHudGauge_top = ( top != top || top < 0.0f ) ? 0.0f : top;
}

float iosHudGauge_Top( void )
{
	return iosHudGauge_top;
}

void iosHudGauge_SetOpacity( float opacity )
{
	iosHudGauge_opacity = iosHudGauge_StepOpacity( opacity );
}

float iosHudGauge_Opacity( void )
{
	return iosHudGauge_opacity;
}

float iosHudGauge_Place( int side, const iosHudGaugeRect_t *home, float size, float dy, float top,
						 iosHudGaugeRect_t *out )
{
	if ( !home || !out ) return 0.0f;
	*out = *home;
	const float w = home->x1 - home->x0, h = home->y1 - home->y0;
	if ( !( w > 0.0f ) || !( h > 0.0f ) ) return 0.0f;
	const float s = iosHudGauge_StepSize( size );
	const float gw = w * s, gh = h * s;
	if ( dy != dy ) dy = 0.0f;
	if ( top != top ) top = 0.0f;
	// (its top no higher than top; then never lower than home, which wins
	// for one too tall to fit)
	const float dyMin = top + gh - home->y1;
	if ( dy < dyMin ) dy = dyMin;
	if ( dy > 0.0f ) dy = 0.0f;
	out->y1 = home->y1 + dy;
	out->y0 = out->y1 - gh;
	if ( side == IOSHUDGAUGE_RIGHT ) {
		out->x1 = home->x1;
		out->x0 = home->x1 - gw;
	} else {
		out->x0 = home->x0;
		out->x1 = home->x0 + gw;
	}
	return dy;
}

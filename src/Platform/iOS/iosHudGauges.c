// Added: entire file. See iosHudGauges.h.

#include "iosHudGauges.h"

#include <math.h>

static float iosHudGauge_aDy[IOSHUDGAUGE_COUNT];
static float iosHudGauge_aSize[IOSHUDGAUGE_COUNT] = { 1.0f, 1.0f, 1.0f, 1.0f, 1.0f };
static float iosHudGauge_top = 0.0f;
static float iosHudGauge_opacity = 1.0f;
static int iosHudGauge_look = IOSHUDLOOK_DEFAULT;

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

void iosHudGauge_SetLook( int look )
{
	iosHudGauge_look = ( look >= 0 && look < IOSHUDLOOK_COUNT ) ? look : IOSHUDLOOK_DEFAULT;
}

int iosHudGauge_Look( void )
{
	return iosHudGauge_look;
}

int iosHudGauge_Shows( int piece )
{
	switch ( piece ) {
	case IOSHUDGAUGE_LEFT:
	case IOSHUDGAUGE_RIGHT:			return iosHudGauge_look == IOSHUDLOOK_CLASSIC;
	case IOSHUDGAUGE_PILL_LEFT:
	case IOSHUDGAUGE_PILL_RIGHT:	return iosHudGauge_look == IOSHUDLOOK_SPLIT;
	case IOSHUDGAUGE_PILL_STRIP:	return iosHudGauge_look == IOSHUDLOOK_STRIP;
	default:						return 0;
	}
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
	if ( side == IOSHUDGAUGE_RIGHT || side == IOSHUDGAUGE_PILL_RIGHT ) {
		out->x1 = home->x1;
		out->x0 = home->x1 - gw;
	} else if ( side == IOSHUDGAUGE_PILL_STRIP ) {
		const float mid = ( home->x0 + home->x1 ) * 0.5f;
		out->x0 = mid - gw * 0.5f;
		out->x1 = mid + gw * 0.5f;
	} else {
		out->x0 = home->x0;
		out->x1 = home->x0 + gw;
	}
	return dy;
}

// ---- the pills

// (the mockup's measures, in its pixels)
#define PILL_PAD 24.0f		// each end, inside the pill's round
#define PILL_CROSS 24.0f
#define PILL_SHIELD 22.0f
#define PILL_ICON_GAP 12.0f
#define PILL_DIV 36.0f
#define PILL_FORCE_MIN 100.0f
#define PILL_FORCE_STRIP 110.0f

int iosHudPill_Layout( int piece, float numW, iosHudPillLayout_t *out )
{
	if ( !out ) return 0;
	for ( int i = 0; i < IOSHUDPILL_NUM_PARTS; i++ ) {
		out->x[i] = -1.0f;
		out->w[i] = 0.0f;
	}
	out->width = 0.0f;
	if ( piece < IOSHUDGAUGE_PILL_LEFT || piece > IOSHUDGAUGE_PILL_STRIP ) return 0;
	if ( !( numW > 0.0f ) ) numW = 0.0f;
	float x = PILL_PAD;
#define PUT( part, wide ) do { out->x[part] = x; out->w[part] = ( wide ); x += ( wide ); } while ( 0 )
	if ( piece != IOSHUDGAUGE_PILL_RIGHT ) {
		PUT( IOSHUDPILL_CROSS, PILL_CROSS );
		x += PILL_ICON_GAP;
		PUT( IOSHUDPILL_HEALTH, numW );
		PUT( IOSHUDPILL_DIV_HS, PILL_DIV );
		PUT( IOSHUDPILL_SHIELDICON, PILL_SHIELD );
		x += PILL_ICON_GAP;
		PUT( IOSHUDPILL_SHIELDS, numW );
	}
	if ( piece == IOSHUDGAUGE_PILL_STRIP ) PUT( IOSHUDPILL_DIV_SA, PILL_DIV );
	if ( piece != IOSHUDGAUGE_PILL_LEFT ) {
		// (SPLIT's right pill as wide as its left one: the Force's rows take
		// what the ammo leaves)
		const float leftInside = PILL_CROSS + PILL_ICON_GAP + PILL_DIV + PILL_SHIELD + PILL_ICON_GAP + 2.0f * numW;
		float force = leftInside - numW - PILL_DIV;
		if ( force < PILL_FORCE_MIN ) force = PILL_FORCE_MIN;
		if ( piece == IOSHUDGAUGE_PILL_STRIP ) force = PILL_FORCE_STRIP;
		PUT( IOSHUDPILL_AMMO, numW );
		PUT( IOSHUDPILL_DIV_AF, PILL_DIV );
		PUT( IOSHUDPILL_FORCE, force );
	}
#undef PUT
	out->width = x + PILL_PAD;
	return 1;
}

float iosHudPill_Height( float screenH )
{
	float k = ( screenH == screenH && screenH > 0.0f ) ? screenH / 393.0f : 1.0f;
	if ( k < 0.8f ) k = 0.8f;
	if ( k > 1.25f ) k = 1.25f;
	return 40.0f * k;
}

void iosHudPill_Homes( float W, float H, float inLeft, float inTop, float inRight, float inBottom, float numW,
					   iosHudGaugeRect_t out[IOSHUDGAUGE_NUM_PILLS] )
{
	if ( !out ) return;
	// The HUD's frame, as the other ports': its corners 2 pt inside the
	// screen's rounded ones (a 45 degree diagonal in from the largest inset);
	// on a notched phone the notch's side 22 pt less
	if ( !( inLeft >= 0.0f ) ) inLeft = 0.0f;
	if ( !( inTop >= 0.0f ) ) inTop = 0.0f;
	if ( !( inRight >= 0.0f ) ) inRight = 0.0f;
	if ( !( inBottom >= 0.0f ) ) inBottom = 0.0f;
	float R = inLeft > inRight ? inLeft : inRight;
	if ( inTop > R ) R = inTop;
	if ( inBottom > R ) R = inBottom;
	const float c = R > 2.0f ? R - ( R - 2.0f ) / sqrtf( 2.0f ) : 0.0f;
	const float sideIn = inLeft > inRight ? inLeft : inRight;
	float side = c;
	if ( sideIn >= 40.0f && sideIn < 55.0f && sideIn - 22.0f > c ) side = sideIn - 22.0f;
	float left = side + 2.4f, right = W - side - 2.4f;
	if ( left < 10.0f ) left = 10.0f;
	if ( right > W - 10.0f ) right = W - 10.0f;
	const float h = iosHudPill_Height( H );
	const float u = h / IOSHUDPILL_UNITS;
	const float bottom = H - ( inBottom > 0.0f ? 16.3f : 8.0f );
	iosHudPillLayout_t lay;
	for ( int k = 0; k < IOSHUDGAUGE_NUM_PILLS; k++ ) {
		const int piece = IOSHUDGAUGE_PILL_LEFT + k;
		iosHudPill_Layout( piece, numW, &lay );
		const float w = lay.width * u;
		out[k].y1 = bottom;
		out[k].y0 = bottom - h;
		if ( piece == IOSHUDGAUGE_PILL_LEFT ) {
			out[k].x0 = left;
			out[k].x1 = left + w;
		} else if ( piece == IOSHUDGAUGE_PILL_RIGHT ) {
			out[k].x1 = right;
			out[k].x0 = right - w;
		} else {
			out[k].x0 = W * 0.5f - w * 0.5f;
			out[k].x1 = W * 0.5f + w * 0.5f;
		}
	}
}

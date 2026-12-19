/*
 * Added: tests for the HUD gauges' plain C part (src/Platform/iOS/iosHudGauges.c):
 * where MOVE BUTTONS' editor and the game put the two corner gauges, and the
 * HUD's look and its pills (SPLIT, STRIP): their insides and places.
 *
 *   cc -std=c99 -Wall -Wextra -Werror -O2 -I src/Platform/iOS src/Platform/iOS/iosHudGauges.c \
 *      src/Platform/iOS/tests/IOSHudGaugesTest.c -lm -o /tmp/gaugetest && /tmp/gaugetest
 *
 * (from the repository's top). Prints each failed check and exits 1 if any fails.
 */

#include "iosHudGauges.h"

#include <math.h>
#include <stdio.h>

static int failures, checks;

#define CHECK(cond, ...) do { \
	checks++; \
	if (!(cond)) { failures++; printf("FAIL %s:%d: ", __FILE__, __LINE__); printf(__VA_ARGS__); printf("\n"); } \
} while (0)

#define NEAR(a, b) (fabsf((a) - (b)) < 0.01f)

// an 852 x 393 phone: the gauges about 100 pt square, lifted 21 pt
static const iosHudGaugeRect_t homeL = { 0.0f, 272.0f, 98.0f, 372.0f };
static const iosHudGaugeRect_t homeR = { 750.0f, 274.0f, 852.0f, 372.0f };

static void TestUnmoved(void)
{
	iosHudGaugeRect_t r;
	float dy = iosHudGauge_Place(IOSHUDGAUGE_LEFT, &homeL, 1.0f, 0.0f, 0.0f, &r);
	CHECK(dy == 0.0f && r.x0 == homeL.x0 && r.y0 == homeL.y0 && r.x1 == homeL.x1 && r.y1 == homeL.y1,
		  "unmoved at size 1 is exactly home");
	dy = iosHudGauge_Place(IOSHUDGAUGE_RIGHT, &homeR, 1.0f, 0.0f, 0.0f, &r);
	CHECK(dy == 0.0f && r.x0 == homeR.x0 && r.y1 == homeR.y1, "the right one too");
}

static void TestSize(void)
{
	iosHudGaugeRect_t r;
	iosHudGauge_Place(IOSHUDGAUGE_LEFT, &homeL, 1.5f, 0.0f, 0.0f, &r);
	CHECK(NEAR(r.x0, 0.0f) && NEAR(r.x1, 147.0f), "left: grows from the left edge (%g..%g)", r.x0, r.x1);
	CHECK(NEAR(r.y1, 372.0f) && NEAR(r.y0, 222.0f), "left: grows up from its bottom (%g..%g)", r.y0, r.y1);
	iosHudGauge_Place(IOSHUDGAUGE_RIGHT, &homeR, 0.7f, 0.0f, 0.0f, &r);
	CHECK(NEAR(r.x1, 852.0f) && NEAR(r.x0, 852.0f - 102.0f * 0.7f), "right: shrinks into the right edge (%g..%g)", r.x0, r.x1);
	CHECK(NEAR(r.y1, 372.0f), "right: its bottom stays");
	iosHudGauge_Place(IOSHUDGAUGE_LEFT, &homeL, 3.0f, 0.0f, 0.0f, &r);
	CHECK(NEAR(r.y1 - r.y0, 150.0f), "a size past 150%% is kept at 150%%");
	iosHudGauge_Place(IOSHUDGAUGE_LEFT, &homeL, 0.1f, 0.0f, 0.0f, &r);
	CHECK(NEAR(r.y1 - r.y0, 70.0f), "below 70%% is kept at 70%%");
	iosHudGauge_Place(IOSHUDGAUGE_LEFT, &homeL, NAN, 0.0f, 0.0f, &r);
	CHECK(NEAR(r.y1 - r.y0, 100.0f), "NaN is the normal size");
}

static void TestMove(void)
{
	iosHudGaugeRect_t r;
	float dy = iosHudGauge_Place(IOSHUDGAUGE_LEFT, &homeL, 1.0f, -100.0f, 0.0f, &r);
	CHECK(NEAR(dy, -100.0f) && NEAR(r.y0, 172.0f) && NEAR(r.x0, 0.0f), "moved up 100 (%g)", dy);
	dy = iosHudGauge_Place(IOSHUDGAUGE_LEFT, &homeL, 1.0f, 40.0f, 0.0f, &r);
	CHECK(dy == 0.0f && NEAR(r.y1, 372.0f), "never below its normal place (%g)", dy);
	dy = iosHudGauge_Place(IOSHUDGAUGE_RIGHT, &homeR, 1.0f, -1000.0f, 0.0f, &r);
	CHECK(NEAR(r.y0, 0.0f) && NEAR(dy, -274.0f), "kept on screen at the top (%g, %g)", r.y0, dy);
	dy = iosHudGauge_Place(IOSHUDGAUGE_RIGHT, &homeR, 1.5f, -1000.0f, 10.0f, &r);
	CHECK(NEAR(r.y0, 10.0f) && NEAR(r.y1 - r.y0, 147.0f), "at its size, its top at the top given (%g)", r.y0);
	// one too tall to fit: its normal place wins (never lower), its top as high as it goes
	const iosHudGaugeRect_t tall = { 0.0f, 50.0f, 100.0f, 372.0f };
	dy = iosHudGauge_Place(IOSHUDGAUGE_LEFT, &tall, 1.5f, -50.0f, 0.0f, &r);
	CHECK(dy == 0.0f && NEAR(r.y1, 372.0f), "too tall: not moved down (%g)", dy);
	dy = iosHudGauge_Place(IOSHUDGAUGE_LEFT, &homeL, 1.0f, NAN, 0.0f, &r);
	CHECK(dy == 0.0f, "NaN: no move");
	const iosHudGaugeRect_t none = { 0, 0, 0, 0 };
	dy = iosHudGauge_Place(IOSHUDGAUGE_LEFT, &none, 1.2f, -20.0f, 0.0f, &r);
	CHECK(dy == 0.0f && r.x1 == 0.0f && r.y1 == 0.0f, "no gauge: left as it is");
}

static void TestSettings(void)
{
	CHECK(iosHudGauge_Dy(IOSHUDGAUGE_LEFT) == 0.0f && iosHudGauge_Size(IOSHUDGAUGE_RIGHT) == 1.0f
		  && iosHudGauge_Opacity() == 1.0f, "nothing set: in place, normal size, full strength");
	iosHudGauge_Set(IOSHUDGAUGE_LEFT, -30.0f, 1.23f);
	CHECK(NEAR(iosHudGauge_Dy(IOSHUDGAUGE_LEFT), -30.0f) && NEAR(iosHudGauge_Size(IOSHUDGAUGE_LEFT), 1.25f),
		  "kept, the size on its step (%g)", iosHudGauge_Size(IOSHUDGAUGE_LEFT));
	CHECK(iosHudGauge_Size(IOSHUDGAUGE_RIGHT) == 1.0f, "each gauge on its own");
	iosHudGauge_Set(IOSHUDGAUGE_RIGHT, 12.0f, 9.0f);
	CHECK(iosHudGauge_Dy(IOSHUDGAUGE_RIGHT) == 0.0f && NEAR(iosHudGauge_Size(IOSHUDGAUGE_RIGHT), 1.5f), "down and too big: kept in range");
	iosHudGauge_Set(5, -10.0f, 1.0f);
	CHECK(iosHudGauge_Dy(5) == 0.0f && iosHudGauge_Size(-1) == 1.0f, "no such gauge");
	iosHudGauge_SetOpacity(0.43f);
	CHECK(NEAR(iosHudGauge_Opacity(), 0.45f), "the strength on its step (%g)", iosHudGauge_Opacity());
	iosHudGauge_SetOpacity(0.0f);
	CHECK(NEAR(iosHudGauge_Opacity(), 0.2f), "never below 20%%");
	iosHudGauge_SetOpacity(NAN);
	CHECK(iosHudGauge_Opacity() == 1.0f, "NaN: full");
	iosHudGauge_SetTop(-3.0f);
	CHECK(iosHudGauge_Top() == 0.0f, "the top on screen");
	iosHudGauge_SetTop(24.0f);
	CHECK(iosHudGauge_Top() == 24.0f, "the top kept");
}

static void TestLook(void)
{
	CHECK(iosHudGauge_Look() == IOSHUDLOOK_CLASSIC, "CLASSIC by default (the game's gauges)");
	CHECK(iosHudGauge_Shows(IOSHUDGAUGE_LEFT) && iosHudGauge_Shows(IOSHUDGAUGE_RIGHT) && !iosHudGauge_Shows(IOSHUDGAUGE_PILL_LEFT)
		  && !iosHudGauge_Shows(IOSHUDGAUGE_PILL_STRIP), "CLASSIC: the gauges only");
	iosHudGauge_SetLook(IOSHUDLOOK_SPLIT);
	CHECK(!iosHudGauge_Shows(IOSHUDGAUGE_LEFT) && iosHudGauge_Shows(IOSHUDGAUGE_PILL_LEFT) && iosHudGauge_Shows(IOSHUDGAUGE_PILL_RIGHT)
		  && !iosHudGauge_Shows(IOSHUDGAUGE_PILL_STRIP), "SPLIT: its two pills");
	iosHudGauge_SetLook(IOSHUDLOOK_STRIP);
	CHECK(iosHudGauge_Shows(IOSHUDGAUGE_PILL_STRIP) && !iosHudGauge_Shows(IOSHUDGAUGE_PILL_RIGHT) && !iosHudGauge_Shows(IOSHUDGAUGE_RIGHT),
		  "STRIP: its one pill");
	iosHudGauge_SetLook(IOSHUDLOOK_NONE);
	int any = 0;
	for (int k = -1; k <= IOSHUDGAUGE_COUNT; k++) any |= iosHudGauge_Shows(k);
	CHECK(!any, "NONE: nothing");
	iosHudGauge_SetLook(7);
	CHECK(iosHudGauge_Look() == IOSHUDLOOK_CLASSIC, "out of range: the default");
}

static void TestPillLayout(void)
{
	iosHudPillLayout_t l, r, s;
	const float n = 58.8f; // (three seven-segment digits, as the mockup's)
	CHECK(iosHudPill_Layout(IOSHUDGAUGE_PILL_LEFT, n, &l) && iosHudPill_Layout(IOSHUDGAUGE_PILL_RIGHT, n, &r)
		  && iosHudPill_Layout(IOSHUDGAUGE_PILL_STRIP, n, &s), "the three pills");
	CHECK(NEAR(l.width, 154.0f + 2.0f * n), "the left pill as the mockup's (%g)", l.width);
	CHECK(NEAR(l.width, r.width), "SPLIT's two the same width (%g, %g)", l.width, r.width);
	CHECK(l.x[IOSHUDPILL_AMMO] < 0.0f && l.x[IOSHUDPILL_FORCE] < 0.0f && r.x[IOSHUDPILL_CROSS] < 0.0f && r.x[IOSHUDPILL_DIV_SA] < 0.0f,
		  "each its own parts");
	CHECK(NEAR(l.x[IOSHUDPILL_CROSS], 24.0f) && NEAR(l.x[IOSHUDPILL_HEALTH], 60.0f) && NEAR(l.x[IOSHUDPILL_SHIELDICON], 96.0f + n),
		  "left to right, with the mockup's gaps");
	CHECK(NEAR(r.x[IOSHUDPILL_AMMO], 24.0f) && NEAR(r.x[IOSHUDPILL_FORCE] + r.w[IOSHUDPILL_FORCE] + 24.0f, r.width),
		  "the right pill: the Force's rows to its end");
	CHECK(NEAR(s.w[IOSHUDPILL_FORCE], 110.0f) && NEAR(s.width, 336.0f + 3.0f * n) && s.x[IOSHUDPILL_DIV_SA] > s.x[IOSHUDPILL_SHIELDS],
		  "STRIP: all four in a row (%g)", s.width);
	iosHudPill_Layout(IOSHUDGAUGE_PILL_RIGHT, 10.0f, &r);
	CHECK(NEAR(r.w[IOSHUDPILL_FORCE], 100.0f), "narrow numbers: the Force's rows at least 100");
	CHECK(!iosHudPill_Layout(IOSHUDGAUGE_LEFT, n, &l) && l.width == 0.0f && l.x[0] < 0.0f, "not a pill");
}

static void TestPillHomes(void)
{
	iosHudGaugeRect_t h[IOSHUDGAUGE_NUM_PILLS];
	CHECK(NEAR(iosHudPill_Height(393.0f), 40.0f) && NEAR(iosHudPill_Height(100.0f), 32.0f) && NEAR(iosHudPill_Height(2000.0f), 50.0f),
		  "40 pt high on a 393 pt phone, scaled 0.8-1.25x");
	// an 852 x 393 phone (side insets 59, the home indicator's 21)
	iosHudPill_Homes(852.0f, 393.0f, 59.0f, 0.0f, 59.0f, 21.0f, 58.8f, h);
	const float c = 59.0f - 57.0f / sqrtf(2.0f);
	CHECK(NEAR(h[0].x0, c + 2.4f) && NEAR(h[1].x1, 852.0f - c - 2.4f), "inside the frame's rounded corners (%g)", h[0].x0);
	CHECK(NEAR(h[0].y1, 393.0f - 16.3f) && NEAR(h[0].y1 - h[0].y0, 40.0f) && NEAR(h[2].y1, h[0].y1), "16.3 pt up, 40 high");
	CHECK(NEAR(h[0].x1 - h[0].x0, h[1].x1 - h[1].x0), "the same width");
	CHECK(NEAR(h[2].x0 + h[2].x1, 852.0f), "STRIP's in the middle");
	// a notched phone's 47 pt sides: 22 less; no home indicator: 8 pt up
	iosHudPill_Homes(844.0f, 390.0f, 47.0f, 0.0f, 47.0f, 0.0f, 58.8f, h);
	CHECK(NEAR(h[0].x0, 25.0f + 2.4f) && NEAR(h[0].y1, 382.0f), "notch: %g, %g", h[0].x0, h[0].y1);
	// a phone with no insets: 10 pt from the edge at least
	iosHudPill_Homes(667.0f, 375.0f, 0.0f, 0.0f, 0.0f, 0.0f, 58.8f, h);
	CHECK(NEAR(h[0].x0, 10.0f) && NEAR(h[1].x1, 657.0f), "no insets: %g", h[0].x0);
}

static void TestPillPlace(void)
{
	const iosHudGaugeRect_t strip = { 300.0f, 337.0f, 552.0f, 377.0f };
	iosHudGaugeRect_t r;
	iosHudGauge_Place(IOSHUDGAUGE_PILL_STRIP, &strip, 1.5f, -20.0f, 0.0f, &r);
	CHECK(NEAR(r.x0 + r.x1, 852.0f) && NEAR(r.x1 - r.x0, 378.0f) && NEAR(r.y1, 357.0f) && NEAR(r.y1 - r.y0, 60.0f),
		  "STRIP's grows from its middle (%g..%g)", r.x0, r.x1);
	const iosHudGaugeRect_t right = { 690.0f, 337.0f, 830.0f, 377.0f };
	iosHudGauge_Place(IOSHUDGAUGE_PILL_RIGHT, &right, 0.7f, 10.0f, 0.0f, &r);
	CHECK(NEAR(r.x1, 830.0f) && NEAR(r.y1, 377.0f) && NEAR(r.x1 - r.x0, 98.0f), "the right pill into its edge, never lower");
	iosHudGauge_Set(IOSHUDGAUGE_PILL_STRIP, -12.0f, 1.31f);
	CHECK(NEAR(iosHudGauge_Dy(IOSHUDGAUGE_PILL_STRIP), -12.0f) && NEAR(iosHudGauge_Size(IOSHUDGAUGE_PILL_STRIP), 1.3f),
		  "kept as the gauges' are");
}

int main(void)
{
	TestUnmoved();
	TestSize();
	TestMove();
	TestSettings();
	TestLook();
	TestPillLayout();
	TestPillHomes();
	TestPillPlace();
	printf("%d checks, %d failed\n", checks, failures);
	return failures ? 1 : 0;
}

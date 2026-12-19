/*
 * Added: tests for the HUD gauges' plain C part (src/Platform/iOS/iosHudGauges.c):
 * where MOVE BUTTONS' editor and the game put the two corner gauges.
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

int main(void)
{
	TestUnmoved();
	TestSize();
	TestMove();
	TestSettings();
	printf("%d checks, %d failed\n", checks, failures);
	return failures ? 1 : 0;
}

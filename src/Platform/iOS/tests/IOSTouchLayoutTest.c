/*
 * Added: tests for MOVE BUTTONS' plain C part (src/Platform/iOS/IOSTouchLayout.c,
 * the same in every port), off the phone, with Jedi Knight's button names:
 *
 *   cc -std=c99 -Wall -Wextra -Werror -O2 -I src/Platform/iOS src/Platform/iOS/IOSTouchLayout.c \
 *      src/Platform/iOS/tests/IOSTouchLayoutTest.c -lm -o /tmp/layouttest && /tmp/layouttest
 *
 * (from the repository's top). Prints each failed check and exits 1 if any fails.
 */

#include "IOSTouchLayout.h"

#include <math.h>
#include <stdio.h>
#include <string.h>

static int failures, checks;

#define CHECK(cond, ...) do { \
	checks++; \
	if (!(cond)) { failures++; printf("FAIL %s:%d: ", __FILE__, __LINE__); printf(__VA_ARGS__); printf("\n"); } \
} while (0)

// an iPhone 14 Pro-ish screen in landscape: 852 x 393, insets 59 / 59 / 0 / 21
static iosTouchArea_t Phone(void)
{
	iosTouchArea_t a = { 852.0f, 393.0f, 59.0f, 59.0f, 0.0f, 21.0f, 8.0f, 16.0f, 70.0f, 30.0f };
	return a;
}

static float Dist(const iosTouchCircle_t* a, const iosTouchCircle_t* b, float dx, float dy)
{
	return hypotf(a->x + dx - b->x, a->y + dy - b->y);
}

static void TestFits(void)
{
	iosTouchArea_t a = Phone();
	// FIRE where the layout puts it: 16 from the right edge, near the bottom
	iosTouchCircle_t fire = { 852.0f - 16.0f - 42.0f, 393.0f - 21.0f - 8.0f - 58.0f + 8.0f, 42.0f };
	CHECK(IOSTouchLayout_Fits(&fire, &a), "FIRE's normal place fits");
	// the top row's first button
	iosTouchCircle_t next = { 59.0f + 8.0f + 22.0f, 8.0f + 22.0f, 22.0f };
	CHECK(IOSTouchLayout_Fits(&next, &a), "NEXT WPN's normal place fits");
	// top left corner, past the safe area: no
	iosTouchCircle_t corner = { 16.0f + 22.0f, 8.0f + 22.0f, 22.0f };
	CHECK(!IOSTouchLayout_Fits(&corner, &a), "the top corner is kept clear");
	// level with the Dynamic Island at the edge: no
	iosTouchCircle_t island = { 16.0f + 22.0f, 393.0f * 0.5f, 22.0f };
	CHECK(!IOSTouchLayout_Fits(&island, &a), "the Dynamic Island's band is kept clear");
	// lower left, near the edge, out of the band: yes
	iosTouchCircle_t low = { 16.0f + 22.0f, 393.0f - 21.0f - 8.0f - 22.0f, 22.0f };
	CHECK(IOSTouchLayout_Fits(&low, &a), "low by the edge fits, as the FIRE cluster");
	// over the home indicator: no
	iosTouchCircle_t home = { 426.0f, 393.0f - 20.0f, 22.0f };
	CHECK(!IOSTouchLayout_Fits(&home, &a), "the home indicator is kept clear");
	// off the top: no
	iosTouchCircle_t up = { 426.0f, 10.0f, 22.0f };
	CHECK(!IOSTouchLayout_Fits(&up, &a), "the top margin is kept");
}

static void TestSettleClear(void)
{
	iosTouchArea_t a = Phone();
	// two buttons: dropping the first right onto the second moves it clear
	iosTouchCircle_t c[2] = { { 200.0f, 200.0f, 22.0f }, { 400.0f, 300.0f, 22.0f } };
	int moving[2] = { 1, 0 }, fixed[2] = { 0, 1 };
	float dx = 200.0f, dy = 100.0f;	// straight onto the second
	int ok = IOSTouchLayout_Settle(c, moving, fixed, 2, &a, IOSTOUCHLAYOUT_GAP, &dx, &dy);
	CHECK(ok, "room found next to the other");
	float d = Dist(&c[0], &c[1], dx, dy);
	CHECK(d >= 22.0f + 22.0f + IOSTOUCHLAYOUT_GAP - 0.05f, "at least 4 pt apart (%.2f)", d);
	CHECK(d <= 22.0f + 22.0f + IOSTOUCHLAYOUT_GAP + 2.5f, "and only just moved off (%.2f)", d);
	iosTouchCircle_t m = { c[0].x + dx, c[0].y + dy, c[0].r };
	CHECK(IOSTouchLayout_Fits(&m, &a), "still in the area");

	// a drop already clear stays exactly where it was
	dx = 50.0f; dy = 10.0f;
	ok = IOSTouchLayout_Settle(c, moving, fixed, 2, &a, IOSTOUCHLAYOUT_GAP, &dx, &dy);
	CHECK(ok && dx == 50.0f && dy == 10.0f, "a clear drop isn't moved (%.1f, %.1f)", dx, dy);
}

static void TestSettleArea(void)
{
	iosTouchArea_t a = Phone();
	// dropped off the bottom right: pulled back in, as near as can be
	iosTouchCircle_t c[1] = { { 400.0f, 200.0f, 30.0f } };
	int moving[1] = { 1 }, fixed[1] = { 0 };
	float dx = 600.0f, dy = 300.0f;
	IOSTouchLayout_Settle(c, moving, fixed, 1, &a, IOSTOUCHLAYOUT_GAP, &dx, &dy);
	iosTouchCircle_t m = { c[0].x + dx, c[0].y + dy, c[0].r };
	CHECK(IOSTouchLayout_Fits(&m, &a), "pulled back into the area (%.1f, %.1f)", m.x, m.y);
	CHECK(fabsf(m.x + m.r - (852.0f - 16.0f)) < 2.5f && fabsf(m.y + m.r - (393.0f - 29.0f)) < 2.5f,
		  "into the bottom right corner of it (%.1f, %.1f)", m.x, m.y);

	// a group (FIRE and an arc button) dragged left: all of it kept in
	iosTouchCircle_t g[3] = { { 700.0f, 300.0f, 42.0f }, { 585.0f, 300.0f, 30.0f }, { 100.0f, 100.0f, 22.0f } };
	int gm[3] = { 1, 1, 0 }, gf[3] = { 0, 0, 1 };
	dx = -640.0f; dy = 0.0f;
	IOSTouchLayout_Settle(g, gm, gf, 3, &a, IOSTOUCHLAYOUT_GAP, &dx, &dy);
	iosTouchCircle_t g0 = { g[0].x + dx, g[0].y + dy, g[0].r }, g1 = { g[1].x + dx, g[1].y + dy, g[1].r };
	CHECK(IOSTouchLayout_Fits(&g0, &a) && IOSTouchLayout_Fits(&g1, &a), "the whole group kept in");
	CHECK(fabsf(g1.x - g1.r - 16.0f) < 2.5f, "against the left edge (%.1f)", g1.x - g1.r);
	CHECK(fabsf((g0.x - g1.x) - 115.0f) < 0.01f, "the group keeps its shape");
}

static void TestSettleNoRoom(void)
{
	// a tiny screen with a button filling it: no room clear, but in the area
	iosTouchArea_t a = { 120.0f, 120.0f, 0, 0, 0, 0, 8.0f, 8.0f, 0.0f, 0.0f };
	iosTouchCircle_t c[2] = { { 60.0f, 60.0f, 20.0f }, { 60.0f, 60.0f, 40.0f } };
	int moving[2] = { 1, 0 }, fixed[2] = { 0, 1 };
	float dx = 0.0f, dy = 0.0f;
	int ok = IOSTouchLayout_Settle(c, moving, fixed, 2, &a, IOSTOUCHLAYOUT_GAP, &dx, &dy);
	iosTouchCircle_t m = { c[0].x + dx, c[0].y + dy, c[0].r };
	CHECK(!ok, "no room reported");
	CHECK(IOSTouchLayout_Fits(&m, &a), "but kept in the area");
}

static void TestText(void)
{
	static const char* const names[5] = { "FIRE", "JUMP", "", "NEXTWPN", "SAVE" };
	float dx[5] = { 12.34f, 0.0f, 5.0f, -100.0f, 0.0f }, dy[5] = { -30.0f, 0.0f, 5.0f, 0.04f, 0.0f };
	char text[256];
	int len = IOSTouchLayout_Format(names, 5, dx, dy, NULL, text, sizeof(text));
	CHECK(len > 0 && strcmp(text, "#:2;FIRE:12.3,-30.0;NEXTWPN:-100.0,0.0") == 0, "formatted: \"%s\"", text);

	float px[5], py[5];
	int v = IOSTouchLayout_Parse(text, names, 5, px, py, NULL, NULL);
	CHECK(v == IOSTOUCHLAYOUT_VERSION, "today's text read as version 2 (%d)", v);
	CHECK(fabsf(px[0] - 12.3f) < 0.001f && fabsf(py[0] + 30.0f) < 0.001f, "FIRE read back");
	CHECK(px[1] == 0.0f && py[1] == 0.0f && px[2] == 0.0f && px[4] == 0.0f, "the others zero");
	CHECK(fabsf(px[3] + 100.0f) < 0.001f && py[3] == 0.0f, "NEXTWPN read back");

	// nothing moved: empty
	float zx[5] = { 0 }, zy[5] = { 0 };
	len = IOSTouchLayout_Format(names, 5, zx, zy, NULL, text, sizeof(text));
	CHECK(len == 0 && text[0] == '\0', "nothing moved, no text");

	// too small a buffer
	char tiny[8];
	CHECK(IOSTouchLayout_Format(names, 5, dx, dy, NULL, tiny, sizeof(tiny)) == -1 && tiny[0] == '\0', "too small: -1, empty");

	// junk, unknown names, bad numbers, huge values
	IOSTouchLayout_Parse("garbage;FOO:1,2;JUMP:3;SAVE:4,5x;FIRE:1e9,-7;NEXTWPN:nan,2;;:1,1", names, 5, px, py, NULL, NULL);
	CHECK(px[1] == 0.0f && py[1] == 0.0f, "JUMP without a y skipped");
	CHECK(px[4] == 0.0f && py[4] == 0.0f, "SAVE with junk after skipped");
	CHECK(px[0] == IOSTOUCHLAYOUT_MOVE_MAX && py[0] == -7.0f, "a huge offset cut (%.1f)", px[0]);
	// a long move (across a big phone: more than a drop's search) kept whole
	{
		float lx[5] = { -760.0f, 0, 0, 0, 0 }, ly[5] = { 0, -650.0f, 0, 0, 0 }, rx[5], ry[5];
		char t[256];
		CHECK(IOSTouchLayout_Format(names, 5, lx, ly, NULL, t, sizeof(t)) > 0, "a long move written");
		IOSTouchLayout_Parse(t, names, 5, rx, ry, NULL, NULL);
		CHECK(rx[0] == -760.0f && ry[1] == -650.0f, "a long move read back whole (%.1f, %.1f)", rx[0], ry[1]);
	}
	CHECK(px[3] == 0.0f && py[3] == 2.0f, "a NaN read as zero");
	IOSTouchLayout_Parse(NULL, names, 5, px, py, NULL, NULL);
	CHECK(px[0] == 0.0f && py[3] == 0.0f, "no text: all zero");

	char key[64];
	IOSTouchLayout_Key("iosTouchButtonOffsets", 852.4f, 392.6f, key, sizeof(key));
	CHECK(strcmp(key, "iosTouchButtonOffsets_852x393") == 0, "key \"%s\"", key);
}


// sizes: the range, the slider's steps
static void TestSizes(void)
{
	CHECK(IOSTouchLayout_ClampSize(0.5f) == IOSTOUCHLAYOUT_SIZE_MIN, "70%% at least");
	CHECK(IOSTouchLayout_ClampSize(2.0f) == IOSTOUCHLAYOUT_SIZE_MAX, "150%% at most");
	CHECK(IOSTouchLayout_ClampSize(NAN) == 1.0f && IOSTouchLayout_ClampSize(0.0f) == 1.0f, "NaN or none: 100%%");
	CHECK(IOSTouchLayout_ClampSize(1.23f) == 1.23f, "a pinch's size kept as it is");
	CHECK(fabsf(IOSTouchLayout_StepSize(1.12f) - 1.10f) < 0.001f, "the slider to 5%% steps (%.3f)", IOSTouchLayout_StepSize(1.12f));
	CHECK(fabsf(IOSTouchLayout_StepSize(1.13f) - 1.15f) < 0.001f, "and up (%.3f)", IOSTouchLayout_StepSize(1.13f));
	CHECK(IOSTouchLayout_StepSize(0.66f) == IOSTOUCHLAYOUT_SIZE_MIN && IOSTouchLayout_StepSize(9.0f) == IOSTOUCHLAYOUT_SIZE_MAX, "the slider's ends");
}

// a bigger button fits less: pushed in from an edge
static void TestFitsBigger(void)
{
	iosTouchArea_t a = Phone();
	float r = 42.0f;
	iosTouchCircle_t fire = { 852.0f - 16.0f - r, 393.0f - 21.0f - 8.0f - r, r };
	CHECK(IOSTouchLayout_Fits(&fire, &a), "FIRE at 100%% against the corner fits");
	iosTouchCircle_t big = fire;
	big.r = r * 1.5f;
	CHECK(!IOSTouchLayout_Fits(&big, &a), "at 150%% in the same place it doesn't");
	int moving[1] = { 1 }, fixed[1] = { 0 };
	float dx = 0.0f, dy = 0.0f;
	IOSTouchLayout_Settle(&big, moving, fixed, 1, &a, IOSTOUCHLAYOUT_GAP, &dx, &dy);
	iosTouchCircle_t m = { big.x + dx, big.y + dy, big.r };
	CHECK(IOSTouchLayout_Fits(&m, &a), "pushed in, it fits (%.1f, %.1f)", m.x, m.y);
	// (up the 21 pt it grew; across that and into the safe area too, as it
	// now reaches the Dynamic Island's band)
	CHECK(fabsf(dy + 21.0f) < 2.5f && fabsf(dx + 21.0f + 43.0f) < 2.5f, "pushed in the least it takes (%.1f, %.1f)", dx, dy);

	// smaller: the same place still fits
	iosTouchCircle_t small = fire;
	small.r = r * 0.7f;
	CHECK(IOSTouchLayout_Fits(&small, &a), "at 70%% it fits where it was");
}

// laid out with sizes: nudged clear of each other, the least it takes
static void TestResolve(void)
{
	iosTouchArea_t a = Phone();
	// the top row's right end: SAVE, LOAD, MENU 50 apart, MENU fixed
	float right = 852.0f - 59.0f - 8.0f;
	iosTouchCircle_t c[3] = { { right - 22.0f - 100.0f, 30.0f, 22.0f * 1.5f },	// SAVE at 150%
							  { right - 22.0f - 50.0f, 30.0f, 22.0f * 1.5f },	// LOAD at 150%
							  { right - 22.0f, 30.0f, 22.0f } };				// MENU, as it is
	int shown[3] = { 1, 1, 1 }, isFree[3] = { 1, 1, 0 }, order[3] = { 1, 0, 2 };
	// (they're too high for 150%: the top margin pushes them down too)
	int failed = IOSTouchLayout_Resolve(c, shown, isFree, order, 3, &a, IOSTOUCHLAYOUT_GAP);
	CHECK(failed == 0, "room for all");
	CHECK(c[2].x == right - 22.0f && c[2].y == 30.0f, "MENU not moved");
	float d01 = hypotf(c[0].x - c[1].x, c[0].y - c[1].y), d12 = hypotf(c[1].x - c[2].x, c[1].y - c[2].y);
	CHECK(d12 >= 33.0f + 22.0f + IOSTOUCHLAYOUT_GAP - 0.05f, "LOAD 4 pt from MENU (%.2f)", d12);
	CHECK(d01 >= 33.0f + 33.0f + IOSTOUCHLAYOUT_GAP - 0.05f, "SAVE 4 pt from LOAD (%.2f)", d01);
	CHECK(d12 <= 33.0f + 22.0f + IOSTOUCHLAYOUT_GAP + 2.5f, "LOAD only just moved off (%.2f)", d12);
	for (int i = 0; i < 2; i++) CHECK(IOSTouchLayout_Fits(&c[i], &a), "button %d in the area (%.1f, %.1f)", i, c[i].x, c[i].y);
	CHECK(c[1].y - c[1].r >= 8.0f - 0.05f, "kept under the top margin (%.1f)", c[1].y - c[1].r);

	// not changed: left exactly as the layout had it, even close
	iosTouchCircle_t d[2] = { { 300.0f, 200.0f, 22.0f }, { 340.0f, 200.0f, 22.0f } };
	int dShown[2] = { 1, 1 }, dFree[2] = { 0, 0 }, dOrder[2] = { 0, 1 };
	IOSTouchLayout_Resolve(d, dShown, dFree, dOrder, 2, &a, IOSTOUCHLAYOUT_GAP);
	CHECK(d[0].x == 300.0f && d[1].x == 340.0f, "unchanged buttons stay put");

	// kept far off the screen (a bad kept move, past a drop's search):
	// brought onto it, then placed in the area
	iosTouchCircle_t o[2] = { { 3800.0f, -2500.0f, 30.0f }, { -1900.0f, 4000.0f, 22.0f } };
	int oShown[2] = { 1, 1 }, oFree[2] = { 1, 1 };
	CHECK(IOSTouchLayout_Resolve(o, oShown, oFree, dOrder, 2, &a, IOSTOUCHLAYOUT_GAP) == 0, "far off the screen: room found");
	for (int i = 0; i < 2; i++) CHECK(IOSTouchLayout_Fits(&o[i], &a), "far-off button %d in the area (%.1f, %.1f)", i, o[i].x, o[i].y);

	// hidden ones don't count
	iosTouchCircle_t h[2] = { { 300.0f, 200.0f, 30.0f }, { 320.0f, 200.0f, 22.0f } };
	int hShown[2] = { 1, 0 }, hFree[2] = { 1, 0 };
	IOSTouchLayout_Resolve(h, hShown, hFree, dOrder, 2, &a, IOSTOUCHLAYOUT_GAP);
	CHECK(h[0].x == 300.0f && h[0].y == 200.0f, "a hidden button is no obstacle");

	// FIRE at 150% in the corner: pushed in, its arc button left where it is
	// (every button on its own)
	float r = 42.0f * 1.5f;
	iosTouchCircle_t f[2] = { { 852.0f - 16.0f - 42.0f, 393.0f - 29.0f - 42.0f, r },
							  { 852.0f - 16.0f - 42.0f - 115.0f, 393.0f - 29.0f - 42.0f, 30.0f } };
	int fShown[2] = { 1, 1 }, fFree[2] = { 1, 0 };
	float arcX = f[1].x, arcY = f[1].y;
	IOSTouchLayout_Resolve(f, fShown, fFree, dOrder, 2, &a, IOSTOUCHLAYOUT_GAP);
	CHECK(IOSTouchLayout_Fits(&f[0], &a), "big FIRE in the area");
	CHECK(f[1].x == arcX && f[1].y == arcY, "its arc button doesn't follow it (%.1f, %.1f)", f[1].x, f[1].y);
	float dfa = hypotf(f[0].x - f[1].x, f[0].y - f[1].y);
	CHECK(dfa >= r + 30.0f + IOSTOUCHLAYOUT_GAP - 0.05f, "but FIRE keeps clear of it (%.2f)", dfa);
}

// build 49's text (no sizes) and the new one
static void TestSizeText(void)
{
	static const char* const names[4] = { "FIRE", "JUMP", "SAVE", "CAMERA" };
	float px[4], py[4], ps[4], all = 0.0f;
	// as build 49 kept it
	IOSTouchLayout_Parse("FIRE:12.3,-30.0;SAVE:-100.0,0.0", names, 4, px, py, ps, &all);
	CHECK(fabsf(px[0] - 12.3f) < 0.001f && fabsf(px[2] + 100.0f) < 0.001f, "build 49's moves read");
	CHECK(ps[0] == 1.0f && ps[1] == 1.0f && ps[2] == 1.0f && ps[3] == 1.0f && all == 1.0f, "as 100%%");

	float dx[4] = { 12.3f, 0.0f, 0.0f, 0.0f }, dy[4] = { -30.0f, 0.0f, 0.0f, 0.0f };
	float s[4] = { 1.0f, 1.25f, 1.0f, 0.7f };
	char text[256];
	int len = IOSTouchLayout_Format(names, 4, dx, dy, s, text, sizeof(text));
	CHECK(len > 0 && strcmp(text, "#:2;FIRE:12.3,-30.0;JUMP:0.0,0.0,1.25;CAMERA:0.0,0.0,0.70") == 0, "formatted: \"%s\"", text);
	IOSTouchLayout_Parse(text, names, 4, px, py, ps, &all);
	CHECK(fabsf(ps[1] - 1.25f) < 0.001f && fabsf(ps[3] - 0.7f) < 0.001f && ps[0] == 1.0f && ps[2] == 1.0f, "sizes read back");
	CHECK(all == 1.0f, "no \"*\" written (%.3f)", all);
	CHECK(fabsf(px[0] - 12.3f) < 0.001f && px[1] == 0.0f, "moves read back with them");
	// every button at 80% (ALL): each one's own size written
	float z[4] = { 0 }, one[4] = { 1, 1, 1, 1 }, eighty[4] = { 0.8f, 0.8f, 0.8f, 0.8f };
	len = IOSTouchLayout_Format(names, 4, z, z, eighty, text, sizeof(text));
	CHECK(strcmp(text, "#:2;FIRE:0.0,0.0,0.80;JUMP:0.0,0.0,0.80;SAVE:0.0,0.0,0.80;CAMERA:0.0,0.0,0.80") == 0, "ALL at 80%%: \"%s\"", text);
	// reset: everything at default, no text
	len = IOSTouchLayout_Format(names, 4, z, z, one, text, sizeof(text));
	CHECK(len == 0 && text[0] == '\0', "reset: no text");
	// sizes out of range kept in it, bad ones skipped, NULL sizes allowed
	IOSTouchLayout_Parse("FIRE:1,2,9;JUMP:3,4,0.1;SAVE:5,6,x;CAMERA:7,8,1.2,3;*:5", names, 4, px, py, ps, &all);
	CHECK(ps[0] == IOSTOUCHLAYOUT_SIZE_MAX && ps[1] == IOSTOUCHLAYOUT_SIZE_MIN, "sizes kept in range");
	CHECK(px[2] == 0.0f && ps[2] == 1.0f && px[3] == 0.0f && ps[3] == 1.0f, "bad sizes skip the entry");
	CHECK(all == IOSTOUCHLAYOUT_SIZE_MAX, "the slider kept in range");
	IOSTouchLayout_Parse("FIRE:1,2,1.3;*:1.2", names, 4, px, py, NULL, NULL);
	CHECK(px[0] == 1.0f && py[0] == 2.0f, "read without sizes");
}

// MOVE BUTTONS 2: the old texts made today's, so nothing jumps
static void TestUpgrade(void)
{
	// FIRE, its arc (JUMP, DUCK), SAVE, MENU
	static const char* const names[5] = { "FIRE", "JUMP", "DUCK", "SAVE", "MENU" };
	const int leader[5] = { -1, 0, 0, -1, -1 };
	const int inAll[5] = { 1, 1, 1, 1, 0 };	// (build 51's slider left MENU alone)
	float dx[5], dy[5], sz[5], all;

	// build 49: FIRE moved, its arc with it, DUCK also on its own; SAVE moved
	int v = IOSTouchLayout_Parse("FIRE:-100.0,-20.0;DUCK:10.0,5.0;SAVE:-30.0,40.0", names, 5, dx, dy, sz, &all);
	CHECK(v == 1, "build 49's text is version 1 (%d)", v);
	IOSTouchLayout_Upgrade(v, leader, inAll, 5, dx, dy, sz, &all);
	CHECK(dx[0] == -100.0f && dy[0] == -20.0f, "FIRE keeps its move");
	CHECK(dx[1] == -100.0f && dy[1] == -20.0f, "JUMP gets FIRE's move, where it was drawn (%.1f, %.1f)", dx[1], dy[1]);
	CHECK(dx[2] == -90.0f && dy[2] == -15.0f, "DUCK: FIRE's and its own (%.1f, %.1f)", dx[2], dy[2]);
	CHECK(dx[3] == -30.0f && dy[3] == 40.0f && dx[4] == 0.0f, "the others as they were");
	CHECK(sz[0] == 1.0f && sz[4] == 1.0f && all == 1.0f, "sizes 100%%");

	// build 51: sizes, and the slider multiplying them (not MENU's)
	v = IOSTouchLayout_Parse("FIRE:20.0,0.0,1.20;JUMP:0.0,0.0,0.80;*:1.10", names, 5, dx, dy, sz, &all);
	CHECK(v == 1 && fabsf(all - 1.1f) < 0.001f, "build 51's text: version 1, the slider read");
	IOSTouchLayout_Upgrade(v, leader, inAll, 5, dx, dy, sz, &all);
	CHECK(fabsf(sz[0] - 1.32f) < 0.001f && fabsf(sz[1] - 0.88f) < 0.001f, "own sizes times the slider (%.3f, %.3f)", sz[0], sz[1]);
	CHECK(fabsf(sz[3] - 1.1f) < 0.001f, "a button only the slider sized: the slider's (%.3f)", sz[3]);
	CHECK(sz[4] == 1.0f, "MENU stays 100%%, as build 51 drew it");
	CHECK(all == 1.0f, "the slider then 1");
	CHECK(dx[1] == 20.0f && dx[2] == 20.0f, "the arc gets FIRE's move");
	// at the ends: kept in range
	IOSTouchLayout_Parse("FIRE:0,0,1.5;JUMP:0,0,0.7;*:1.5", names, 5, dx, dy, sz, &all);
	IOSTouchLayout_Upgrade(1, leader, inAll, 5, dx, dy, sz, &all);
	CHECK(sz[0] == IOSTOUCHLAYOUT_SIZE_MAX && fabsf(sz[1] - 1.05f) < 0.001f, "kept in range (%.3f, %.3f)", sz[0], sz[1]);

	// today's text: read as it is, the arc not given FIRE's move again
	float wx[5] = { -100.0f, -100.0f, -90.0f, 0.0f, -40.0f }, wy[5] = { -20.0f, -20.0f, -15.0f, 0.0f, 60.0f };
	float ws[5] = { 1.32f, 0.88f, 1.0f, 1.0f, 1.25f };
	char text[256];
	IOSTouchLayout_Format(names, 5, wx, wy, ws, text, sizeof(text));
	v = IOSTouchLayout_Parse(text, names, 5, dx, dy, sz, &all);
	IOSTouchLayout_Upgrade(v, leader, inAll, 5, dx, dy, sz, &all);
	CHECK(v == 2 && dx[1] == -100.0f && dx[2] == -90.0f && dy[2] == -15.0f, "today's moves not added twice (%.1f, %.1f)", dx[1], dx[2]);
	CHECK(dx[4] == -40.0f && dy[4] == 60.0f && fabsf(sz[4] - 1.25f) < 0.001f, "MENU's move and size kept (\"%s\")", text);
	// once upgraded and written again, a second read is the same
	float ux[5], uy[5], us[5];
	char text2[256];
	IOSTouchLayout_Parse("FIRE:-100.0,-20.0;DUCK:10.0,5.0", names, 5, ux, uy, us, &all);
	IOSTouchLayout_Upgrade(1, leader, inAll, 5, ux, uy, us, &all);
	IOSTouchLayout_Format(names, 5, ux, uy, us, text2, sizeof(text2));
	v = IOSTouchLayout_Parse(text2, names, 5, dx, dy, sz, &all);
	IOSTouchLayout_Upgrade(v, leader, inAll, 5, dx, dy, sz, &all);
	CHECK(dx[2] == -90.0f && dx[1] == -100.0f, "upgraded once only (\"%s\")", text2);
}

// SIZE: a button picked sizes it alone; ALL sets every one to the value
static void TestSizeSlider(void)
{
	float sz[5] = { 1.0f, 1.0f, 1.0f, 1.0f, 1.0f };
	float k = IOSTouchLayout_SetSize(sz, NULL, 5, 0, 1.18f);
	CHECK(fabsf(k - 1.2f) < 0.001f && fabsf(sz[0] - 1.2f) < 0.001f, "FIRE picked: 120%% (%.3f)", sz[0]);
	CHECK(sz[1] == 1.0f && sz[4] == 1.0f, "the others not changed");
	IOSTouchLayout_SetSize(sz, NULL, 5, 4, 0.7f);
	CHECK(fabsf(sz[4] - 0.7f) < 0.001f && fabsf(sz[0] - 1.2f) < 0.001f, "MENU picked: just MENU");
	CHECK(IOSTouchLayout_CommonSize(sz, NULL, 5) == 0.0f, "mixed sizes: none in common");
	IOSTouchLayout_SetSize(sz, NULL, 5, -1, 0.9f);
	int same = 1;
	for (int i = 0; i < 5; i++) same &= fabsf(sz[i] - 0.9f) < 0.001f;
	CHECK(same, "ALL: every button 90%%, their own sizes overwritten");
	CHECK(fabsf(IOSTouchLayout_CommonSize(sz, NULL, 5) - 0.9f) < 0.001f, "and in common");
	IOSTouchLayout_SetSize(sz, NULL, 5, 2, 1.0f);
	const int in[5] = { 1, 1, 0, 1, 1 };
	CHECK(fabsf(IOSTouchLayout_CommonSize(sz, in, 5) - 0.9f) < 0.001f, "in common among those asked");
	IOSTouchLayout_SetSize(sz, NULL, 5, -1, 9.0f);
	CHECK(sz[3] == IOSTOUCHLAYOUT_SIZE_MAX, "ALL kept in range");
	IOSTouchLayout_SetSize(sz, NULL, 5, 1, 0.1f);
	CHECK(sz[1] == IOSTOUCHLAYOUT_SIZE_MIN && sz[0] == IOSTOUCHLAYOUT_SIZE_MAX, "one kept in range, alone");
}

// each button on its own: dragging FIRE moves only FIRE, and MENU (now
// movable) is kept in the area like the rest
static void TestOnItsOwn(void)
{
	iosTouchArea_t a = Phone();
	// FIRE, JUMP above it, DUCK left of it, MENU top right
	float fx = 852.0f - 16.0f - 42.0f, fy = 393.0f - 29.0f - 42.0f, right = 852.0f - 59.0f - 8.0f;
	iosTouchCircle_t c[4] = { { fx, fy, 42.0f }, { fx, fy - 115.0f, 30.0f }, { fx - 115.0f, fy, 30.0f }, { right - 22.0f, 30.0f, 22.0f } };
	int moving[4] = { 1, 0, 0, 0 }, fixed[4] = { 0, 1, 1, 1 };
	float dx = -300.0f, dy = -60.0f;
	IOSTouchLayout_Settle(c, moving, fixed, 4, &a, IOSTOUCHLAYOUT_GAP, &dx, &dy);
	CHECK(dx == -300.0f && dy == -60.0f, "FIRE dropped in the open stays there");
	// (applied as the overlay keeps it: FIRE's offset alone, none for its arc)
	float mx[4] = { dx, 0, 0, 0 }, my[4] = { dy, 0, 0, 0 };
	iosTouchCircle_t l[4];
	int shown[4] = { 1, 1, 1, 1 }, isFree[4], order[4] = { 0, 1, 2, 3 };
	for (int i = 0; i < 4; i++) {
		l[i] = c[i];
		l[i].x += mx[i];
		l[i].y += my[i];
		isFree[i] = mx[i] != 0.0f || my[i] != 0.0f;
	}
	IOSTouchLayout_Resolve(l, shown, isFree, order, 4, &a, IOSTOUCHLAYOUT_GAP);
	CHECK(l[1].x == c[1].x && l[1].y == c[1].y && l[2].x == c[2].x && l[2].y == c[2].y, "JUMP and DUCK stay put");
	CHECK(l[0].x == fx - 300.0f && l[0].y == fy - 60.0f, "FIRE where it was dropped");

	// MENU dragged off the top right: kept in the safe area
	int mm[4] = { 0, 0, 0, 1 }, mf[4] = { 1, 1, 1, 0 };
	dx = 120.0f;
	dy = -80.0f;
	IOSTouchLayout_Settle(c, mm, mf, 4, &a, IOSTOUCHLAYOUT_GAP, &dx, &dy);
	iosTouchCircle_t m = { c[3].x + dx, c[3].y + dy, c[3].r };
	CHECK(IOSTouchLayout_Fits(&m, &a), "MENU kept in the area (%.1f, %.1f)", m.x, m.y);
	CHECK(m.x > 852.0f * 0.75f && m.y < 393.0f * 0.25f, "near where it was dropped, top right (%.1f, %.1f)", m.x, m.y);
	// MENU dropped onto FIRE: moved clear of it
	dx = fx - c[3].x;
	dy = fy - c[3].y;
	int ok = IOSTouchLayout_Settle(c, mm, mf, 4, &a, IOSTOUCHLAYOUT_GAP, &dx, &dy);
	float d = hypotf(c[3].x + dx - fx, c[3].y + dy - fy);
	CHECK(ok && d >= 42.0f + 22.0f + IOSTOUCHLAYOUT_GAP - 0.05f, "MENU dropped on FIRE kept clear (%.2f)", d);
	// MENU at 150%, resolved with the others: in the area, clear
	iosTouchCircle_t r[4] = { c[0], c[1], c[2], c[3] };
	r[3].r = 22.0f * 1.5f;
	int rFree[4] = { 0, 0, 0, 1 };
	int failed = IOSTouchLayout_Resolve(r, shown, rFree, order, 4, &a, IOSTOUCHLAYOUT_GAP);
	CHECK(failed == 0 && IOSTouchLayout_Fits(&r[3], &a), "MENU at 150%% pushed in (%.1f, %.1f)", r[3].x, r[3].y);
}

// Jedi Knight's own buttons (iosTouch.m's iosTouch_aMoveNames, in its order):
// every one moved and sized, kept as text and read back the same; and FORCE
// WHEEL (POWERS) dropped onto FORCE kept clear of it, FORCE staying put
static void TestJediKnight(void)
{
	enum { N = 19 };
	static const char* const names[N] = { "FIRE", "ALT", "DUCK", "ACT", "JUMP", "FORCE", "NEXTWPN", "LASTWPN", "POWERS",
										   "LIGHT", "IR", "BACTA", "SAVE", "LOAD", "MENU", "CAMERA", "SABER", "CHEAT", "VIEW" };
	float dx[N], dy[N], sz[N];
	for (int i = 0; i < N; i++) {
		dx[i] = -10.0f * i - 0.5f;
		dy[i] = 3.0f * i;
		sz[i] = IOSTouchLayout_StepSize(0.7f + 0.05f * (float)(i % 17));
	}
	char text[2048];
	int len = IOSTouchLayout_Format(names, N, dx, dy, sz, text, sizeof(text));
	CHECK(len > 0 && len < 1024, "all 19 kept in the overlay's 1024 (%d)", len);
	float rx[N], ry[N], rs[N], all = 1.0f;
	int v = IOSTouchLayout_Parse(text, names, N, rx, ry, rs, &all);
	int same = v == IOSTOUCHLAYOUT_VERSION && all == 1.0f;
	for (int i = 0; i < N; i++) same &= fabsf(rx[i] - dx[i]) < 0.06f && fabsf(ry[i] - dy[i]) < 0.06f && fabsf(rs[i] - sz[i]) < 0.006f;
	CHECK(same, "read back as kept");
	// a phone (iPhone 16 Pro: 874 x 402, insets 62 / 62 / 0 / 21, as the overlay sets it)
	iosTouchArea_t a = { 874.0f, 402.0f, 62.0f, 62.0f, 0.0f, 21.0f, 2.0f, 4.0f, 70.0f, 30.0f };
	iosTouchCircle_t c[2] = { { 700.0f, 200.0f, 30.0f }, { 640.0f, 160.0f, 20.0f } }; // FORCE, POWERS
	int moving[2] = { 0, 1 }, fixed[2] = { 1, 0 };
	float mx = 700.0f - 640.0f, my = 200.0f - 160.0f;
	int ok = IOSTouchLayout_Settle(c, moving, fixed, 2, &a, IOSTOUCHLAYOUT_GAP, &mx, &my);
	CHECK(ok && Dist(&c[1], &c[0], mx, my) >= 50.0f + IOSTOUCHLAYOUT_GAP - 0.05f, "POWERS on FORCE kept clear (%.2f)", Dist(&c[1], &c[0], mx, my));
	CHECK(c[0].x == 700.0f && c[0].y == 200.0f, "FORCE stays put");
	// the top row's normal places fit the area (a move of a few points stays where it is)
	iosTouchCircle_t next = { 62.0f + 8.0f + 24.0f, 8.0f + 26.0f, 22.0f };
	CHECK(IOSTouchLayout_Fits(&next, &a), "NEXT WPN's normal place fits");
	iosTouchCircle_t menu = { 874.0f - 62.0f - 8.0f - 24.0f, 8.0f + 26.0f, 22.0f };
	CHECK(IOSTouchLayout_Fits(&menu, &a), "MENU's normal place fits");
	char key[96];
	IOSTouchLayout_Key("iosTouchButtonOffsets", 874.0f, 402.0f, key, sizeof(key));
	CHECK(strcmp(key, "iosTouchButtonOffsets_874x402") == 0, "key \"%s\"", key);
}

int main(void)
{
	TestFits();
	TestSettleClear();
	TestSettleArea();
	TestSettleNoRoom();
	TestText();
	TestSizes();
	TestFitsBigger();
	TestResolve();
	TestSizeText();
	TestUpgrade();
	TestSizeSlider();
	TestOnItsOwn();
	TestJediKnight();
	printf("%d checks, %d failed\n", checks, failures);
	return failures ? 1 : 0;
}

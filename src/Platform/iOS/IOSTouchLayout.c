/*
 * MOVE BUTTONS: where a button may be dropped, and the moves kept as text.
 * See IOSTouchLayout.h.
 */

#include "IOSTouchLayout.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

// the search's step between tries (points)
#define IOSTOUCHLAYOUT_STEP 2.0f

int IOSTouchLayout_Fits(const iosTouchCircle_t* c, const iosTouchArea_t* a)
{
	float top = a->insT + a->margin, bottom = a->h - a->insB - a->margin;
	if (c->y - c->r < top - 0.01f || c->y + c->r > bottom + 0.01f) return 0;
	float left, right;
	if (fabsf(c->y - a->h * 0.5f) < a->island + c->r) {
		// level with the Dynamic Island: inside the safe area (as the FIRE
		// cluster keeps there)
		left = a->insL;
		right = a->w - a->insR;
	} else if (c->y - c->r < top + a->cornerZone) {
		// near the top, by the rounded corners: as the top row
		left = a->insL + a->margin;
		right = a->w - a->insR - a->margin;
	} else {
		left = a->edge;
		right = a->w - a->edge;
	}
	return c->x - c->r >= left - 0.01f && c->x + c->r <= right + 0.01f;
}

// whether the moving group, moved by (dx, dy), fits (and keeps gap from the
// fixed ones, with gap >= 0)
static int IOSTouchLayout_Fine(const iosTouchCircle_t* c, const int* moving, const int* fixed, int n,
							   const iosTouchArea_t* a, float gap, float dx, float dy)
{
	for (int i = 0; i < n; i++) {
		if (!moving[i]) continue;
		iosTouchCircle_t m = { c[i].x + dx, c[i].y + dy, c[i].r };
		if (!IOSTouchLayout_Fits(&m, a)) return 0;
	}
	if (gap < 0.0f) return 1;
	for (int i = 0; i < n; i++) {
		if (!moving[i]) continue;
		float mx = c[i].x + dx, my = c[i].y + dy;
		for (int j = 0; j < n; j++) {
			if (moving[j] || !fixed[j]) continue;
			float ex = mx - c[j].x, ey = my - c[j].y, need = c[i].r + c[j].r + gap;
			if (ex * ex + ey * ey < need * need - 0.01f) return 0;
		}
	}
	return 1;
}

// the nearest move to (*dx, *dy) that is fine, in rings round it
static int IOSTouchLayout_Search(const iosTouchCircle_t* c, const int* moving, const int* fixed, int n,
								 const iosTouchArea_t* a, float gap, float* dx, float* dy)
{
	for (int k = 0; k * IOSTOUCHLAYOUT_STEP <= IOSTOUCHLAYOUT_SEARCH; k++) {
		float rad = k * IOSTOUCHLAYOUT_STEP;
		int m = k == 0 ? 1 : (int)ceilf(2.0f * (float)M_PI * rad / IOSTOUCHLAYOUT_STEP);
		// (each ring from straight down, the way a thumb drops, round)
		for (int s = 0; s < m; s++) {
			float ang = (float)M_PI * 0.5f + 2.0f * (float)M_PI * s / m;
			float tx = *dx + rad * cosf(ang), ty = *dy + rad * sinf(ang);
			if (IOSTouchLayout_Fine(c, moving, fixed, n, a, gap, tx, ty)) {
				*dx = tx;
				*dy = ty;
				return 1;
			}
		}
	}
	return 0;
}

int IOSTouchLayout_Settle(const iosTouchCircle_t* c, const int* moving, const int* fixed, int n,
						  const iosTouchArea_t* a, float gap, float* dx, float* dy)
{
	float tx = *dx, ty = *dy;
	if (IOSTouchLayout_Search(c, moving, fixed, n, a, gap, &tx, &ty)) {
		*dx = tx;
		*dy = ty;
		return 1;
	}
	// no room clear of the others: in the area at least
	tx = *dx;
	ty = *dy;
	if (gap >= 0.0f && IOSTouchLayout_Search(c, moving, fixed, n, a, -1.0f, &tx, &ty)) {
		*dx = tx;
		*dy = ty;
	}
	return 0;
}

static float IOSTouchLayout_Cut(float v)
{
	if (!isfinite(v)) return 0.0f;
	if (v > IOSTOUCHLAYOUT_MOVE_MAX) return IOSTOUCHLAYOUT_MOVE_MAX;
	if (v < -IOSTOUCHLAYOUT_MOVE_MAX) return -IOSTOUCHLAYOUT_MOVE_MAX;
	return v;
}

float IOSTouchLayout_ClampSize(float s)
{
	if (!isfinite(s) || s <= 0.0f) return 1.0f;
	if (s < IOSTOUCHLAYOUT_SIZE_MIN) return IOSTOUCHLAYOUT_SIZE_MIN;
	if (s > IOSTOUCHLAYOUT_SIZE_MAX) return IOSTOUCHLAYOUT_SIZE_MAX;
	return s;
}

float IOSTouchLayout_StepSize(float s)
{
	s = IOSTouchLayout_ClampSize(s);
	return IOSTouchLayout_ClampSize(roundf(s / IOSTOUCHLAYOUT_SIZE_STEP) * IOSTOUCHLAYOUT_SIZE_STEP);
}

int IOSTouchLayout_Resolve(iosTouchCircle_t* c, const int* shown, const int* free, const int* order, int n,
						   const iosTouchArea_t* a, float gap)
{
	int failed = 0;
	// placed[i]: where it is now counts (fixed, or laid out already)
	int placed[64], moving[64], fixed[64];
	if (n > 64) n = 64;
	for (int i = 0; i < n; i++) placed[i] = shown[i] && !free[i];
	for (int k = 0; k < n; k++) {
		int i = order[k];
		if (i < 0 || i >= n || !shown[i] || !free[i]) continue;
		for (int j = 0; j < n; j++) {
			moving[j] = j == i;
			fixed[j] = j != i && placed[j];
		}
		// (a button kept off the screen itself -- a finger never drops one
		// there, but a kept move can say so if the text is bad -- brought
		// to its edge first, so the search, which only looks so far round,
		// finds it a place)
		if (a->w > 2.0f * c[i].r && a->h > 2.0f * c[i].r) {
			if (c[i].x < c[i].r) c[i].x = c[i].r;
			if (c[i].x > a->w - c[i].r) c[i].x = a->w - c[i].r;
			if (c[i].y < c[i].r) c[i].y = c[i].r;
			if (c[i].y > a->h - c[i].r) c[i].y = a->h - c[i].r;
		}
		float tx = 0.0f, ty = 0.0f;
		int clear = IOSTouchLayout_Fits(&c[i], a);
		for (int j = 0; clear && j < n; j++) {
			if (!fixed[j]) continue;
			float ex = c[i].x - c[j].x, ey = c[i].y - c[j].y, need = c[i].r + c[j].r + gap;
			if (ex * ex + ey * ey < need * need - 0.01f) clear = 0;
		}
		if (!clear && !IOSTouchLayout_Settle(c, moving, fixed, n, a, gap, &tx, &ty)) failed++;
		c[i].x += tx;
		c[i].y += ty;
		placed[i] = 1;
	}
	return failed;
}

float IOSTouchLayout_SetSize(float* size, const int* in, int n, int picked, float value)
{
	float k = IOSTouchLayout_StepSize(value);
	if (picked >= 0) {
		if (picked < n) size[picked] = k;
		return k;
	}
	for (int i = 0; i < n; i++) {
		if (!in || in[i]) size[i] = k;
	}
	return k;
}

float IOSTouchLayout_CommonSize(const float* size, const int* in, int n)
{
	float s = 0.0f;
	for (int i = 0; i < n; i++) {
		if (in && !in[i]) continue;
		float v = roundf(IOSTouchLayout_ClampSize(size[i]) * 100.0f) / 100.0f;
		if (s == 0.0f) s = v;
		else if (v != s) return 0.0f;
	}
	return s;
}

void IOSTouchLayout_Upgrade(int version, const int* leader, const int* inAll, int n, float* dx, float* dy,
							float* size, float* all)
{
	if (version < IOSTOUCHLAYOUT_VERSION && leader) {
		// (from the moves as read: a leader's own, never one already added)
		float ox[64], oy[64];
		if (n > 64) n = 64;
		for (int i = 0; i < n; i++) {
			ox[i] = dx[i];
			oy[i] = dy[i];
		}
		for (int i = 0; i < n; i++) {
			int l = leader[i];
			if (l < 0 || l >= n || l == i) continue;
			dx[i] = IOSTouchLayout_Cut(ox[i] + ox[l]);
			dy[i] = IOSTouchLayout_Cut(oy[i] + oy[l]);
		}
	}
	if (all) {
		float k = IOSTouchLayout_ClampSize(*all);
		if (size && k != 1.0f) {
			for (int i = 0; i < n; i++) {
				if (!inAll || inAll[i]) size[i] = IOSTouchLayout_ClampSize(size[i] * k);
			}
		}
		*all = 1.0f;
	}
}

// one entry, "NAME:dx,dy" or "NAME:dx,dy,size" or "*:size"
static void IOSTouchLayout_Entry(char* entry, const char* const* names, int n, float* dx, float* dy,
								 float* size, float* all, int* version)
{
	char* colon = strchr(entry, ':');
	if (!colon) return;
	*colon = '\0';
	char* rest = colon + 1;
	if (strcmp(entry, "#") == 0) {
		char* e;
		long v = strtol(rest, &e, 10);
		if (e != rest && *e == '\0' && v > 0 && v < 1000) *version = (int)v;
		return;
	}
	if (strcmp(entry, "*") == 0) {
		char* e;
		float s = strtof(rest, &e);
		if (e != rest && *e == '\0' && all) *all = IOSTouchLayout_StepSize(s);
		return;
	}
	char* e1;
	float x = strtof(rest, &e1);
	if (e1 == rest || *e1 != ',') return;
	char* e2;
	float y = strtof(e1 + 1, &e2);
	if (e2 == e1 + 1) return;
	float s = 1.0f;
	if (*e2 == ',') {
		char* e3;
		s = strtof(e2 + 1, &e3);
		if (e3 == e2 + 1 || *e3 != '\0') return;
	} else if (*e2 != '\0') {
		return;
	}
	for (int i = 0; i < n; i++) {
		if (names[i] && names[i][0] && strcmp(names[i], entry) == 0) {
			dx[i] = IOSTouchLayout_Cut(x);
			dy[i] = IOSTouchLayout_Cut(y);
			if (size) size[i] = IOSTouchLayout_ClampSize(s);
			break;
		}
	}
}

int IOSTouchLayout_Parse(const char* text, const char* const* names, int n, float* dx, float* dy,
						 float* size, float* all)
{
	int version = 1;
	for (int i = 0; i < n; i++) {
		dx[i] = dy[i] = 0.0f;
		if (size) size[i] = 1.0f;
	}
	if (all) *all = 1.0f;
	if (!text) return IOSTOUCHLAYOUT_VERSION;
	const char* p = text;
	while (*p) {
		const char* end = strchr(p, ';');
		size_t len = end ? (size_t)(end - p) : strlen(p);
		char entry[96];
		if (len < sizeof(entry)) {
			memcpy(entry, p, len);
			entry[len] = '\0';
			IOSTouchLayout_Entry(entry, names, n, dx, dy, size, all, &version);
		}
		if (!end) break;
		p = end + 1;
	}
	return version;
}

int IOSTouchLayout_Format(const char* const* names, int n, const float* dx, const float* dy,
						  const float* size, char* out, int outSize)
{
	if (outSize <= 0) return -1;
	out[0] = '\0';
	int len = 0;
	for (int i = 0; i < n; i++) {
		if (!names[i] || !names[i][0]) continue;
		// to a tenth of a point and a hundredth of the size; nothing for one
		// not moved or sized
		float x = roundf(IOSTouchLayout_Cut(dx[i]) * 10.0f) / 10.0f;
		float y = roundf(IOSTouchLayout_Cut(dy[i]) * 10.0f) / 10.0f;
		float s = size ? roundf(IOSTouchLayout_ClampSize(size[i]) * 100.0f) / 100.0f : 1.0f;
		if (x == 0.0f && y == 0.0f && s == 1.0f) continue;
		// (the version first, once there is anything)
		int k = len ? 0 : snprintf(out, (size_t)outSize, "#:%d", IOSTOUCHLAYOUT_VERSION);
		if (k < 0 || k >= outSize) {
			out[0] = '\0';
			return -1;
		}
		len += k;
		if (s == 1.0f) {
			k = snprintf(out + len, (size_t)(outSize - len), ";%s:%.1f,%.1f", names[i], x + 0.0f, y + 0.0f);
		} else {
			k = snprintf(out + len, (size_t)(outSize - len), ";%s:%.1f,%.1f,%.2f", names[i], x + 0.0f, y + 0.0f, s);
		}
		if (k < 0 || k >= outSize - len) {
			out[0] = '\0';
			return -1;
		}
		len += k;
	}
	return len;
}

void IOSTouchLayout_Key(const char* prefix, float w, float h, char* out, int size)
{
	snprintf(out, (size_t)size, "%s_%dx%d", prefix, (int)lroundf(w), (int)lroundf(h));
}

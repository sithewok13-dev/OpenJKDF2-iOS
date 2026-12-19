// Added: entire file. See iosHudPills.h. Compiled with ARC
// (cmake_modules/config_platform_deps.cmake).
//
// Everything is drawn with Core Graphics from the approved mockups' measures
// (their pixels: a pill 75 high, so one unit is the pill's height / 75): the
// pill near black at 64% with a thin 29% white edge and a soft shadow, faint
// dividers; the red cross and health, the green shield and shields, the ammo
// in red, the Force (the game's own fire art in a small round badge, and an
// orange-gold bar) over the battery (its glyph and six green marks). The
// numbers' glow is a few wide strokes of their colour at low strength (the
// same on the screen and in a photo's bitmap, where Core Graphics' shadows
// would be measured differently).

#import <UIKit/UIKit.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "Platform/iOS/iosHudPills.h"
#include "Platform/iOS/iosHudGauges.h"
#include "Enhanced/iosCapture.h"

unsigned char* jkHud_IosForceArtRGBA(int* pW, int* pH); // (jkHud.c)

// what is drawn round a pill (its shadow, the numbers' glow), in units
#define PILLS_MARGIN 12.0

// ------------------------------------------------------------ the state

static int s_font = IOSHUDPILLS_FONT_DIGITAL;
static iosGameHud s_hud;
static int s_bHud = 0;
static CGFloat s_alpha = 1.0;
static int s_pulse = -1;           // (health's warning pulse, in steps: -1 none)
static CGRect s_aRect[IOSHUDGAUGE_NUM_PILLS];
static int s_aShown[IOSHUDGAUGE_NUM_PILLS];
static int s_bHiddenForPhoto = 0;
static UIImage* s_forceArt = nil;  // (the game's fire, once read; nil: the flame drawn instead)
static int s_forceArtTries = 0;
static CFTimeInterval s_forceArtNext = 0.0;
static __weak UIView* s_parent = nil;

static void iosHudPills_DrawRGBA(unsigned char* pRgba, int w, int h);

// ------------------------------------------------------------ drawing helpers

static void SetFill(CGContextRef c, int r, int g, int b, CGFloat a)
{
    CGContextSetRGBFillColor(c, r / 255.0, g / 255.0, b / 255.0, a);
}

static void SetStroke(CGContextRef c, int r, int g, int b, CGFloat a)
{
    CGContextSetRGBStrokeColor(c, r / 255.0, g / 255.0, b / 255.0, a);
}

static void AddRoundRect(CGContextRef c, CGRect r, CGFloat rad)
{
    if (!(r.size.width > 0.0) || !(r.size.height > 0.0)) return;
    rad = fmin(rad, fmin(r.size.width, r.size.height) * 0.5);
    if (rad < 0.0) rad = 0.0;
    CGPathRef p = CGPathCreateWithRoundedRect(r, rad, rad, NULL);
    CGContextAddPath(c, p);
    CGPathRelease(p);
}

static void FillRoundRect(CGContextRef c, CGRect r, CGFloat rad)
{
    CGContextBeginPath(c);
    AddRoundRect(c, r, rad);
    CGContextFillPath(c);
}

// The path in c glowing in this colour: a few strokes, widest faintest
// (spread: how far out it reaches; a: its strength next to the shape)
static void GlowPath(CGContextRef c, CGPathRef path, int r, int g, int b, CGFloat spread, CGFloat a)
{
    if (!path || a <= 0.0 || spread <= 0.0) return;
    CGContextSaveGState(c);
    CGContextSetLineJoin(c, kCGLineJoinRound);
    CGContextSetLineCap(c, kCGLineCapRound);
    const int n = 4;
    for (int k = n; k >= 1; k--) {
        CGContextBeginPath(c);
        CGContextAddPath(c, path);
        CGContextSetLineWidth(c, 2.0 * spread * k / n);
        SetStroke(c, r, g, b, fmin(a / n * 1.15, 1.0));
        CGContextStrokePath(c);
    }
    CGContextRestoreGState(c);
}

// ------------------------------------------------------------ the numbers

static const char* const kSegs[10] = { "abcdef", "bc", "abged", "abgcd", "fgbc", "afgcd", "afgedc", "abc", "abcdefg", "abcdfg" };

// One segment of an upright seven-segment digit h high, its cell's top left
// at (ox, oy), added to path p (the mockup's: width 0.54 h, thickness 0.17 h)
static void AddSegment(CGMutablePathRef p, CGFloat ox, CGFloat oy, CGFloat h, char seg)
{
    const CGFloat w = h * 0.54, t = h * 0.17, g = t * 0.15;
    const CGFloat top = t / 2, mid = h / 2, bot = h - t / 2;
    CGPoint q[6];
    if (seg == 'a' || seg == 'g' || seg == 'd') {
        const CGFloat y = seg == 'a' ? top : (seg == 'g' ? mid : bot);
        const CGFloat x0 = t / 2 + g, x1 = w - t / 2 - g;
        q[0] = CGPointMake(x0, y); q[1] = CGPointMake(x0 + t / 2, y - t / 2); q[2] = CGPointMake(x1 - t / 2, y - t / 2);
        q[3] = CGPointMake(x1, y); q[4] = CGPointMake(x1 - t / 2, y + t / 2); q[5] = CGPointMake(x0 + t / 2, y + t / 2);
    }
    else {
        const CGFloat x = (seg == 'f' || seg == 'e') ? t / 2 : w - t / 2;
        CGFloat y0 = (seg == 'f' || seg == 'b') ? top : mid, y1 = (seg == 'f' || seg == 'b') ? mid : bot;
        y0 += g;
        y1 -= g;
        q[0] = CGPointMake(x, y0); q[1] = CGPointMake(x + t / 2, y0 + t / 2); q[2] = CGPointMake(x + t / 2, y1 - t / 2);
        q[3] = CGPointMake(x, y1); q[4] = CGPointMake(x - t / 2, y1 - t / 2); q[5] = CGPointMake(x - t / 2, y0 + t / 2);
    }
    CGPathMoveToPoint(p, NULL, ox + q[0].x, oy + q[0].y);
    for (int i = 1; i < 6; i++) CGPathAddLineToPoint(p, NULL, ox + q[i].x, oy + q[i].y);
    CGPathCloseSubpath(p);
}

// DIGITAL: three cells, the number to the right, the cells it doesn't use
// (and every segment it doesn't light) faintly there, as an unlit display's;
// "-1" draws "---"
#define DIGIT_H 30.0      // (units)
#define DIGIT_ADV ((0.54 + 0.17) * DIGIT_H)

static void DrawSegNumber(CGContextRef c, CGFloat x, CGFloat cy, CGFloat u, int value, int r, int g, int b, CGFloat glow, CGFloat spread)
{
    char txt[8];
    if (value < 0) strcpy(txt, "---");
    else snprintf(txt, sizeof(txt), "%d", value > 999 ? 999 : value);
    const int len = (int)strlen(txt);
    const CGFloat h = DIGIT_H * u, oy = cy - h / 2;
    CGMutablePathRef unlit = CGPathCreateMutable(), lit = CGPathCreateMutable();
    for (int cell = 0; cell < 3; cell++) {
        const CGFloat ox = x + cell * DIGIT_ADV * u;
        const int k = cell - (3 - len);
        const char ch = k >= 0 ? txt[k] : 0;
        const char* on = (ch >= '0' && ch <= '9') ? kSegs[ch - '0'] : (ch == '-' ? "g" : "");
        for (const char* s = "abcdefg"; *s; s++) AddSegment(strchr(on, *s) ? lit : unlit, ox, oy, h, *s);
    }
    CGContextBeginPath(c);
    CGContextAddPath(c, unlit);
    SetFill(c, r, g, b, 34.0 / 255.0);
    CGContextFillPath(c);
    GlowPath(c, lit, r, g, b, spread * u, glow);
    CGContextBeginPath(c);
    CGContextAddPath(c, lit);
    SetFill(c, r, g, b, 1.0);
    CGContextFillPath(c);
    CGPathRelease(unlit);
    CGPathRelease(lit);
}

// MODERN: the system font, bold, its digits all one width (tabular), the
// cap height 27 units (the mockup's Inter Display Bold), centred in its
// three digits' room
#define MODERN_CAP 27.0
static CGFloat ModernCapRatio(void)
{
    static CGFloat k = 0.0;
    if (k <= 0.0) {
        UIFont* f = [UIFont monospacedDigitSystemFontOfSize:100.0 weight:UIFontWeightBold];
        k = f.capHeight > 1.0 ? f.capHeight / 100.0 : 0.7;
    }
    return k;
}

static UIFont* ModernFont(CGFloat u)
{
    return [UIFont monospacedDigitSystemFontOfSize:fmax(MODERN_CAP * u / ModernCapRatio(), 1.0) weight:UIFontWeightBold];
}

static void DrawTextNumber(CGContextRef c, CGFloat x, CGFloat w, CGFloat cy, CGFloat u, int value, int r, int g, int b, CGFloat glow, CGFloat spread)
{
    NSString* txt = value < 0 ? @"---" : [NSString stringWithFormat:@"%d", value > 999 ? 999 : value];
    UIFont* f = ModernFont(u);
    UIColor* col = [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1.0];
    const CGSize sz = [txt sizeWithAttributes:@{ NSFontAttributeName: f }];
    const CGPoint at = CGPointMake(x + (w - sz.width) * 0.5, cy + f.capHeight * 0.5 - f.ascender);
    UIGraphicsPushContext(c);
    if (glow > 0.0) {
        // (the glow: the letters stroked wide and faint, as the digits are)
        const int n = 4;
        for (int k = n; k >= 1; k--) {
            const CGFloat width = 2.0 * spread * u * k / n;
            UIColor* gc = [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:fmin(glow / n * 1.15, 1.0)];
            [txt drawAtPoint:at withAttributes:@{ NSFontAttributeName: f, NSForegroundColorAttributeName: [UIColor clearColor],
                                                  NSStrokeColorAttributeName: gc,
                                                  NSStrokeWidthAttributeName: @(width / f.pointSize * 100.0) }];
        }
    }
    [txt drawAtPoint:at withAttributes:@{ NSFontAttributeName: f, NSForegroundColorAttributeName: col }];
    UIGraphicsPopContext();
}

float iosHudPills_NumberWidth(int font)
{
    if (font == IOSHUDPILLS_FONT_MODERN) {
        UIFont* f = ModernFont(1.0);
        const CGFloat w = [@"000" sizeWithAttributes:@{ NSFontAttributeName: f }].width;
        return (float)(w > 1.0 ? ceil(w) : 58.8);
    }
    return (float)(3.0 * DIGIT_ADV - 0.17 * DIGIT_H);
}

// ------------------------------------------------------------ the icons

static void DrawCross(CGContextRef c, CGFloat x, CGFloat cy, CGFloat u, CGFloat glow)
{
    const CGFloat sz = 24.0 * u, t = sz * 0.36, rad = 2.2 * u;
    CGMutablePathRef p = CGPathCreateMutable();
    CGPathAddRoundedRect(p, NULL, CGRectMake(x, cy - t / 2, sz, t), fmin(rad, t / 2), fmin(rad, t / 2));
    CGPathAddRoundedRect(p, NULL, CGRectMake(x + sz / 2 - t / 2, cy - sz / 2, t, sz), fmin(rad, t / 2), fmin(rad, t / 2));
    GlowPath(c, p, 236, 40, 34, 7.0 * u, glow);
    CGContextBeginPath(c);
    CGContextAddPath(c, p);
    SetFill(c, 236, 40, 34, 1.0);
    CGContextFillPath(c);
    CGPathRelease(p);
}

// the mockup's shield: rounded top corners, straight sides a third of the
// way down, curving in to the point
static CGMutablePathRef ShieldPath(CGFloat x, CGFloat cy, CGFloat w, CGFloat h)
{
    CGMutablePathRef p = CGPathCreateMutable();
    const CGFloat top = cy - h / 2, r = w * 0.16, y1 = top + h * 0.34, bot = cy + h / 2;
    CGPathMoveToPoint(p, NULL, x, top + r);
    CGPathAddArc(p, NULL, x + r, top + r, r, M_PI, 1.5 * M_PI, false);
    CGPathAddArc(p, NULL, x + w - r, top + r, r, 1.5 * M_PI, 2.0 * M_PI, false);
    CGPathAddLineToPoint(p, NULL, x + w, y1);
    for (int k = 1; k <= 24; k++) {
        const CGFloat t = k / 24.0;
        CGPathAddLineToPoint(p, NULL, x + w / 2 + w / 2 * pow(1.0 - pow(t, 1.6), 0.8), y1 + (bot - y1) * t);
    }
    for (int k = 23; k >= 1; k--) {
        const CGFloat t = k / 24.0;
        CGPathAddLineToPoint(p, NULL, x + w / 2 - w / 2 * pow(1.0 - pow(t, 1.6), 0.8), y1 + (bot - y1) * t);
    }
    CGPathAddLineToPoint(p, NULL, x, y1);
    CGPathCloseSubpath(p);
    return p;
}

static void DrawShield(CGContextRef c, CGFloat x, CGFloat cy, CGFloat u)
{
    const CGFloat sz = 22.0 * u, w = sz * 0.82, h = sz;
    CGMutablePathRef p = ShieldPath(x, cy, w, h);
    CGContextBeginPath(c);
    CGContextAddPath(c, p);
    SetFill(c, 52, 220, 70, 1.0);
    CGContextFillPath(c);
    CGPathRelease(p);
    // (its right half shaded inside, as the mockup's)
    p = ShieldPath(x + 2.2 * u, cy + 0.5 * u, w - 4.4 * u, h - 5.0 * u);
    CGContextSaveGState(c);
    CGContextClipToRect(c, CGRectMake(x + w / 2, cy - h, w, 2 * h));
    CGContextBeginPath(c);
    CGContextAddPath(c, p);
    SetFill(c, 22, 120, 40, 1.0);
    CGContextFillPath(c);
    CGContextRestoreGState(c);
    CGPathRelease(p);
}

// a small flame (when the game's fire art can't be had): orange to red, a
// pale core
static void DrawFlame(CGContextRef c, CGRect r)
{
    const CGFloat cx = CGRectGetMidX(r), top = CGRectGetMinY(r), w = r.size.width * 0.84, h = r.size.height;
#define FP(a, b) CGPointMake(cx + (a) * w, top + (b) * h)
    CGMutablePathRef p = CGPathCreateMutable();
    const CGPoint tip = FP(0.08, 0.0);
    CGPathMoveToPoint(p, NULL, tip.x, tip.y);
    CGPoint q[15] = { FP(0.16, 0.24), FP(0.56, 0.38), FP(0.48, 0.70), FP(0.44, 1.02), FP(-0.44, 1.02), FP(-0.48, 0.68),
                      FP(-0.52, 0.50), FP(-0.42, 0.36), FP(-0.30, 0.22), FP(-0.30, 0.40), FP(-0.20, 0.48), FP(-0.12, 0.44),
                      FP(-0.16, 0.26), FP(-0.04, 0.10), tip };
#undef FP
    for (int i = 0; i < 15; i += 3) CGPathAddCurveToPoint(p, NULL, q[i].x, q[i].y, q[i + 1].x, q[i + 1].y, q[i + 2].x, q[i + 2].y);
    CGPathCloseSubpath(p);
    CGContextSaveGState(c);
    CGContextBeginPath(c);
    CGContextAddPath(c, p);
    CGContextClip(c);
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    const CGFloat comps[8] = { 1.0, 214 / 255.0, 70 / 255.0, 1.0, 236 / 255.0, 70 / 255.0, 0.0, 1.0 };
    CGGradientRef grad = CGGradientCreateWithColorComponents(space, comps, NULL, 2);
    CGContextDrawLinearGradient(c, grad, CGPointMake(0, top), CGPointMake(0, top + h), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(space);
    CGContextRestoreGState(c);
    CGPathRelease(p);
}

// The Force's badge, s across at (x, y): a grey rim, a dark disc and in it
// the game's fire at its fullest, sitting at the bottom (the mockup's 5)
static void DrawForceBadge(CGContextRef c, CGFloat x, CGFloat y, CGFloat s, CGFloat u)
{
    const CGRect outer = CGRectMake(x, y, s, s);
    const CGFloat inset = 1.6 * u;
    const CGRect inner = CGRectInset(outer, inset, inset);
    SetFill(c, 150, 150, 158, 1.0);
    CGContextFillEllipseInRect(c, outer);
    SetFill(c, 8, 4, 4, 1.0);
    CGContextFillEllipseInRect(c, inner);
    CGContextSaveGState(c);
    CGContextBeginPath(c);
    CGContextAddEllipseInRect(c, inner);
    CGContextClip(c);
    if (s_forceArt && s_forceArt.size.width > 0.0) {
        const CGFloat fw = inner.size.width, fh = fw * s_forceArt.size.height / s_forceArt.size.width;
        UIGraphicsPushContext(c);
        [s_forceArt drawInRect:CGRectMake(inner.origin.x, y + s - inset - fh - 1.2 * u, fw, fh)];
        UIGraphicsPopContext();
    }
    else {
        DrawFlame(c, CGRectInset(inner, inner.size.width * 0.18, inner.size.height * 0.12));
    }
    CGContextRestoreGState(c);
}

// a rounded bar's track and its fill (frac of it), the fill a gradient
// across it from c0 to c1
static void DrawBar(CGContextRef c, CGRect r, CGFloat frac, const CGFloat c0[3], const CGFloat c1[3])
{
    SetFill(c, 255, 255, 255, 36.0 / 255.0);
    FillRoundRect(c, r, r.size.height / 2);
    if (!(frac > 0.0)) return;
    const CGFloat fw = fmax(r.size.height, r.size.width * fmin(frac, 1.0));
    const CGRect f = CGRectMake(r.origin.x, r.origin.y, fw, r.size.height);
    CGContextSaveGState(c);
    CGContextBeginPath(c);
    AddRoundRect(c, f, f.size.height / 2);
    CGContextClip(c);
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    const CGFloat comps[8] = { c0[0], c0[1], c0[2], 1.0, c1[0], c1[1], c1[2], 1.0 };
    CGGradientRef grad = CGGradientCreateWithColorComponents(space, comps, NULL, 2);
    CGContextDrawLinearGradient(c, grad, CGPointMake(f.origin.x, 0), CGPointMake(CGRectGetMaxX(f), 0), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(space);
    CGContextRestoreGState(c);
}

// The battery's glyph, w x h at (x, y): an outline, its nub, three cells
static void DrawBatteryGlyph(CGContextRef c, CGFloat x, CGFloat y, CGFloat w, CGFloat h, CGFloat u)
{
    const CGFloat lw = 1.6 * u, nub = fmax(2.5 * u, h * 0.22), bw = w - nub - 0.5 * u;
    CGContextSaveGState(c);
    CGContextSetLineWidth(c, lw);
    SetStroke(c, 140, 236, 80, 1.0);
    CGContextBeginPath(c);
    AddRoundRect(c, CGRectInset(CGRectMake(x, y, bw, h), lw / 2, lw / 2), h * 0.3 - lw / 2);
    CGContextStrokePath(c);
    CGContextRestoreGState(c);
    SetFill(c, 140, 236, 80, 1.0);
    FillRoundRect(c, CGRectMake(x + bw + 0.5 * u, y + h * 0.3, w - bw - 0.5 * u, h * 0.4), 1.0 * u);
    const CGFloat ip = lw + 1.6 * u, g = 1.6 * u, sw = (bw - 2 * ip - 2 * g) / 3;
    for (int i = 0; i < 3; i++) FillRoundRect(c, CGRectMake(x + ip + i * (sw + g), y + ip, sw, h - 2 * ip), 1.2 * u);
}

// The Force and the battery, w wide from x: the badge and the bar above, the
// glyph and six marks below (the mockup's 5)
static void DrawForceBattery(CGContextRef c, CGFloat x, CGFloat w, CGFloat cy, CGFloat u, const iosGameHud* v)
{
    const CGFloat r1 = cy - 12.0 * u, r2 = cy + 12.0 * u, iw = 22.0 * u, bx = x + iw + 10.0 * u;
    DrawForceBadge(c, x - 1.0 * u, r1 - 11.0 * u, 22.0 * u, u);
    static const CGFloat aOrange[2][3] = { { 1.0, 92 / 255.0, 0.0 }, { 1.0, 200 / 255.0, 60 / 255.0 } };
    static const CGFloat aSurge[2][3] = { { 1.0, 222 / 255.0, 140 / 255.0 }, { 1.0, 250 / 255.0, 215 / 255.0 } };
    const CGFloat (*col)[3] = v->bSurge ? aSurge : aOrange;
    DrawBar(c, CGRectMake(bx, r1 - 3.0 * u, x + w - bx, 6.0 * u), v->bSurge ? 1.0 : v->mana, col[0], col[1]);
    DrawBatteryGlyph(c, x + (iw - 21.0 * u) / 2 + 1.0 * u, r2 - 6.0 * u, 21.0 * u, 12.0 * u, u);
    const int n = 6;
    const CGFloat g = 4.0 * u, mw = (x + w - bx - (n - 1) * g) / n;
    const int lit = v->battery <= 0 ? 0 : (int)ceil(v->battery * (double)n / 200.0 - 1e-6);
    for (int i = 0; i < n; i++) {
        SetFill(c, 140, 236, 80, i < lit ? 1.0 : 50.0 / 255.0);
        FillRoundRect(c, CGRectMake(bx + i * (mw + g), r2 - 3.0 * u, mw, 6.0 * u), 3.0 * u);
    }
}

// ------------------------------------------------------------ a pill

static void DrawDivider(CGContextRef c, CGFloat x, CGFloat cy, CGFloat u)
{
    SetFill(c, 255, 255, 255, 46.0 / 255.0);
    CGContextFillRect(c, CGRectMake(x + 17.0 * u, cy - 19.0 * u, 1.6 * u, 38.0 * u));
}

static void DrawNumber(CGContextRef c, int font, CGFloat x, CGFloat w, CGFloat cy, CGFloat u, int value, int r, int g, int b,
                       CGFloat glow, CGFloat spread)
{
    if (font == IOSHUDPILLS_FONT_MODERN) DrawTextNumber(c, x, w, cy, u, value, r, g, b, glow, spread);
    else DrawSegNumber(c, x + (w - (3.0 * DIGIT_ADV - 0.17 * DIGIT_H) * u) * 0.5, cy, u, value, r, g, b, glow, spread);
}

// A pill (IOSHUDGAUGE_PILL_*) with its outline at pr, in c (points, y down)
static void DrawPill(CGContextRef c, CGRect pr, int piece, int font, const iosGameHud* v, int pulse)
{
    iosHudPillLayout_t lay;
    if (!iosHudPill_Layout(piece, iosHudPills_NumberWidth(font), &lay) || !(pr.size.height > 0.0)) return;
    const CGFloat u = pr.size.height / IOSHUDPILL_UNITS, cy = CGRectGetMidY(pr), x0 = pr.origin.x;
    // the pill: a soft shadow, the dark fill, the thin edge
    for (int k = 4; k >= 1; k--) {
        SetFill(c, 0, 0, 0, 0.07);
        FillRoundRect(c, CGRectOffset(CGRectInset(pr, -2.0 * k * u, -2.0 * k * u), 0.0, 3.0 * u), pr.size.height / 2 + 2.0 * k * u);
    }
    SetFill(c, 6, 8, 12, 163.0 / 255.0);
    FillRoundRect(c, pr, pr.size.height / 2);
    CGContextSaveGState(c);
    CGContextSetLineWidth(c, 1.9 * u);
    SetStroke(c, 255, 255, 255, 74.0 / 255.0);
    CGContextBeginPath(c);
    AddRoundRect(c, CGRectInset(pr, 0.95 * u, 0.95 * u), pr.size.height / 2 - 0.95 * u);
    CGContextStrokePath(c);
    CGContextRestoreGState(c);
    // the warnings: health under 25 pulsing (twice a second), the ammo low
    // (strictly under a quarter of what there can be, or none) glowing more
    const CGFloat p = pulse >= 0 ? pulse / 10.0 : 0.0;
    const CGFloat healthGlow = pulse >= 0 ? 0.6 + 1.2 * p : 0.6, healthSpread = pulse >= 0 ? 7.0 + 4.0 * p : 7.0;
    const int bAmmoLow = v->ammo >= 0 && (v->ammo == 0 || (v->ammoMax > 0 && v->ammo * 4 < v->ammoMax));
    for (int i = 0; i < IOSHUDPILL_NUM_PARTS; i++) {
        if (lay.x[i] < 0.0f) continue;
        const CGFloat x = x0 + lay.x[i] * u, w = lay.w[i] * u;
        switch (i) {
        case IOSHUDPILL_CROSS: DrawCross(c, x, cy, u, pulse >= 0 ? healthGlow * 0.8 : 0.0); break;
        case IOSHUDPILL_HEALTH: DrawNumber(c, font, x, w, cy, u, v->health, 255, 52, 40, healthGlow, healthSpread); break;
        case IOSHUDPILL_SHIELDICON: DrawShield(c, x, cy, u); break;
        case IOSHUDPILL_SHIELDS: DrawNumber(c, font, x, w, cy, u, v->shields, 64, 236, 78, 0.6, 7.0); break;
        case IOSHUDPILL_AMMO: DrawNumber(c, font, x, w, cy, u, v->ammo, 255, 52, 40, bAmmoLow ? 1.3 : 0.6, bAmmoLow ? 10.0 : 7.0); break;
        case IOSHUDPILL_FORCE: DrawForceBattery(c, x, w, cy, u, v); break;
        default: DrawDivider(c, x, cy, u); break;
        }
    }
}

// ------------------------------------------------------------ the views

@interface IOSHudPillView : UIView
@property (nonatomic) int piece;
@end

@implementation IOSHudPillView
- (void)drawRect:(CGRect)rect
{
    (void)rect;
    if (!s_bHud) return;
    const CGFloat m = PILLS_MARGIN * self.bounds.size.height / (IOSHUDPILL_UNITS + 2.0 * PILLS_MARGIN);
    DrawPill(UIGraphicsGetCurrentContext(), CGRectInset(self.bounds, m, m), self.piece, s_font, &s_hud, s_pulse);
}
@end

static IOSHudPillView* s_aView[IOSHUDGAUGE_NUM_PILLS];

static void Redraw(void)
{
    for (int k = 0; k < IOSHUDGAUGE_NUM_PILLS; k++) {
        if (s_aView[k] && !s_aView[k].hidden) [s_aView[k] setNeedsDisplay];
    }
}

static void ShowViews(void)
{
    for (int k = 0; k < IOSHUDGAUGE_NUM_PILLS; k++) {
        IOSHudPillView* view = s_aView[k];
        if (!view) continue;
        const BOOL bHide = !s_aShown[k] || !s_bHud || s_bHiddenForPhoto;
        if (view.hidden != bHide) {
            view.hidden = bHide;
            if (!bHide) [view setNeedsDisplay];
        }
        view.alpha = s_alpha;
    }
}

void iosHudPills_Attach(void* parentView, void* belowView)
{
    UIView* parent = (__bridge UIView*)parentView;
    UIView* below = (__bridge UIView*)belowView;
    if (!parent) return;
    s_parent = parent;
    for (int k = 0; k < IOSHUDGAUGE_NUM_PILLS; k++) {
        if (!s_aView[k]) {
            IOSHudPillView* view = [[IOSHudPillView alloc] initWithFrame:CGRectZero];
            view.piece = IOSHUDGAUGE_PILL_LEFT + k;
            view.userInteractionEnabled = NO;
            view.opaque = NO;
            view.backgroundColor = [UIColor clearColor];
            view.contentMode = UIViewContentModeRedraw;
            view.hidden = YES;
            s_aView[k] = view;
        }
        if (s_aView[k].superview != parent || below) {
            [s_aView[k] removeFromSuperview];
            if (below && below.superview == parent) [parent insertSubview:s_aView[k] belowSubview:below];
            else [parent addSubview:s_aView[k]];
        }
    }
    iosCapture_pfnDrawOverHud = iosHudPills_DrawRGBA;
}

void iosHudPills_SetFont(int font)
{
    font = font == IOSHUDPILLS_FONT_MODERN ? IOSHUDPILLS_FONT_MODERN : IOSHUDPILLS_FONT_DIGITAL;
    if (font == s_font) return;
    s_font = font;
    Redraw();
}

int iosHudPills_Font(void)
{
    return s_font;
}

void iosHudPills_Place(int piece, float x0, float y0, float x1, float y1, int bShown)
{
    const int k = piece - IOSHUDGAUGE_PILL_LEFT;
    if (k < 0 || k >= IOSHUDGAUGE_NUM_PILLS) return;
    const CGRect r = CGRectMake(x0, y0, x1 - x0, y1 - y0);
    bShown = bShown && r.size.width > 0.0 && r.size.height > 0.0;
    s_aShown[k] = bShown;
    if (bShown) {
        const CGFloat m = PILLS_MARGIN * r.size.height / IOSHUDPILL_UNITS;
        const CGRect f = CGRectInset(r, -m, -m);
        if (!CGRectEqualToRect(s_aRect[k], r)) {
            s_aRect[k] = r;
            if (s_aView[k]) {
                [CATransaction begin];
                [CATransaction setDisableActions:YES];
                s_aView[k].frame = f;
                [CATransaction commit];
                [s_aView[k] setNeedsDisplay];
            }
        }
    }
    ShowViews();
}

// (the game's fire for the Force's badge: read once the HUD has it, tried
// again now and then until then, at most a few times)
static void TryForceArt(void)
{
    if (s_forceArt || s_forceArtTries >= 20) return;
    const CFTimeInterval now = CACurrentMediaTime();
    if (now < s_forceArtNext) return;
    s_forceArtNext = now + 1.0;
    s_forceArtTries++;
    int w = 0, h = 0;
    unsigned char* p = jkHud_IosForceArtRGBA(&w, &h);
    if (!p) return;
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CFDataRef data = CFDataCreate(NULL, p, (CFIndex)w * h * 4);
    free(p);
    CGDataProviderRef prov = data ? CGDataProviderCreateWithCFData(data) : NULL;
    CGImageRef img = prov ? CGImageCreate(w, h, 8, 32, (size_t)w * 4, space, (CGBitmapInfo)kCGImageAlphaLast,
                                          prov, NULL, false, kCGRenderingIntentDefault) : NULL;
    if (img) {
        s_forceArt = [UIImage imageWithCGImage:img];
        CGImageRelease(img);
        Redraw();
    }
    if (prov) CGDataProviderRelease(prov);
    if (data) CFRelease(data);
    CGColorSpaceRelease(space);
}

void iosHudPills_Update(const iosGameHud* pHud, float alpha)
{
    int bChanged = 0;
    const int bHud = pHud != NULL;
    if (bHud != s_bHud) {
        s_bHud = bHud;
        bChanged = 1;
    }
    if (pHud && memcmp(pHud, &s_hud, sizeof(s_hud)) != 0) {
        s_hud = *pHud;
        bChanged = 1;
    }
    // (health under 25: a pulse twice a second, in 11 steps)
    int pulse = -1;
    if (pHud && pHud->health < 25) pulse = (int)lround(5.0 + 5.0 * sin(CACurrentMediaTime() * 4.0 * M_PI));
    if (pulse != s_pulse) {
        s_pulse = pulse;
        bChanged = 1;
    }
    s_alpha = alpha < 0.0f ? 0.0 : (alpha > 1.0f ? 1.0 : alpha);
    int bAny = 0;
    for (int k = 0; k < IOSHUDGAUGE_NUM_PILLS; k++) bAny |= s_aShown[k];
    if (bAny && bHud) TryForceArt();
    ShowViews();
    if (bChanged) Redraw();
}

int iosHudPills_ShownRect(int piece, float* pX0, float* pY0, float* pX1, float* pY1)
{
    const int k = piece - IOSHUDGAUGE_PILL_LEFT;
    if (k < 0 || k >= IOSHUDGAUGE_NUM_PILLS || !s_aView[k] || s_aView[k].hidden) return 0;
    const CGRect f = s_aView[k].frame;
    if (pX0) *pX0 = (float)f.origin.x;
    if (pY0) *pY0 = (float)f.origin.y;
    if (pX1) *pX1 = (float)CGRectGetMaxX(f);
    if (pY1) *pY1 = (float)CGRectGetMaxY(f);
    return 1;
}

void iosHudPills_HideForPhoto(int bHide)
{
    s_bHiddenForPhoto = bHide != 0;
    ShowViews();
}

// CAMERA's HUD photos: the pills shown drawn into the frame (RGBA, top row
// first, opaque), where they are on the screen, at the HUD's strength
static void iosHudPills_DrawRGBA(unsigned char* pRgba, int w, int h)
{
    UIView* parent = s_parent;
    if (!pRgba || w <= 0 || h <= 0 || !s_bHud || !parent || parent.hidden) return;
    const CGSize sz = parent.bounds.size;
    if (sz.width <= 0.0 || sz.height <= 0.0) return;
    int bAny = 0;
    for (int k = 0; k < IOSHUDGAUGE_NUM_PILLS; k++) bAny |= s_aView[k] && !s_aView[k].hidden;
    if (!bAny) return;
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(pRgba, w, h, 8, (size_t)w * 4, space, (CGBitmapInfo)kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if (!c) return;
    // (the overlay's points, y down, as on the screen)
    CGContextTranslateCTM(c, 0.0, h);
    CGContextScaleCTM(c, w / sz.width, -h / sz.height);
    CGContextSetAlpha(c, s_alpha);
    CGContextBeginTransparencyLayer(c, NULL);
    for (int k = 0; k < IOSHUDGAUGE_NUM_PILLS; k++) {
        if (s_aView[k] && !s_aView[k].hidden) DrawPill(c, s_aRect[k], IOSHUDGAUGE_PILL_LEFT + k, s_font, &s_hud, s_pulse);
    }
    CGContextEndTransparencyLayer(c);
    CGContextRelease(c);
}

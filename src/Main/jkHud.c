#include "jkHud.h"

#ifdef TARGET_DREAMCAST
#include "Platform/Dreamcast/dcDebug.h" // Added: 4th-port debug overlay (FPS + mem)
#endif

#include "Gameplay/sithInventory.h"
#include "Win95/Video.h"
#include "Win95/Windows.h"
#include "Platform/stdControl.h"
#include "Win95/stdDisplay.h"
#include "Devices/sithConsole.h"
#include "General/stdBitmap.h"
#include "General/stdFont.h"
#include "General/stdColor.h"
#include "General/stdString.h"
#include "General/stdFnames.h"
#include "General/stdMath.h"
#include "Primitives/rdPrimit2.h"
#include "Primitives/rdPrimit3.h"
#include "Gameplay/sithOverlayMap.h"
#include "Dss/sithMulti.h"
#include "Main/jkDev.h"
#include "Main/jkStrings.h"
#include "Gui/jkGUITitle.h"
#include "Platform/std3D.h"
#include "World/jkPlayer.h"
#include "../jk.h"
#include "types.h"
#include "types_enums.h"

#if defined(TARGET_IOS) || defined(TOUCHUI_ENABLED)
#include "Platform/iOS/iosSafeArea.h" // Added
#ifdef TARGET_IOS
#include "Platform/iOS/iosHudGauges.h" // Added: the gauges moved, sized and faded (MOVE BUTTONS, BUTTONS' HUD)
#endif
#include <math.h>
#include <string.h>
#include <stdlib.h>
#include "Win95/Window.h"
extern int Window_screenYSize; // (Window.h misspells it Window_screenYsSize)

// Added: the health and shield numbers are drawn this much bigger than the
// rest of the HUD (a phone shows the gauges small), re-centred in the dial's
// black, at these offsets (gauge pixels). 1.35 is about as big as they go
// while keeping clear of the dial's arcs and a gap between the red and the
// green row (with super shields both rows are yellow); the ammo numbers are
// big already, and the force meter right below them leaves no room to grow.
#define JKHUD_IOS_DIGIT_SCALE ((flex_t)1.35)
#define JKHUD_IOS_SHIELD_X 16.4
#define JKHUD_IOS_SHIELD_Y 44.0
#define JKHUD_IOS_HEALTH_X 9.6
#define JKHUD_IOS_HEALTH_Y 33.6

// Added: the corner gauges' art was drawn to sit on the screen's bottom edge,
// so each one's bezel ring stops a few rows short of its bottom -- lifted
// clear of the home indicator, that shows as a flat cut. When the HUD opens,
// the missing rows are added under the art (jkHud_IosCompleteGauge): each new
// pixel inside the ring takes the ring's colour at the same radius where that
// circle comes out of the art, both ways round, blended by angle. The rings
// as fitted to Jedi Knight's statusLeft16 / statusRight16 (pixel centres);
// art that doesn't match one (another size, or a ring elsewhere) is left as
// it is.
typedef struct {
    int w, h;     // the art's size
    int extra;    // rows to add under it
    double cx, cy, r;
    int deg0, deg1; // an intact stretch of the ring (degrees, y down) to check it against
} jkHudIosRing;
static const jkHudIosRing jkHud_iosRingLeft = { 59, 60, 3, 27.08, 33.57, 29.46, -60, 5 };
static const jkHudIosRing jkHud_iosRingRight = { 61, 59, 2, 30.11, 30.62, 29.63, 160, 200 };
static int jkHud_iosLeftExtraRows = 0;  // rows added under each gauge's art (they don't move it)
static int jkHud_iosRightExtraRows = 0;
// Added: where jkHud_Open puts each gauge (its normal place, at the HUD's
// scale); on iOS jkHud_leftBlitX..rightBlitY are where it is drawn, moved
// and sized as the player put it (jkHud_IosPlaceGauges)
static int jkHud_iosHomeLeftY = 0, jkHud_iosHomeRightX = 0, jkHud_iosHomeRightY = 0;

// Added: the right corner (ammo/force) gauge's rectangle in window points, so
// the touch overlay can keep FIRE beside it and ALT above it (iosTouch.m
// can't include engine headers). How big the gauge is in points depends on
// the device -- far bigger on an iPad than on a phone -- so fixed offsets
// can't do it. Returns 0 while there is no HUD.
int jkHud_IosGetRightGaugeRectPt(float* pX0, float* pY0, float* pX1, float* pY1)
{
    if (!jkHud_bOpened || !jkHud_pStatusRightBm || Video_format.width <= 0 || Video_format.height <= 0
        || Window_screenXSize <= 0 || Window_screenYSize <= 0)
        return 0;

    tVBuffer* pGauge = *jkHud_pStatusRightBm->mipSurfaces;
    float sx = (float)Window_screenXSize / (float)Video_format.width;
    float sy = (float)Window_screenYSize / (float)Video_format.height;
    // (its normal place: the buttons are laid out by it, wherever the player
    // moved the gauge to)
    *pX0 = (float)jkHud_iosHomeRightX * sx;
    *pY0 = (float)jkHud_iosHomeRightY * sy;
    *pX1 = (float)(jkHud_iosHomeRightX + HUD_SCALED(pGauge->format.width)) * sx;
    *pY1 = (float)(jkHud_iosHomeRightY + HUD_SCALED(pGauge->format.height)) * sy;
    return 1;
}

// Added: the left corner (health/shield) gauge's, likewise (for the touch
// overlay's swapped controls, with FIRE and its buttons on the left)
int jkHud_IosGetLeftGaugeRectPt(float* pX0, float* pY0, float* pX1, float* pY1)
{
    if (!jkHud_bOpened || !jkHud_pStatusLeftBm || Video_format.width <= 0 || Video_format.height <= 0
        || Window_screenXSize <= 0 || Window_screenYSize <= 0)
        return 0;

    tVBuffer* pGauge = *jkHud_pStatusLeftBm->mipSurfaces;
    float sx = (float)Window_screenXSize / (float)Video_format.width;
    float sy = (float)Window_screenYSize / (float)Video_format.height;
    *pX0 = 0.0f;
    *pY0 = (float)jkHud_iosHomeLeftY * sy;
    *pX1 = (float)HUD_SCALED(pGauge->format.width) * sx;
    *pY1 = (float)(jkHud_iosHomeLeftY + HUD_SCALED(pGauge->format.height)) * sy;
    return 1;
}

// jkHud_IosRingMatches / jkHud_IosCompleteRing work on plain 16-bit pixels
// (pitches in pixels), so they can be checked on their own.
// (jkHud ring completion: begin)

// Whether the art (w x h, colour key `key` transparent) has the ring where
// `ring` says: along its intact stretch, every 5 degrees, the outermost art
// pixel is within 1.5px of the circle -- and in the middle of the art's last
// row there is art, so the ring is cut off there.
static int jkHud_IosRingMatches(const uint16_t* pPx, int pitch, int w, int h, uint16_t key, const jkHudIosRing* ring)
{
    if (w != ring->w || h != ring->h) return 0;
    for (int a = ring->deg0; a <= ring->deg1; a += 5) {
        double t = a * 3.14159265358979323846 / 180.0;
        double rOut = -1.0;
        for (int j = 0; j <= 32; j++) {
            double r = ring->r - 8.0 + 0.5 * j;
            int ix = (int)floor(ring->cx + r * cos(t)), iy = (int)floor(ring->cy + r * sin(t));
            if (ix >= 0 && ix < w && iy >= 0 && iy < h && pPx[iy * pitch + ix] != key) rOut = r;
        }
        if (fabs(rOut - ring->r) > 1.5) return 0;
    }
    return pPx[(h - 1) * pitch + (int)floor(ring->cx)] != key;
}

// Fills rows h .. h+extra-1 of pDst (the art's own rows already copied above
// them): inside the ring, each pixel gets the ring's colour at the same radius
// where that circle comes back into the art, walking round both ways in half
// degrees -- the two blended by how far round each is; outside it, the key.
static void jkHud_IosCompleteRing(const uint16_t* pSrc, int srcPitch, uint16_t* pDst, int dstPitch, uint16_t key, const jkHudIosRing* ring)
{
    const int w = ring->w, h = ring->h;
    const double cx = ring->cx, cy = ring->cy;
    for (int y = h; y < h + ring->extra; y++) {
        for (int x = 0; x < w; x++) {
            uint16_t* pOut = &pDst[y * dstPitch + x];
            *pOut = key;
            double px = x + 0.5, py = y + 0.5;
            double r = sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy));
            if (r > ring->r + 0.35) continue;
            double th = atan2(py - cy, px - cx);
            double aDeg[2];
            uint16_t aVal[2];
            int num = 0;
            for (int side = 0; side < 2; side++) {
                double sgn = side ? -1.0 : 1.0;
                for (int k = 1; k <= 150; k++) {
                    double ts = th + sgn * (k * 0.5) * 3.14159265358979323846 / 180.0;
                    int ix = (int)floor(cx + r * cos(ts)), iy = (int)floor(cy + r * sin(ts));
                    if (ix >= 0 && ix < w && iy >= 0 && iy < h && pSrc[iy * srcPitch + ix] != key) {
                        aDeg[num] = k * 0.5;
                        aVal[num] = pSrc[iy * srcPitch + ix];
                        num++;
                        break;
                    }
                }
            }
            if (num == 1) {
                *pOut = aVal[0];
            }
            else if (num == 2) {
                double f = aDeg[0] / (aDeg[0] + aDeg[1]);
                int a[3] = { (aVal[0] >> 11) & 31, (aVal[0] >> 5) & 63, aVal[0] & 31 };
                int b[3] = { (aVal[1] >> 11) & 31, (aVal[1] >> 5) & 63, aVal[1] & 31 };
                int c[3];
                for (int i = 0; i < 3; i++) c[i] = (int)floor(a[i] * (1.0 - f) + b[i] * f + 0.5);
                uint16_t v = (uint16_t)((c[0] << 11) | (c[1] << 5) | c[2]);
                if (v == key) v ^= 1;
                *pOut = v;
            }
        }
    }
}
// (jkHud ring completion: end)

// Gives a gauge's art the rows its ring is missing (see jkHudIosRing): a
// taller copy replaces the loaded one, its texture made again when it is next
// drawn. Returns how many rows were added (0: the art is left as it is).
static int jkHud_IosCompleteGauge(stdBitmap* pBm, const jkHudIosRing* ring)
{
    if (!pBm || pBm->numMips < 1 || !pBm->mipSurfaces || !(pBm->palFmt & 1)) return 0;
    tVBuffer* pOld = pBm->mipSurfaces[0];
    if (!pOld || pOld->format.format.bpp != 16 || pOld->format.width != ring->w || pOld->format.height != ring->h) return 0;
    const uint16_t key = (uint16_t)pOld->transparent_color;

    stdDisplay_VBufferLock(pOld);
    const uint16_t* pSrc = (const uint16_t*)pOld->surface_lock_alloc;
    const int srcPitch = (int)(pOld->format.rowSize / 2);
    if (!pSrc || !jkHud_IosRingMatches(pSrc, srcPitch, ring->w, ring->h, key, ring)) {
        stdDisplay_VBufferUnlock(pOld);
        return 0;
    }
    tRasterInfo fmt = pOld->format; // (stdDisplay_VBufferNew clears some of what it is given)
    fmt.height = ring->h + ring->extra;
    tVBuffer* pNew = stdDisplay_VBufferNew(&fmt, 0, 0, NULL);
    if (!pNew) {
        stdDisplay_VBufferUnlock(pOld);
        return 0;
    }
    stdDisplay_VBufferLock(pNew);
    uint16_t* pDst = (uint16_t*)pNew->surface_lock_alloc;
    const int dstPitch = (int)(pNew->format.rowSize / 2);
    if (pDst) {
        for (int y = 0; y < ring->h; y++) {
            memcpy(&pDst[y * dstPitch], &pSrc[y * srcPitch], ring->w * sizeof(uint16_t));
        }
        jkHud_IosCompleteRing(pSrc, srcPitch, pDst, dstPitch, key, ring);
    }
    stdDisplay_VBufferUnlock(pNew);
    stdDisplay_VBufferUnlock(pOld);
    if (!pDst) {
        stdDisplay_VBufferFree(pNew);
        return 0;
    }
    stdDisplay_VBufferSetColorKey(pNew, key);
    pNew->palette = pOld->palette;
#ifdef SDL2_RENDER
    std3D_PurgeBitmapRefs(pBm); // the old texture goes; the new one is made when drawn
#endif
    pBm->mipSurfaces[0] = pNew;
    stdDisplay_VBufferFree(pOld);
    return ring->extra;
}

#ifdef TARGET_IOS
// Added: the "000"s drawn into the left gauge's art under the health and
// shield numbers blanked in the art itself (black, as the digit cells are),
// once, as it is loaded, so the bigger numbers drawn elsewhere
// (JKHUD_IOS_DIGIT_SCALE) need no black blocks drawn over them each frame --
// which, with the gauge faded (BUTTONS' HUD), would let them show through.
// Returns 1 if done (the art as expected: 16-bit, big enough).
static int jkHud_IosBlankBakedDigits(stdBitmap* pBm)
{
    if (!pBm || pBm->numMips < 1 || !pBm->mipSurfaces || !(pBm->palFmt & 1)) return 0;
    tVBuffer* pVb = pBm->mipSurfaces[0];
    if (!pVb || pVb->format.format.bpp != 16 || pVb->format.width < 23 + 15 || pVb->format.height < 43 + 7) return 0;
    const uint16_t key = (uint16_t)pVb->transparent_color;
    const uint16_t black = key == 0 ? 1 : 0; // (black, or as near as the key allows)
    stdDisplay_VBufferLock(pVb);
    uint16_t* pPx = (uint16_t*)pVb->surface_lock_alloc;
    const int pitch = (int)(pVb->format.rowSize / 2);
    if (pPx) {
        static const int aBlock[2][2] = { { 23, 43 }, { 13, 35 } }; // (the shields', the health's: 15 x 7 each)
        for (int b = 0; b < 2; b++) {
            for (int y = aBlock[b][1]; y < aBlock[b][1] + 7; y++) {
                for (int x = aBlock[b][0]; x < aBlock[b][0] + 15; x++) pPx[y * pitch + x] = black;
            }
        }
    }
    stdDisplay_VBufferUnlock(pVb);
    if (!pPx) return 0;
#ifdef SDL2_RENDER
    std3D_PurgeBitmapRefs(pBm); // (its texture made again when next drawn)
#endif
    return 1;
}
static int jkHud_iosBakedDigitsBlank = 0;

// Added: how many frames have had the gauges up (drawn, or, with the HUD's
// LOOK not CLASSIC, left out where they would have been): the overlay shows
// its pills while this keeps counting, so they come and go with the game's
// HUD (a selfie, AUTOPLAY's HUD OFF, a scene, a dead player's camera...)
static unsigned int jkHud_iosDialFrames = 0;
unsigned int jkHud_IosDialFrames(void)
{
    return jkHud_iosDialFrames;
}

// Added: the Force gauge's art at its fullest (stFrc16.bm's first frame, from
// the player's own files, as loaded for the gauge), as straight RGBA with the
// colour key clear, for the overlay's pills (their Force badge). malloc'd: the
// caller frees it. NULL without it (not loaded, not 16-bit).
unsigned char* jkHud_IosForceArtRGBA(int* pW, int* pH)
{
    *pW = *pH = 0;
    if (!jkHud_bOpened || !jkHud_pStFrcBm || jkHud_pStFrcBm->numMips < 1 || !jkHud_pStFrcBm->mipSurfaces) return NULL;
    tVBuffer* pVb = jkHud_pStFrcBm->mipSurfaces[0];
    if (!pVb || pVb->format.format.bpp != 16 || pVb->format.width <= 0 || pVb->format.height <= 0
        || pVb->format.width > 1024 || pVb->format.height > 1024)
        return NULL;
    const rdTexFormat* f = &pVb->format.format;
    if (f->r_bits < 1 || f->r_bits > 8 || f->g_bits < 1 || f->g_bits > 8 || f->b_bits < 1 || f->b_bits > 8) return NULL;
    const int w = (int)pVb->format.width, h = (int)pVb->format.height;
    unsigned char* pOut = (unsigned char*)malloc((size_t)w * h * 4);
    if (!pOut) return NULL;
    const uint16_t key = (uint16_t)pVb->transparent_color;
    stdDisplay_VBufferLock(pVb);
    const uint16_t* pPx = (const uint16_t*)pVb->surface_lock_alloc;
    const int pitch = (int)(pVb->format.rowSize / 2);
    if (pPx) {
        const unsigned rm = (1u << f->r_bits) - 1, gm = (1u << f->g_bits) - 1, bm = (1u << f->b_bits) - 1;
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                const uint16_t v = pPx[y * pitch + x];
                unsigned char* d = pOut + ((size_t)y * w + x) * 4;
                if (v == key) {
                    d[0] = d[1] = d[2] = d[3] = 0;
                    continue;
                }
                d[0] = (unsigned char)(((v >> f->r_shift) & rm) * 255 / rm);
                d[1] = (unsigned char)(((v >> f->g_shift) & gm) * 255 / gm);
                d[2] = (unsigned char)(((v >> f->b_shift) & bm) * 255 / bm);
                d[3] = 255;
            }
        }
    }
    stdDisplay_VBufferUnlock(pVb);
    if (!pPx) {
        free(pOut);
        return NULL;
    }
    *pW = w;
    *pH = h;
    return pOut;
}

// Added: the gauges as MOVE BUTTONS' editor left them (iosHudGauges.c):
// each one's size and where it is drawn, worked out once a frame from its
// normal place (jkHud_Open's) in window points, as the editor does
static flex_t jkHud_iosBaseScale = 1.0;      // (the HUD's own scale, jkPlayer_hudScale, while a frame is drawn)
static flex_t jkHud_iosGaugeSize[2] = { 1.0, 1.0 };
static int jkHud_iosUsing = -1;              // (the gauge being drawn: -1 none)

static void jkHud_IosPlaceGauges(void)
{
    jkHud_iosBaseScale = jkPlayer_hudScale;
    jkHud_iosUsing = -1;
    jkHud_leftBlitX = 0;
    jkHud_leftBlitY = jkHud_iosHomeLeftY;
    jkHud_rightBlitX = jkHud_iosHomeRightX;
    jkHud_rightBlitY = jkHud_iosHomeRightY;
    jkHud_iosGaugeSize[0] = jkHud_iosGaugeSize[1] = 1.0;
    if (!jkHud_pStatusLeftBm || !jkHud_pStatusRightBm || Video_format.width <= 0 || Video_format.height <= 0
        || Window_screenXSize <= 0 || Window_screenYSize <= 0)
        return;
    const float sx = (float)Window_screenXSize / (float)Video_format.width;
    const float sy = (float)Window_screenYSize / (float)Video_format.height;
    for (int side = 0; side < 2; side++) {
        const tVBuffer* pArt = side ? *jkHud_pStatusRightBm->mipSurfaces : *jkHud_pStatusLeftBm->mipSurfaces;
        const int w = (int)pArt->format.width, h = (int)pArt->format.height;
        const int homeX = side ? jkHud_iosHomeRightX : 0, homeY = side ? jkHud_iosHomeRightY : jkHud_iosHomeLeftY;
        iosHudGaugeRect_t home = { homeX * sx, homeY * sy, (homeX + HUD_SCALED(w)) * sx, (homeY + HUD_SCALED(h)) * sy };
        iosHudGaugeRect_t at;
        const float size = iosHudGauge_StepSize(iosHudGauge_Size(side));
        const float dy = iosHudGauge_Place(side, &home, size, iosHudGauge_Dy(side), iosHudGauge_Top(), &at);
        const flex_t scale = jkHud_iosBaseScale * (flex_t)size;
        // (the bottom where it was, moved; it grows up from there and from
        // its screen edge)
        const int bottom = homeY + HUD_SCALED(h) + (int)lroundf(dy / sy);
        const int y = bottom - (int)((flex_t)h * scale);
        jkHud_iosGaugeSize[side] = (flex_t)size;
        if (side) {
            jkHud_rightBlitX = Video_format.width - (int)((flex_t)w * scale);
            jkHud_rightBlitY = y;
        }
        else {
            jkHud_leftBlitY = y;
        }
    }
}

// What follows is drawn for this gauge (0 left, 1 right): at its size (the
// HUD's scale times it, so everything placed with HUD_SCALED from the
// gauge's corner moves and sizes with it) and at the HUD's strength; -1:
// the HUD's own scale back, at full strength
static void jkHud_IosUseGauge(int side)
{
    if (side == jkHud_iosUsing) return;
    jkHud_iosUsing = side;
    if (side < 0) {
        jkPlayer_hudScale = jkHud_iosBaseScale;
        std3D_IosSetUIAlpha(0xFF);
        return;
    }
    jkPlayer_hudScale = jkHud_iosBaseScale * jkHud_iosGaugeSize[side ? 1 : 0];
    std3D_IosSetUIAlpha((uint8_t)lroundf(iosHudGauge_StepOpacity(iosHudGauge_Opacity()) * 255.0f));
}
#endif // TARGET_IOS
#endif

//stdBitmap* jkHud_pTestbitmap = NULL;

static jkHudFont jkHud_aFonts[6] = {
    {&jkHud_pHelthNumSft, "HelthNum.sft", "HelthNum16.sft"},
    {&jkHud_pArmorNumSft, "ArmorNum.sft", "ArmorNum16.sft"},
    {&jkHud_pArmorNumsSuperSft, "ArmorNumsSuper.sft", "ArmorNumsSuper16.sft"},
    {&jkHud_pAmoNumsSft, "AmoNums.sft", "AmoNums16.sft"},
    {&jkHud_pAmoNumsSuperSft, "AmoNumsSuper.sft", "AmoNumsSuper16.sft"},
    {&jkHud_pMsgFontSft, "msgFont.sft", "msgFont16.sft"}, // TODO: msgFonts, msgFont16s
};

static jkHudBitmap jkHud_aBitmaps[8] = {
    {&jkHud_pStatusLeftBm, "statusLeft.bm", "statusLeft16.bm"},
    {&jkHud_pStatusRightBm, "statusRight.bm", "statusRight16.bm"},
    {&jkHud_pFieldlightBm, "stFieldLite.bm", "stFieldLite16.bm"},
    {&jkHud_pStFrcBm, "stFrc.bm", "stFrc16.bm"},
    {&jkHud_pStBatBm, "stBat.bm", "stBat16.bm"},
    {&jkHud_pStHealthBm, "stHealth.bm", "stHealth16.bm"},
    {&jkHud_pStShieldBm, "stShield.bm", "stShield16.bm"},
    {&jkHud_pStFrcSuperBm, "stFrcSuper.bm", "stFrcSuper16.bm"},
};

void jkHud_DrawGPU();

int jkHud_Startup()
{
    if ( Main_bNoHUD )
        return 1;
    jkHud_bHasTarget = 0;
    jkHud_pTargetThing = NULL;
    jkHud_targetBlue = 2;
    jkHud_targetRed = 1;
    jkHud_targetGreen = 3;
    jkHud_bInitted = 1;
    return 1;
}

void jkHud_Shutdown()
{
    // Added: clean reset
    jkHud_Close();

    if ( !Main_bNoHUD )
    {
        jkHud_pTargetThing = NULL;
        jkHud_bInitted = 0;
    }
}

// MOTS altered: Added a font for smaller (bigger?) screens
int jkHud_Open()
{
    signed int result; // eax
    jkHudBitmap* bitmapIter; // esi
    stdBitmap *v3; // eax
    jkHudFont* fontIter; // esi
    stdFont *v5; // eax
    tVBuffer *v6; // ecx
    int v7; // esi
    int *aTeamColors; // esi
    char tmp[128]; // [esp+Ch] [ebp-80h] BYREF

    if ( Main_bNoHUD )
        return 1;
    if ( jkHud_bOpened )
        return 0;
    bitmapIter = &jkHud_aBitmaps[0];
    for (int i = 0; i < 8; i++)
    {
#ifndef SDL2_RENDER
        if ( Video_format.format.bpp == 8 )
            _sprintf(tmp, "ui\\bm\\%s", bitmapIter->path8bpp);
        else
#endif
            _sprintf(tmp, "ui\\bm\\%s", bitmapIter->path16bpp);
        v3 = stdBitmap_Load(tmp, 0, 0);
        *bitmapIter->pBitmap = v3;
        if ( !v3 )
            Windows_GameErrorMsgbox("ERR_CANNOT_LOAD_FILE %s", tmp);
#ifndef RDMATERIAL_MINIMIZE_STRUCTS
        stdBitmap_ConvertColorFormat(&Video_format.format, v3);
#endif
        ++bitmapIter;
    }

    //jkHud_pTestbitmap = stdBitmap_Load("ui\\bm\\statusLeft16.bm",0,0);
    
    jkHud_blittedAmmoAmt = 0;
    jkHud_blittedHealthIdx = 0;
    jkHud_blittedBatteryAmt = 0;
    jkHud_blittedFieldlightAmt = 0;
    jkHud_blittedShieldIdx = 0;
    jkHud_blittedForceIdx = -1;
    jkHud_isSuper = 0;
    jkHud_idk14 = 0;
    jkHud_idk15 = 0;
    jkHud_idk16 = 0;
    fontIter = &jkHud_aFonts[0];
    for (int i = 0; i < 6; i++)
    {
#ifndef SDL2_RENDER
        if ( Video_format.format.bpp == 8 )
            _sprintf(tmp, "ui\\sft\\%s", fontIter->path8bpp);
        else
#endif
            _sprintf(tmp, "ui\\sft\\%s", fontIter->path16bpp);
        v5 = stdFont_Load(tmp, 0, 0);
        *fontIter->pFont = v5;
        if ( !v5 )
            Windows_GameErrorMsgbox("ERR_CANNOT_LOAD_FILE %s", tmp);
#ifndef RDMATERIAL_MINIMIZE_STRUCTS
        stdBitmap_ConvertColorFormat(&Video_format.format, v5->pBitmap);
#endif
        ++fontIter;
    }
#if defined(TARGET_IOS) || defined(TOUCHUI_ENABLED)
    // Added: complete the bottom of each gauge's ring (see jkHudIosRing)
    jkHud_iosLeftExtraRows = jkHud_IosCompleteGauge(jkHud_pStatusLeftBm, &jkHud_iosRingLeft);
    jkHud_iosRightExtraRows = jkHud_IosCompleteGauge(jkHud_pStatusRightBm, &jkHud_iosRingRight);
    stdPlatform_Printf("OpenJKDF2: gauge rings completed: left +%d rows, right +%d rows\n", jkHud_iosLeftExtraRows, jkHud_iosRightExtraRows);
#endif
#ifdef TARGET_IOS
    jkHud_iosBakedDigitsBlank = jkHud_IosBlankBakedDigits(jkHud_pStatusLeftBm); // Added
#endif
    jkHud_leftBlitX = 0;
    jkHud_leftBlitY = Video_format.height - HUD_SCALED((*jkHud_pStatusLeftBm->mipSurfaces)->format.height);
    v6 = *jkHud_pStatusRightBm->mipSurfaces;
    jkHud_rightBlitX = Video_format.width - HUD_SCALED(v6->format.width);
    jkHud_rightBlitY = Video_format.height - HUD_SCALED(v6->format.height);
#if defined(TARGET_IOS) || defined(TOUCHUI_ENABLED)
    // Added: lift the corner gauges (and everything drawn relative to them)
    // clear of the home indicator. Sideways they stay against the screen
    // edges, as the art was drawn to be: the straps and bezels end in a
    // straight cut that only the screen edge hides, so a gauge moved in from
    // the edge looks cut off. Lifted like this, the rounded screen corner
    // only trims the end of a strap, never the dial. (The bottom of each
    // ring, cut the same way, is completed: jkHud_IosCompleteGauge.)
    {
        int marginLeft, marginRight, marginBottom;
        iosSafeArea_GetHudMargins(Video_format.width, Video_format.height, &marginLeft, &marginRight, &marginBottom);
        // (the rows added under the art hang below where it sits)
        jkHud_leftBlitY = Video_format.height - HUD_SCALED((*jkHud_pStatusLeftBm->mipSurfaces)->format.height - jkHud_iosLeftExtraRows) - marginBottom;
        jkHud_rightBlitY = Video_format.height - HUD_SCALED(v6->format.height - jkHud_iosRightExtraRows) - marginBottom;
    }
    jkHud_iosHomeLeftY = jkHud_leftBlitY;
    jkHud_iosHomeRightX = jkHud_rightBlitX;
    jkHud_iosHomeRightY = jkHud_rightBlitY;
#endif
    for (v7 = 0; v7 < 5; v7++)
    {
        jkHud_aTeamColors16bpp[v7] = stdColor_Indexed8ToRGB16(jkHud_aTeamColors8bpp[v7], Video_aPalette, &Video_format.format);
    }

    if ( Video_format.format.bpp == 8 )
    {
        jkHud_mapRendConfig.paColors = jkHud_aColors8bpp;
        jkHud_mapRendConfig.otherColor = 48;
        jkHud_mapRendConfig.playerColor = 6;
        jkHud_mapRendConfig.playerLineColor = 7;
        jkHud_mapRendConfig.actorColor = 114;
        jkHud_mapRendConfig.actorLineColor = 116;
        jkHud_mapRendConfig.itemColor = 11;
        jkHud_mapRendConfig.weaponColor = 17;
        aTeamColors = jkHud_aTeamColors8bpp;
    }
    else
    {
        for (int i = 0; i < 5; ++i)
            jkHud_aColors16bpp[i] = stdColor_Indexed8ToRGB16(jkHud_aColors8bpp[i], Video_aPalette, &Video_format.format);
        jkHud_mapRendConfig.paColors = jkHud_aColors16bpp;
        jkHud_mapRendConfig.otherColor = stdColor_Indexed8ToRGB16(0x30u, Video_aPalette, &Video_format.format);
        jkHud_mapRendConfig.playerColor = stdColor_Indexed8ToRGB16(6u, Video_aPalette, &Video_format.format);
        jkHud_mapRendConfig.playerLineColor = stdColor_Indexed8ToRGB16(7u, Video_aPalette, &Video_format.format);
        jkHud_mapRendConfig.actorColor = stdColor_Indexed8ToRGB16(0x72u, Video_aPalette, &Video_format.format);
        jkHud_mapRendConfig.actorLineColor = stdColor_Indexed8ToRGB16(0x74u, Video_aPalette, &Video_format.format);
        jkHud_mapRendConfig.itemColor = stdColor_Indexed8ToRGB16(0xBu, Video_aPalette, &Video_format.format);
        jkHud_mapRendConfig.weaponColor = stdColor_Indexed8ToRGB16(0x11u, Video_aPalette, &Video_format.format);
        aTeamColors = jkHud_aTeamColors16bpp;
    }
    _memcpy(jkHud_mapRendConfig.aTeamColors, aTeamColors, sizeof(jkHud_mapRendConfig.aTeamColors));
    jkHud_mapRendConfig.numArr = 5;
    jkHud_mapRendConfig.unkArr = jkHud_aFltIdk;
    jkHud_mapRendConfig.bRotateOverlayMap = jkPlayer_setRotateOverlayMap;
    sithOverlayMap_Startup(&jkHud_mapRendConfig);
    jkHud_targetRed16 = stdColor_Indexed8ToRGB16(jkHud_targetRed, Video_aPalette, &Video_format.format);
    jkHud_targetGreen16 = stdColor_Indexed8ToRGB16(jkHud_targetBlue, Video_aPalette, &Video_format.format);
    jkHud_targetBlue16 = stdColor_Indexed8ToRGB16(jkHud_targetGreen, Video_aPalette, &Video_format.format);
    jkHud_rectViewScores.x = (int32_t)(Video_modeStruct.aViewSizes[Video_modeStruct.viewSizeIdx].xMax - -0.5) - HUD_SCALED(110);
    jkHud_bViewScores = 0;
    jkHud_dword_553EDC = 0;
    jkHud_rectViewScores.y = HUD_SCALED(60);
    jkHud_rectViewScores.width = HUD_SCALED(240);
    jkHud_rectViewScores.height = HUD_SCALED(120);
    jkHud_bOpened = 1;
    return 1;
}

void jkHud_Close()
{
    if ( jkHud_bChatOpen )
    {
        jkHud_idk_time(); // Inlined
    }
    if ( !Main_bNoHUD )
    {
        sithOverlayMap_Close();

        for (int i = 0; i < 8; i++)
        {
            if ( jkHud_aBitmaps[i].pBitmap )
            {
                stdBitmap_Free(*jkHud_aBitmaps[i].pBitmap);
                *jkHud_aBitmaps[i].pBitmap = NULL;
            }
        }

        for (int i = 0; i < 6; i++)
        {
            if ( jkHud_aFonts[i].pFont )
            {
                stdFont_Free(*jkHud_aFonts[i].pFont);
                *jkHud_aFonts[i].pFont = NULL;
            }
        }        
    }
    if ( jkHud_bOpened )
        jkHud_bOpened = 0;
}

int jkHud_ClearRects(int unk)
{
    int v0; // ecx
    int v1; // edi    
    int v3; // eax
    int v5; // esi
    int v7; // eax

    int v2; // eax
    int v4; // eax
    int v6; // ecx
    int v8; // eax
    int result; // eax
    rdRect a4; // [esp+Ch] [ebp-10h] BYREF

    // Added: no crashing
    if (!jkHud_bOpened)
        return 1;

    v0 = Video_pCanvas->xStart;
    v1 = 0;
    if ( jkHud_rectViewScores.x < v0 )
        v2 = 0;
    else
        v2 = jkHud_rectViewScores.x <= Video_pCanvas->widthMinusOne;
    if ( !v2
      || ((v3 = jkHud_rectViewScores.x + jkHud_rectViewScores.width - 1, v3 < v0) ? (v4 = 0) : (v4 = v3 <= Video_pCanvas->widthMinusOne),
          !v4
       || ((v5 = Video_pCanvas->yStart, jkHud_rectViewScores.y < v5) ? (v6 = 0) : (v6 = jkHud_rectViewScores.y <= Video_pCanvas->heightMinusOne),
           !v6 || ((v7 = jkHud_rectViewScores.y + jkHud_rectViewScores.height - 1, v7 < v5) ? (v8 = 0) : (v8 = v7 <= Video_pCanvas->heightMinusOne), !v8))) )
    {
        v1 = 1;
    }
    if ( v1 && (jkHud_bViewScores || jkHud_tallyWhich) ) {
        stdDisplay_VBufferFill(Video_pMenuBuffer, Video_fillColor, &jkHud_rectViewScores);
    }
    if ( !jkHud_bViewScores && jkHud_tallyWhich )
        --jkHud_tallyWhich;
    if ( (playerThings[playerThingIdx].actorThing->actorParams.flags & SITH_AF_NOIDLECAMERA) == 0 )
    {
        result = 0;
LABEL_29:
        jkHud_dword_553EDC = result;
        if ( !result )
            return result;
        goto LABEL_30;
    }
    if ( !jkHud_dword_553EDC )
    {
        jkHud_dword_553EE0 = 2;
        result = 1;
        goto LABEL_29;
    }
LABEL_30:
    result = jkHud_dword_553EE0;
    if ( jkHud_dword_553EE0 )
    {
        if ( Video_modeStruct.viewSizeIdx < 0xAu )
        {
            a4.x = jkHud_leftBlitX;
            a4.y = jkHud_leftBlitY;
            a4.width = (*jkHud_pStatusLeftBm->mipSurfaces)->format.width;
            a4.height = (*jkHud_pStatusLeftBm->mipSurfaces)->format.height;
            stdDisplay_VBufferFill(Video_pMenuBuffer, Video_fillColor, &a4);
            a4.x = jkHud_rightBlitX;
            a4.y = jkHud_rightBlitY;
            a4.width = (*jkHud_pStatusRightBm->mipSurfaces)->format.width;
            a4.height = (*jkHud_pStatusRightBm->mipSurfaces)->format.height;
            stdDisplay_VBufferFill(Video_pMenuBuffer, Video_fillColor, &a4);
            result = --jkHud_dword_553EE0;
        }
    }
    return result;
}

// MOTS altered
void jkHud_Draw()
{
    SithThing *pLocalPlayer; // esi
    SithInventoryItem *v1; // eax
    int v2; // eax
    int v3; // eax
    SithThing *v4; // ebp
    int32_t v5; // eax
    int v6; // eax
    int32_t v7; // eax
    unsigned int v8; // kr00_4
    int32_t v9; // rax
    int v10; // esi
    int v11; // edi
    stdFont *v12; // edi
    int v13; // esi
    int32_t v14; // rax
    unsigned int v15; // ebx
    int v16; // eax
    stdFont *healthFont; // edi
    int v18; // eax
    stdFont *ammoFont; // esi
    flex_d_t v20; // st7
    int32_t v21; // rax
    int v22; // esi
    int v23; // edi
    int v24; // ebp
    int v25; // ebx
    int v26; // ecx
    int v27; // ecx
    size_t v29; // edx
    unsigned int v30; // ebx
    SithPlayer* playerInfoIter; // edi
    SithPlayer *v32; // esi
    char *v33; // ecx
    char16_t *v34; // eax
    int v35; // edx
    int v36; // ecx
    jkHudTeamScore* v39; // ecx
    int32_t *v40; // eax
    int v41; // edx
    char16_t *v42; // eax
    int v43; // eax
    int v44; // edi
    unsigned int v45; // ebp
    jkHudPlayerScore* v46; // esi
    int v47; // eax
    int v48; // edx
    char16_t *v49; // eax
    char16_t *v50; // eax
    char16_t *v51; // eax
    char16_t *v52; // eax
    int v53; // esi
    jkHudTeamScore *v54; // edi
    char16_t *v55; // eax
    flex_t v56; // [esp+0h] [ebp-168h]
    flex_t v57; // [esp+0h] [ebp-168h]
    flex_t v58; // [esp+0h] [ebp-168h]
    flex_t v59; // [esp+0h] [ebp-168h]
    flex_t v60; // [esp+0h] [ebp-168h]
    flex_t a2; // [esp+4h] [ebp-164h]
    flex_t a2a; // [esp+4h] [ebp-164h]
    flex_t a2b; // [esp+4h] [ebp-164h]
    flex_t a2c; // [esp+4h] [ebp-164h]
    flex_t a2d; // [esp+4h] [ebp-164h]
    char16_t *v66; // [esp+8h] [ebp-160h]
    rdRect a4; // [esp+28h] [ebp-140h] BYREF
    char tmp[32]; // [esp+48h] [ebp-120h] BYREF
    char16_t a6[128]; // [esp+68h] [ebp-100h] BYREF
    flex_t tmpFloat1;

    if (!jkHud_bOpened)
        return;

#ifdef SITH_DEBUG_STRUCT_NAMES
    if ( Main_bDispStats )
    {
        pLocalPlayer = sithWorld_g_pCurrentWorld->pLocalPlayer;
        if ( pLocalPlayer->type == SITH_THING_PLAYER )
        {
            v1 = sithInventory_GetBin(pLocalPlayer, SITHBIN_FORCEMANA);
            if ( v1 )
            {
                tmpFloat1 = v1->amount;
            }
            else
            {
                tmpFloat1 = 0.0;
            }
            stdString_snprintf(std_g_genBuffer, 1024, "force: %3.0f, ", tmpFloat1);
            jkHud_GetWeaponAmmo(pLocalPlayer);
            if ( pLocalPlayer->type == SITH_THING_PLAYER )
            {
                v2 = pLocalPlayer->actorParams.pPlayer->curItemID;
                if ( v2 >= 0 )
                    stdString_snprintf(
                        &std_g_genBuffer[_strlen(std_g_genBuffer)],
                        1024 - _strlen(std_g_genBuffer),
                        " item: %s,",
                        sithInventory_g_aTypes[v2].fpath);
                if ( pLocalPlayer->type == SITH_THING_PLAYER )
                {
                    v3 = pLocalPlayer->actorParams.pPlayer->curPower;
                    if ( v3 >= 0 )
                        stdString_snprintf(
                            &std_g_genBuffer[_strlen(std_g_genBuffer)],
                            1024 - _strlen(std_g_genBuffer),
                            " force: %s,",
                            sithInventory_g_aTypes[v3].fpath);
                }
            }
        }
        jkDev_sub_41FC40(0x66, std_g_genBuffer);
    }
#endif

#ifdef SDL2_RENDER
    jkHud_DrawGPU();
    return;
#endif

    //std3D_DrawUIBitmap(0,0,64,64,0,0,4.0,jkHud_pTestbitmap);

#ifndef SDL2_RENDER
    tVBuffer* pOverlayBuffer = Video_pMenuBuffer;
    rdCanvas* pOverlayCanvas = Video_pCanvas;
#else
    tVBuffer* pOverlayBuffer = Video_pCanvasOverlayMap->pVBuffer;
    rdCanvas* pOverlayCanvas = Video_pCanvasOverlayMap;
#endif

    if (Main_bNoHUD) {
#ifdef SDL2_RENDER
    stdDisplay_VBufferUnlock(Video_pCanvas->pVBuffer);
#endif
        return;
    }

    v4 = sithWorld_g_pCurrentWorld->pLocalPlayer;
    if ( Video_modeStruct.b3DAccel )
        stdDisplay_VBufferLock(Video_pMenuBuffer);

#ifdef SDL2_RENDER
    stdDisplay_VBufferLock(pOverlayBuffer);
#endif

    sithOverlayMap_Draw(pOverlayCanvas);
    if ( Video_modeStruct.b3DAccel )
        stdDisplay_VBufferUnlock(Video_pMenuBuffer);

#ifdef SDL2_RENDER
    stdDisplay_VBufferLock(Video_pCanvas->pVBuffer);
#endif

    if ( v4->type == SITH_THING_PLAYER && !(sithNet_isServer && jkGuiNetHost_bIsDedicated) )
    {
        v5 = (int32_t)sithInventory_GetInventory(v4, SITHBIN_BATTERY);
        if ( v5 < 0 )
        {
            v5 = 0;
        }
        else if ( v5 > SITHBIN_NUMBINS )
        {
            v5 = SITHBIN_NUMBINS;
        }
        if ( jkHud_blittedBatteryAmt != v5 )
        {
            jkHud_blittedBatteryAmt = v5;
            stdDisplay_VBufferCopy(
                *jkHud_pStatusRightBm->mipSurfaces,
                jkHud_pStBatBm->mipSurfaces[v5 * (jkHud_pStBatBm->numMips - 1) / 200],
                jkHud_pStBatBm->xPos,
                jkHud_pStBatBm->yPos,
                0,
                1);
        }
        v6 = sithInventory_IsInventoryActivated(v4, SITHBIN_FIELDLIGHT);
        if ( jkHud_blittedFieldlightAmt != v6 )
        {
            jkHud_blittedFieldlightAmt = v6;
            stdDisplay_VBufferCopy(
                *jkHud_pStatusRightBm->mipSurfaces,
                jkHud_pFieldlightBm->mipSurfaces[v6],
                jkHud_pFieldlightBm->xPos,
                jkHud_pFieldlightBm->yPos,
                0,
                1);
        }
        v7 = (int32_t)sithInventory_GetInventory(v4, SITHBIN_FORCEMANA);
        if ( v7 < 0 )
        {
            v7 = 0;
        }
        else if ( v7 > 400 )
        {
            v7 = 400;
        }
        v8 = (jkHud_pStFrcBm->numMips - 1) * (400 - v7);
        if ( jkHud_blittedForceIdx != v8 / 400 || jkHud_idk15 != playerThings[playerThingIdx].bHasForceSurge )
        {
            jkHud_idk15 = playerThings[playerThingIdx].bHasForceSurge;
            if ( jkHud_idk15 )
            {
                stdDisplay_VBufferCopy(
                    *jkHud_pStatusRightBm->mipSurfaces,
                    *jkHud_pStFrcSuperBm->mipSurfaces,
                    jkHud_pStFrcSuperBm->xPos,
                    jkHud_pStFrcSuperBm->yPos,
                    0,
                    1);
            }
            else
            {
                stdDisplay_VBufferCopy(
                    *jkHud_pStatusRightBm->mipSurfaces,
                    jkHud_pStFrcBm->mipSurfaces[v8 / 400],
                    jkHud_pStFrcBm->xPos,
                    jkHud_pStFrcBm->yPos,
                    0,
                    1);
                jkHud_blittedForceIdx = v8 / 400;
            }
        }
        v9 = (int32_t)sithInventory_GetInventory(v4, SITHBIN_SHIELDS);
        v10 = v9;
        if ( (int)v9 < 0 )
        {
            v10 = 0;
        }
        else if ( (int)v9 > SITHBIN_NUMBINS )
        {
            v10 = SITHBIN_NUMBINS;
        }
        v11 = playerThingIdx;
        if ( jkHud_blittedShieldIdx != v10 || jkHud_isSuper != playerThings[playerThingIdx].bHasSuperShields )
        {
            jkHud_blittedShieldIdx = v10;
            v12 = jkHud_pArmorNumsSuperSft;
            if ( !playerThings[playerThingIdx].bHasSuperShields )
                v12 = jkHud_pArmorNumSft;
            stdString_snprintf(tmp, 32, "%03d", v10); // v10
            stdFont_DrawAscii(*jkHud_pStatusLeftBm->mipSurfaces, v12, 23u, 43, 999, tmp, 0);
            stdDisplay_VBufferCopy(
                *jkHud_pStatusLeftBm->mipSurfaces,
                jkHud_pStShieldBm->mipSurfaces[(jkHud_pStShieldBm->numMips - 1) * (SITHBIN_NUMBINS - v10) / SITHBIN_NUMBINS],
                jkHud_pStShieldBm->xPos,
                jkHud_pStShieldBm->yPos,
                0,
                1);
            v11 = playerThingIdx;
        }
        v13 = (int32_t)v4->actorParams.health;
        v14 = (int32_t)v4->actorParams.maxHealth;
        v15 = v14;
        if ( v13 < 0 )
        {
            v13 = 0;
        }
        else if ( v13 > (int)v14 )
        {
            v13 = v14;
        }
        if ( jkHud_blittedHealthIdx != v13 || jkHud_isSuper != playerThings[v11].bHasSuperShields )
        {
            jkHud_blittedHealthIdx = v13;
            v16 = v11;
            healthFont = jkHud_pArmorNumsSuperSft;
            jkHud_isSuper = playerThings[v16].bHasSuperShields;
            if ( !jkHud_isSuper )
                healthFont = jkHud_pHelthNumSft;
            stdString_snprintf(tmp, 32, "%03d", v13);
            stdFont_DrawAscii(*jkHud_pStatusLeftBm->mipSurfaces, healthFont, 13u, 35, 999, tmp, 0);
            stdDisplay_VBufferCopy(
                *jkHud_pStatusLeftBm->mipSurfaces,
                jkHud_pStHealthBm->mipSurfaces[(jkHud_pStHealthBm->numMips - 1) * (v15 - v13) / v15],
                jkHud_pStHealthBm->xPos,
                jkHud_pStHealthBm->yPos,
                0,
                1);
        }
        v18 = jkHud_GetWeaponAmmo(v4);
        if ( jkHud_blittedAmmoAmt != v18 || jkHud_idk14 != playerThings[playerThingIdx].bHasSuperWeapon )
        {
            ammoFont = jkHud_pAmoNumsSuperSft;
            jkHud_blittedAmmoAmt = v18;
            jkHud_idk14 = playerThings[playerThingIdx].bHasSuperWeapon;
            if ( !jkHud_idk14 )
                ammoFont = jkHud_pAmoNumsSft;
            if ( v18 == -999 )
            {
                _strncpy(tmp, ":::", 0x1Fu);
                tmp[31] = 0;
            }
            else
            {
                stdString_snprintf(tmp, 32, "%03d", v18);
            }
            stdFont_DrawAscii(*jkHud_pStatusRightBm->mipSurfaces, ammoFont, 13u, 19, 999, tmp, 0);
        }
    }

    if (
        jkPlayer_setCrosshair 
        && sithCamera_g_pCurCamera->type == 1
        && !(sithPlayer_g_pLocalPlayerThing->flags & SITH_TF_DEAD) 
        && MOTS_ONLY_COND(!(sithPlayer_g_pLocalPlayerThing->actorParams.flags & SITH_AF_SCOPEHUD))
#ifdef QOL_IMPROVEMENTS
        && jkHud_shouldCrosshairBeShownForWeapon(sithPlayer_g_pLocalPlayerThing)
#endif /* ifdef QOL_IMPROVEMENTS */

    )

    {
        uint32_t tmpInt;
#ifdef QOL_IMPROVEMENTS
        // Scale crosshair with vertical resolution, not horizontal.
        v20 = (flex_d_t)Video_format.height * (0.0015625 / 3.0) * 4.0;
#else
        v20 = (flex_d_t)Video_format.width * 0.0015625;
#endif // QOL_IMPROVEMENTS
        v21 = (int32_t)(v20 + v20 + Video_modeStruct.aViewSizes[Video_modeStruct.viewSizeIdx].xMax - -0.5);
        v22 = v21;
        v23 = (int32_t)((flex_d_t)(unsigned int)Video_format.height * 0.0020833334
                      + (flex_d_t)(unsigned int)Video_format.height * 0.0020833334
                      + Video_modeStruct.aViewSizes[Video_modeStruct.viewSizeIdx].yMax
                      - -0.5);
        if ( Video_format.format.bpp == 8 )
            tmpInt = 48;
        else
            tmpInt = stdColor_Indexed8ToRGB16(0x30u, (rdColor24 *)Video_aPalette, &Video_format.format);
        v24 = (int32_t)(v20 * 18.0 - -0.5);
        v25 = (int32_t)(v20 * 6.0 - -0.5);
        
        rdPrimit2_DrawClippedLine(Video_pCanvas, v22 - v24, v23,       v22 - v25, v23,       tmpInt, -1);
        rdPrimit2_DrawClippedLine(Video_pCanvas, v22 + v25, v23,       v22 + v24, v23,       tmpInt, -1);
        rdPrimit2_DrawClippedLine(Video_pCanvas, v22,       v23 - v24, v22,       v23 - v25, tmpInt, -1);
        rdPrimit2_DrawClippedLine(Video_pCanvas, v22,       v23 + v25, v22,       v23 + v24, tmpInt, -1);
    }

    rdScreenPoint tmpScreenPt;
    if ( jkHud_bHasTarget && jkHud_pTargetThing && rdPrimit3_GetScreenCoord(&jkHud_pTargetThing->position, &tmpScreenPt) )
    {
        flex_t valSin, valCos;
        a2 = sithTime_g_secGameTime * 200.0;
        if ( Video_format.format.is16bit )
        {
            stdMath_SinCos(a2, &valSin, &valCos);
            v58 = valSin * 20.0;
            rdPrimit2_DrawClippedCircle(pOverlayCanvas, tmpScreenPt.x, tmpScreenPt.y, v58, 20.0, jkHud_targetRed16, -1);
            a2c = (sithTime_g_secGameTime - 0.1) * 200.0;
            stdMath_SinCos(a2c, &valSin, &valCos);
            v59 = valSin * 20.0;
            rdPrimit2_DrawClippedCircle(pOverlayCanvas, tmpScreenPt.x, tmpScreenPt.y, v59, 20.0, jkHud_targetGreen16, -1);
            a2d = (sithTime_g_secGameTime - 0.2) * 200.0;
            stdMath_SinCos(a2d, &valSin, &valCos);
            v26 = jkHud_targetBlue16;
        }
        else
        {
            stdMath_SinCos(a2, &valSin, &valCos);
            v56 = valSin * 20.0;
            rdPrimit2_DrawClippedCircle(pOverlayCanvas, tmpScreenPt.x, tmpScreenPt.y, v56, 20.0, jkHud_targetRed, -1);
            a2a = (sithTime_g_secGameTime - 0.1) * 200.0;
            stdMath_SinCos(a2a, &valSin, &valCos);
            v57 = valSin * 20.0;
            rdPrimit2_DrawClippedCircle(pOverlayCanvas, tmpScreenPt.x, tmpScreenPt.y, v57, 20.0, jkHud_targetBlue, -1);
            a2b = (sithTime_g_secGameTime - 0.2) * 200.0;
            stdMath_SinCos(a2b, &valSin, &valCos);
            v26 = jkHud_targetGreen;
        }
        v60 = valSin * 20.0;
        rdPrimit2_DrawClippedCircle(pOverlayCanvas, tmpScreenPt.x, tmpScreenPt.y, v60, 20.0, v26, -1);
    }

    
    if ( jkHud_bViewScores )
    {
        char tmpFname[16];
        for (v27 = 0; v27 < 5; v27++)
        {
            jkHud_aTeamScores[v27].field_0 = v27;
            jkHud_aTeamScores[v27].field_8 = 0;
            jkHud_aTeamScores[v27].field_C = 0;
        }
        v29 = 0;
        v30 = 0;
        jkHud_numPlayers = 0;
        if ( jkPlayer_maxPlayers )
        {
            playerInfoIter = &jkPlayer_playerInfos[0];
            do
            {
                v32 = playerInfoIter;
                if ((playerInfoIter->flags & 1) != 0)
                {
                    stdString_SafeWStrCopy(jkHud_aPlayerScores[v29].playerName, playerInfoIter->player_name, 0x20);
                    v33 = v32->pLocalPlayer->renderData.model3->filename;
                    stdFnames_CopyShortName(tmpFname, 16, v33);
                    jkGuiTitle_sub_4189A0(tmpFname);
                    v34 = jkStrings_GetUniStringWithFallback(tmpFname);
                    stdString_SafeWStrCopy(jkHud_aPlayerScores[jkHud_numPlayers].modelName, v34, 0x20);
                    v35 = jkHud_numPlayers;
                    v36 = v32->score;
                    jkHud_aPlayerScores[jkHud_numPlayers].score = v36;
                    jkHud_aPlayerScores[jkHud_numPlayers].teamNum = playerInfoIter->teamNum;
                    jkHud_aTeamScores[playerInfoIter->teamNum].field_8 = 1;
                    jkHud_aTeamScores[playerInfoIter->teamNum].field_C++;
                    v29 = v35 + 1;
                    jkHud_numPlayers = v29;
                }
                ++v30;
                ++playerInfoIter;
            }
            while ( v30 < jkPlayer_maxPlayers );
        }
        _qsort(jkHud_aPlayerScores, v29, sizeof(jkHudPlayerScore), jkHud_SortPlayerScore);
        if ( (sithNet_MultiModeFlags & MULTIMODEFLAG_TEAMS) != 0 )
        {
            v39 = &jkHud_aTeamScores[0];
            v40 = sithNet_teamScore;
            for (int i = 0; i < 5; i++)
            {
                v41 = *v40++;
                v39->score = v41;
                v39++;
            }
            _qsort(jkHud_aTeamScores, 5u, sizeof(jkHudTeamScore), jkHud_SortTeamScore);
        }
        if ( jkHud_bViewScores == 1 )
        {
            a4.width = 9;
            a4.x = jkHud_rectViewScores.x + 20;
            a4.height = stdFont_GetHeight(jkHud_pMsgFontSft) - 2;
            v49 = jkStrings_GetUniStringWithFallback("HUD_TEAMSCORESTITLE");
            stdFont_Draw4(
                Video_pMenuBuffer,
                jkHud_pMsgFontSft,
                jkHud_rectViewScores.x,
                60,
                jkHud_rectViewScores.width,
                jkHud_rectViewScores.height,
                1,
                v49,
                1);
            v50 = jkStrings_GetUniStringWithFallback("HUD_TEAMNAME");
            stdFont_Draw4(
                Video_pMenuBuffer,
                jkHud_pMsgFontSft,
                jkHud_rectViewScores.x + 40,
                80,
                jkHud_rectViewScores.width,
                jkHud_rectViewScores.height,
                0,
                v50,
                1);
            v51 = jkStrings_GetUniStringWithFallback("HUD_TEAMPLAYERS");
            stdFont_Draw4(
                Video_pMenuBuffer,
                jkHud_pMsgFontSft,
                jkHud_rectViewScores.x + 80,
                80,
                jkHud_rectViewScores.width,
                jkHud_rectViewScores.height,
                0,
                v51,
                1);
            v52 = jkStrings_GetUniStringWithFallback("HUD_TEAMSCORE");
            stdFont_Draw4(
                Video_pMenuBuffer,
                jkHud_pMsgFontSft,
                jkHud_rectViewScores.x + 140,
                80,
                jkHud_rectViewScores.width,
                jkHud_rectViewScores.height,
                0,
                v52,
                1);
            v53 = 100;
            v54 = jkHud_aTeamScores;
            for (int i = 0; i < 5; i++)
            {
                if ( v54->field_8 )
                {
                    a4.y = v53 + 1;
                    if ( Video_format.format.is16bit )
                        stdDisplay_VBufferFill(Video_pMenuBuffer, jkHud_aTeamColors16bpp[v54->field_0], &a4);
                    else
                        stdDisplay_VBufferFill(Video_pMenuBuffer, jkHud_aTeamColors8bpp[v54->field_0], &a4);
                    switch ( v54->field_0 )
                    {
                        case 1:
                            v55 = jkStrings_GetUniStringWithFallback("GUI_RED");
                            goto LABEL_115;
                        case 2:
                            v55 = jkStrings_GetUniStringWithFallback("GUI_GOLD");
                            goto LABEL_115;
                        case 3:
                            v66 = jkStrings_GetUniStringWithFallback("GUI_BLUE");
                            stdFont_Draw1(Video_pMenuBuffer, jkHud_pMsgFontSft, jkHud_rectViewScores.x + 40, v53, jkHud_rectViewScores.width, v66, 1);
                            goto LABEL_116;
                        case 4:
                            v55 = jkStrings_GetUniStringWithFallback("GUI_GREEN");
                            goto LABEL_115;
                        default:
                            v55 = jkStrings_GetUniStringWithFallback("GUI_NONE");
LABEL_115:
                            stdFont_Draw1(Video_pMenuBuffer, jkHud_pMsgFontSft, jkHud_rectViewScores.x + 40, v53, jkHud_rectViewScores.width, v55, 1);
LABEL_116:
                            jk_snwprintf(a6, 0x80u, u"%4d", v54->field_C);
                            stdFont_Draw1(Video_pMenuBuffer, jkHud_pMsgFontSft, jkHud_rectViewScores.x + 90, v53, jkHud_rectViewScores.width, a6, 1);
                            jk_snwprintf(a6, 0x80u, u"%4d", v54->score);
                            stdFont_Draw1(Video_pMenuBuffer, jkHud_pMsgFontSft, jkHud_rectViewScores.x + 150, v53, jkHud_rectViewScores.width, a6, 1);
                            v53 += stdFont_GetHeight(jkHud_pMsgFontSft) + jkHud_pMsgFontSft->marginY;
                            break;
                    }
                }
                ++v54;
            }
            jkHud_idk16 = 1;
        }
        else if ( jkHud_bViewScores == 2 )
        {
            a4.x = jkHud_rectViewScores.x;
            a4.width = 9;
            a4.height = stdFont_GetHeight(jkHud_pMsgFontSft) - 2;
            v42 = jkStrings_GetUniStringWithFallback("HUD_PLAYERSCORES");
            stdFont_Draw4(
                Video_pMenuBuffer,
                jkHud_pMsgFontSft,
                jkHud_rectViewScores.x,
                60,
                jkHud_rectViewScores.width,
                jkHud_rectViewScores.height,
                1,
                v42,
                1);
            v43 = jkHud_dword_553ED0;
            v44 = 80;
            v45 = jkHud_dword_553ED0;
            if ( jkHud_dword_553ED0 < jkHud_numPlayers )
            {
                v46 = &jkHud_aPlayerScores[jkHud_dword_553ED0];
                while ( v45 < v43 + 8 )
                {
                    a4.y = v44 + 1;
                    if ( (sithNet_MultiModeFlags & MULTIMODEFLAG_TEAMS) != 0 )
                    {
                        v47 = v46->teamNum;
                        if ( v46->teamNum )
                        {
                            if ( Video_format.format.is16bit )
                                v48 = jkHud_aTeamColors16bpp[v47];
                            else
                                v48 = jkHud_aTeamColors8bpp[v47];
                            stdDisplay_VBufferFill(Video_pMenuBuffer, v48, &a4);
                        }
                    }
                    jk_snwprintf(a6, 0x11u, u"%.16ls", v46);
                    stdFont_Draw1(Video_pMenuBuffer, jkHud_pMsgFontSft, jkHud_rectViewScores.x + 10, v44, jkHud_rectViewScores.width, a6, 1);
                    jk_snwprintf(a6, 0x80u, u"(%.8ls)", v46->modelName);
                    stdFont_Draw1(Video_pMenuBuffer, jkHud_pMsgFontSft, jkHud_rectViewScores.x + 130, v44, jkHud_rectViewScores.width, a6, 1);
                    jk_snwprintf(a6, 0x80u, u"%4d", v46->score);
                    stdFont_Draw1(Video_pMenuBuffer, jkHud_pMsgFontSft, jkHud_rectViewScores.x + 190, v44, jkHud_rectViewScores.width, a6, 1);
                    ++v46;
                    v44 += stdFont_GetHeight(jkHud_pMsgFontSft) + jkHud_pMsgFontSft->marginY;
                    if ( ++v45 >= jkHud_numPlayers )
                        break;
                    v43 = jkHud_dword_553ED0;
                }
            }
            jkHud_idk16 = 2;
        }
    }
    else
    {
        jkHud_idk16 = 0;
    }
    if ( Video_modeStruct.viewSizeIdx < 0xAu  && !(sithNet_isServer && jkGuiNetHost_bIsDedicated))
    {
        stdDisplay_VBufferCopy(Video_pMenuBuffer, *jkHud_pStatusLeftBm->mipSurfaces, jkHud_leftBlitX, jkHud_leftBlitY, 0, 1);
        stdDisplay_VBufferCopy(Video_pMenuBuffer, *jkHud_pStatusRightBm->mipSurfaces, jkHud_rightBlitX, jkHud_rightBlitY, 0, 1);
    }

    // Debug overlay: FPS (+ memory pressure on Dreamcast). On DC it's toggled by
    // a controller in the 4th maple port; elsewhere by the DEBUG_QOL_CHEATS build.
#if defined(TARGET_DREAMCAST)
    if (dcDebug_PadInPort4())
#elif defined(DEBUG_QOL_CHEATS)
    if (1)
#else
    if (0)
#endif
    {
        int fps = (int)sithTime_g_fps;
        if (fps > 999) fps = 999;
        if (fps < 0) fps = 0;
        memset(tmp, 0, 32);
        stdString_snprintf(tmp, 32, "%03d", fps);
        stdFont_DrawAscii(Video_pMenuBuffer, jkHud_pMsgFontSft, jkHud_leftBlitX, jkHud_leftBlitY, 999, tmp, 0);
#ifdef TARGET_DREAMCAST
        char dbgLine[48];
        int dbgY = 30;
        for (int dbgI = 0; dcDebug_GetOverlayLine(dbgI, dbgLine, sizeof(dbgLine)); dbgI++) {
            stdFont_DrawAscii(Video_pMenuBuffer, jkHud_pMsgFontSft, jkHud_leftBlitX + 10, dbgY, 999, dbgLine, 0);
            dbgY += 14;
        }
#endif
    }

#ifdef SDL2_RENDER
    stdDisplay_VBufferUnlock(Video_pCanvasOverlayMap->pVBuffer);
    stdDisplay_VBufferUnlock(Video_pCanvas->pVBuffer);
#endif

    jkHud_DrawGPU();
}

// MOTS altered
void jkHud_DrawGPU()
{
    SithThing *pLocalPlayer; // esi
    SithInventoryItem *v1; // eax
    int v2; // eax
    int v3; // eax
    SithThing *v4; // ebp
    int32_t v5; // eax
    int v6; // eax
    int32_t v7; // eax
    unsigned int v8; // kr00_4
    int32_t v9; // rax
    int v10; // esi
    int v11; // edi
    stdFont *v12; // edi
    int v13; // esi
    int32_t v14; // rax
    unsigned int v15; // ebx
    int v16; // eax
    stdFont *healthFont; // edi
    int v18; // eax
    stdFont *ammoFont; // esi
    flex_d_t v20; // st7
    int32_t v21; // rax
    int v22; // esi
    int v23; // edi
    int v24; // ebp
    int v25; // ebx
    int v26; // ecx
    int v27; // ecx
    size_t v29; // edx
    unsigned int v30; // ebx
    SithPlayer* playerInfoIter; // edi
    SithPlayer *v32; // esi
    char *v33; // ecx
    char16_t *v34; // eax
    int v35; // edx
    int v36; // ecx
    jkHudTeamScore* v39; // ecx
    int32_t *v40; // eax
    int v41; // edx
    char16_t *v42; // eax
    int v43; // eax
    int v44; // edi
    unsigned int v45; // ebp
    jkHudPlayerScore* v46; // esi
    int v47; // eax
    int v48; // edx
    char16_t *v49; // eax
    char16_t *v50; // eax
    char16_t *v51; // eax
    char16_t *v52; // eax
    int v53; // esi
    jkHudTeamScore *v54; // edi
    char16_t *v55; // eax
    flex_t v56; // [esp+0h] [ebp-168h]
    flex_t v57; // [esp+0h] [ebp-168h]
    flex_t v58; // [esp+0h] [ebp-168h]
    flex_t v59; // [esp+0h] [ebp-168h]
    flex_t v60; // [esp+0h] [ebp-168h]
    flex_t a2; // [esp+4h] [ebp-164h]
    flex_t a2a; // [esp+4h] [ebp-164h]
    flex_t a2b; // [esp+4h] [ebp-164h]
    flex_t a2c; // [esp+4h] [ebp-164h]
    flex_t a2d; // [esp+4h] [ebp-164h]
    char16_t *v66; // [esp+8h] [ebp-160h]
    rdRect a4; // [esp+28h] [ebp-140h] BYREF
    char tmp[32]; // [esp+48h] [ebp-120h] BYREF
    char16_t a6[128]; // [esp+68h] [ebp-100h] BYREF
    flex_t tmpFloat1;

    if (!jkHud_bOpened)
        return;

    if (!(Video_modeStruct.viewSizeIdx < 0xAu  && !(sithNet_isServer && jkGuiNetHost_bIsDedicated)))
    {
        return;
    }

    //std3D_DrawUIBitmap(0,0,64,64,0,0,4.0,jkHud_pTestbitmap);

#ifndef SDL2_RENDER
    tVBuffer* pOverlayBuffer = Video_pMenuBuffer;
    rdCanvas* pOverlayCanvas = Video_pCanvas;
#else
    tVBuffer* pOverlayBuffer = Video_pCanvasOverlayMap->pVBuffer;
    rdCanvas* pOverlayCanvas = Video_pCanvasOverlayMap;
#endif

    if (Main_bNoHUD) {
#ifdef SDL2_RENDER
    stdDisplay_VBufferUnlock(Video_pCanvas->pVBuffer);
#endif
        return;
    }

    v4 = sithWorld_g_pCurrentWorld->pLocalPlayer;
    if ( Video_modeStruct.b3DAccel )
        stdDisplay_VBufferLock(Video_pMenuBuffer);

#ifdef SDL2_RENDER
    stdDisplay_VBufferLock(pOverlayBuffer);
#endif

    sithOverlayMap_Draw(pOverlayCanvas);
    if ( Video_modeStruct.b3DAccel )
        stdDisplay_VBufferUnlock(Video_pMenuBuffer);

#ifdef SDL2_RENDER
    stdDisplay_VBufferLock(Video_pCanvas->pVBuffer);
#endif

    // The rendering for GPU is kind of inverted from how the original does it.
    // The original blits onto the left/right statuses, then blits those to the screen.
    // We have to blit the left/right status, then everything on top of it.
#ifdef TARGET_IOS
    // Added: each gauge where the player put it, at its size and the HUD's
    // strength; what is drawn on it follows it (jkHud_IosUseGauge before
    // each part, the HUD's own scale and full strength back after them)
    // (the HUD's LOOK not CLASSIC: the gauges and all drawn on them left
    // out -- the overlay's pills, or nothing, stand in -- the rest kept)
    const int bIosDials = iosHudGauge_Shows(IOSHUDGAUGE_LEFT);
    jkHud_IosPlaceGauges();
    if (bIosDials) {
        jkHud_IosUseGauge(0);
        std3D_DrawUIBitmap(jkHud_pStatusLeftBm, 0, jkHud_leftBlitX, jkHud_leftBlitY, NULL, jkPlayer_hudScale, 1);
        jkHud_IosUseGauge(1);
        std3D_DrawUIBitmap(jkHud_pStatusRightBm, 0, jkHud_rightBlitX, jkHud_rightBlitY, NULL, jkPlayer_hudScale, 1);
    }
#else
    std3D_DrawUIBitmap(jkHud_pStatusLeftBm, 0, jkHud_leftBlitX, jkHud_leftBlitY, NULL, jkPlayer_hudScale, 1);
    std3D_DrawUIBitmap(jkHud_pStatusRightBm, 0, jkHud_rightBlitX, jkHud_rightBlitY, NULL, jkPlayer_hudScale, 1);
#endif

#ifdef TARGET_IOS
    // Added: the gauges would show this frame (the overlay's pills show while
    // this counts on: jkHud_IosDialFrames)
    if ( v4->type == SITH_THING_PLAYER && !(sithNet_isServer && jkGuiNetHost_bIsDedicated) )
        jkHud_iosDialFrames++;
    if ( bIosDials && v4->type == SITH_THING_PLAYER && !(sithNet_isServer && jkGuiNetHost_bIsDedicated) )
#else
    if ( v4->type == SITH_THING_PLAYER && !(sithNet_isServer && jkGuiNetHost_bIsDedicated) )
#endif
    {
        v5 = (int32_t)sithInventory_GetInventory(v4, SITHBIN_BATTERY);
        if ( v5 < 0 )
        {
            v5 = 0;
        }
        else if ( v5 > SITHBIN_NUMBINS )
        {
            v5 = SITHBIN_NUMBINS;
        }
        //if ( jkHud_blittedBatteryAmt != v5 )
        {
            jkHud_blittedBatteryAmt = v5;
            /*stdDisplay_VBufferCopy(
                *jkHud_pStatusRightBm->mipSurfaces,
                jkHud_pStBatBm->mipSurfaces[v5 * (jkHud_pStBatBm->numMips - 1) / 200],
                jkHud_pStBatBm->xPos,
                jkHud_pStBatBm->yPos,
                0,
                1);*/
            //std3D_DrawUIBitmap(jkHud_pStatusRightBm,0, 0,0,64,64,0,0,4.0);
            std3D_DrawUIBitmap(jkHud_pStBatBm, v5 * (jkHud_pStBatBm->numMips - 1) / 200, jkHud_rightBlitX + HUD_SCALED(jkHud_pStBatBm->xPos), jkHud_rightBlitY + HUD_SCALED(jkHud_pStBatBm->yPos), NULL, jkPlayer_hudScale, 1);
        }
        v6 = sithInventory_IsInventoryActivated(v4, SITHBIN_FIELDLIGHT);
        //if ( jkHud_blittedFieldlightAmt != v6 )
        {
            jkHud_blittedFieldlightAmt = v6;
            /*stdDisplay_VBufferCopy(
                *jkHud_pStatusRightBm->mipSurfaces,
                jkHud_pFieldlightBm->mipSurfaces[v6],
                jkHud_pFieldlightBm->xPos,
                jkHud_pFieldlightBm->yPos,
                0,
                1);*/
            std3D_DrawUIBitmap(jkHud_pFieldlightBm, v6, jkHud_rightBlitX + (int)((flex_t)jkHud_pFieldlightBm->xPos * jkPlayer_hudScale), jkHud_rightBlitY + (int)((flex_t)jkHud_pFieldlightBm->yPos * jkPlayer_hudScale), NULL, jkPlayer_hudScale, 1);
        }
        v7 = (int32_t)sithInventory_GetInventory(v4, SITHBIN_FORCEMANA);
        if ( v7 < 0 )
        {
            v7 = 0;
        }
        else if ( v7 > 400 )
        {
            v7 = 400;
        }
        v8 = (jkHud_pStFrcBm->numMips - 1) * (400 - v7);
        //if ( jkHud_blittedForceIdx != v8 / 400 || jkHud_idk15 != playerThings[playerThingIdx].bHasForceSurge )
        {
            jkHud_idk15 = playerThings[playerThingIdx].bHasForceSurge;
            if ( jkHud_idk15 )
            {
                /*stdDisplay_VBufferCopy(
                    *jkHud_pStatusRightBm->mipSurfaces,
                    *jkHud_pStFrcSuperBm->mipSurfaces,
                    jkHud_pStFrcSuperBm->xPos,
                    jkHud_pStFrcSuperBm->yPos,
                    0,
                    1);*/
                std3D_DrawUIBitmap(jkHud_pStFrcSuperBm, 0, jkHud_rightBlitX + HUD_SCALED(jkHud_pStFrcSuperBm->xPos), jkHud_rightBlitY + HUD_SCALED(jkHud_pStFrcSuperBm->yPos), NULL, jkPlayer_hudScale, 1);
            }
            else
            {
                /*stdDisplay_VBufferCopy(
                    *jkHud_pStatusRightBm->mipSurfaces,
                    jkHud_pStFrcBm->mipSurfaces[v8 / 400],
                    jkHud_pStFrcBm->xPos,
                    jkHud_pStFrcBm->yPos,
                    0,
                    1);*/

                std3D_DrawUIBitmap(jkHud_pStFrcBm, v8 / 400, jkHud_rightBlitX + HUD_SCALED(jkHud_pStFrcBm->xPos), jkHud_rightBlitY + HUD_SCALED(jkHud_pStFrcBm->yPos), NULL, jkPlayer_hudScale, 1);
                jkHud_blittedForceIdx = v8 / 400;
            }
        }
        v9 = (int32_t)sithInventory_GetInventory(v4, SITHBIN_SHIELDS);
        v10 = v9;
        if ( (int)v9 < 0 )
        {
            v10 = 0;
        }
        else if ( (int)v9 > SITHBIN_NUMBINS )
        {
            v10 = SITHBIN_NUMBINS;
        }
        v11 = playerThingIdx;
#ifdef TARGET_IOS
        jkHud_IosUseGauge(0); // Added: the shields and health, on the left gauge
#endif
        //if ( jkHud_blittedShieldIdx != v10 || jkHud_isSuper != playerThings[playerThingIdx].bHasSuperShields )
        {
            jkHud_blittedShieldIdx = v10;
            v12 = jkHud_pArmorNumsSuperSft;
            if ( !playerThings[playerThingIdx].bHasSuperShields )
                v12 = jkHud_pArmorNumSft;
            stdString_snprintf(tmp, 32, "%03d", v10); // v10
#ifdef TARGET_IOS
            // Added: the digit cells are opaque, so at stock size they cover
            // the "000"s drawn into the gauge art exactly; the bigger ones sit
            // elsewhere, so blank both out first (both before either row is
            // drawn, or blanking one would cut into the other). Each 15x7
            // block is sized from its scaled edges: HUD_SCALED rounds down,
            // and its scaled size alone can come up short of the far edge.
            // (not needed once they are blanked in the art: jkHud_IosBlankBakedDigits)
            if (!jkHud_iosBakedDigitsBlank) {
                rdRect rBaked = {jkHud_leftBlitX + HUD_SCALED(23), jkHud_leftBlitY + HUD_SCALED(43),
                                 HUD_SCALED(23 + 15) - HUD_SCALED(23) + 1, HUD_SCALED(43 + 7) - HUD_SCALED(43) + 1};
                std3D_DrawUIClearedRectRGBA(0, 0, 0, 0xFF, &rBaked);
                rBaked.x = jkHud_leftBlitX + HUD_SCALED(13);
                rBaked.y = jkHud_leftBlitY + HUD_SCALED(35);
                rBaked.width = HUD_SCALED(13 + 15) - HUD_SCALED(13) + 1;
                rBaked.height = HUD_SCALED(35 + 7) - HUD_SCALED(35) + 1;
                std3D_DrawUIClearedRectRGBA(0, 0, 0, 0xFF, &rBaked);
            }
            stdFont_DrawAsciiGPU(v12, jkHud_leftBlitX + HUD_SCALED(JKHUD_IOS_SHIELD_X), jkHud_leftBlitY + HUD_SCALED(JKHUD_IOS_SHIELD_Y), 999, tmp, 0, jkPlayer_hudScale * JKHUD_IOS_DIGIT_SCALE);
#else
            stdFont_DrawAsciiGPU(v12, jkHud_leftBlitX + HUD_SCALED(23u), jkHud_leftBlitY + HUD_SCALED(43), 999, tmp, 0, jkPlayer_hudScale);
#endif
            /*stdDisplay_VBufferCopy(
                *jkHud_pStatusLeftBm->mipSurfaces,
                jkHud_pStShieldBm->mipSurfaces[(jkHud_pStShieldBm->numMips - 1) * (SITHBIN_NUMBINS - v10) / SITHBIN_NUMBINS],
                jkHud_pStShieldBm->xPos,
                jkHud_pStShieldBm->yPos,
                0,
                1);*/
            std3D_DrawUIBitmap(jkHud_pStShieldBm, (jkHud_pStShieldBm->numMips - 1) * (SITHBIN_NUMBINS - v10) / SITHBIN_NUMBINS, jkHud_leftBlitX + HUD_SCALED(jkHud_pStShieldBm->xPos), jkHud_leftBlitY + HUD_SCALED(jkHud_pStShieldBm->yPos), NULL, jkPlayer_hudScale, 1);
            v11 = playerThingIdx;
        }
        v13 = (int32_t)v4->actorParams.health;
        v14 = (int32_t)v4->actorParams.maxHealth;
        v15 = v14;
        if ( v13 < 0 )
        {
            v13 = 0;
        }
        else if ( v13 > (int)v14 )
        {
            v13 = v14;
        }
        //if ( jkHud_blittedHealthIdx != v13 || jkHud_isSuper != playerThings[v11].bHasSuperShields )
        {
            jkHud_blittedHealthIdx = v13;
            v16 = v11;
            healthFont = jkHud_pArmorNumsSuperSft;
            jkHud_isSuper = playerThings[v16].bHasSuperShields;
            if ( !jkHud_isSuper )
                healthFont = jkHud_pHelthNumSft;
            stdString_snprintf(tmp, 32, "%03d", v13);
#ifdef TARGET_IOS
            // Added: bigger (see JKHUD_IOS_DIGIT_SCALE)
            stdFont_DrawAsciiGPU(healthFont, jkHud_leftBlitX + HUD_SCALED(JKHUD_IOS_HEALTH_X), jkHud_leftBlitY + HUD_SCALED(JKHUD_IOS_HEALTH_Y), 999, tmp, 0, jkPlayer_hudScale * JKHUD_IOS_DIGIT_SCALE);
#else
            stdFont_DrawAsciiGPU(healthFont, jkHud_leftBlitX + HUD_SCALED(13u), jkHud_leftBlitY + HUD_SCALED(35), 999, tmp, 0, jkPlayer_hudScale);
#endif
            /*stdDisplay_VBufferCopy(
                *jkHud_pStatusLeftBm->mipSurfaces,
                jkHud_pStHealthBm->mipSurfaces[(jkHud_pStHealthBm->numMips - 1) * (v15 - v13) / v15],
                jkHud_pStHealthBm->xPos,
                jkHud_pStHealthBm->yPos,
                0,
                1);*/
            std3D_DrawUIBitmap(jkHud_pStHealthBm, (jkHud_pStHealthBm->numMips - 1) * (v15 - v13) / v15, jkHud_leftBlitX + HUD_SCALED(jkHud_pStHealthBm->xPos), jkHud_leftBlitY + HUD_SCALED(jkHud_pStHealthBm->yPos), NULL, jkPlayer_hudScale, 1);
        }
#ifdef TARGET_IOS
        jkHud_IosUseGauge(1); // Added: the ammo, on the right gauge
#endif
        v18 = jkHud_GetWeaponAmmo(v4);
        //if ( jkHud_blittedAmmoAmt != v18 || jkHud_idk14 != playerThings[playerThingIdx].bHasSuperWeapon )
        {
            ammoFont = jkHud_pAmoNumsSuperSft;
            jkHud_blittedAmmoAmt = v18;
            jkHud_idk14 = playerThings[playerThingIdx].bHasSuperWeapon;
            if ( !jkHud_idk14 )
                ammoFont = jkHud_pAmoNumsSft;
            if ( v18 == -999 )
            {
                _strncpy(tmp, ":::", 0x1Fu);
                tmp[31] = 0;
            }
            else
            {
                stdString_snprintf(tmp, 32, "%03d", v18);
            }
            stdFont_DrawAsciiGPU(ammoFont, jkHud_rightBlitX + HUD_SCALED(13u), jkHud_rightBlitY + HUD_SCALED(19), 999, tmp, 0, jkPlayer_hudScale);
        }
    }
#ifdef TARGET_IOS
    jkHud_IosUseGauge(-1); // Added: the rest at the HUD's own scale, at full strength
#endif

    // MoTS altered: Scope hud
    if (
        jkPlayer_setCrosshair
        && sithCamera_g_pCurCamera->type == 1 
        && !(sithPlayer_g_pLocalPlayerThing->flags & SITH_TF_DEAD) 
        && MOTS_ONLY_COND(!(sithPlayer_g_pLocalPlayerThing->actorParams.flags & SITH_AF_SCOPEHUD))
#ifdef QOL_IMPROVEMENTS
        && jkHud_shouldCrosshairBeShownForWeapon(sithPlayer_g_pLocalPlayerThing)
#endif /* ifdef QOL_IMPROVEMENTS */
  )
    {
        uint32_t tmpInt;
#ifdef QOL_IMPROVEMENTS
        // Scale crosshair with vertical resolution, not horizontal.
        v20 = (flex_d_t)Video_format.height * (0.0015625 / 3.0) * 4.0;
#else
        v20 = (flex_d_t)Video_format.width * 0.0015625;
#endif // QOL_IMPROVEMENTS
        v21 = (int32_t)(v20 + v20 + Video_modeStruct.aViewSizes[Video_modeStruct.viewSizeIdx].xMax - -0.5);
        v22 = v21;
        v23 = (int32_t)((flex_d_t)(unsigned int)Video_format.height * 0.0020833334
                      + (flex_d_t)(unsigned int)Video_format.height * 0.0020833334
                      + Video_modeStruct.aViewSizes[Video_modeStruct.viewSizeIdx].yMax
                      - -0.5);
        if ( Video_format.format.bpp == 8 )
            tmpInt = 48;
        else
            tmpInt = stdColor_Indexed8ToRGB16(0x30u, (rdColor24 *)Video_aPalette, &Video_format.format);
        v24 = (int32_t)(v20 * 18.0 * jkPlayer_crosshairScale - -0.5);
        v25 = (int32_t)(v20 * 6.0 * jkPlayer_crosshairScale - -0.5);
        
        //rdPrimit2_DrawClippedLine(Video_pCanvas, v22 - v24, v23,       v22 - v25, v23,       tmpInt, -1);
        //rdPrimit2_DrawClippedLine(Video_pCanvas, v22 + v25, v23,       v22 + v24, v23,       tmpInt, -1);
        //rdPrimit2_DrawClippedLine(Video_pCanvas, v22,       v23 - v24, v22,       v23 - v25, tmpInt, -1);
        //rdPrimit2_DrawClippedLine(Video_pCanvas, v22,       v23 + v25, v22,       v23 + v24, tmpInt, -1);

        flex_t line_len = v24 - v25 + 1;
        flex_t line_width = jkPlayer_crosshairLineWidth;

        rdRect rect1 = {(int)(v22 - v24), (int)(v23-(line_width/2)), (int)(line_len), (int)(line_width)}; // left
        rdRect rect2 = {(int)(v22 + v25), (int)(v23-(line_width/2)), (int)(line_len), (int)(line_width)}; // right
        rdRect rect3 = {(int)(v22-(line_width/2)), (int)(v23 - v24), (int)(line_width), (int)(line_len)}; // up
        rdRect rect4 = {(int)(v22-(line_width/2)), (int)(v23 + v25), (int)(line_width), (int)(line_len)}; // down

        std3D_DrawUIClearedRect(tmpInt, &rect1);
        std3D_DrawUIClearedRect(tmpInt, &rect2);
        std3D_DrawUIClearedRect(tmpInt, &rect3);
        std3D_DrawUIClearedRect(tmpInt, &rect4);

        //rdRect rect1a = {(flex_d_t)Video_format.width/2, (flex_d_t)Video_format.height/2, 20, 20};
        //std3D_DrawUIClearedRect(tmpInt, &rect1a);
    }

    rdScreenPoint tmpScreenPt;
    if ( jkHud_bHasTarget && jkHud_pTargetThing && rdPrimit3_GetScreenCoord(&jkHud_pTargetThing->position, &tmpScreenPt) )
    {
        flex_t valSin, valCos;
        a2 = sithTime_g_secGameTime * 200.0;
        if ( Video_format.format.is16bit )
        {
            stdMath_SinCos(a2, &valSin, &valCos);
            v58 = valSin * 20.0;
            rdPrimit2_DrawClippedCircle(pOverlayCanvas, tmpScreenPt.x, tmpScreenPt.y, v58, 20.0, jkHud_targetRed16, -1);
            a2c = (sithTime_g_secGameTime - 0.1) * 200.0;
            stdMath_SinCos(a2c, &valSin, &valCos);
            v59 = valSin * 20.0;
            rdPrimit2_DrawClippedCircle(pOverlayCanvas, tmpScreenPt.x, tmpScreenPt.y, v59, 20.0, jkHud_targetGreen16, -1);
            a2d = (sithTime_g_secGameTime - 0.2) * 200.0;
            stdMath_SinCos(a2d, &valSin, &valCos);
            v26 = jkHud_targetBlue16;
        }
        else
        {
            stdMath_SinCos(a2, &valSin, &valCos);
            v56 = valSin * 20.0;
            rdPrimit2_DrawClippedCircle(pOverlayCanvas, tmpScreenPt.x, tmpScreenPt.y, v56, 20.0, jkHud_targetRed, -1);
            a2a = (sithTime_g_secGameTime - 0.1) * 200.0;
            stdMath_SinCos(a2a, &valSin, &valCos);
            v57 = valSin * 20.0;
            rdPrimit2_DrawClippedCircle(pOverlayCanvas, tmpScreenPt.x, tmpScreenPt.y, v57, 20.0, jkHud_targetBlue, -1);
            a2b = (sithTime_g_secGameTime - 0.2) * 200.0;
            stdMath_SinCos(a2b, &valSin, &valCos);
            v26 = jkHud_targetGreen;
        }
        v60 = valSin * 20.0;
        rdPrimit2_DrawClippedCircle(pOverlayCanvas, tmpScreenPt.x, tmpScreenPt.y, v60, 20.0, v26, -1);
    }

    
    if ( jkHud_bViewScores )
    {
        char tmpFname[16];
        for (v27 = 0; v27 < 5; v27++)
        {
            jkHud_aTeamScores[v27].field_0 = v27;
            jkHud_aTeamScores[v27].field_8 = 0;
            jkHud_aTeamScores[v27].field_C = 0;
        }
        v29 = 0;
        v30 = 0;
        jkHud_numPlayers = 0;
        if ( jkPlayer_maxPlayers )
        {
            playerInfoIter = &jkPlayer_playerInfos[0];
            do
            {
                v32 = playerInfoIter;
                if ((playerInfoIter->flags & 1) != 0)
                {
                    stdString_SafeWStrCopy(jkHud_aPlayerScores[v29].playerName, playerInfoIter->player_name, 0x20);
                    v33 = v32->pLocalPlayer->renderData.model3->filename;
                    stdFnames_CopyShortName(tmpFname, 16, v33);
                    jkGuiTitle_sub_4189A0(tmpFname);
                    // MOTS altered here "_SHORT" TODO
                    /*
                            _sprintf(local_11c,"%s_SHORT",&local_14c);
                            pwVar7 = jkStrings_GetUniString(local_11c);
                            if (pwVar7 == (char16_t *)0x0) {
                                pwVar7 = jkStrings_GetUniStringWithFallback((char *)&local_14c);
                            }
                    */
                    v34 = jkStrings_GetUniStringWithFallback(tmpFname);
                    stdString_SafeWStrCopy(jkHud_aPlayerScores[jkHud_numPlayers].modelName, v34, 0x20);
                    v35 = jkHud_numPlayers;
                    v36 = v32->score;
                    jkHud_aPlayerScores[jkHud_numPlayers].score = v36;
                    jkHud_aPlayerScores[jkHud_numPlayers].teamNum = playerInfoIter->teamNum;
                    jkHud_aTeamScores[playerInfoIter->teamNum].field_8 = 1;
                    jkHud_aTeamScores[playerInfoIter->teamNum].field_C++;
                    v29 = v35 + 1;
                    jkHud_numPlayers = v29;
                }
                ++v30;
                ++playerInfoIter;
            }
            while ( v30 < jkPlayer_maxPlayers );
        }
        _qsort(jkHud_aPlayerScores, v29, sizeof(jkHudPlayerScore), jkHud_SortPlayerScore);
        if ( (sithNet_MultiModeFlags & MULTIMODEFLAG_TEAMS) != 0 )
        {
            v39 = &jkHud_aTeamScores[0];
            v40 = sithNet_teamScore;
            for (int i = 0; i < 5; i++)
            {
                v41 = *v40++;
                v39->score = v41;
                v39++;
            }
            _qsort(jkHud_aTeamScores, 5u, sizeof(jkHudTeamScore), jkHud_SortTeamScore);
        }
        if ( jkHud_bViewScores == 1 )
        {
            a4.width = HUD_SCALED(9);
            a4.x = jkHud_rectViewScores.x + HUD_SCALED(20);
            a4.height = HUD_SCALED(stdFont_GetHeight(jkHud_pMsgFontSft) - 2);
            v49 = jkStrings_GetUniStringWithFallback("HUD_TEAMSCORESTITLE");
            stdFont_Draw4GPU(
                jkHud_pMsgFontSft,
                jkHud_rectViewScores.x,
                HUD_SCALED(60),
                jkHud_rectViewScores.width,
                jkHud_rectViewScores.height,
                1,
                v49,
                1,
                jkPlayer_hudScale);
            v50 = jkStrings_GetUniStringWithFallback("HUD_TEAMNAME");
            stdFont_Draw4GPU(
                jkHud_pMsgFontSft,
                jkHud_rectViewScores.x + HUD_SCALED(40),
                HUD_SCALED(80),
                jkHud_rectViewScores.width,
                jkHud_rectViewScores.height,
                0,
                v50,
                1,
                jkPlayer_hudScale);
            v51 = jkStrings_GetUniStringWithFallback("HUD_TEAMPLAYERS");
            stdFont_Draw4GPU(
                jkHud_pMsgFontSft,
                jkHud_rectViewScores.x + HUD_SCALED(80),
                HUD_SCALED(80),
                jkHud_rectViewScores.width,
                jkHud_rectViewScores.height,
                0,
                v51,
                1,
                jkPlayer_hudScale);
            v52 = jkStrings_GetUniStringWithFallback("HUD_TEAMSCORE");
            stdFont_Draw4GPU(
                jkHud_pMsgFontSft,
                jkHud_rectViewScores.x + HUD_SCALED(140),
                HUD_SCALED(80),
                jkHud_rectViewScores.width,
                jkHud_rectViewScores.height,
                0,
                v52,
                1,
                jkPlayer_hudScale);
            v53 = HUD_SCALED(100);
            v54 = jkHud_aTeamScores;
            for (int i = 0; i < 5; i++)
            {
                if ( v54->field_8 )
                {
                    a4.y = v53 + 1;
                    /*if ( Video_format.format.is16bit )
                        stdDisplay_VBufferFill(Video_pMenuBuffer, jkHud_aTeamColors16bpp[v54->field_0], &a4);
                    else
                        stdDisplay_VBufferFill(Video_pMenuBuffer, jkHud_aTeamColors8bpp[v54->field_0], &a4);*/
                    std3D_DrawUIClearedRect(jkHud_aTeamColors8bpp[v54->field_0], &a4);
                    switch ( v54->field_0 )
                    {
                        case 1:
                            v55 = jkStrings_GetUniStringWithFallback("GUI_RED");
                            goto LABEL_115;
                        case 2:
                            v55 = jkStrings_GetUniStringWithFallback("GUI_GOLD");
                            goto LABEL_115;
                        case 3:
                            v66 = jkStrings_GetUniStringWithFallback("GUI_BLUE");
                            stdFont_Draw1GPU(jkHud_pMsgFontSft, jkHud_rectViewScores.x + HUD_SCALED(40), v53, jkHud_rectViewScores.width, v66, 1, jkPlayer_hudScale);
                            goto LABEL_116;
                        case 4:
                            v55 = jkStrings_GetUniStringWithFallback("GUI_GREEN");
                            goto LABEL_115;
                        default:
                            v55 = jkStrings_GetUniStringWithFallback("GUI_NONE");
LABEL_115:
                            stdFont_Draw1GPU(jkHud_pMsgFontSft, jkHud_rectViewScores.x + HUD_SCALED(40), v53, jkHud_rectViewScores.width, v55, 1, jkPlayer_hudScale);
LABEL_116:
                            jk_snwprintf(a6, 0x80u, u"%4d", v54->field_C);
                            stdFont_Draw1GPU(jkHud_pMsgFontSft, jkHud_rectViewScores.x + HUD_SCALED(90), v53, jkHud_rectViewScores.width, a6, 1, jkPlayer_hudScale);
                            jk_snwprintf(a6, 0x80u, u"%4d", v54->score);
                            stdFont_Draw1GPU(jkHud_pMsgFontSft, jkHud_rectViewScores.x + HUD_SCALED(150), v53, jkHud_rectViewScores.width, a6, 1, jkPlayer_hudScale);
                            v53 += HUD_SCALED(stdFont_GetHeight(jkHud_pMsgFontSft) + jkHud_pMsgFontSft->marginY);
                            break;
                    }
                }
                ++v54;
            }
            jkHud_idk16 = 1;
        }
        else if ( jkHud_bViewScores == 2 )
        {
            a4.x = jkHud_rectViewScores.x;
            a4.width = HUD_SCALED(9);
            a4.height = HUD_SCALED(stdFont_GetHeight(jkHud_pMsgFontSft) - 2);
            v42 = jkStrings_GetUniStringWithFallback("HUD_PLAYERSCORES");
            stdFont_Draw4GPU(
                jkHud_pMsgFontSft,
                jkHud_rectViewScores.x,
                HUD_SCALED(60),
                jkHud_rectViewScores.width,
                jkHud_rectViewScores.height,
                1,
                v42,
                1,
                jkPlayer_hudScale);
            v43 = jkHud_dword_553ED0;
            v44 = HUD_SCALED(80);
            v45 = jkHud_dword_553ED0;
            if ( jkHud_dword_553ED0 < jkHud_numPlayers )
            {
                v46 = &jkHud_aPlayerScores[jkHud_dword_553ED0];
                while ( v45 < v43 + 8 )
                {
                    a4.y = v44 + 1;
                    if ( (sithNet_MultiModeFlags & MULTIMODEFLAG_TEAMS) != 0 )
                    {
                        v47 = v46->teamNum;
                        if ( v46->teamNum )
                        {
                            if ( Video_format.format.is16bit )
                                v48 = jkHud_aTeamColors16bpp[v47];
                            else
                                v48 = jkHud_aTeamColors8bpp[v47];
                            //stdDisplay_VBufferFill(Video_pMenuBuffer, v48, &a4);
                            std3D_DrawUIClearedRect(v48, &a4);
                        }
                    }
                    jk_snwprintf(a6, 0x11u, u"%.16ls", v46);
                    stdFont_Draw1GPU(jkHud_pMsgFontSft, jkHud_rectViewScores.x + HUD_SCALED(10), v44, jkHud_rectViewScores.width, a6, 1, jkPlayer_hudScale);
                    jk_snwprintf(a6, 0x80u, u"(%.8ls)", v46->modelName);
                    stdFont_Draw1GPU(jkHud_pMsgFontSft, jkHud_rectViewScores.x + HUD_SCALED(130), v44, jkHud_rectViewScores.width, a6, 1, jkPlayer_hudScale);
                    jk_snwprintf(a6, 0x80u, u"%4d", v46->score);
                    stdFont_Draw1GPU(jkHud_pMsgFontSft, jkHud_rectViewScores.x + HUD_SCALED(190), v44, jkHud_rectViewScores.width, a6, 1, jkPlayer_hudScale);
                    ++v46;
                    v44 += HUD_SCALED(stdFont_GetHeight(jkHud_pMsgFontSft) + jkHud_pMsgFontSft->marginY);
                    if ( ++v45 >= jkHud_numPlayers )
                        break;
                    v43 = jkHud_dword_553ED0;
                }
            }
            jkHud_idk16 = 2;
        }
    }
    else
    {
        jkHud_idk16 = 0;
    }

    // Debug overlay (GPU HUD path): FPS (+ memory pressure on Dreamcast).
#if defined(TARGET_DREAMCAST)
    if (dcDebug_PadInPort4())
#elif defined(DEBUG_QOL_CHEATS)
    if (1)
#else
    if (0)
#endif
    {
        int fps = (int)sithTime_g_fps;
        if (fps > 999) fps = 999;
        if (fps < 0) fps = 0;
        memset(tmp, 0, 32);
        stdString_snprintf(tmp, 32, "%03d", fps);
        stdFont_DrawAsciiGPU(jkHud_pMsgFontSft, jkHud_leftBlitX, jkHud_leftBlitY, 999, tmp, 1, jkPlayer_hudScale);
#ifdef TARGET_DREAMCAST
        char dbgLine[48];
        int dbgY = jkHud_leftBlitY + 14;
        for (int dbgI = 0; dcDebug_GetOverlayLine(dbgI, dbgLine, sizeof(dbgLine)); dbgI++) {
            stdFont_DrawAsciiGPU(jkHud_pMsgFontSft, jkHud_leftBlitX, dbgY, 999, dbgLine, 1, jkPlayer_hudScale);
            dbgY += 14;
        }
#endif
    }

#ifdef SDL2_RENDER
    stdDisplay_VBufferUnlock(Video_pCanvasOverlayMap->pVBuffer);
    stdDisplay_VBufferUnlock(Video_pCanvas->pVBuffer);
#endif
}

int jkHud_GetWeaponAmmo(SithThing *player)
{
    if (Main_bMotsCompat) {
        int binIdxWeap;
        int binIdx;
        SithInventoryItem *pItemInfo;
        int weaponToAmmo [21];
        
        weaponToAmmo[5] = SITHBIN_CARBPELLETS;
        weaponToAmmo[20] = SITHBIN_CARBPELLETS;
        weaponToAmmo[2] = SITHBIN_ENERGY;
        weaponToAmmo[3] = SITHBIN_ENERGY;
        weaponToAmmo[12] = SITHBIN_ENERGY;
        weaponToAmmo[13] = SITHBIN_ENERGY;
        weaponToAmmo[6] = SITHBIN_POWER;
        weaponToAmmo[9] = SITHBIN_POWER;
        weaponToAmmo[15] = SITHBIN_POWER;
        weaponToAmmo[0] = -1;
        weaponToAmmo[1] = -1;
        weaponToAmmo[4] = SITHBIN_MOTS_THERMAL_DETONATOR;
        weaponToAmmo[7] = SITHBIN_RAILCHARGES;
        weaponToAmmo[8] = SITHBIN_MOTS_SEQUENCER_CHARGE;
        weaponToAmmo[10] = SITHBIN_EWEB_ROUNDS;
        weaponToAmmo[11] = -1;
        weaponToAmmo[14] = SITHBIN_MOTS_FLASH_BOMB;
        weaponToAmmo[16] = -1;
        weaponToAmmo[17] = SITHBIN_SEEKRAILS;
        weaponToAmmo[18] = SITHBIN_MOTS_SEQUENCER_CHARGE;
        weaponToAmmo[19] = -1;

        binIdxWeap = sithInventory_SelectWeaponPrior(player->actorParams.pPlayer->curWeaponID);
        if (binIdxWeap < 0) {
            return -999;
        }
        binIdx = weaponToAmmo[binIdxWeap];
        if (binIdx < 0xb) {
            binIdx = sithInventory_SelectWeaponFollowing(binIdx);
        }
        if (binIdx == -1) {
            return -999;
        }
        pItemInfo = sithInventory_GetBin(player,binIdx);
        if (!pItemInfo) {
            return -999;
        }
        binIdxWeap = (int)pItemInfo->amount;
        if (binIdxWeap < 0) {
            binIdxWeap = 0;
        }
        return binIdxWeap;
    }
    else {
        SithPlayer *v1; // eax
        int v2; // eax
        BOOL v3; // ecx
        int v4; // eax
        int binidx; // eax
        SithInventoryItem *v6; // eax
        int weaponToAmmo[11]; // [esp+4h] [ebp-2Ch]

        weaponToAmmo[2] = SITHBIN_ENERGY;
        weaponToAmmo[3] = SITHBIN_ENERGY;
        weaponToAmmo[5] = SITHBIN_POWER;
        weaponToAmmo[6] = SITHBIN_POWER;
        weaponToAmmo[9] = SITHBIN_POWER;
        v1 = player->actorParams.pPlayer;
        weaponToAmmo[4] = SITHBIN_THERMAL_DETONATOR;
        v2 = v1->curWeaponID;
        weaponToAmmo[0] = -1;
        weaponToAmmo[1] = -1;
        weaponToAmmo[7] = SITHBIN_RAILCHARGES;
        weaponToAmmo[8] = SITHBIN_SEQUENCER_CHARGE;
        weaponToAmmo[10] = -1;
        if ( v2 < 0 )
            return -999;
        if (v2 > 10)
            return -999;
        binidx = weaponToAmmo[v2];
        if ( binidx == -1 )
            return -999;
        v6 = sithInventory_GetBin(player, binidx);
        if ( !v6 )
            return -999;
        v4 = (int32_t)v6->amount;
        if ( v4 < 0 )
            v4 = 0;
        return v4;
    }
}

int jkHud_Chat()
{
    size_t v0; // eax
    char16_t *v2; // [esp-8h] [ebp-108h]
    char16_t *v3; // [esp-8h] [ebp-108h]
    char16_t tmp[256]; // [esp+0h] [ebp-100h] BYREF

    // Added: Android/similar
    stdControl_ShowSystemKeyboard();

    jkHud_bChatOpen = 1;
    jkHud_chatStr[0] = 0;
    jkHud_chatStrPos = 0;
    jkHud_dword_552D10 = (sithNet_isMulti != 0) - 2;
    stdControl_bDisableKeyboard = 1;
    if ( sithNet_isMulti )
    {
        if ( sithNet_isMulti != 0 )
        {
            v2 = jkStrings_GetUniStringWithFallback("HUD_SENDTOALL");
            stdString_SafeWStrCopy(tmp, v2, 0x80u);
        }
    }
    else
    {
        v3 = jkStrings_GetUniStringWithFallback("HUD_COMMAND");
        stdString_SafeWStrCopy(tmp, v3, 0x80u);
    }
    v0 = _wcslen(tmp);
    stdString_CharToWchar(&tmp[v0], jkHud_chatStr, 127 - v0);
    tmp[127] = 0;
    return jkDev_sub_41FB80(103, tmp);
}

// MOTS altered
void jkHud_SendChat(char a1)
{
    int v1; // eax
    size_t v2; // eax
    char16_t *v3; // [esp-8h] [ebp-10Ch]
    char16_t *v4; // [esp-8h] [ebp-10Ch]
    char16_t tmp[256]; // [esp+4h] [ebp-100h] BYREF

    if ( a1 == VK_RETURN )
    {
        if ( jkHud_chatStrPos )
        {
            if ( jkHud_dword_552D10 == -1 && sithNet_isMulti )
            {
                _sprintf(std_g_genBuffer, "You say, '%s'", jkHud_chatStr);
                jkDev_DebugLog(std_g_genBuffer);
                sithMulti_SendChat(jkHud_chatStr, -1, playerThingIdx);
            }
            else if ( !jkDev_TryCommand(jkHud_chatStr) )
            {
                sithConsole_ExeCommand(jkHud_chatStr);
            }
        }
        jkHud_idk_time(); // Inlined
    }
    else
    {
        if ( a1 == VK_BACK )
        {
            if ( jkHud_chatStrPos )
                jkHud_chatStr[--jkHud_chatStrPos] = 0;
        }
        else if ( a1 == VK_TAB )
        {
            if ( sithNet_isMulti )
                jkHud_dword_552D10 = (jkHud_dword_552D10 == -2) - 2;
        }
        else
        {
            v1 = jkHud_chatStrPos;
            if ( (unsigned int)jkHud_chatStrPos < 0x7F )
            {
                jkHud_chatStr[jkHud_chatStrPos] = a1;
                jkHud_chatStr[v1 + 1] = 0;
                jkHud_chatStrPos = v1 + 1;
            }
        }
        if ( jkHud_dword_552D10 == -2 )
        {
            v4 = jkStrings_GetUniStringWithFallback("HUD_COMMAND");
            stdString_SafeWStrCopy(tmp, v4, 0x80u);
        }
        else if ( jkHud_dword_552D10 == -1 )
        {
            v3 = jkStrings_GetUniStringWithFallback("HUD_SENDTOALL");
            stdString_SafeWStrCopy(tmp, v3, 0x80u);
        }
        v2 = _wcslen(tmp);
        stdString_CharToWchar(&tmp[v2], jkHud_chatStr, 127 - v2);
        tmp[127] = 0;
        jkDev_sub_41FB80(103, tmp);
    }
}

void jkHud_SetTargetColors(int *color_idxs)
{
    jkHud_targetRed = color_idxs[0];
    jkHud_targetBlue = color_idxs[1];
    jkHud_targetGreen = color_idxs[2];
    jkHud_targetRed16 = stdColor_Indexed8ToRGB16(color_idxs[0] & 0xFF, (rdColor24 *)Video_aPalette, &Video_format.format);
    jkHud_targetGreen16 = stdColor_Indexed8ToRGB16(color_idxs[1] & 0xFF, (rdColor24 *)Video_aPalette, &Video_format.format);
    jkHud_targetBlue16 = stdColor_Indexed8ToRGB16(color_idxs[2] & 0xFF, (rdColor24 *)Video_aPalette, &Video_format.format);
}

void jkHud_SetTarget(SithThing *target)
{
    jkHud_pTargetThing = target;
    if ( target )
        jkHud_bHasTarget = 1;
}

void jkHud_EndTarget()
{
    jkHud_bHasTarget = 0;
    jkHud_pTargetThing = NULL;
}

int jkHud_SortPlayerScore(const void* a, const void* b)
{
    const jkHudPlayerScore *a1 = (const jkHudPlayerScore *)a;
    const jkHudPlayerScore *a2 = (const jkHudPlayerScore *)b;
    return a2->score - a1->score;
}

int jkHud_SortTeamScore(const void* a, const void* b)
{
    const jkHudTeamScore *a1 = (const jkHudTeamScore *)a;
    const jkHudTeamScore *a2 = (const jkHudTeamScore *)b;
    return a2->score - a1->score;
}

void jkHud_Tally()
{
    if ( !sithNet_isMulti )
        return;
    switch ( jkHud_bViewScores )
    {
        case 0:
            if ( (sithNet_MultiModeFlags & MULTIMODEFLAG_TEAMS) != 0 )
            {
                jkHud_bViewScores = 1;
                return;
            }
            goto LABEL_9;
        case 1:
LABEL_9:
            jkHud_bViewScores = 2;
            jkHud_dword_553ED0 = 0;
            jkHud_numPlayers = 0;
            return;
        case 2:
            jkHud_dword_553ED0 += 8;
            if ( jkHud_dword_553ED0 > jkHud_numPlayers )
            {
                jkHud_bViewScores = 0;
                jkHud_tallyWhich = 2;
            }
            break;
    }
}

void jkHud_idk_time()
{
    jkHud_chatStrPos = 0;
    jkHud_bChatOpen = 0;
    jkDev_sub_41FC90(103);
    stdControl_Flush();
    stdControl_bDisableKeyboard = 0;

    // Added: Android/similar
    stdControl_HideSystemKeyboard();
}

int jkHud_chat2()
{
    size_t v0; // eax
    char16_t *v2; // [esp-8h] [ebp-108h]
    char16_t *v3; // [esp-8h] [ebp-108h]
    char16_t a1[128]; // [esp+0h] [ebp-100h] BYREF

    if ( jkHud_dword_552D10 == -2 )
    {
        v3 = jkStrings_GetUniStringWithFallback("HUD_COMMAND");
        _wcsncpy(a1, v3, 0x80u);
    }
    else if ( jkHud_dword_552D10 == -1 )
    {
        v2 = jkStrings_GetUniStringWithFallback("HUD_SENDTOALL");
        _wcsncpy(a1, v2, 0x80u);
    }
    v0 = _wcslen(a1);
    stdString_CharToWchar(&a1[v0], jkHud_chatStr, 127 - v0);
    a1[127] = 0;
    return jkDev_sub_41FB80(103, a1);
}

#ifdef QOL_IMPROVEMENTS
BOOL jkHud_shouldCrosshairBeShownForWeapon(SithThing *player) {
  int currentWeapon = sithInventory_GetCurrentWeapon(player);
  if (currentWeapon == SITHBIN_FISTS || MOTS_ONLY_FLAG(currentWeapon == SITHBIN_MOTS_FISTS)) {
    return jkPlayer_setCrosshairOnFist;
  }

  if (currentWeapon == SITHBIN_LIGHTSABER || MOTS_ONLY_FLAG(currentWeapon == SITHBIN_MOTS_LIGHTSABER)){
    return jkPlayer_setCrosshairOnLightsaber;
  }

  return 1;
}
#endif /* ifdef QOL_IMPROVEMENTS */

#ifndef _ENHANCED_IOSWEAPONPICS_H
#define _ENHANCED_IOSWEAPONPICS_H

// Added: entire file. The touch overlay's weapon wheel (NEXT WPN) as pictures:
// each weapon drawn from the player's own game files -- its 3D pickup model
// (3do\*.3do), that model's materials (3do\mat\*.mat, mat\*.mat) and the
// game's palette (misc\cmp\dflt.cmp), never shipped with the app -- by a small
// software renderer here, once, when the overlay first wants them:
//   - read through the game's file system on its own thread
//     (iosWeaponPics_ReadFiles), then drawn anywhere (iosWeaponPics_Make: some
//     tens to hundreds of milliseconds, touching nothing of the game's);
//   - each model turned to show its side (the owner's approved previews: the
//     guns from their left, a little from above; the thermal and the
//     sequencer charge from above; the fist level, light from the front),
//     flat-shaded with one light and the face's own extra light, its colours
//     lifted for a dark wheel, cropped, made smooth, then a thin light rim and
//     a soft dark shadow round it, so dark metal reads on dark glass;
//   - the lightsaber as its hilt stood upright with a glowing blade out of the
//     emitter (Jedi Knight green, Mysteries of the Sith Mara's purple), turned
//     38 degrees; Mysteries of the Sith's scope rifle the rifle with its scope,
//     its manual sequencer the hand trigger alone;
//   - and where each goes in its slice (iosWeaponPics_Fit): the biggest it
//     fits, turned a little where that buys real room, clear of the slice's
//     ammo count.
// Plain C. With a model missing or not read, that weapon has no picture, and
// the overlay keeps its text wheel.

#ifdef JK_ENHANCED

#ifdef __cplusplus
extern "C" {
#endif

#define IOSWEAPONPICS_MAX 17

// The files the pictures are drawn from, read in one go
typedef struct iosWeaponPicsFiles iosWeaponPicsFiles;

// Reads one file (a path as the game names it: "3do\\bryp.3do") into a
// malloc'd buffer: 1 if read
typedef int (*iosWeaponPics_ReadFn)(void* ctx, const char* path, unsigned char** pData, int* pLen);

// Every file the game's (bMots) pictures need, read with fn; NULL if none of
// the models could be read
iosWeaponPicsFiles* iosWeaponPics_ReadFilesWith(int bMots, iosWeaponPics_ReadFn fn, void* ctx);
#ifndef IOSWEAPONPICS_STANDALONE
// ...read through the game's own file system (its GOBs), on the game's thread
iosWeaponPicsFiles* iosWeaponPics_ReadFiles(int bMots);
#endif
void iosWeaponPics_FreeFiles(iosWeaponPicsFiles* f);

// Draws every weapon's picture from the files, px pixels on its longer side:
// the number made (0: none, the text wheel). Can run on another thread while
// nothing else here is used. Replaces the pictures made before.
int iosWeaponPics_Make(const iosWeaponPicsFiles* f, int px);
// The game the pictures were made for (1 Mysteries of the Sith, 0 Jedi
// Knight), -1 none
int iosWeaponPics_Game(void);
// A weapon's picture (its bin: Jedi Knight's 1-10, Mysteries of the Sith's
// 121-140), premultiplied RGBA, w x h; NULL if it has none
const unsigned char* iosWeaponPics_Pic(int bin, int* pW, int* pH);
// Whether a weapon of the made game shows an ammo count in its slice (and so
// keeps its picture clear of it)
int iosWeaponPics_HasAmmo(int bin);
// Lets go of the pictures' pixels (once copied: the fits still work)
void iosWeaponPics_FreePixels(void);
void iosWeaponPics_Free(void);

// Where a weapon's picture goes in its slice: the slice's middle (degrees
// anticlockwise from the right, as the overlay's maps), its width in degrees,
// the ring's inner and outer radius (points): the picture's middle (*pX right,
// *pY down from the wheel's centre, points), its scale (points per picture
// pixel) and its turn (*pRotDeg, degrees anticlockwise on screen). Also where
// the slice's ammo count goes (*pAmmoR, its radius) and its size (*pAmmoPt).
// 1 if it has a picture.
typedef struct {
    float x, y, scale, rotDeg;
    float ammoR, ammoPt;
} iosWeaponPicFit;
int iosWeaponPics_Fit(int bin, float midDeg, float spanDeg, float r0, float r1, iosWeaponPicFit* pFit);

#ifdef __cplusplus
}
#endif

#endif // JK_ENHANCED

#endif // _ENHANCED_IOSWEAPONPICS_H

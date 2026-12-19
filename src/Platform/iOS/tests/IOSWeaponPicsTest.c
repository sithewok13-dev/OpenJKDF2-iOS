/*
 * Added: a test of the weapon wheel's pictures (src/Enhanced/iosWeaponPics.c),
 * drawn from the player's own game files: reads them from the GOBs given,
 * draws every weapon's picture and writes each as a PNG into the folder given,
 * with fits.txt (where each goes in its slice of a 168 pt ring, the overlay's
 * largest), to look at beside the approved previews. Game files and the
 * pictures stay local: never in the repository.
 *
 *   cc -std=c99 -O2 -Wall -Wextra -DJK_ENHANCED -DIOSWEAPONPICS_STANDALONE -I src/Enhanced \
 *      src/Enhanced/iosWeaponPics.c src/Platform/iOS/tests/IOSWeaponPicsTest.c -lm -o /tmp/wpics
 *   /tmp/wpics jk <outdir> <px> Res2.gob [Res1hi.gob ...]
 *   /tmp/wpics mots <outdir> <px> JKMRES.GOO [JKM.GOO ...]
 *
 * (from the repository's top). Exits 1 if no picture was made or any is missing.
 */

#include "iosWeaponPics.h"

#include <ctype.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

// ------------------------------------------------------------ GOB files

static const char* g_aGob[8];
static int g_nGob;

static unsigned rd32(const unsigned char* d) { return d[0] | (d[1] << 8) | (d[2] << 16) | ((unsigned)d[3] << 24); }

static int SameName(const char* a, const char* b)
{
    for (; *a && *b; a++, b++)
        if (tolower((unsigned char)*a) != tolower((unsigned char)*b)) return 0;
    return *a == *b;
}

static int GobRead(void* ctx, const char* path, unsigned char** pData, int* pLen)
{
    (void)ctx;
    for (int g = 0; g < g_nGob; g++) {
        FILE* f = fopen(g_aGob[g], "rb");
        if (!f) continue;
        unsigned char h[12];
        if (fread(h, 1, 12, f) != 12 || memcmp(h, "GOB ", 4)) { fclose(f); continue; }
        fseek(f, (long)rd32(h + 8), SEEK_SET);
        unsigned char nb[4];
        if (fread(nb, 1, 4, f) != 4) { fclose(f); continue; }
        unsigned n = rd32(nb);
        for (unsigned i = 0; i < n; i++) {
            unsigned char e[136];
            if (fread(e, 1, 136, f) != 136) break;
            char name[129];
            memcpy(name, e + 8, 128);
            name[128] = 0;
            if (!SameName(name, path)) continue;
            unsigned off = rd32(e), size = rd32(e + 4);
            unsigned char* d = (unsigned char*)malloc(size ? size : 1);
            fseek(f, (long)off, SEEK_SET);
            if (!d || fread(d, 1, size, f) != size) { free(d); fclose(f); return 0; }
            fclose(f);
            *pData = d;
            *pLen = (int)size;
            return 1;
        }
        fclose(f);
    }
    return 0;
}

// ------------------------------------------------------------ PNG (stored)

static unsigned g_crcTab[256];
static void CrcInit(void)
{
    for (unsigned n = 0; n < 256; n++) {
        unsigned c = n;
        for (int k = 0; k < 8; k++) c = (c & 1) ? 0xEDB88320u ^ (c >> 1) : c >> 1;
        g_crcTab[n] = c;
    }
}
static unsigned Crc(unsigned c, const unsigned char* d, size_t n)
{
    for (size_t i = 0; i < n; i++) c = g_crcTab[(c ^ d[i]) & 0xFF] ^ (c >> 8);
    return c;
}
static void Be32(unsigned char* o, unsigned v) { o[0] = v >> 24; o[1] = v >> 16; o[2] = v >> 8; o[3] = v; }
static void Chunk(FILE* f, const char* type, const unsigned char* d, size_t n)
{
    unsigned char b[4];
    Be32(b, (unsigned)n);
    fwrite(b, 1, 4, f);
    unsigned c = Crc(0xFFFFFFFFu, (const unsigned char*)type, 4);
    if (n) c = Crc(c, d, n);
    fwrite(type, 1, 4, f);
    if (n) fwrite(d, 1, n, f);
    Be32(b, c ^ 0xFFFFFFFFu);
    fwrite(b, 1, 4, f);
}

// premultiplied RGBA written as a straight-alpha PNG
static int WritePng(const char* path, const unsigned char* px, int w, int h)
{
    size_t raw = (size_t)(w * 4 + 1) * h;
    unsigned char* r = (unsigned char*)malloc(raw);
    if (!r) return 0;
    for (int y = 0; y < h; y++) {
        r[y * (w * 4 + 1)] = 0;
        for (int x = 0; x < w; x++) {
            const unsigned char* s = &px[(y * w + x) * 4];
            unsigned char* o = &r[y * (w * 4 + 1) + 1 + x * 4];
            for (int c = 0; c < 3; c++) o[c] = s[3] ? (unsigned char)(s[c] * 255 / s[3]) : 0;
            o[3] = s[3];
        }
    }
    size_t nBlocks = (raw + 65534) / 65535;
    size_t zn = 2 + raw + nBlocks * 5 + 4;
    unsigned char* z = (unsigned char*)malloc(zn);
    if (!z) { free(r); return 0; }
    size_t at = 0;
    z[at++] = 0x78; z[at++] = 0x01;
    unsigned a = 1, b = 0;
    for (size_t i = 0; i < raw; i++) { a = (a + r[i]) % 65521; b = (b + a) % 65521; }
    for (size_t off = 0; off < raw; off += 65535) {
        size_t n = raw - off < 65535 ? raw - off : 65535;
        z[at++] = off + n >= raw;
        z[at++] = n & 0xFF; z[at++] = n >> 8; z[at++] = ~n & 0xFF; z[at++] = (~n >> 8) & 0xFF;
        memcpy(z + at, r + off, n);
        at += n;
    }
    Be32(z + at, (b << 16) | a);
    at += 4;
    FILE* f = fopen(path, "wb");
    if (!f) { free(r); free(z); return 0; }
    static const unsigned char sig[8] = { 137, 80, 78, 71, 13, 10, 26, 10 };
    fwrite(sig, 1, 8, f);
    unsigned char ih[13];
    Be32(ih, (unsigned)w); Be32(ih + 4, (unsigned)h);
    ih[8] = 8; ih[9] = 6; ih[10] = 0; ih[11] = 0; ih[12] = 0;
    Chunk(f, "IHDR", ih, 13);
    Chunk(f, "IDAT", z, at);
    Chunk(f, "IEND", NULL, 0);
    fclose(f);
    free(r);
    free(z);
    return 1;
}

// ------------------------------------------------------------ the test

static const struct { int bin; const char* key; float deg; } jkSlices[] = {
    { 1, "fist", 234 }, { 2, "bryar", 202 }, { 3, "storm", 170 }, { 4, "thermal", 138 }, { 5, "bowcaster", 106 },
    { 6, "repeater", 74 }, { 7, "rail", 42 }, { 8, "seq", 10 }, { 9, "conc", -22 }, { 10, "saber", -54 },
}, motsSlices[] = {
    { 121, "fist", 242 }, { 131, "saber", 223 }, { 122, "bryar", 204 }, { 132, "blastech", 185 }, { 123, "rifle", 166 },
    { 133, "scope", 147 }, { 124, "thermal", 128 }, { 134, "flash", 109 }, { 135, "bowcaster", 90 }, { 126, "repeater", 71 },
    { 127, "rail", 52 }, { 137, "seeker", 33 }, { 128, "seq", 14 }, { 138, "manseq", -5 }, { 129, "conc", -24 },
    { 130, "eweb", -43 }, { 140, "carbo", -62 },
};

int main(int argc, char** argv)
{
    if (argc < 5) {
        fprintf(stderr, "usage: %s jk|mots <outdir> <px> <gob>...\n", argv[0]);
        return 2;
    }
    CrcInit();
    const int bMots = !strcmp(argv[1], "mots");
    const char* out = argv[2];
    const int px = atoi(argv[3]);
    for (int i = 4; i < argc && g_nGob < 8; i++) g_aGob[g_nGob++] = argv[i];
    clock_t t0 = clock();
    iosWeaponPicsFiles* f = iosWeaponPics_ReadFilesWith(bMots, GobRead, NULL);
    clock_t t1 = clock();
    if (!f) { printf("FAIL: no files read\n"); return 1; }
    const int n = iosWeaponPics_Make(f, px);
    clock_t t2 = clock();
    iosWeaponPics_FreeFiles(f);
    printf("read %.0f ms, made %d pictures in %.0f ms\n", (t1 - t0) * 1000.0 / CLOCKS_PER_SEC, n, (t2 - t1) * 1000.0 / CLOCKS_PER_SEC);
    const int nS = bMots ? (int)(sizeof(motsSlices) / sizeof(motsSlices[0])) : (int)(sizeof(jkSlices) / sizeof(jkSlices[0]));
    const float span = bMots ? 19.0f : 32.0f, r1 = 168.0f, r0 = (float)round(168.0 * 0.37);
    char path[512];
    snprintf(path, sizeof(path), "%s/fits.txt", out);
    FILE* fits = fopen(path, "w");
    int failures = 0, aW[32], aH[32];
    for (int i = 0; i < nS; i++) {
        const int bin = bMots ? motsSlices[i].bin : jkSlices[i].bin;
        const char* key = bMots ? motsSlices[i].key : jkSlices[i].key;
        const unsigned char* p = iosWeaponPics_Pic(bin, &aW[i], &aH[i]);
        if (!p) { printf("FAIL: no picture for %s (%d)\n", key, bin); failures++; aW[i] = 0; continue; }
        snprintf(path, sizeof(path), "%s/%s.png", out, key);
        WritePng(path, p, aW[i], aH[i]);
    }
    // (the overlay lets go of the pixels once it has its images: the fits must still work)
    iosWeaponPics_FreePixels();
    clock_t t3 = clock();
    for (int i = 0; i < nS; i++) {
        const int bin = bMots ? motsSlices[i].bin : jkSlices[i].bin;
        const char* key = bMots ? motsSlices[i].key : jkSlices[i].key;
        const float deg = bMots ? motsSlices[i].deg : jkSlices[i].deg;
        const int w = aW[i], h = aH[i];
        if (!w) continue;
        iosWeaponPicFit fit;
        if (!iosWeaponPics_Fit(bin, deg, span, r0, r1, &fit)) { printf("FAIL: no fit for %s\n", key); failures++; continue; }
        if (fits) fprintf(fits, "%s %d %d %d %.2f %.3f %.3f %.5f %.1f %.2f %.2f %d\n", key, bin, w, h, deg, fit.x, fit.y, fit.scale, fit.rotDeg,
                          fit.ammoR, fit.ammoPt, iosWeaponPics_HasAmmo(bin));
    }
    clock_t t4 = clock();
    if (fits) {
        fprintf(fits, "# ring %.1f %.1f span %.1f\n", r0, r1, span);
        fclose(fits);
    }
    printf("fits %.0f ms\n", (t4 - t3) * 1000.0 / CLOCKS_PER_SEC);
    iosWeaponPics_Free();
    printf("%s: %d pictures, %d failures\n", bMots ? "mots" : "jk", n, failures);
    return (failures || !n) ? 1 : 0;
}

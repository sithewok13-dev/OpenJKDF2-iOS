// Added: entire file. The weapon wheel's pictures, drawn from the player's own
// game files (see iosWeaponPics.h). A port of the owner's approved preview
// recipe: each pickup model rendered flat-shaded with one light, its colours
// lifted, cropped, made smooth, a thin light rim and a soft dark shadow round
// it; the lightsaber's blade drawn out of its upright hilt.

#include "iosWeaponPics.h"

#ifdef JK_ENHANCED

#include <ctype.h>
#include <float.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef IOSWEAPONPICS_STANDALONE
#include "stdPlatform.h"
#include "jk.h"
#endif

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

// ------------------------------------------------------------ the weapons

enum { IWP_PLAIN = 0, IWP_SABER, IWP_FIST, IWP_SCOPE, IWP_REMOTE };
enum { IWP_ROT_NONE = 0, IWP_ROT_SABER, IWP_ROT_TURN };

typedef struct {
    int bin;
    const char* model;
    float yaw, pitch, roll;
    int kind;
    float gain, gamma;
    float shrink;   // brought down from its fit (the round ones fill a slice)
    int ammoDigits; // its full ammo's digits (the count kept clear of), 0 none
    int rot;        // how it may turn in its slice
} iwpSpec;

// Jedi Knight's (bins 1-10) and Mysteries of the Sith's (121-140), as the
// approved previews made them (icons3d.py, icons3d_mots.py, wheel*.py)
static const iwpSpec iwp_aJk[] = {
    {  1, "fistv",   0.0f, -90.0f, 10.0f, IWP_FIST,  1.0f,  0.9f, 0.9f,  0, IWP_ROT_NONE },
    {  2, "bryp",  -70.0f,   8.0f,  0.0f, IWP_PLAIN, 1.35f, 0.8f, 1.0f,  3, IWP_ROT_TURN },
    {  3, "strp",  -70.0f,   8.0f,  0.0f, IWP_PLAIN, 1.35f, 0.8f, 1.0f,  3, IWP_ROT_TURN },
    {  4, "det0",   60.0f,  20.0f,  0.0f, IWP_PLAIN, 1.0f,  1.0f, 0.72f, 2, IWP_ROT_NONE },
    {  5, "bowp",  -64.0f,   6.0f,  0.0f, IWP_PLAIN, 1.35f, 0.8f, 1.0f,  3, IWP_ROT_TURN },
    {  6, "rptp",  -68.0f,   8.0f,  0.0f, IWP_PLAIN, 1.35f, 0.8f, 1.0f,  3, IWP_ROT_TURN },
    {  7, "rldp",  -68.0f,   8.0f,  0.0f, IWP_PLAIN, 1.35f, 0.8f, 1.0f,  2, IWP_ROT_TURN },
    {  8, "seqp_1", 30.0f, -40.0f,  0.0f, IWP_PLAIN, 0.95f, 1.0f, 1.0f,  2, IWP_ROT_NONE },
    {  9, "conp",  -70.0f,   8.0f,  0.0f, IWP_PLAIN, 1.35f, 0.8f, 1.0f,  3, IWP_ROT_TURN },
    { 10, "sabp",  -20.0f,  10.0f,  0.0f, IWP_SABER, 1.35f, 0.8f, 1.0f,  0, IWP_ROT_SABER },
};
static const iwpSpec iwp_aMots[] = {
    { 121, "fistv_m",  0.0f, -90.0f, 10.0f, IWP_FIST,   1.0f,  0.9f, 0.9f,  0, IWP_ROT_NONE },
    { 131, "sabp",   -20.0f,  10.0f,  0.0f, IWP_SABER,  1.35f, 0.8f, 1.0f,  0, IWP_ROT_SABER },
    { 122, "bryp",   -70.0f,   8.0f,  0.0f, IWP_PLAIN,  1.35f, 0.8f, 1.0f,  3, IWP_ROT_TURN },
    { 132, "blsp",   -70.0f,   8.0f,  0.0f, IWP_PLAIN,  1.35f, 0.8f, 1.0f,  3, IWP_ROT_TURN },
    { 123, "strp",   -70.0f,   8.0f,  0.0f, IWP_PLAIN,  1.35f, 0.8f, 1.0f,  3, IWP_ROT_TURN },
    { 133, "strp",   -70.0f,   8.0f,  0.0f, IWP_SCOPE,  1.35f, 0.8f, 1.0f,  3, IWP_ROT_TURN },
    { 124, "det0",    60.0f,  20.0f,  0.0f, IWP_PLAIN,  1.0f,  1.0f, 0.78f, 2, IWP_ROT_NONE },
    { 134, "fls0",    60.0f,  20.0f,  0.0f, IWP_PLAIN,  1.2f,  0.9f, 0.78f, 2, IWP_ROT_NONE },
    { 135, "bowp",   -64.0f,   6.0f,  0.0f, IWP_PLAIN,  1.35f, 0.8f, 1.0f,  3, IWP_ROT_TURN },
    { 126, "rptp",   -68.0f,   8.0f,  0.0f, IWP_PLAIN,  1.35f, 0.8f, 1.0f,  3, IWP_ROT_TURN },
    { 127, "rldp",   -68.0f,   8.0f,  0.0f, IWP_PLAIN,  1.35f, 0.8f, 1.0f,  2, IWP_ROT_TURN },
    { 137, "skrp",   -68.0f,   8.0f,  0.0f, IWP_PLAIN,  1.35f, 0.8f, 1.0f,  2, IWP_ROT_TURN },
    { 128, "seqp_1",  30.0f, -40.0f,  0.0f, IWP_PLAIN,  0.95f, 1.0f, 1.0f,  2, IWP_ROT_TURN },
    { 138, "seqb",   -60.0f,  15.0f,  0.0f, IWP_REMOTE, 1.35f, 0.8f, 0.8f,  2, IWP_ROT_TURN },
    { 129, "conp",   -70.0f,   8.0f,  0.0f, IWP_PLAIN,  1.35f, 0.8f, 1.0f,  3, IWP_ROT_TURN },
    { 130, "eweb",   -62.0f,  12.0f,  0.0f, IWP_PLAIN,  1.35f, 0.8f, 1.0f,  3, IWP_ROT_TURN },
    { 140, "cbnp",   -68.0f,   8.0f,  0.0f, IWP_PLAIN,  1.35f, 0.8f, 1.0f,  2, IWP_ROT_TURN },
};
#define IWP_COUNT(a) ((int)(sizeof(a) / sizeof((a)[0])))

// The fist's view model without the arm's other parts, the light from the
// front; the scope's place on the rifle; the manual sequencer's trigger
static const char* const iwp_aHandNodes[] = { "K_Lforearm", "K_Lhand", "K_Lshouldr", "K_Rshouldr", "K_Rforearm" };
static const char* const iwp_aRemoteMats[] = { "SEQTBODY.MAT", "SEQTTRIG.MAT" };
static const double iwp_aScopeOffset[3] = { -0.004, -0.005, 0.0185 };

static const iwpSpec* iwp_Specs(int bMots, int* pN)
{
    *pN = bMots ? IWP_COUNT(iwp_aMots) : IWP_COUNT(iwp_aJk);
    return bMots ? iwp_aMots : iwp_aJk;
}

// ------------------------------------------------------------ the files

#define IWP_MAX_FILES 320
typedef struct {
    char path[96];
    unsigned char* data;
    int len;
} iwpFile;

struct iosWeaponPicsFiles {
    int bMots;
    int n;
    iwpFile a[IWP_MAX_FILES];
};

static int iwp_SameName(const char* a, const char* b)
{
    for (; *a && *b; a++, b++) {
        int ca = tolower((unsigned char)*a), cb = tolower((unsigned char)*b);
        if (ca == '/') ca = '\\';
        if (cb == '/') cb = '\\';
        if (ca != cb) return 0;
    }
    return *a == *b;
}

static const iwpFile* iwp_Find(const iosWeaponPicsFiles* f, const char* path)
{
    for (int i = 0; i < f->n; i++)
        if (iwp_SameName(f->a[i].path, path)) return f->a[i].data ? &f->a[i] : NULL;
    return NULL;
}

// Reads a file once (kept, even if missing, so it isn't asked for again)
static const iwpFile* iwp_Read(iosWeaponPicsFiles* f, const char* path, iosWeaponPics_ReadFn fn, void* ctx)
{
    for (int i = 0; i < f->n; i++)
        if (iwp_SameName(f->a[i].path, path)) return f->a[i].data ? &f->a[i] : NULL;
    if (f->n >= IWP_MAX_FILES || strlen(path) >= sizeof(f->a[0].path)) return NULL;
    iwpFile* e = &f->a[f->n++];
    snprintf(e->path, sizeof(e->path), "%s", path);
    e->data = NULL;
    e->len = 0;
    unsigned char* d = NULL;
    int len = 0;
    if (fn(ctx, path, &d, &len) && d && len > 0) {
        // (a nul after it: the models are read as text)
        unsigned char* d2 = (unsigned char*)realloc(d, (size_t)len + 1);
        if (d2) {
            d2[len] = 0;
            e->data = d2;
            e->len = len;
        }
        else free(d);
    }
    else free(d);
    return e->data ? e : NULL;
}

// ------------------------------------------------------------ a model (.3do)

typedef struct { double v[3][3]; double tv[3][2]; int mat; double el; } iwpTri;

typedef struct {
    int nMats;
    char (*aMat)[64];
    int nTris, capTris;
    iwpTri* aTri;
} iwpModel;

typedef struct {
    int mesh, parent;
    double pos[3], pyr[3], pivot[3];
    char name[64];
    double R[9], t[3];
    int bDone;
} iwpNode;

// The next non-empty line, '#' comments cut; NULL at the end
static char* iwp_NextLine(char** pp, char* buf, int cap)
{
    while (**pp) {
        char* s = *pp;
        char* e = s;
        while (*e && *e != '\n' && *e != '\r') e++;
        *pp = *e ? e + 1 : e;
        int n = (int)(e - s);
        if (n >= cap) n = cap - 1;
        memcpy(buf, s, (size_t)n);
        buf[n] = 0;
        char* h = strchr(buf, '#');
        if (h) *h = 0;
        char* a = buf;
        while (*a == ' ' || *a == '\t') a++;
        char* z = a + strlen(a);
        while (z > a && (z[-1] == ' ' || z[-1] == '\t')) *--z = 0;
        if (*a) return a;
    }
    return NULL;
}

static int iwp_Starts(const char* s, const char* p) { return strncmp(s, p, strlen(p)) == 0; }

// Splits a line into tokens at spaces, tabs (and commas, with bCommas)
static int iwp_Split(char* s, char** aTok, int cap, int bCommas)
{
    int n = 0;
    while (*s && n < cap) {
        while (*s == ' ' || *s == '\t' || (bCommas && *s == ',')) s++;
        if (!*s) break;
        aTok[n++] = s;
        while (*s && *s != ' ' && *s != '\t' && !(bCommas && *s == ',')) s++;
        if (*s) *s++ = 0;
    }
    return n;
}

static void iwp_Rot(double p, double y, double r, double* M) // Rz(y) Rx(p) Ry(r)
{
    p *= M_PI / 180.0; y *= M_PI / 180.0; r *= M_PI / 180.0;
    const double Rx[9] = { 1, 0, 0, 0, cos(p), -sin(p), 0, sin(p), cos(p) };
    const double Ry[9] = { cos(r), 0, sin(r), 0, 1, 0, -sin(r), 0, cos(r) };
    const double Rz[9] = { cos(y), -sin(y), 0, sin(y), cos(y), 0, 0, 0, 1 };
    double T[9];
    for (int i = 0; i < 3; i++)
        for (int j = 0; j < 3; j++) T[i * 3 + j] = Rz[i * 3] * Rx[j] + Rz[i * 3 + 1] * Rx[3 + j] + Rz[i * 3 + 2] * Rx[6 + j];
    for (int i = 0; i < 3; i++)
        for (int j = 0; j < 3; j++) M[i * 3 + j] = T[i * 3] * Ry[j] + T[i * 3 + 1] * Ry[3 + j] + T[i * 3 + 2] * Ry[6 + j];
}

static void iwp_MatMul(const double* A, const double* B, double* C)
{
    double T[9];
    for (int i = 0; i < 3; i++)
        for (int j = 0; j < 3; j++) T[i * 3 + j] = A[i * 3] * B[j] + A[i * 3 + 1] * B[3 + j] + A[i * 3 + 2] * B[6 + j];
    memcpy(C, T, sizeof(T));
}

static void iwp_MatVec(const double* A, const double* v, double* o)
{
    double t[3];
    for (int i = 0; i < 3; i++) t[i] = A[i * 3] * v[0] + A[i * 3 + 1] * v[1] + A[i * 3 + 2] * v[2];
    memcpy(o, t, sizeof(t));
}

static void iwp_NodeMat(iwpNode* aN, int nN, int k, int depth)
{
    if (aN[k].bDone || depth > 64) return;
    double R[9];
    iwp_Rot(aN[k].pyr[0], aN[k].pyr[1], aN[k].pyr[2], R);
    int p = aN[k].parent;
    if (p >= 0 && p < nN) {
        iwp_NodeMat(aN, nN, p, depth + 1);
        iwp_MatMul(aN[p].R, R, aN[k].R);
        iwp_MatVec(aN[p].R, aN[k].pos, aN[k].t);
        for (int i = 0; i < 3; i++) aN[k].t[i] += aN[p].t[i];
    }
    else {
        memcpy(aN[k].R, R, sizeof(R));
        memcpy(aN[k].t, aN[k].pos, sizeof(aN[k].t));
    }
    aN[k].bDone = 1;
}

static int iwp_InList(const char* s, const char* const* a, int n)
{
    for (int i = 0; i < n; i++)
        if (iwp_SameName(s, a[i])) return 1;
    return 0;
}

static int iwp_AddTri(iwpModel* m, const iwpTri* t)
{
    if (m->nTris == m->capTris) {
        int cap = m->capTris ? m->capTris * 2 : 512;
        iwpTri* a = (iwpTri*)realloc(m->aTri, sizeof(iwpTri) * (size_t)cap);
        if (!a) return 0;
        m->aTri = a;
        m->capTris = cap;
    }
    m->aTri[m->nTris++] = *t;
    return 1;
}

typedef struct {
    int nv, ntv;
    double* v;  // 3 each
    double* tv; // 2 each
    int nf;
    int* fMat; int* fN; int* fIdx; double* fEl; // (fIdx: v, tv pairs; face k starts at fStart[k])
    int* fStart;
} iwpRawMesh;

static void iwp_FreeRaw(iwpRawMesh* a, int n)
{
    for (int i = 0; i < n; i++) {
        free(a[i].v); free(a[i].tv); free(a[i].fMat); free(a[i].fN); free(a[i].fIdx); free(a[i].fEl); free(a[i].fStart);
    }
    free(a);
}

static void iwp_FreeModel(iwpModel* m)
{
    free(m->aMat);
    free(m->aTri);
    memset(m, 0, sizeof(*m));
}

// The model's triangles in its own space, each node's mesh placed by the
// hierarchy (meshes with no hierarchy as they are), less the named nodes and
// materials (with bKeepOnly, the materials named are the only ones kept)
static int iwp_LoadModel(const char* text, iwpModel* m, const char* const* skipNodes, int nSkipNodes,
                         const char* const* mats, int nMatsList, int bKeepOnly)
{
    memset(m, 0, sizeof(*m));
    size_t tl = strlen(text);
    char* copy = (char*)malloc(tl + 1);
    if (!copy) return 0;
    memcpy(copy, text, tl + 1);
    char* p = copy;
    char lineBuf[1024];
    char* aTok[80];
    int nMesh = 0, capMesh = 0;
    iwpRawMesh* aMesh = NULL;
    int nNode = 0;
    iwpNode* aNode = NULL;
    char* l;
    int bOk = 1;
    while (bOk && (l = iwp_NextLine(&p, lineBuf, sizeof(lineBuf)))) {
        if (iwp_Starts(l, "MATERIALS")) {
            int n = atoi(l + 9);
            if (n < 0 || n > 4096) { bOk = 0; break; }
            free(m->aMat); // (a second list: the last one kept)
            m->nMats = 0;
            m->aMat = (char (*)[64])calloc((size_t)(n ? n : 1), 64);
            if (!m->aMat) { bOk = 0; break; }
            m->nMats = n;
            for (int k = 0; k < n; k++) {
                char* s = iwp_NextLine(&p, lineBuf, sizeof(lineBuf));
                if (!s) { bOk = 0; break; }
                int nt = iwp_Split(s, aTok, 80, 0);
                if (nt >= 2) snprintf(m->aMat[k], 64, "%s", aTok[1]);
            }
        }
        else if (iwp_Starts(l, "MESH ")) {
            if (nMesh == capMesh) {
                int cap = capMesh ? capMesh * 2 : 16;
                iwpRawMesh* a = (iwpRawMesh*)realloc(aMesh, sizeof(iwpRawMesh) * (size_t)cap);
                if (!a) { bOk = 0; break; }
                aMesh = a;
                capMesh = cap;
            }
            memset(&aMesh[nMesh++], 0, sizeof(iwpRawMesh));
        }
        else if (iwp_Starts(l, "VERTICES") && nMesh) {
            iwpRawMesh* me = &aMesh[nMesh - 1];
            int n = atoi(l + 8);
            if (n < 0 || n > 100000) { bOk = 0; break; }
            free(me->v);
            me->v = (double*)calloc((size_t)(n ? n : 1) * 3, sizeof(double));
            if (!me->v) { bOk = 0; break; }
            me->nv = n;
            for (int k = 0; k < n; k++) {
                char* s = iwp_NextLine(&p, lineBuf, sizeof(lineBuf));
                if (!s) { bOk = 0; break; }
                int nt = iwp_Split(s, aTok, 80, 0);
                for (int j = 0; j < 3 && j + 1 < nt; j++) me->v[k * 3 + j] = atof(aTok[j + 1]);
            }
        }
        else if (iwp_Starts(l, "TEXTURE VERTICES") && nMesh) {
            iwpRawMesh* me = &aMesh[nMesh - 1];
            int n = atoi(l + 16);
            if (n < 0 || n > 100000) { bOk = 0; break; }
            free(me->tv);
            me->tv = (double*)calloc((size_t)(n ? n : 1) * 2, sizeof(double));
            if (!me->tv) { bOk = 0; break; }
            me->ntv = n;
            for (int k = 0; k < n; k++) {
                char* s = iwp_NextLine(&p, lineBuf, sizeof(lineBuf));
                if (!s) { bOk = 0; break; }
                int nt = iwp_Split(s, aTok, 80, 0);
                for (int j = 0; j < 2 && j + 1 < nt; j++) me->tv[k * 2 + j] = atof(aTok[j + 1]);
            }
        }
        else if (iwp_Starts(l, "FACES") && nMesh) {
            iwpRawMesh* me = &aMesh[nMesh - 1];
            int n = atoi(l + 5);
            if (n < 0 || n > 100000) { bOk = 0; break; }
            free(me->fMat); free(me->fN); free(me->fStart); free(me->fEl); free(me->fIdx); // (a second list: the last one kept)
            me->nf = 0;
            me->fMat = (int*)calloc((size_t)(n ? n : 1), sizeof(int));
            me->fN = (int*)calloc((size_t)(n ? n : 1), sizeof(int));
            me->fStart = (int*)calloc((size_t)(n ? n : 1), sizeof(int));
            me->fEl = (double*)calloc((size_t)(n ? n : 1), sizeof(double));
            me->fIdx = (int*)calloc((size_t)(n ? n : 1) * 64, sizeof(int));
            if (!me->fMat || !me->fN || !me->fStart || !me->fEl || !me->fIdx) { bOk = 0; break; }
            me->nf = n;
            int at = 0;
            for (int k = 0; k < n; k++) {
                char* s = iwp_NextLine(&p, lineBuf, sizeof(lineBuf));
                if (!s) { bOk = 0; break; }
                int nt = iwp_Split(s, aTok, 80, 1);
                if (nt < 8) { me->fN[k] = 0; continue; }
                int nv = atoi(aTok[7]);
                if (nv < 0 || nv > 31 || nt < 8 + 2 * nv) nv = 0;
                me->fMat[k] = atoi(aTok[1]);
                me->fEl[k] = atof(aTok[6]);
                me->fN[k] = nv;
                me->fStart[k] = at;
                for (int j = 0; j < nv; j++) {
                    me->fIdx[at++] = atoi(aTok[8 + 2 * j]);
                    me->fIdx[at++] = atoi(aTok[9 + 2 * j]);
                }
            }
        }
        else if (iwp_Starts(l, "HIERARCHY NODES")) {
            int n = atoi(l + 15);
            if (n < 0 || n > 4096) { bOk = 0; break; }
            free(aNode); // (a second list: the last one kept)
            nNode = 0;
            aNode = (iwpNode*)calloc((size_t)(n ? n : 1), sizeof(iwpNode));
            if (!aNode) { bOk = 0; break; }
            nNode = n;
            for (int k = 0; k < n; k++) {
                char* s = iwp_NextLine(&p, lineBuf, sizeof(lineBuf));
                if (!s) { bOk = 0; break; }
                int nt = iwp_Split(s, aTok, 80, 0);
                if (nt < 18) { aNode[k].mesh = -1; aNode[k].parent = -1; continue; }
                aNode[k].mesh = atoi(aTok[3]);
                aNode[k].parent = atoi(aTok[4]);
                for (int j = 0; j < 3; j++) {
                    aNode[k].pos[j] = atof(aTok[8 + j]);
                    aNode[k].pyr[j] = atof(aTok[11 + j]);
                    aNode[k].pivot[j] = atof(aTok[14 + j]);
                }
                snprintf(aNode[k].name, sizeof(aNode[k].name), "%s", aTok[17]);
            }
        }
    }
    free(copy);
    if (bOk && !nNode) {
        // (no hierarchy: every mesh as it is)
        free(aNode); // (an empty list's)
        aNode = (iwpNode*)calloc((size_t)(nMesh ? nMesh : 1), sizeof(iwpNode));
        if (!aNode) bOk = 0;
        for (int k = 0; bOk && k < nMesh; k++) {
            aNode[k].mesh = k;
            aNode[k].parent = -1;
        }
        nNode = nMesh;
    }
    for (int k = 0; bOk && k < nNode; k++) iwp_NodeMat(aNode, nNode, k, 0);
    for (int ni = 0; bOk && ni < nNode; ni++) {
        const iwpNode* nd = &aNode[ni];
        if (nd->mesh < 0 || nd->mesh >= nMesh || iwp_InList(nd->name, skipNodes, nSkipNodes)) continue;
        const iwpRawMesh* me = &aMesh[nd->mesh];
        if (!me->nv || !me->nf) continue;
        for (int f = 0; f < me->nf && bOk; f++) {
            const int mat = me->fMat[f];
            if (me->fN[f] < 3) continue;
            if (nMatsList && mat >= 0 && mat < m->nMats) {
                const int bIn = iwp_InList(m->aMat[mat], mats, nMatsList);
                if (bKeepOnly ? !bIn : bIn) continue;
            }
            const int* idx = &me->fIdx[me->fStart[f]];
            for (int j = 1; j + 1 < me->fN[f]; j++) {
                iwpTri t;
                const int pick[3] = { 0, j, j + 1 };
                t.mat = mat;
                t.el = me->fEl[f];
                for (int q = 0; q < 3; q++) {
                    int vi = idx[pick[q] * 2], ti = idx[pick[q] * 2 + 1];
                    double v[3] = { 0, 0, 0 };
                    if (vi >= 0 && vi < me->nv)
                        for (int c = 0; c < 3; c++) v[c] = me->v[vi * 3 + c] + nd->pivot[c];
                    iwp_MatVec(nd->R, v, t.v[q]);
                    for (int c = 0; c < 3; c++) t.v[q][c] += nd->t[c];
                    t.tv[q][0] = (ti >= 0 && ti < me->ntv) ? me->tv[ti * 2] : 0.0;
                    t.tv[q][1] = (ti >= 0 && ti < me->ntv) ? me->tv[ti * 2 + 1] : 0.0;
                }
                if (!iwp_AddTri(m, &t)) bOk = 0;
            }
        }
    }
    free(aNode);
    iwp_FreeRaw(aMesh, nMesh);
    if (!bOk || !m->nTris) {
        iwp_FreeModel(m);
        return 0;
    }
    return 1;
}

// ------------------------------------------------------------ materials

typedef struct {
    int bHave, w, h, bSolid, bTransp;
    float solid[3];
    const unsigned char* px; // (into the file's bytes)
} iwpTex;

static int iwp_Rd32(const unsigned char* d, int at) { return (int)(d[at] | (d[at + 1] << 8) | (d[at + 2] << 16) | ((unsigned)d[at + 3] << 24)); }

static void iwp_DecodeMat(const iwpFile* f, const float* pal, iwpTex* t)
{
    memset(t, 0, sizeof(*t));
    if (!f || f->len < 76 + 8) return;
    const unsigned char* d = f->data;
    const int typ = iwp_Rd32(d, 8), n = iwp_Rd32(d, 12);
    if (n <= 0 || n > 256) return;
    int off = 76;
    int t0 = 0, col0 = 0;
    for (int i = 0; i < n; i++) {
        if (off + 8 > f->len) return;
        int tt = iwp_Rd32(d, off), col = iwp_Rd32(d, off + 4);
        if (!i) { t0 = tt; col0 = col; }
        off += tt == 8 ? 40 : 24;
    }
    if (typ == 0 || t0 != 8) {
        int c = col0 & 255;
        t->bHave = t->bSolid = 1;
        for (int k = 0; k < 3; k++) t->solid[k] = pal[c * 3 + k];
        return;
    }
    if (off + 24 > f->len) return;
    int w = iwp_Rd32(d, off), h = iwp_Rd32(d, off + 4), transp = iwp_Rd32(d, off + 8);
    off += 24;
    if (w <= 0 || h <= 0 || w > 4096 || h > 4096 || off + w * h > f->len) return;
    t->bHave = 1;
    t->w = w;
    t->h = h;
    t->bTransp = transp != 0;
    t->px = d + off;
}

// ------------------------------------------------------------ pictures

typedef struct { int w, h; float* p; } iwpImg; // RGBA, premultiplied, 0..255

static int iwp_NewImg(iwpImg* im, int w, int h)
{
    im->w = w; im->h = h;
    im->p = (w > 0 && h > 0) ? (float*)calloc((size_t)w * (size_t)h * 4, sizeof(float)) : NULL;
    return im->p != NULL;
}
static void iwp_FreeImg(iwpImg* im) { free(im->p); im->p = NULL; im->w = im->h = 0; }

static void iwp_Mul3x(const double* R, const double* v, double* o) { iwp_MatVec(R, v, o); }

// Renders the triangles from (yaw, pitch, roll), then turned by spin in the
// picture's plane (the light staying), size x size, the model 0.92 of it:
// x right, z up, y into the screen (the nearer wins)
static int iwp_Render(const iwpTri* aT, int nT, const iwpTex* aTex, int nTex, const float* pal,
                      double yaw, double pitch, double roll, double spin, const double* light, double ambient,
                      int size, iwpImg* out)
{
    double R[9];
    iwp_Rot(pitch, yaw, roll, R);
    if (spin != 0.0) {
        double S[9];
        iwp_Rot(0.0, 0.0, spin, S);
        iwp_MatMul(S, R, R);
    }
    double mn[3] = { DBL_MAX, DBL_MAX, DBL_MAX }, mx[3] = { -DBL_MAX, -DBL_MAX, -DBL_MAX };
    for (int i = 0; i < nT; i++)
        for (int q = 0; q < 3; q++) {
            double v[3];
            iwp_Mul3x(R, aT[i].v[q], v);
            for (int c = 0; c < 3; c++) { if (v[c] < mn[c]) mn[c] = v[c]; if (v[c] > mx[c]) mx[c] = v[c]; }
        }
    double span = fmax(mx[0] - mn[0], mx[2] - mn[2]);
    if (!(span > 0.0)) return 0;
    const double sc = size * 0.92 / span;
    const double cx = (mn[0] + mx[0]) / 2, cz = (mn[2] + mx[2]) / 2;
    const int W = size, H = size;
    if (!iwp_NewImg(out, W, H)) return 0;
    float* zb = (float*)malloc(sizeof(float) * (size_t)W * H);
    if (!zb) { iwp_FreeImg(out); return 0; }
    for (int i = 0; i < W * H; i++) zb[i] = FLT_MAX;
    double L[3] = { light[0], light[1], light[2] };
    double ll = sqrt(L[0] * L[0] + L[1] * L[1] + L[2] * L[2]);
    for (int c = 0; c < 3; c++) L[c] /= ll;
    for (int i = 0; i < nT; i++) {
        const iwpTri* t = &aT[i];
        double v[3][3], sx[3], sy[3], sz[3];
        for (int q = 0; q < 3; q++) {
            iwp_Mul3x(R, t->v[q], v[q]);
            sx[q] = (v[q][0] - cx) * sc + W / 2.0;
            sy[q] = H / 2.0 - (v[q][2] - cz) * sc;
            sz[q] = v[q][1];
        }
        double e1[3], e2[3], n[3];
        for (int c = 0; c < 3; c++) { e1[c] = v[1][c] - v[0][c]; e2[c] = v[2][c] - v[0][c]; }
        n[0] = e1[1] * e2[2] - e1[2] * e2[1];
        n[1] = e1[2] * e2[0] - e1[0] * e2[2];
        n[2] = e1[0] * e2[1] - e1[1] * e2[0];
        double nl = sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]);
        if (nl == 0.0) continue;
        for (int c = 0; c < 3; c++) n[c] /= nl;
        int x0 = (int)fmax(0.0, floor(fmin(sx[0], fmin(sx[1], sx[2]))));
        int x1 = (int)fmin(W - 1.0, ceil(fmax(sx[0], fmax(sx[1], sx[2]))));
        int y0 = (int)fmax(0.0, floor(fmin(sy[0], fmin(sy[1], sy[2]))));
        int y1 = (int)fmin(H - 1.0, ceil(fmax(sy[0], fmax(sy[1], sy[2]))));
        if (x1 < x0 || y1 < y0) continue;
        double d = (sy[1] - sy[2]) * (sx[0] - sx[2]) + (sx[2] - sx[1]) * (sy[0] - sy[2]);
        if (fabs(d) < 1e-9) continue;
        // two-sided: the normal toward the camera
        double nn[3];
        for (int c = 0; c < 3; c++) nn[c] = n[1] < 0 ? n[c] : -n[c];
        double lam = fmax(0.0, nn[0] * L[0] + nn[1] * L[1] + nn[2] * L[2]);
        double rim = 0.15 * fmax(0.0, -nn[1]);
        float shade = (float)fmin(1.35, ambient + 0.75 * lam + rim + t->el);
        const iwpTex* tx = (t->mat >= 0 && t->mat < nTex && aTex[t->mat].bHave) ? &aTex[t->mat] : NULL;
        for (int y = y0; y <= y1; y++) {
            double Y = y + 0.5;
            for (int x = x0; x <= x1; x++) {
                double X = x + 0.5;
                double a = ((sy[1] - sy[2]) * (X - sx[2]) + (sx[2] - sx[1]) * (Y - sy[2])) / d;
                double b = ((sy[2] - sy[0]) * (X - sx[2]) + (sx[0] - sx[2]) * (Y - sy[2])) / d;
                double c = 1 - a - b;
                if (a < -1e-4 || b < -1e-4 || c < -1e-4) continue;
                float z = (float)(a * sz[0] + b * sz[1] + c * sz[2]);
                const int at = y * W + x;
                if (!(z < zb[at])) continue;
                float col[3] = { 160, 160, 160 };
                if (tx && tx->bSolid) {
                    col[0] = tx->solid[0]; col[1] = tx->solid[1]; col[2] = tx->solid[2];
                }
                else if (tx) {
                    double u = a * t->tv[0][0] + b * t->tv[1][0] + c * t->tv[2][0];
                    double vv = a * t->tv[0][1] + b * t->tv[1][1] + c * t->tv[2][1];
                    int ui = (int)floor(u) % tx->w, vi = (int)floor(vv) % tx->h;
                    if (ui < 0) ui += tx->w;
                    if (vi < 0) vi += tx->h;
                    int ix = tx->px[vi * tx->w + ui];
                    if (tx->bTransp && ix == 0) continue;
                    col[0] = pal[ix * 3]; col[1] = pal[ix * 3 + 1]; col[2] = pal[ix * 3 + 2];
                }
                float* o = &out->p[at * 4];
                for (int k = 0; k < 3; k++) o[k] = col[k] * shade;
                o[3] = 255.0f;
                zb[at] = z;
            }
        }
    }
    free(zb);
    for (int i = 0; i < W * H; i++)
        for (int k = 0; k < 3; k++) {
            float* o = &out->p[i * 4 + k];
            if (*o > 255.0f) *o = 255.0f;
        }
    return 1;
}

// Colours lifted for the dark wheel: (c ^ gamma) * gain
static void iwp_Lift(iwpImg* im, float gain, float gamma)
{
    for (int i = 0; i < im->w * im->h; i++) {
        float* o = &im->p[i * 4];
        if (o[3] <= 0.0f) continue;
        float a = o[3] / 255.0f;
        for (int k = 0; k < 3; k++) {
            float c = o[k] / a / 255.0f;
            c = powf(c > 0.0f ? c : 0.0f, gamma) * gain;
            if (c > 1.0f) c = 1.0f;
            o[k] = c * 255.0f * a;
        }
    }
}

// Cut to what shows (alpha above 0)
static int iwp_Crop(iwpImg* im)
{
    int x0 = im->w, y0 = im->h, x1 = -1, y1 = -1;
    for (int y = 0; y < im->h; y++)
        for (int x = 0; x < im->w; x++)
            if (im->p[(y * im->w + x) * 4 + 3] > 0.5f) {
                if (x < x0) x0 = x;
                if (x > x1) x1 = x;
                if (y < y0) y0 = y;
                if (y > y1) y1 = y;
            }
    if (x1 < 0) return 0;
    iwpImg o;
    if (!iwp_NewImg(&o, x1 - x0 + 1, y1 - y0 + 1)) return 0;
    for (int y = 0; y < o.h; y++) memcpy(&o.p[y * o.w * 4], &im->p[((y + y0) * im->w + x0) * 4], sizeof(float) * 4 * (size_t)o.w);
    iwp_FreeImg(im);
    *im = o;
    return 1;
}

// src over dst at (ox, oy)
static void iwp_Over(iwpImg* dst, const iwpImg* src, int ox, int oy)
{
    for (int y = 0; y < src->h; y++) {
        int dy = y + oy;
        if (dy < 0 || dy >= dst->h) continue;
        for (int x = 0; x < src->w; x++) {
            int dx = x + ox;
            if (dx < 0 || dx >= dst->w) continue;
            const float* s = &src->p[(y * src->w + x) * 4];
            if (s[3] <= 0.0f) continue;
            float* d = &dst->p[(dy * dst->w + dx) * 4];
            float k = 1.0f - s[3] / 255.0f;
            for (int c = 0; c < 4; c++) d[c] = s[c] + d[c] * k;
        }
    }
}

// A colour (r, g, b, a 0..255) laid over dst through a mask (0..1)
static void iwp_OverMask(iwpImg* dst, const float* mask, float r, float g, float b, float a)
{
    for (int i = 0; i < dst->w * dst->h; i++) {
        float m = mask[i] * a / 255.0f;
        if (m <= 0.0f) continue;
        if (m > 1.0f) m = 1.0f;
        float* d = &dst->p[i * 4];
        float k = 1.0f - m;
        d[0] = r * m + d[0] * k;
        d[1] = g * m + d[1] * k;
        d[2] = b * m + d[2] * k;
        d[3] = 255.0f * m + d[3] * k;
    }
}

// A Gaussian blur (three box blurs) of a w x h mask, sigma pixels
static void iwp_BoxPass(const float* src, float* dst, int w, int h, int r, int bHoriz)
{
    const int n = bHoriz ? w : h, lines = bHoriz ? h : w;
    const float k = 1.0f / (2 * r + 1);
    for (int li = 0; li < lines; li++) {
        const int st = bHoriz ? 1 : w;
        const float* s = bHoriz ? src + li * w : src + li;
        float* d = bHoriz ? dst + li * w : dst + li;
        double acc = 0.0;
        for (int i = 0; i <= r && i < n; i++) acc += s[i * st];
        for (int i = 0; i < n; i++) {
            d[i * st] = (float)(acc * k);
            int add = i + r + 1, sub = i - r;
            if (add < n) acc += s[add * st];
            if (sub >= 0) acc -= s[sub * st];
        }
    }
}

static int iwp_Blur(float* m, int w, int h, float sigma)
{
    if (sigma <= 0.05f) return 1;
    float* t = (float*)malloc(sizeof(float) * (size_t)w * h);
    if (!t) return 0;
    // three boxes approximating the Gaussian
    double wIdeal = sqrt(12.0 * sigma * sigma / 3.0 + 1.0);
    int wl = (int)floor(wIdeal);
    if (wl % 2 == 0) wl--;
    int wu = wl + 2;
    double mIdeal = (12.0 * sigma * sigma - 3.0 * wl * wl - 12.0 * wl - 9.0) / (-4.0 * wl - 4.0);
    int mm = (int)lround(mIdeal);
    for (int i = 0; i < 3; i++) {
        int r = ((i < mm ? wl : wu) - 1) / 2;
        if (r < 1) r = 1;
        iwp_BoxPass(m, t, w, h, r, 1);
        iwp_BoxPass(t, m, w, h, r, 0);
    }
    free(t);
    return 1;
}

// The largest in a (2r+1) square round each pixel
static int iwp_MaxFilter(float* m, int w, int h, int r)
{
    if (r <= 0) return 1;
    float* t = (float*)malloc(sizeof(float) * (size_t)w * h);
    if (!t) return 0;
    for (int y = 0; y < h; y++)
        for (int x = 0; x < w; x++) {
            float v = 0.0f;
            for (int k = -r; k <= r; k++) { int xx = x + k; if (xx >= 0 && xx < w && m[y * w + xx] > v) v = m[y * w + xx]; }
            t[y * w + x] = v;
        }
    for (int y = 0; y < h; y++)
        for (int x = 0; x < w; x++) {
            float v = 0.0f;
            for (int k = -r; k <= r; k++) { int yy = y + k; if (yy >= 0 && yy < h && t[yy * w + x] > v) v = t[yy * w + x]; }
            m[y * w + x] = v;
        }
    free(t);
    return 1;
}

// Bilinear sample (premultiplied), 0 outside
static void iwp_Sample(const iwpImg* im, double x, double y, float* o)
{
    x -= 0.5; y -= 0.5;
    int x0 = (int)floor(x), y0 = (int)floor(y);
    double fx = x - x0, fy = y - y0;
    o[0] = o[1] = o[2] = o[3] = 0.0f;
    for (int j = 0; j < 2; j++)
        for (int i = 0; i < 2; i++) {
            int xx = x0 + i, yy = y0 + j;
            if (xx < 0 || yy < 0 || xx >= im->w || yy >= im->h) continue;
            double wgt = (i ? fx : 1 - fx) * (j ? fy : 1 - fy);
            const float* s = &im->p[(yy * im->w + xx) * 4];
            for (int c = 0; c < 4; c++) o[c] += (float)(s[c] * wgt);
        }
}

// Turned deg anticlockwise (on screen) about its middle, the picture made big
// enough to hold it all
static int iwp_Rotate(iwpImg* im, double deg)
{
    double a = deg * M_PI / 180.0, ca = cos(a), sa = sin(a);
    double hw = im->w / 2.0, hh = im->h / 2.0;
    int W = (int)ceil(fabs(im->w * ca) + fabs(im->h * sa) - 1e-6);
    int H = (int)ceil(fabs(im->w * sa) + fabs(im->h * ca) - 1e-6);
    iwpImg o;
    if (!iwp_NewImg(&o, W, H)) return 0;
    for (int y = 0; y < H; y++)
        for (int x = 0; x < W; x++) {
            // (screen y down: anticlockwise on screen takes (dx, dy) from the source's (sx, sy) as below)
            double dx = x + 0.5 - W / 2.0, dy = y + 0.5 - H / 2.0;
            double sx = dx * ca - dy * sa, sy = dx * sa + dy * ca;
            iwp_Sample(im, sx + hw, sy + hh, &o.p[(y * W + x) * 4]);
        }
    iwp_FreeImg(im);
    *im = o;
    return 1;
}

// Resized to w x h: an area average going down, bilinear going up
static int iwp_Resize(iwpImg* im, int w, int h)
{
    if (w < 1) w = 1;
    if (h < 1) h = 1;
    iwpImg o;
    if (!iwp_NewImg(&o, w, h)) return 0;
    double kx = (double)im->w / w, ky = (double)im->h / h;
    if (kx <= 1.0 && ky <= 1.0) {
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++) iwp_Sample(im, (x + 0.5) * kx, (y + 0.5) * ky, &o.p[(y * w + x) * 4]);
    }
    else {
        // separable box: across, then down
        float* t = (float*)calloc((size_t)w * im->h * 4, sizeof(float));
        if (!t) { iwp_FreeImg(&o); return 0; }
        for (int y = 0; y < im->h; y++)
            for (int x = 0; x < w; x++) {
                double s0 = x * kx, s1 = (x + 1) * kx, acc[4] = { 0, 0, 0, 0 }, wsum = 0;
                for (int sx = (int)floor(s0); sx < (int)ceil(s1) && sx < im->w; sx++) {
                    double wgt = fmin(s1, sx + 1.0) - fmax(s0, (double)sx);
                    if (wgt <= 0) continue;
                    for (int c = 0; c < 4; c++) acc[c] += im->p[(y * im->w + sx) * 4 + c] * wgt;
                    wsum += wgt;
                }
                for (int c = 0; c < 4; c++) t[(y * w + x) * 4 + c] = (float)(wsum > 0 ? acc[c] / wsum : 0);
            }
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++) {
                double s0 = y * ky, s1 = (y + 1) * ky, acc[4] = { 0, 0, 0, 0 }, wsum = 0;
                for (int sy = (int)floor(s0); sy < (int)ceil(s1) && sy < im->h; sy++) {
                    double wgt = fmin(s1, sy + 1.0) - fmax(s0, (double)sy);
                    if (wgt <= 0) continue;
                    for (int c = 0; c < 4; c++) acc[c] += t[(sy * w + x) * 4 + c] * wgt;
                    wsum += wgt;
                }
                for (int c = 0; c < 4; c++) o.p[(y * w + x) * 4 + c] = (float)(wsum > 0 ? acc[c] / wsum : 0);
            }
        free(t);
    }
    iwp_FreeImg(im);
    *im = o;
    return 1;
}

// The hilt stood upright: its long axis (of what is solid) straight up and
// down, the end that was higher kept on top
static int iwp_Upright(iwpImg* im)
{
    double sx = 0, sy = 0, n = 0;
    for (int y = 0; y < im->h; y++)
        for (int x = 0; x < im->w; x++)
            if (im->p[(y * im->w + x) * 4 + 3] > 128.0f) { sx += x; sy += y; n++; }
    if (n < 3) return 1;
    double cx = sx / n, cy = sy / n, cxx = 0, cyy = 0, cxy = 0;
    for (int y = 0; y < im->h; y++)
        for (int x = 0; x < im->w; x++)
            if (im->p[(y * im->w + x) * 4 + 3] > 128.0f) {
                double dx = x - cx, dy = y - cy;
                cxx += dx * dx; cyy += dy * dy; cxy += dx * dy;
            }
    // the main axis of [[cxx cxy][cxy cyy]]
    double tr = cxx + cyy, det = cxx * cyy - cxy * cxy;
    double l1 = tr / 2 + sqrt(fmax(0.0, tr * tr / 4 - det));
    double ax, ay;
    if (fabs(cxy) > 1e-12) { ax = l1 - cyy; ay = cxy; }
    else if (cxx >= cyy) { ax = 1; ay = 0; }
    else { ax = 0; ay = 1; }
    double al = sqrt(ax * ax + ay * ay);
    ax /= al; ay /= al;
    if (ay > 0) { ax = -ax; ay = -ay; } // (pointing up)
    double ang = atan2(ax, -ay) * 180.0 / M_PI; // clockwise from up
    if (!iwp_Rotate(im, ang)) return 0;
    return iwp_Crop(im);
}

// The lightsaber: the hilt upright with the blade out of its emitter, two
// hilts long, glowing, a little glow laid back over the emitter so the two
// read as one, all turned 38 degrees clockwise. k: the hilt's size against
// the previews' (rendered at 1400)
static int iwp_Saber(iwpImg* im, int bMots, double k)
{
    if (!iwp_Crop(im) || !iwp_Upright(im)) return 0;
    const int W = im->w, hh = im->h, L = (int)(hh * 2.0);
    int toprow = -1;
    for (int y = 0; y < hh && toprow < 0; y++)
        for (int x = 0; x < W; x++)
            if (im->p[(y * W + x) * 4 + 3] > 128.0f) { toprow = y; break; }
    if (toprow < 0) return 0;
    int r3 = toprow + 3 < hh ? toprow + 3 : hh - 1, tx0 = -1, tx1 = -1;
    for (int x = 0; x < W; x++)
        if (im->p[(r3 * W + x) * 4 + 3] > 128.0f) { if (tx0 < 0) tx0 = x; tx1 = x; }
    if (tx0 < 0) { tx0 = 0; tx1 = W - 1; }
    const double ex = (tx0 + tx1) / 2.0;
    const int padx = W * 2;
    iwpImg cv;
    if (!iwp_NewImg(&cv, W + 2 * padx, hh + L + 3 * W)) return 0;
    const double hx = padx, hy = L + 2 * W;
    const double bx = hx + ex, by0 = hy + toprow + W * 0.12, bw = W * 0.46, top = hy - L;
    float* m = (float*)malloc(sizeof(float) * (size_t)cv.w * cv.h);
    if (!m) { iwp_FreeImg(&cv); return 0; }
    static const float aCol[2][4][4] = {
        { { 40, 255, 70, 255 }, { 110, 255, 130, 255 }, { 232, 255, 232, 255 }, { 70, 255, 100, 150 } },   // Kyle's green
        { { 165, 60, 255, 255 }, { 215, 130, 252, 255 }, { 250, 236, 255, 255 }, { 185, 95, 255, 150 } }, // Mara's purple
    };
    const float (*col)[4] = aCol[bMots ? 1 : 0];
    const double aWidth[3] = { bw * 2.6, bw, bw * 0.5 }, aBlur[3] = { bw * 0.9, 1.2 * k, 1.0 * k };
    for (int b = 0; b < 3; b++) {
        // a line straight up from the emitter, round at its tip
        const double half = (int)aWidth[b] / 2.0, r = aWidth[b] / 2.0;
        for (int y = 0; y < cv.h; y++)
            for (int x = 0; x < cv.w; x++) {
                double X = x + 0.5, Y = y + 0.5;
                int in = (fabs(X - bx) <= half && Y >= top && Y <= by0) || ((X - bx) * (X - bx) + (Y - top) * (Y - top) <= r * r);
                m[y * cv.w + x] = in ? 1.0f : 0.0f;
            }
        iwp_Blur(m, cv.w, cv.h, (float)aBlur[b]);
        iwp_OverMask(&cv, m, col[b][0], col[b][1], col[b][2], col[b][3]);
    }
    iwp_Over(&cv, im, (int)hx, (int)hy);
    const double ey = hy + toprow, rx = bw * 1.1, ry = bw * 0.9;
    for (int y = 0; y < cv.h; y++)
        for (int x = 0; x < cv.w; x++) {
            double dx = (x + 0.5 - bx) / rx, dy = (y + 0.5 - ey) / ry;
            m[y * cv.w + x] = dx * dx + dy * dy <= 1.0 ? 1.0f : 0.0f;
        }
    iwp_Blur(m, cv.w, cv.h, (float)(bw * 0.45));
    iwp_OverMask(&cv, m, col[3][0], col[3][1], col[3][2], col[3][3]);
    free(m);
    iwp_FreeImg(im);
    *im = cv;
    return iwp_Rotate(im, -38.0) && iwp_Crop(im);
}

// Made px on its longer side, then a thin light rim and a soft dark shadow
// round it; as 8-bit premultiplied RGBA
static unsigned char* iwp_Finish(iwpImg* im, int px, int* pW, int* pH)
{
    if (!iwp_Crop(im)) return NULL;
    double s = (double)px / (im->w > im->h ? im->w : im->h);
    if (!iwp_Resize(im, (int)(im->w * s) > 0 ? (int)(im->w * s) : 1, (int)(im->h * s) > 0 ? (int)(im->h * s) : 1)) return NULL;
    const double k = px / 520.0;
    const int pad = (int)lround(24 * k) > 2 ? (int)lround(24 * k) : 2;
    const int W = im->w + 2 * pad, H = im->h + 2 * pad;
    float* a = (float*)calloc((size_t)W * H, sizeof(float));
    float* rim = (float*)calloc((size_t)W * H, sizeof(float));
    iwpImg out;
    if (!a || !rim || !iwp_NewImg(&out, W, H)) { free(a); free(rim); return NULL; }
    for (int y = 0; y < im->h; y++)
        for (int x = 0; x < im->w; x++) a[(y + pad) * W + x + pad] = im->p[(y * im->w + x) * 4 + 3] / 255.0f;
    memcpy(rim, a, sizeof(float) * (size_t)W * H);
    int rr = (int)lround(2 * k); if (rr < 1) rr = 1;
    int rs = (int)lround(4 * k); if (rs < 1) rs = 1;
    iwp_MaxFilter(rim, W, H, rr);
    iwp_Blur(rim, W, H, (float)(1.5 * k));
    iwp_MaxFilter(a, W, H, rs);
    iwp_Blur(a, W, H, (float)(8 * k));
    iwp_OverMask(&out, a, 0, 0, 0, 255.0f * 0.8f);
    iwp_OverMask(&out, rim, 210, 220, 235, 255.0f * 0.55f);
    iwp_Over(&out, im, pad, pad);
    free(a);
    free(rim);
    unsigned char* o = (unsigned char*)malloc((size_t)W * H * 4);
    if (o) {
        for (int i = 0; i < W * H * 4; i++) {
            float v = out.p[i];
            o[i] = (unsigned char)(v <= 0 ? 0 : v >= 255 ? 255 : lroundf(v));
        }
        for (int i = 0; i < W * H; i++) // (premultiplied: no colour past its alpha)
            for (int c = 0; c < 3; c++) if (o[i * 4 + c] > o[i * 4 + 3]) o[i * 4 + c] = o[i * 4 + 3];
    }
    iwp_FreeImg(&out);
    *pW = W;
    *pH = H;
    return o;
}

// ------------------------------------------------------------ made

#define IWP_MAX_PTS 1600
typedef struct {
    int bin;
    unsigned char* px;
    int w, h;
    int nPts;
    float* pts; // x, y from its middle (y down), its opaque parts' edge and inside
} iwpPic;

static iwpPic iwp_aPic[IOSWEAPONPICS_MAX];
static int iwp_nPic, iwp_game = -1;

void iosWeaponPics_Free(void)
{
    for (int i = 0; i < iwp_nPic; i++) {
        free(iwp_aPic[i].px);
        free(iwp_aPic[i].pts);
    }
    memset(iwp_aPic, 0, sizeof(iwp_aPic));
    iwp_nPic = 0;
    iwp_game = -1;
}

int iosWeaponPics_Game(void) { return iwp_nPic ? iwp_game : -1; }

// (a weapon's, made: its pixels may have been let go, its points stay for the fits)
static const iwpPic* iwp_PicOf(int bin)
{
    for (int i = 0; i < iwp_nPic; i++)
        if (iwp_aPic[i].bin == bin) return &iwp_aPic[i];
    return NULL;
}

void iosWeaponPics_FreePixels(void)
{
    for (int i = 0; i < iwp_nPic; i++) {
        free(iwp_aPic[i].px);
        iwp_aPic[i].px = NULL;
    }
}

const unsigned char* iosWeaponPics_Pic(int bin, int* pW, int* pH)
{
    const iwpPic* p = iwp_PicOf(bin);
    if (!p || !p->px) return NULL;
    if (pW) *pW = p->w;
    if (pH) *pH = p->h;
    return p->px;
}

static const iwpSpec* iwp_SpecOf(int bin)
{
    int n;
    const iwpSpec* a = iwp_Specs(iwp_game == 1, &n);
    for (int i = 0; i < n; i++)
        if (a[i].bin == bin) return &a[i];
    return NULL;
}

int iosWeaponPics_HasAmmo(int bin)
{
    const iwpSpec* s = iwp_SpecOf(bin);
    return s && s->ammoDigits > 0;
}

// The points the fit checks: the edge of what is opaque (alpha over 60) and a
// grid inside it
static void iwp_MakePoints(iwpPic* p)
{
    const int W = p->w, H = p->h;
    int nEdge = 0, nIn = 0;
    for (int pass = 0; pass < 2; pass++) {
        if (pass) {
            p->pts = (float*)malloc(sizeof(float) * 2 * IWP_MAX_PTS);
            if (!p->pts) return;
        }
        int stepE = nEdge > 1200 ? (nEdge + 1199) / 1200 : 1, stepI = nIn > 400 ? (nIn + 399) / 400 : 1;
        int e = 0, in = 0, n = 0;
        for (int y = 0; y < H; y++)
            for (int x = 0; x < W; x++) {
                if (p->px[(y * W + x) * 4 + 3] <= 60) continue;
                int bEdge = x == 0 || y == 0 || x == W - 1 || y == H - 1
                            || p->px[(y * W + x - 1) * 4 + 3] <= 60 || p->px[(y * W + x + 1) * 4 + 3] <= 60
                            || p->px[((y - 1) * W + x) * 4 + 3] <= 60 || p->px[((y + 1) * W + x) * 4 + 3] <= 60;
                int bGrid = !bEdge && x % 6 == 0 && y % 6 == 0;
                if (!pass) { nEdge += bEdge; nIn += bGrid; continue; }
                int bTake = 0;
                if (bEdge) bTake = (e++ % stepE) == 0;
                else if (bGrid) bTake = (in++ % stepI) == 0;
                if (bTake && n < IWP_MAX_PTS) {
                    p->pts[n * 2] = x - W / 2.0f;
                    p->pts[n * 2 + 1] = y - H / 2.0f;
                    n++;
                }
            }
        if (pass) p->nPts = n;
    }
}

static int iwp_LoadTexes(const iosWeaponPicsFiles* f, const iwpModel* m, const float* pal, iwpTex** paTex)
{
    iwpTex* a = (iwpTex*)calloc((size_t)(m->nMats ? m->nMats : 1), sizeof(iwpTex));
    if (!a) return 0;
    for (int i = 0; i < m->nMats; i++) {
        char path[128];
        snprintf(path, sizeof(path), "3do\\mat\\%s", m->aMat[i]);
        const iwpFile* mf = iwp_Find(f, path);
        if (!mf) {
            snprintf(path, sizeof(path), "mat\\%s", m->aMat[i]);
            mf = iwp_Find(f, path);
        }
        iwp_DecodeMat(mf, pal, &a[i]);
    }
    *paTex = a;
    return 1;
}

static int iwp_LoadModelFile(const iosWeaponPicsFiles* f, const char* name, iwpModel* m, const char* const* skipNodes,
                             int nSkipNodes, const char* const* mats, int nMats, int bKeepOnly)
{
    char path[128];
    snprintf(path, sizeof(path), "3do\\%s.3do", name);
    const iwpFile* mf = iwp_Find(f, path);
    if (!mf) return 0;
    return iwp_LoadModel((const char*)mf->data, m, skipNodes, nSkipNodes, mats, nMats, bKeepOnly);
}

// One weapon's picture (render size rs, finished px)
static int iwp_MakeOne(const iosWeaponPicsFiles* f, const iwpSpec* s, const float* pal, int rs, int px, iwpPic* out)
{
    static const double lightDefault[3] = { -0.4, -0.5, 0.75 }, lightFist[3] = { -0.3, -0.9, 0.35 };
    iwpModel m;
    int ok;
    if (s->kind == IWP_FIST) ok = iwp_LoadModelFile(f, s->model, &m, iwp_aHandNodes, IWP_COUNT(iwp_aHandNodes), NULL, 0, 0);
    else if (s->kind == IWP_REMOTE) ok = iwp_LoadModelFile(f, s->model, &m, NULL, 0, iwp_aRemoteMats, IWP_COUNT(iwp_aRemoteMats), 1);
    else ok = iwp_LoadModelFile(f, s->model, &m, NULL, 0, NULL, 0, 0);
    if (!ok) return 0;
    iwpTex* aTex = NULL;
    if (!iwp_LoadTexes(f, &m, pal, &aTex)) { iwp_FreeModel(&m); return 0; }
    int nTex = m.nMats;
    if (s->kind == IWP_SCOPE) {
        // the scope's triangles added at its place on the rifle, its materials after the rifle's
        iwpModel sc;
        memset(&sc, 0, sizeof(sc)); // (left as it is when its file isn't there)
        iwpTex* aTex2 = NULL;
        if (iwp_LoadModelFile(f, "scpe", &sc, NULL, 0, NULL, 0, 0) && iwp_LoadTexes(f, &sc, pal, &aTex2)) {
            iwpTex* both = (iwpTex*)realloc(aTex, sizeof(iwpTex) * (size_t)(nTex + sc.nMats + 1));
            if (both) {
                aTex = both;
                memcpy(aTex + nTex, aTex2, sizeof(iwpTex) * (size_t)sc.nMats);
                for (int i = 0; i < sc.nTris; i++) {
                    iwpTri t = sc.aTri[i];
                    for (int q = 0; q < 3; q++)
                        for (int c = 0; c < 3; c++) t.v[q][c] += iwp_aScopeOffset[c];
                    t.mat += nTex;
                    iwp_AddTri(&m, &t);
                }
                nTex += sc.nMats;
            }
            free(aTex2);
            iwp_FreeModel(&sc);
        }
        else {
            free(aTex2);
            if (sc.aTri || sc.aMat) iwp_FreeModel(&sc);
        }
    }
    const int bSaber = s->kind == IWP_SABER;
    const int size = bSaber ? rs / 2 : rs; // (the hilt is a third of the saber's picture)
    iwpImg im = { 0, 0, NULL };
    ok = iwp_Render(m.aTri, m.nTris, aTex, nTex, pal, s->yaw, s->pitch, s->roll, s->kind == IWP_FIST ? -104.0 : 0.0,
                    s->kind == IWP_FIST ? lightFist : lightDefault, 0.55, size, &im);
    free(aTex);
    iwp_FreeModel(&m);
    if (!ok) return 0;
    iwp_Lift(&im, s->gain, s->gamma);
    if (bSaber && !iwp_Saber(&im, iwp_game == 1, size / 1400.0)) { iwp_FreeImg(&im); return 0; }
    out->px = iwp_Finish(&im, px, &out->w, &out->h);
    iwp_FreeImg(&im);
    if (!out->px) return 0;
    out->bin = s->bin;
    iwp_MakePoints(out);
    return 1;
}

static int iwp_Palette(const iosWeaponPicsFiles* f, float* pal)
{
    const iwpFile* c = iwp_Find(f, "misc\\cmp\\dflt.cmp");
    if (!c || c->len < 64 + 768) return 0;
    for (int i = 0; i < 768; i++) pal[i] = c->data[64 + i];
    return 1;
}

int iosWeaponPics_Make(const iosWeaponPicsFiles* f, int px)
{
    iosWeaponPics_Free();
    float pal[768];
    if (!f || px < 16 || px > 2048 || !iwp_Palette(f, pal)) return 0;
    iwp_game = f->bMots ? 1 : 0;
    int n;
    const iwpSpec* a = iwp_Specs(f->bMots, &n);
    for (int i = 0; i < n && iwp_nPic < IOSWEAPONPICS_MAX; i++) {
        iwpPic p;
        memset(&p, 0, sizeof(p));
        if (iwp_MakeOne(f, &a[i], pal, px * 2, px, &p)) iwp_aPic[iwp_nPic++] = p;
    }
    if (!iwp_nPic) iwp_game = -1;
    return iwp_nPic;
}

// ------------------------------------------------------------ reading

iosWeaponPicsFiles* iosWeaponPics_ReadFilesWith(int bMots, iosWeaponPics_ReadFn fn, void* ctx)
{
    if (!fn) return NULL;
    iosWeaponPicsFiles* f = (iosWeaponPicsFiles*)calloc(1, sizeof(iosWeaponPicsFiles));
    if (!f) return NULL;
    f->bMots = bMots != 0;
    iwp_Read(f, "misc\\cmp\\dflt.cmp", fn, ctx);
    int n, nModels = 0;
    const iwpSpec* a = iwp_Specs(f->bMots, &n);
    for (int i = 0; i <= n; i++) {
        // (and the scope, after the weapons)
        const char* name = i < n ? a[i].model : (f->bMots ? "scpe" : NULL);
        if (!name) continue;
        char path[128];
        snprintf(path, sizeof(path), "3do\\%s.3do", name);
        const iwpFile* mf = iwp_Read(f, path, fn, ctx);
        if (!mf) continue;
        nModels += i < n;
        // its materials: the MATERIALS list
        iwpModel m;
        memset(&m, 0, sizeof(m));
        if (!iwp_LoadModel((const char*)mf->data, &m, NULL, 0, NULL, 0, 0)) continue;
        for (int k = 0; k < m.nMats; k++) {
            snprintf(path, sizeof(path), "3do\\mat\\%s", m.aMat[k]);
            if (!iwp_Read(f, path, fn, ctx)) {
                snprintf(path, sizeof(path), "mat\\%s", m.aMat[k]);
                iwp_Read(f, path, fn, ctx);
            }
        }
        iwp_FreeModel(&m);
    }
    if (!nModels || !iwp_Find(f, "misc\\cmp\\dflt.cmp")) {
        iosWeaponPics_FreeFiles(f);
        return NULL;
    }
    return f;
}

void iosWeaponPics_FreeFiles(iosWeaponPicsFiles* f)
{
    if (!f) return;
    for (int i = 0; i < f->n; i++) free(f->a[i].data);
    free(f);
}

#ifndef IOSWEAPONPICS_STANDALONE
// Through the game's own file system (its GOBs), as it reads its models
static int iwp_GameRead(void* ctx, const char* path, unsigned char** pData, int* pLen)
{
    (void)ctx;
    if (!std_g_pHS || !std_g_pHS->fileOpen) return 0;
    stdFile_t fh = std_g_pHS->fileOpen(path, "rb");
    if (!fh) return 0;
    int cap = 64 * 1024, len = 0;
    unsigned char* d = (unsigned char*)malloc((size_t)cap);
    while (d) {
        if (len == cap) {
            if (cap >= 8 * 1024 * 1024) break;
            unsigned char* d2 = (unsigned char*)realloc(d, (size_t)cap * 2);
            if (!d2) { free(d); d = NULL; break; }
            d = d2;
            cap *= 2;
        }
        int got = (int)std_g_pHS->fileRead(fh, d + len, (size_t)(cap - len));
        if (got <= 0) break;
        len += got;
    }
    std_g_pHS->fileClose(fh);
    if (!d || len <= 0) { free(d); return 0; }
    *pData = d;
    *pLen = len;
    return 1;
}

iosWeaponPicsFiles* iosWeaponPics_ReadFiles(int bMots)
{
    return iosWeaponPics_ReadFilesWith(bMots, iwp_GameRead, NULL);
}
#endif

// ------------------------------------------------------------ the fit

// In the previews' units (a ring 524 across its outer radius): the margins
// kept from the slice's edges, the ammo count's place and size
#define IWP_U_RING 524.0f

int iosWeaponPics_Fit(int bin, float midDeg, float spanDeg, float r0, float r1, iosWeaponPicFit* pFit)
{
    const iwpPic* p = iwp_PicOf(bin);
    const iwpSpec* s = iwp_SpecOf(bin);
    if (!p || !s || !pFit || p->nPts <= 0 || r1 <= r0) return 0;
    const int bMots = iwp_game == 1;
    const float u = r1 / IWP_U_RING;
    const int bAmmo = s->ammoDigits > 0;
    const float margin = 8.0f * u;
    const float rmin = r0 + (bAmmo ? 30.0f : 22.0f) * u, rmax = r1 - 8.0f * u;
    const float ammoPt = (bMots ? 27.0f : 34.0f) * u, ammoR = r0 + (bMots ? 36.0f : 40.0f) * u;
    const float digitW = (bMots ? 17.1f : 21.5f) * u;
    // the ammo count's box (centred on the slice's middle at ammoR), kept clear
    const double mid = midDeg * M_PI / 180.0;
    const float ax = ammoR * (float)cos(mid), ay = -ammoR * (float)sin(mid);
    const float tw = digitW * s->ammoDigits;
    const float bx0 = ax - tw / 2 - (bMots ? 10.0f : 14.0f) * u, bx1 = ax + tw / 2 + (bMots ? 10.0f : 14.0f) * u;
    const float by0 = ay - (bMots ? 20.0f : 26.0f) * u, by1 = ay + (bMots ? 20.0f : 26.0f) * u;
    // the slice's edges, a degree in from each side (as the overlay draws it): unit vectors, y down
    const double half = spanDeg * 0.5 - 1.0;
    const double a0 = (midDeg - half) * M_PI / 180.0, a1 = (midDeg + half) * M_PI / 180.0;
    const float e0x = (float)cos(a0), e0y = (float)-sin(a0), e1x = (float)cos(a1), e1y = (float)-sin(a1);
    // which turns it may take: the compass angle of its slice's middle (clockwise from up)
    double compass = fmod(450.0 - midDeg, 360.0);
    if (compass < 0) compass += 360.0;
    int aRot[40], nRot = 0;
    float pen = 0.0f;
    if (s->rot == IWP_ROT_SABER) for (int r = -70; r <= 70; r += 10) aRot[nRot++] = r;
    else if (s->rot == IWP_ROT_NONE) aRot[nRot++] = 0;
    else if (!bMots) {
        if (compass < 50 || compass > 310) for (int r = -20; r <= 20; r += 5) aRot[nRot++] = r;
        else for (int r = -15; r <= 10; r += 5) aRot[nRot++] = r;
    }
    else {
        const int bTop = compass <= 30 || compass >= 330;
        const int lim = bTop ? 85 : 60;
        for (int r = -lim; r <= lim; r += 5) aRot[nRot++] = r;
        pen = bTop ? 0.002f : 0.005f;
    }
    const float rmin2 = rmin * rmin, rmax2 = rmax * rmax;
    const float hiStart = 4.0f * r1 / (float)(p->w > p->h ? p->w : p->h);
    float best = 0.0f, bestX = 0.0f, bestY = 0.0f;
    int bestRot = 0, bHave = 0;
    float* q = (float*)malloc(sizeof(float) * 2 * (size_t)p->nPts);
    if (!q) return 0;
    for (int ri = 0; ri < nRot; ri++) {
        // the points turned (anticlockwise on screen, y down)
        const double th = aRot[ri] * M_PI / 180.0;
        const float c = (float)cos(th), sn = (float)sin(th);
        for (int i = 0; i < p->nPts; i++) {
            float x = p->pts[i * 2], y = p->pts[i * 2 + 1];
            q[i * 2] = x * c + y * sn;
            q[i * 2 + 1] = -x * sn + y * c;
        }
        float rotBest = 0.0f, rotX = 0.0f, rotY = 0.0f;
        for (int k = 0; k < 40; k++) {
            const float r = rmin + (rmax - rmin) * k / 39.0f;
            const float cx = r * (float)cos(mid), cy = -r * (float)sin(mid);
            float lo = 0.0f, hi = hiStart;
            for (int it = 0; it < 22; it++) {
                const float sc = (lo + hi) * 0.5f;
                int ok = 1;
                for (int i = 0; i < p->nPts && ok; i++) {
                    const float px = cx + q[i * 2] * sc, py = cy + q[i * 2 + 1] * sc;
                    const float rr = px * px + py * py;
                    // (each side: its distance in from that edge, measured anticlockwise from e0 and clockwise from e1)
                    const float d0 = -(e0x * py - e0y * px), d1 = -(px * e1y - py * e1x);
                    ok = rr >= rmin2 && rr <= rmax2 && d0 >= margin && d1 >= margin;
                    if (ok && bAmmo) ok = !(px > bx0 && px < bx1 && py > by0 && py < by1);
                }
                if (ok) lo = sc;
                else hi = sc;
            }
            if (lo > rotBest) { rotBest = lo; rotX = cx; rotY = cy; }
        }
        float sc = pen > 0.0f ? rotBest * (1.0f - pen * abs(aRot[ri])) : rotBest;
        if (!bHave || sc > best * 1.04f) {
            best = sc; bestX = rotX; bestY = rotY; bestRot = aRot[ri]; bHave = 1;
        }
    }
    free(q);
    if (pen > 0.0f && bestRot) best /= 1.0f - pen * abs(bestRot);
    if (!(best > 0.0f)) return 0;
    pFit->x = bestX;
    pFit->y = bestY;
    pFit->scale = best * s->shrink;
    pFit->rotDeg = (float)bestRot;
    pFit->ammoR = ammoR;
    pFit->ammoPt = ammoPt;
    return 1;
}

#endif // JK_ENHANCED

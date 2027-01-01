#include "geste.h"
#include "dav1d/dav1d.h"
#include <errno.h>
#include <pthread.h>
#ifdef __APPLE__
#include <pthread/qos.h>
#endif
#include <stdlib.h>
#include <string.h>

/* L'en-tête (petit-boutiste) : « GST1 », largeur, hauteur, images (16 bits), cadence, tour (8 bits : 0 = l'aller d'un mouvement, de sa
   fin à son début ; 1 = un tour complet, dans l'ordre, qui recommence : le pédalage), côté de la vignette (16 bits), puis la taille
   des quatre pistes (32 bits). Une piste : pour chaque image du flux, sa taille (24 bits) et ses octets. */
enum { ENTETE = 4 + 2 * 3 + 2 + 2 + 4 * 4 };
static unsigned lire16(const uint8_t *p) { return p[0] | p[1] << 8; }
static uint32_t lire32(const uint8_t *p) { return p[0] | p[1] << 8 | p[2] << 16 | (uint32_t)p[3] << 24; }

int geste_entete(const uint8_t *o, size_t taille, GesteEntete *e) {
    if (!o || taille < ENTETE || memcmp(o, "GST1", 4)) return -1;
    e->largeur = lire16(o + 4); e->hauteur = lire16(o + 6); e->images = lire16(o + 8); e->cadence = o[10]; e->tour = o[11]; e->vignette = lire16(o + 12);
    uint64_t total = ENTETE; for (int i = 0; i < 4; i++) total += lire32(o + 14 + 4 * i);
    return e->largeur < 2 || e->hauteur < 2 || e->largeur > 4096 || e->hauteur > 4096 || (e->largeur | e->hauteur | e->vignette) & 1 || !e->images || !e->cadence || e->tour > 1 || e->vignette > 1024 || total > taille ? -1 : 0;
}

typedef struct { Dav1dContext *decodeur; const uint8_t *p, *fin; Dav1dData attente; } Piste;
struct GesteLecteur { Piste piste[2]; int l, h, restent; };

static void rien(const uint8_t *octets, void *cookie) { (void)octets; (void)cookie; }

/* L'image suivante d'une piste : 1 = la voici, 0 = fin, -1 = abîmée. */
static int image(Piste *s, Dav1dPicture *im) {
    for (;;) {
        int r = dav1d_get_picture(s->decodeur, im);
        if (!r) return 1;
        if (r != DAV1D_ERR(EAGAIN)) return -1;
        if (!s->attente.sz) {
            if (s->fin - s->p < 4) return 0;
            size_t n = s->p[0] | s->p[1] << 8 | (size_t)s->p[2] << 16; s->p += 3;
            if (!n || n > (size_t)(s->fin - s->p) || dav1d_data_wrap(&s->attente, s->p, n, rien, NULL)) return -1;
            s->p += n;
        }
        r = dav1d_send_data(s->decodeur, &s->attente);
        if (r && r != DAV1D_ERR(EAGAIN)) return -1;
    }
}

GesteLecteur *geste_ouvrir(const uint8_t *o, size_t taille, int vignette) {
    GesteEntete e; if (geste_entete(o, taille, &e) || (vignette && !e.vignette)) return NULL;
    GesteLecteur *g = calloc(1, sizeof *g); if (!g) return NULL;
    g->l = vignette ? e.vignette : e.largeur; g->h = vignette ? e.vignette : e.hauteur; g->restent = vignette ? 1 : e.images;
    const uint8_t *p = o + ENTETE;
    for (int i = 0; i < 4; i++) {
        size_t n = lire32(o + 14 + 4 * i);
        if (i / 2 == !!vignette) {
            Piste *s = &g->piste[i % 2]; s->p = p; s->fin = p + n;
            Dav1dSettings r; dav1d_default_settings(&r); r.n_threads = 1; r.max_frame_delay = 1; r.apply_grain = 0;
            if (dav1d_open(&s->decodeur, &r)) { geste_fermer(g); return NULL; }
        }
        p += n;
    }
    return g;
}

void geste_fermer(GesteLecteur *g) {
    if (!g) return;
    for (int i = 0; i < 2; i++) { if (g->piste[i].attente.sz) dav1d_data_unref(&g->piste[i].attente); if (g->piste[i].decodeur) dav1d_close(&g->piste[i].decodeur); }
    free(g);
}

/* Les couleurs : la luminance, puis deux axes choisis pour nos dessins (celui du corail, et son perpendiculaire), amplifiés pour que
   la compression les abîme moins. Voici le chemin du retour, en 1/4096. */
#include "couleurs.h"

static int borne(const Dav1dPicture *im, int l, int h, int gris) {
    return im->p.w == l && im->p.h == h && im->p.bpc == 10 && (gris || im->p.layout == DAV1D_PIXEL_LAYOUT_I420);
}

static void ligne(uint8_t *restrict s, const uint16_t *restrict y, const int16_t *restrict u, const int16_t *restrict v, const uint16_t *restrict a, int l) {
    for (int x = 0; x < l; x++) {
        int Y = y[x] * VERS_RVB_Y + (1 << 13), al = ((a[x] - 40) * 277 + 512) >> 10;               /* 0…1023 -> 0…255, les 4 % de chaque bout avalés : ni voile autour, ni trou dedans */
        int r = (Y + u[x] * VERS_R_1 + v[x] * VERS_R_2) >> 14, g = (Y + u[x] * VERS_V_1 + v[x] * VERS_V_2) >> 14, b = (Y + u[x] * VERS_B_1 + v[x] * VERS_B_2) >> 14;
        r = r < 0 ? 0 : r > 255 ? 255 : r; g = g < 0 ? 0 : g > 255 ? 255 : g; b = b < 0 ? 0 : b > 255 ? 255 : b; al = al < 0 ? 0 : al > 255 ? 255 : al;
        s[4 * x] = (uint8_t)((b * al + 127) / 255); s[4 * x + 1] = (uint8_t)((g * al + 127) / 255); s[4 * x + 2] = (uint8_t)((r * al + 127) / 255); s[4 * x + 3] = (uint8_t)al;
    }
}

/* Une ligne de couleur à la demi-taille, de `x0` à `x1`, étirée à la taille du dessin (chaque point entre ses deux voisins). */
static void etirer(int16_t *restrict s, const uint16_t *restrict a, const uint16_t *restrict b, int x0, int x1, int n, int centre) {
    for (int x = x0; x < x1; x++) {
        int g = x ? x - 1 : 0, d = x + 1 < n ? x + 1 : x, m = 3 * a[x] + b[x], mg = 3 * a[g] + b[g], md = 3 * a[d] + b[d];
        s[2 * x] = (int16_t)(((3 * m + mg + 8) >> 4) - centre); s[2 * x + 1] = (int16_t)(((3 * m + md + 8) >> 4) - centre);
    }
}

/* Les trois quarts du dessin sont vides : on avance par blocs, et un bloc transparent (41 et moins : zéro une fois lu) n'est pas calculé. */
enum { BLOC = 32 };
static int vide(const uint16_t *a, int l) { unsigned m = 0; for (int x = 0; x < l; x++) m = a[x] > m ? a[x] : m; return m <= 41; }

static void convertir(const Dav1dPicture *c, const Dav1dPicture *a, uint8_t *sortie, size_t pas, int l, int h, int16_t *t) {
    int n = l / 2, H = h / 2;
    for (int y = 0; y < h; y++) {
        const uint16_t *Y = (const uint16_t *)((const uint8_t *)c->data[0] + y * c->stride[0]), *A = (const uint16_t *)((const uint8_t *)a->data[0] + y * a->stride[0]);
        uint8_t *s = sortie + (size_t)y * pas; int i = y / 2, j = y & 1 ? (i + 1 < H ? i + 1 : i) : (i ? i - 1 : 0);
        for (int x = 0; x < l;) {
            int f = x + BLOC < l ? x + BLOC : l, v = vide(A + x, f - x);
            while (f < l) { int k = f + BLOC < l ? f + BLOC : l; if (vide(A + f, k - f) != v) break; f = k; }   /* le reste du même genre */
            if (v) memset(s + 4 * x, 0, 4 * (size_t)(f - x));
            else {
                for (int k = 0; k < 2; k++) {
                    const uint8_t *q = c->data[1 + k]; etirer(t + k * l, (const uint16_t *)(q + i * c->stride[1]), (const uint16_t *)(q + j * c->stride[1]), x / 2, f / 2, n, k ? CENTRE_2 : CENTRE_1);
                }
                ligne(s + 4 * x, Y + x, t + x, t + l + x, A + x, f - x);
            }
            x = f;
        }
    }
}

/* La transparence se lit à côté des couleurs, sur un autre cœur. */
typedef struct { Piste *piste; Dav1dPicture im; int r; } Lecture;
static void *lire_a_cote(void *l) { Lecture *a = l; a->r = image(a->piste, &a->im); return NULL; }

int geste_suivante(GesteLecteur *g, uint8_t *sortie, size_t pas) {
    if (!g || !g->restent) return 0;
    Dav1dPicture c = { 0 }; Lecture a = { &g->piste[1], { 0 }, -1 };
    pthread_t fil; pthread_attr_t reglage; pthread_attr_init(&reglage); pthread_attr_setstacksize(&reglage, 1 << 20);
#ifdef __APPLE__
    pthread_attr_set_qos_class_np(&reglage, qos_class_self(), 0);
#endif
    int deux = g->l > 256 && !pthread_create(&fil, &reglage, lire_a_cote, &a); pthread_attr_destroy(&reglage);
    int r = image(&g->piste[0], &c);
    if (deux) pthread_join(fil, NULL); else lire_a_cote(&a);
    r = r == 1 && a.r == 1 && borne(&c, g->l, g->h, 0) && borne(&a.im, g->l, g->h, 1) ? 1 : -1;
    int16_t *t = r == 1 ? malloc(sizeof(int16_t) * 2 * (size_t)g->l) : NULL;
    if (t) { convertir(&c, &a.im, sortie, pas, g->l, g->h, t); free(t); g->restent--; } else r = -1;
    if (c.data[0]) dav1d_picture_unref(&c);
    if (a.im.data[0]) dav1d_picture_unref(&a.im);
    return r;
}

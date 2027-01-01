/* Les gestes de l'app (le bonhomme à l'encre, animé) : un fichier par exercice, en AV1 10 bits, lu par dav1d.
   Quatre pistes : le dessin, sa transparence, puis la même chose pour la petite image des listes. */
#ifndef GESTE_H
#define GESTE_H
#include <stddef.h>
#include <stdint.h>

typedef struct { int largeur, hauteur, images, cadence, tour, vignette; } GesteEntete;
typedef struct GesteLecteur GesteLecteur;

/* Lit l'en-tête ; 0 si le fichier est bon. */
int geste_entete(const uint8_t *octets, size_t taille, GesteEntete *entete);
/* Ouvre le geste (ou sa vignette) ; les octets doivent rester là jusqu'à geste_fermer. NULL si le fichier est abîmé. */
GesteLecteur *geste_ouvrir(const uint8_t *octets, size_t taille, int vignette);
/* L'image suivante, en BVRA 8 bits prémultiplié (`pas` octets par ligne) : 1 = écrite, 0 = il n'y en a plus, -1 = fichier abîmé. */
int geste_suivante(GesteLecteur *lecteur, uint8_t *bgra, size_t pas);
void geste_fermer(GesteLecteur *lecteur);
#endif

// Descripteurs d'ouvertures pratiquées dans les murs (portes et fenêtres)
// at : position sur le mur, width : largeur, bottom/top : hauteur de l'ouverture

export const door = (at, width = 1.75) => ({ at, width, bottom: 0, top: 2.35 });
// Fenêtres agrandies et franchissables : l'ouverture (2 m de haut) dépasse la
// taille du joueur, avec un appui bas qu'on peut sauter.
export const win = (at, width = 2.0, bottom = 0.6, top = 2.6) => ({
  at,
  width: Math.max(2.0, width),
  bottom: Math.min(bottom, 0.6),
  top: Math.max(top, 2.6),
});

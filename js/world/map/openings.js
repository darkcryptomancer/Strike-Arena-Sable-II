// Descripteurs d'ouvertures pratiquées dans les murs (portes et fenêtres)
// at : position sur le mur, width : largeur, bottom/top : hauteur de l'ouverture

export const door = (at, width = 1.75) => ({ at, width, bottom: 0, top: 2.35 });
export const win = (at, width = 1.7, bottom = 1.1, top = 2.25) => ({ at, width, bottom, top });

// Point d'entrée du jeu : démarre Strike Arena une fois le DOM prêt
import { StrikeArenaGame } from './game/index.js';

window.addEventListener('DOMContentLoaded', () => {
  new StrikeArenaGame();
});

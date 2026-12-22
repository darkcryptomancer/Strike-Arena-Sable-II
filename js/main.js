// Point d'entrée du jeu : démarre Strike Arena une fois le DOM prêt
import { StrikeArenaGame } from './game/index.js';

window.addEventListener('DOMContentLoaded', () => {
  const game = new StrikeArenaGame();
  // Accès de debug (console navigateur / tests automatisés)
  window.__game = game;
});

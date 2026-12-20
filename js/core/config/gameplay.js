export const GAME_CONFIG = {
  maxRounds: 9, // Premier à 5 rounds (MR8)
  roundsToWin: 5,
  buyTime: 20,
  roundTime: 150,
  bombTimer: 35,
  plantTime: 3.0,
  defuseTime: 4.5,
  postRoundTime: 4.0,
  startMoney: 800,
  maxMoney: 16000,
  winReward: 3250,
  lossRewardBase: 1900,
  lossRewardStep: 500,
  plantReward: 300,
  defuseReward: 300,
  teamSize: 4, // 4v4 (joueur + 3 bots vs 4 bots)
  playerEyeHeight: 1.65,
  playerCrouchEyeHeight: 1.12,
  playerRadius: 0.42,
  playerHeight: 1.82,
  gravity: 22.0,
  jumpVelocity: 7.6,
  // Déplacement style Warzone : course par défaut, sprint (Shift), sprint tactique (double Shift)
  // et marche tactique silencieuse (Alt). Virgule flottante pour autoriser la course analogique.
  runSpeed: 7.3,
  tacticalWalkSpeed: 3.6,
  sprintSpeed: 9.6,
  tacticalSprintSpeed: 11.8,
  tacSprintDuration: 5.0,   // durée max du sprint tactique (secondes)
  tacSprintRecharge: 0.6,   // recharge par seconde quand il n'est pas utilisé
  crouchSpeed: 3.1,
  // Régénération de vie (style Warzone) : lente, après un délai sans subir de dégât.
  // L'armure absorbe les dégâts en premier et ne se régénère jamais.
  healthRegenDelay: 5.0,
  healthRegenRate: 10.0,
};

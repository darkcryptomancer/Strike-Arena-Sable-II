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

// Largage en parachute (style Warzone) en Battle Royale
export const DROP_CONFIG = {
  startAltitude: 190,     // hauteur de largage (m)
  autoDeployAltitude: 38, // ouverture automatique du parachute
  freefallMinSpeed: 21,   // vitesse verticale en plané (regard à l'horizon)
  freefallMaxSpeed: 58,   // vitesse verticale en piqué
  freefallGlideSpeed: 19, // vitesse horizontale en plané
  freefallDiveGlide: 7,   // vitesse horizontale en piqué
  freefallStrafe: 9,      // déplacement latéral en chute libre
  chuteFallSpeed: 7.5,    // descente sous voile
  chuteForwardSpeed: 13,  // avance sous voile
  chuteStrafe: 6,         // déplacement latéral sous voile
  botDescentSpeed: 8,     // descente "parachute" simplifiée des bots
};

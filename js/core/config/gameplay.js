export const GAME_CONFIG = {
  maxRounds: 9, // Premier à 5 rounds (MR8)
  roundsToWin: 5,
  buyTime: 20,
  roundTime: 150,
  bombTimer: 35,
  plantTime: 3.0,
  defuseTime: 4.5,
  plateTime: 1.0, // pose d'une plaque d'armure (style Warzone)
  postRoundTime: 4.0,
  startMoney: 800,
  maxMoney: 16000,
  winReward: 3250,
  lossRewardBase: 1900,
  lossRewardStep: 500,
  plantReward: 300,
  defuseReward: 300,
  teamSize: 4, // ancien mode tactique (legacy, non sélectionnable)
  brBotCount: 30, // nombre de bots en Battle Royale FFA
  duoTeams: 15, // Battle Royale Duo : nombre total de binômes (vous + votre coéquipier bot inclus)
  brCalmTime: 30, // trêve après le largage : les bots se dispersent avant de s'entretuer
  killCamTime: 4.0, // killcam Battle Royale : durée du point de vue du tueur après votre mort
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
  ladderSpeed: 3.4, // vitesse de montée / descente aux échelles
  // Régénération de vie (style Warzone) : lente, après un délai sans subir de dégât.
  // L'armure absorbe les dégâts en premier et ne se régénère jamais.
  healthRegenDelay: 5.0,
  healthRegenRate: 10.0,
};

// Largage en parachute (style Warzone) en Battle Royale
export const DROP_CONFIG = {
  startAltitude: 190,     // hauteur de largage / de vol de l'avion (m)
  planeSpeed: 42,         // vitesse de l'avion de largage (m/s)
  planeHalfSpan: 245,     // demi-côté de la zone traversée par l'avion (dans l'enceinte)
  planeMaxOffset: 110,    // écart latéral max de la trajectoire par rapport au centre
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

// Zone de gaz qui se referme (Battle Royale, style Warzone)
export const ZONE_CONFIG = {
  startRadius: 400, // couvre toute la carte au départ (même les coins)
  // Limites du centre de zone pour rester sur la partie jouable de la carte
  bounds: { minX: -235, maxX: 235, minZ: -235, maxZ: 235 },
  // Phases successives : attente, rétrécissement, rayon visé, dégâts/s hors zone
  phases: [
    { wait: 50, shrink: 32, radius: 200, dps: 2 },
    { wait: 38, shrink: 28, radius: 120, dps: 4 },
    { wait: 30, shrink: 24, radius: 60, dps: 7 },
    { wait: 24, shrink: 18, radius: 24, dps: 12 },
    { wait: 18, shrink: 14, radius: 6, dps: 20 },
  ],
};

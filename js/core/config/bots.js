export const DIFFICULTY_PRESETS = {
  easy: {
    label: 'Recrue',
    reactionTime: 0.8,
    // Erreur de visée en mètres : base + croissance avec la distance
    aimErr: 0.8,
    aimErrGrowth: 0.012,
    burstLen: 2,
    burstPause: 1.0,
    speedMult: 0.85,
    hpMult: 0.85,
  },
  normal: {
    label: 'Vétéran',
    reactionTime: 0.45,
    aimErr: 0.45,
    aimErrGrowth: 0.006,
    burstLen: 4,
    burstPause: 0.7,
    speedMult: 0.96,
    hpMult: 1.0,
  },
  hard: {
    label: 'Élite',
    reactionTime: 0.25,
    aimErr: 0.38,
    aimErrGrowth: 0.005,
    burstLen: 5,
    burstPause: 0.45,
    speedMult: 1.04,
    hpMult: 1.05,
  },
};

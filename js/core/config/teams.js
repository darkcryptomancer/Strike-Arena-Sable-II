export const TEAMS = {
  CT: {
    id: 'CT',
    name: 'Antiterroristes',
    shortName: 'CT',
    color: '#5ca9e6',
    colorHex: 0x3a6e9c,
    accentHex: 0x20354a,
    skinHex: 0xd9b391,
    helmetHex: 0x283847,
  },
  T: {
    id: 'T',
    name: 'Terroristes',
    shortName: 'T',
    color: '#e5a93c',
    colorHex: 0x9c6e3a,
    accentHex: 0x3b2c1e,
    skinHex: 0xcfa47e,
    helmetHex: 0x453526,
  },
};

export const BOT_NAMES = {
  CT: ['Kestrel', 'Mercer', 'Valen', 'Boreas', 'Atlas', 'Vanguard', 'Rook', 'Cipher'],
  T: ['Viper', 'Sirocco', 'Korsar', 'Dune', 'Onyx', 'Mirage', 'Jackal', 'Cobra'],
};

// Pseudos FPS attribués de façon déterministe à chaque bot (l'indice du bot
// garde le même pseudo d'une partie à l'autre).
export const BOT_PSEUDOS = [
  'xX_Sniper_Xx', 'NoScope420', 'HeadshotHunter', 'Fr0stByte', 'ShadowKill3r',
  'QuickScopez', 'DarkSniper77', 'ProGamer_2000', 'zViperz', 'TTV_Clutch',
  'OneTapKing', 'RushB_Cyber', 'GG_Ez', 'LagSpike', 'CamperKing',
  'Spray_N_Pray', 'MrNoScope', 'ShadowFragger', 'PixelHunter', 'RageQuit',
  'ClutchGod', 'SaltySniper', 'BluntForce', 'DragonSlayer', 'xXx_DarkLord',
  'Sniper_Wolf', 'GlitchKing', 'NadeSpam', 'RunAndGun', 'TryHard_Tom',
  'SweatLord', 'BotSlayerX', 'EliteGamer99', 'TheRealDeal', 'KillerQueen',
  'FrostyFrag', 'NightOwl', 'PhantomX', 'ZeroCool', 'CyberSamurai',
  'TurboNoob', 'CampingCarl', 'SmurfKing', 'ToxicTeammate', '360NoScope',
];

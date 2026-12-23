// Markup statique de la coquille du jeu, injecté au chargement du module :
// index.html ne garde que le conteneur et le script d'entrée.

const SHELL_MARKUP = `
  <!-- Effets plein écran -->
  <div id="damage-vignette" class="fx-layer"></div>
  <div id="flash-overlay" class="fx-layer"></div>
  <div id="gas-overlay" class="fx-layer"></div>
  <div id="scope-overlay" class="fx-layer hidden">
    <div class="scope-circle">
      <div class="scope-line-h"></div>
      <div class="scope-line-v"></div>
      <div class="scope-dot"></div>
    </div>
  </div>

  <!-- Réticule dynamique -->
  <div id="crosshair" class="hidden">
    <div class="ch-line ch-top"></div>
    <div class="ch-line ch-bottom"></div>
    <div class="ch-line ch-left"></div>
    <div class="ch-line ch-right"></div>
    <div class="ch-dot"></div>
  </div>
  <div id="hitmarker" class="hidden">
    <span class="hm-seg hm-1"></span>
    <span class="hm-seg hm-2"></span>
    <span class="hm-seg hm-3"></span>
    <span class="hm-seg hm-4"></span>
  </div>

  <!-- HUD en jeu -->
  <div id="hud" class="hidden">
    <!-- Indicateur de direction des dégâts (demi-cercle + flèche, style Warzone) -->
    <div id="damage-dir" class="hidden">
      <svg viewBox="0 0 240 240" aria-hidden="true">
        <path class="dd-arc" d="M 36 120 A 84 84 0 0 1 204 120" />
        <polygon class="dd-arrow" points="120,8 106,36 134,36" />
      </svg>
    </div>
    <!-- Haut : Score, Chrono, Statut -->
    <div class="hud-top">
      <div class="radar-wrap">
        <canvas id="radar-canvas" width="168" height="168"></canvas>
        <div id="zone-label" class="zone-label">Spawn</div>
      </div>

      <div class="scoreboard-mini">
        <div class="sb-side sb-ct">
          <div class="sb-alive" id="ct-alive">4</div>
          <div class="sb-score" id="ct-score">0</div>
          <div class="sb-tag">CT</div>
        </div>
        <div class="sb-center">
          <div id="round-timer" class="sb-timer">01:45</div>
          <div id="round-phase" class="sb-phase">ROUND 1</div>
          <div id="gas-info" class="gas-info hidden">☣ ZONE</div>
          <div id="bomb-badge" class="bomb-badge hidden">⚠ C4 AMORCÉE</div>
        </div>
        <div class="sb-side sb-t">
          <div class="sb-tag">T</div>
          <div class="sb-score" id="t-score">0</div>
          <div class="sb-alive" id="t-alive">4</div>
        </div>
      </div>

      <div class="hud-top-right">
        <div id="gp-hud-badge" class="gp-hud-badge hidden">🎮 Manette</div>
        <div id="killfeed" class="killfeed"></div>
      </div>
    </div>

    <!-- Bannière centrale de round / notifications -->
    <div id="round-banner" class="round-banner hidden">
      <div id="round-banner-title" class="rb-title"></div>
      <div id="round-banner-sub" class="rb-sub"></div>
    </div>

    <!-- Action contextuelle (Planter / Désamorcer / Acheter) -->
    <div id="action-prompt" class="action-prompt hidden">
      <div id="action-text" class="action-text"></div>
      <div id="action-bar-wrap" class="action-bar-wrap hidden">
        <div id="action-bar" class="action-bar"></div>
      </div>
    </div>

    <!-- Largage en parachute (Battle Royale) -->
    <div id="drop-hud" class="drop-hud hidden">
      <div class="drop-stats">
        <div class="drop-stat">
          <span class="drop-label">ALTITUDE</span>
          <span id="drop-altitude" class="drop-value">0 m</span>
        </div>
        <div class="drop-stat">
          <span class="drop-label">VITESSE</span>
          <span id="drop-speed" class="drop-value">0 m/s</span>
        </div>
      </div>
      <div id="drop-hint" class="drop-hint">[Espace] Ouvrir le parachute</div>
    </div>

    <!-- Bas : Santé / Armure / Argent | Arme / Munitions -->
    <div class="hud-bottom">
      <div class="hud-panel hud-vitals">
        <div class="vital-block">
          <span class="vital-icon">✚</span>
          <span id="hp-value" class="vital-num">100</span>
        </div>
        <div class="vital-sep"></div>
        <div class="vital-block armor">
          <span class="vital-icon">🛡</span>
          <span id="armor-value" class="vital-num">0</span>
          <span id="plate-count" class="plate-count">×0</span>
        </div>
        <div class="vital-sep"></div>
        <div class="money-block">
          <span id="money-value" class="money-num">$800</span>
        </div>
      </div>

      <div class="hud-weapon-strip" id="weapon-strip"></div>

      <div class="hud-panel hud-ammo" id="ammo-panel">
        <div class="ammo-left">
          <span id="weapon-name" class="weapon-name">USP-Tactique</span>
          <span id="bomb-carry-badge" class="carry-c4 hidden">C4</span>
        </div>
        <div class="ammo-nums">
          <span id="ammo-mag" class="ammo-mag">12</span>
          <span class="ammo-slash">/</span>
          <span id="ammo-res" class="ammo-res">36</span>
        </div>
      </div>
    </div>

    <!-- Indicateur rapide de touches -->
    <div class="hud-hints">
      <span>ZQSD/WASD</span> Bouger
      <span>Shift</span> Sprint
      <span>2×Shift</span> Tac
      <span>Alt</span> Marche
      <span>Souris</span> Viser/Tirer
      <span>R</span> Recharger
      <span>V</span> Plaque
      <span>1-5</span> Armes
      <span>Tab</span> Scores
      <span>M</span> Musique
    </div>
  </div>

  <!-- Écran de chargement -->
  <div id="loading-screen" class="overlay">
    <div class="loading-box">
      <div class="brand-kicker">OPÉRATION TACTIQUE • SABLE II</div>
      <h1 class="brand-title">STRIKE ARENA</h1>
      <div class="brand-sub">CARTE : SABLE II</div>
      <div class="loading-bar-bg">
        <div id="loading-bar-fill" class="loading-bar-fill"></div>
      </div>
      <div id="loading-status" class="loading-status">Initialisation des textures et audio libre de droit...</div>
    </div>
  </div>

  <!-- Page de présentation (Splash Screen) -->
  <div id="splash-screen" class="overlay hidden">
    <div class="splash-card">
      <div class="brand-kicker">FPS TACTIQUE IMMERSIF</div>
      <h1 class="brand-title">STRIKE ARENA</h1>
      <div class="brand-sub">OPÉRATION : SABLE II</div>
      <p class="splash-creators">BY XYNTARO ARCADE © 2026</p>
      <div class="menu-actions">
        <button id="btn-start" class="btn-primary">COMMENCER</button>
      </div>
    </div>
  </div>

  <!-- Tableau des scores (Tab) -->
  <div id="scoreboard-overlay" class="overlay-passive hidden">
    <div class="score-modal">
      <div class="score-header">
        <div class="sh-team ct">DÉFENSEURS — <span id="sb-full-ct">0</span></div>
        <div class="sh-mid">SABLE II • ROUND <span id="sb-full-round">1</span></div>
        <div class="sh-team t"><span id="sb-full-t">0</span> — ASSAILLANTS</div>
      </div>
      <div class="score-tables">
        <table class="st-table ct">
          <thead>
            <tr>
              <th>Joueur</th>
              <th>Statut</th>
              <th>K</th>
              <th>D</th>
              <th>$</th>
            </tr>
          </thead>
          <tbody id="sb-ct-body"></tbody>
        </table>
        <table class="st-table t">
          <thead>
            <tr>
              <th>Joueur</th>
              <th>Statut</th>
              <th>K</th>
              <th>D</th>
              <th>$</th>
            </tr>
          </thead>
          <tbody id="sb-t-body"></tbody>
        </table>
      </div>
    </div>
  </div>
`;

document.body.insertAdjacentHTML('beforeend', SHELL_MARKUP);

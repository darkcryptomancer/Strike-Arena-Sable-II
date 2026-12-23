// Déroulement des manches, C4 et fin de partie
import * as THREE from 'three';
import { StrikeArenaGame } from './StrikeArenaGame.js';
import { $ } from '../ui/dom.js';
import { BOT_NAMES, BOT_PSEUDOS, DROP_CONFIG, GAME_CONFIG, WEAPONS } from '../core/config.js';
import { BotAgent } from '../entities/bots/index.js';
import { t } from '../core/i18n.js';

// Écran de fin de match injecté au chargement (index.html reste minimal).
const MATCH_END_MARKUP = `
  <div id="match-end" class="overlay hidden">
    <div class="pause-card match-end-card">
      <div id="me-kicker" class="brand-kicker">FIN DE MATCH</div>
      <h2 id="me-title">VICTOIRE</h2>
      <div id="me-score" class="me-score">5 — 2</div>
      <div id="me-stats" class="me-stats"></div>
      <div class="pause-actions">
        <button id="btn-rematch" class="btn-primary">REJOUER</button>
        <button id="btn-end-menu" class="btn-secondary">Menu principal</button>
      </div>
    </div>
  </div>
`;
document.body.insertAdjacentHTML('beforeend', MATCH_END_MARKUP);

StrikeArenaGame.prototype.startNewMatch = function (fromGamepad = false) {
    this.lastStartedWithGamepad = fromGamepad;
    this.audio.ensureContext();
    this.audio.setMusicMode('game');

    // Nettoyage anciens bots
    this._clearBots();
    this._clearTempFX();

    this.score = { CT: 0, T: 0 };
    this.lossStreak = { CT: 0, T: 0 };
    this.roundNumber = 1;

    const isBR = this._isBRMode();
    const isDuo = this.mode === 'duo';

    // Reset joueur : tout le monde démarre avec un pistolet de base (USP)
    this.player = this._createPlayerState();
    this.player.team = isBR ? 'BR' : 'CT';
    this.player.squadId = isDuo ? 0 : null;
    this.player.pistolId = 'usp';
    this.player.activeId = 'usp';
    this.player.ammo = { usp: { mag: WEAPONS.usp.magSize, res: WEAPONS.usp.reserveAmmo } };

    // Création des bots
    let idCounter = 1;

    if (isDuo) {
      // Battle Royale Duo : un coéquipier bot (binôme 0) et des binômes adverses de 2 bots
      const addBot = (squadId) => {
        this.bots.push(
          new BotAgent(
            idCounter,
            BOT_PSEUDOS[(idCounter - 1) % BOT_PSEUDOS.length] || `Bot_${idCounter}`,
            'BR',
            this.scene,
            this.map,
            this.difficulty,
            this.textures,
            this.models,
            this.modelAnimations,
            squadId
          )
        );
        idCounter++;
      };
      addBot(0); // coéquipier du joueur
      for (let squad = 1; squad < GAME_CONFIG.duoTeams; squad++) {
        addBot(squad);
        addBot(squad);
      }
    } else if (isBR) {
      // Battle Royale : 30 bots en free-for-all (équipe 'BR')
      for (let i = 0; i < GAME_CONFIG.brBotCount; i++) {
        const botId = idCounter++;
        this.bots.push(
          new BotAgent(
            botId,
            BOT_PSEUDOS[(botId - 1) % BOT_PSEUDOS.length] || `Bot_${botId}`,
            'BR',
            this.scene,
            this.map,
            this.difficulty,
            this.textures,
            this.models,
            this.modelAnimations
          )
        );
      }
    } else {
      // 3 coéquipiers CT (puisque le joueur est CT)
      for (let i = 0; i < GAME_CONFIG.teamSize - 1; i++) {
        const botName = BOT_NAMES.CT[i % BOT_NAMES.CT.length] || `CT_Bot_${idCounter}`;
        this.bots.push(
          new BotAgent(
            idCounter++,
            botName,
            'CT',
            this.scene,
            this.map,
            this.difficulty,
            this.textures,
            this.models,
            this.modelAnimations
          )
        );
      }

      // 4 ennemis T
      for (let i = 0; i < GAME_CONFIG.teamSize; i++) {
        const botName = BOT_NAMES.T[i % BOT_NAMES.T.length] || `T_Bot_${idCounter}`;
        this.bots.push(
          new BotAgent(
            idCounter++,
            botName,
            'T',
            this.scene,
            this.map,
            this.difficulty,
            this.textures,
            this.models,
            this.modelAnimations
          )
        );
      }
    }

    this.allActors = [this.player, ...this.bots];

    // Ajustements HUD selon le mode
    const tagCt = document.querySelector('.sb-ct .sb-tag');
    const tagT = document.querySelector('.sb-t .sb-tag');
    if (tagCt) tagCt.textContent = isBR ? 'VOUS' : 'CT';
    if (tagT) tagT.textContent = isBR ? 'BOTS' : 'T';
    const moneyBlock = document.querySelector('.money-block');
    if (moneyBlock) moneyBlock.style.display = isBR ? 'none' : '';

    $('main-menu').classList.add('hidden');
    $('pause-menu').classList.add('hidden');
    $('match-end').classList.add('hidden');
    $('buy-menu').classList.add('hidden');
    $('hud').classList.remove('hidden');
    $('crosshair').classList.remove('hidden');
    $('killfeed').innerHTML = '';

    this.viewModel.setVisible(true);
    this.screen = 'playing';
    this._startRound();
    if (!fromGamepad) this._requestLock();
  };

StrikeArenaGame.prototype._clearBots = function () {
    for (const b of this.bots) b.dispose();
    this.bots = [];
    this.spectateBot = null;
  };

StrikeArenaGame.prototype._clearTempFX = function () {
    for (const h of this.bulletHoles) {
      this.scene.remove(h);
      h.geometry?.dispose();
      h.material?.dispose();
    }
    this.bulletHoles = [];
    for (const t of this.tracers) {
      this.scene.remove(t.mesh);
      t.mesh.geometry?.dispose();
      t.mesh.material?.dispose();
    }
    this.tracers = [];
    for (const p of this.particles) {
      this.scene.remove(p.mesh);
      p.mesh.material?.dispose();
    }
    this.particles = [];
    for (const t of this.floatingTexts || []) {
      this.scene.remove(t.sprite);
      t.sprite.material?.dispose();
    }
    this.floatingTexts = [];
    for (const g of this.grenades) {
      this.scene.remove(g.mesh);
      g.mesh.geometry?.dispose();
      g.mesh.material?.dispose();
    }
    this.grenades = [];
    for (const s of this.shellCasings || []) this.scene.remove(s.mesh);
    this.shellCasings = [];
  };

StrikeArenaGame.prototype._startRound = function () {
    this._clearTempFX();
    this._clearLoot();
    this._spawnLootCrates();
    this.map?.restoreGlass?.();
    this.spectateBot = null;
    this.killCamMode = false;
    this.killCamTimer = 0;
    this._disposeKillCamCorpse();
    this.flashIntensity = 0;
    this.damageVignette = 0;

    // Reset bombe
    this.bombState.planted = false;
    this.bombState.defused = false;
    this.bombState.exploded = false;
    this.bombState.dropped = false;
    this.bombState.siteId = null;
    this.bombState.timer = GAME_CONFIG.bombTimer;
    this.bombState.beepAcc = 0;
    this.bombState.mesh.visible = false;

    // Reset flags for all actors
    this.allActors.forEach((a) => { a.hasBomb = false; });

    if (this._isBRMode()) {
      const isDuo = this.mode === 'duo';
      // === BATTLE ROYALE : un seul round, spawns répartis sur toute la carte ===
      this.phase = 'live';
      this.phaseTimer = 0;
      this.roundNumber = 1;

      // Répartit tous les combattants sur la carte (spirale à angle d'or + distance
      // minimale) pour éviter les atterrissages en grappe.
      const used = [];
      const spreadSpawn = () => {
        const idx = used.length;
        for (let attempt = 0; attempt < 140; attempt++) {
          const ang = idx * 2.399 + attempt * 0.9;
          const rad = Math.min(230, 25 + Math.sqrt((idx + attempt * 0.5) / 32) * 210);
          const candidate = new THREE.Vector3(Math.cos(ang) * rad, 0, Math.sin(ang) * rad);
          if (used.every((u) => u.distanceTo(candidate) > 30)) return candidate;
        }
        return new THREE.Vector3((Math.random() - 0.5) * 460, 0, (Math.random() - 0.5) * 460);
      };

      const playerSpawn = spreadSpawn();
      used.push(playerSpawn);
      this._respawnPlayer(playerSpawn);
      // Arrivée en parachute façon Warzone : largage en altitude
      this._startDrop(playerSpawn);
      // Zone de gaz qui se referme pendant la partie
      this._startGasZone();
      this.announcer.say('Opération Sable II, éliminez tous les hostiles de la zone.', { interrupt: true });

      // En Duo, les membres d'un même binôme sont largués côte à côte.
      const squadSpawns = isDuo ? new Map([[this.player.squadId ?? 0, playerSpawn]]) : null;
      const memberIdx = new Map();
      for (const a of this.allActors) {
        if (a.isPlayer) continue;
        let sp;
        if (isDuo) {
          const sid = a.squadId ?? 0;
          let base = squadSpawns.get(sid);
          if (!base) {
            base = spreadSpawn();
            used.push(base);
            squadSpawns.set(sid, base);
          }
          const m = memberIdx.get(sid) || 0;
          memberIdx.set(sid, m + 1);
          const ang = sid * 1.7 + m * Math.PI;
          sp = base.clone();
          sp.x += Math.cos(ang) * 3.5;
          sp.z += Math.sin(ang) * 3.5;
        } else {
          sp = spreadSpawn();
          used.push(sp);
        }
        a.respawn(sp);
        // Les bots sont largués en altitude et descendent sous "parachute"
        a.pos.y = DROP_CONFIG.startAltitude * (0.55 + Math.random() * 0.45);
        a.velY = -DROP_CONFIG.botDescentSpeed;
        a.onGround = false;
      }

      if (isDuo) {
        this._showBanner(
          'BATTLE ROYALE DUO',
          `${GAME_CONFIG.duoTeams} binômes — le dernier binôme survivant l'emporte !`,
          3.0
        );
      } else {
        this._showBanner('BATTLE ROYALE', `${GAME_CONFIG.brBotCount + 1} combattants — le dernier survivant l'emporte !`, 3.0);
      }
      // Trêve après le largage : les bots se dispersent et s'équipent avant de s'affronter
      this.brCalmTimer = GAME_CONFIG.brCalmTime;
      this._updateHUD();
      return;
    }

    // === 4v4 TACTIQUE : phase d'achat puis manche ===
    this._hideGasZone();
    this.phase = 'buy';
    this.phaseTimer = GAME_CONFIG.buyTime;
    this.announcer.say('Nouvelle manche. Phase d’achat.', { interrupt: true });

    // Attribution spawns: Joueur en spawn CT, ennemis en spawn T
    const ctSpawns = [...this.map.spawns.CT];
    const tSpawns = [...this.map.spawns.T];

    // 1. Spawn Player randomly in CT spawn if available
    let playerSpawn;
    if (ctSpawns.length > 0) {
      const spIndex = Math.floor(Math.random() * ctSpawns.length);
      playerSpawn = ctSpawns[spIndex].clone();
      this._respawnPlayer(playerSpawn);
    } else {
      console.error('No CT spawns found on map');
      this._respawnPlayer(new THREE.Vector3(0, 0, -78)); // Fallback
    }

    // 2. Spawn bots
    let EnemyTIndex = 0;
    this.allActors.forEach((a) => {
      if (a.isPlayer) return; // Already spawned

      let sp;
      if (a.team === 'CT') {
        // Teammates -> close to player
        sp = this.player.pos.clone();
        sp.x += (Math.random() - 0.5) * 5;
        sp.z += (Math.random() - 0.5) * 5;
      } else {
        // Enemies -> T spawn
        if (tSpawns.length > 0) {
          sp = tSpawns[EnemyTIndex % tSpawns.length].clone();
          EnemyTIndex++;
        } else {
          sp = new THREE.Vector3(0, 0, 78);
        }
      }

      // Achat des bots à partir de la 2e manche (manche 1 = pistolet de base pour tous)
      if (this.roundNumber > 1) a.buyForRound();
      a.respawn(sp);
    });

    // 3. Attribution de la bombe C4 à un Terroriste (bot)
    const tCarriers = this.allActors.filter((a) => a.team === 'T' && !a.isPlayer);
    if (tCarriers.length > 0) {
      const carrier = tCarriers[Math.floor(Math.random() * tCarriers.length)];
      carrier.hasBomb = true;
      if (carrier.c4Pack) carrier.c4Pack.visible = true;
    }

    this._showBanner(
      'PHASE DE PRÉPARATION',
      'Achetez votre équipement avec [B] avant le début de la manche',
      2.8
    );
    this._updateHUD();
  };

StrikeArenaGame.prototype._plantBomb = function (actor, siteId) {
    if (this.bombState.planted) return;
    actor.hasBomb = false;
    this.bombState.planted = true;
    this.bombState.dropped = false;
    this.bombState.siteId = siteId;
    this.bombState.timer = GAME_CONFIG.bombTimer;
    this.bombState.beepAcc = 0;
    this.bombState.pos.set(actor.pos.x, actor.pos.y, actor.pos.z);
    this.bombState.mesh.position.copy(this.bombState.pos);
    this.bombState.mesh.visible = true;
    actor.money = Math.min(GAME_CONFIG.maxMoney, actor.money + GAME_CONFIG.plantReward);
    this.audio.playBombPlant();
    this._showBanner(`BOMBE AMORCÉE — SITE ${siteId}`, '35 secondes avant détonation', 3.0);
    this.announcer.say('C4 amorcée.', { interrupt: true });
  };

StrikeArenaGame.prototype._defuseBomb = function (actor) {
    if (!this.bombState.planted || this.bombState.defused) return;
    this.bombState.defused = true;
    actor.money = Math.min(GAME_CONFIG.maxMoney, actor.money + GAME_CONFIG.defuseReward);
    this.audio.playBombDefuse();
    this.announcer.say('C4 désamorcée.', { interrupt: true });
    this._endRound('CT', 'La bombe C4 a été désamorcée !');
  };

StrikeArenaGame.prototype._checkRoundEnd = function () {
    if (this.phase === 'post') return;

    if (this._isBRMode()) {
      if (this.screen !== 'playing') return;
      // Killcam en cours : la fin de partie attend la fin du point de vue du tueur
      if (!this.player.alive && this.killCamTimer > 0) return;
      const aliveBots = this.bots.filter((b) => b.alive).length;
      if (this.mode === 'duo') {
        // Duo : victoire quand il ne reste plus qu'un binôme (forcément celui du joueur),
        // défaite dès que le binôme du joueur est entièrement éliminé.
        const playerSquad = this.player.squadId ?? 0;
        const playerSquadAlive = this.allActors.some((a) => a.alive && a.squadId === playerSquad);
        if (!playerSquadAlive) {
          this._finishBRMatch(false, aliveBots);
          return;
        }
        const enemySquads = new Set();
        for (const a of this.allActors) {
          if (a.alive && a.squadId != null && a.squadId !== playerSquad) enemySquads.add(a.squadId);
        }
        if (enemySquads.size === 0) this._finishBRMatch(true, 0);
        return;
      }
      if (!this.player.alive) {
        this._finishBRMatch(false, aliveBots);
      } else if (aliveBots === 0) {
        this._finishBRMatch(true, 0);
      }
      return;
    }

    const ctAlive = this.allActors.filter((a) => a.team === 'CT' && a.alive).length;
    const tAlive = this.allActors.filter((a) => a.team === 'T' && a.alive).length;

    if (ctAlive === 0) {
      this._endRound('T', 'Équipe antiterroriste éliminée');
    } else if (tAlive === 0 && !this.bombState.planted) {
      this._endRound('CT', 'Équipe terroriste éliminée');
    }
  };

StrikeArenaGame.prototype._finishBRMatch = function (won, aliveBots) {
    if (this.screen === 'end') return;
    this.killCamMode = false;
    this.killCamTimer = 0;
    this._disposeKillCamCorpse();
    const isDuo = this.mode === 'duo';
    this.announcer.say(won ? (isDuo ? 'Victoire. Dernier binôme survivant.' : 'Victoire. Dernier survivant.') : 'Éliminé.', { interrupt: true });
    this._exitLock();
    this.screen = 'end';
    this.phase = 'post';
    const total = isDuo ? GAME_CONFIG.duoTeams : GAME_CONFIG.brBotCount + 1;
    let aliveEnemySquads = 0;
    if (isDuo) {
      const playerSquad = this.player.squadId ?? 0;
      const squads = new Set();
      for (const a of this.allActors) {
        if (a.alive && a.squadId != null && a.squadId !== playerSquad) squads.add(a.squadId);
      }
      aliveEnemySquads = squads.size;
    }
    const rank = won ? 1 : isDuo ? Math.min(total, aliveEnemySquads + 1) : Math.min(total, aliveBots + 1);
    // Carrière : récompense selon le classement
    const reward = won ? 350 : rank <= 5 ? 120 : 40;
    const xpGain = won ? 250 : rank <= 5 ? 100 : 50;
    this._awardProgress(reward, xpGain);
    this.profile?.recordMatch(won);
    $('me-kicker').textContent = isDuo ? t('end.duo.kicker') : t('end.br.kicker');
    $('me-title').textContent = won ? t('end.win') : t('end.lose');
    $('me-title').style.color = won ? '#7ee787' : '#ff6b6b';
    $('me-score').textContent = `#${rank} / ${total}`;
    const resultText = won
      ? (isDuo ? t('end.duoWon') : t('end.lastAlive'))
      : (isDuo ? t('end.duoLeft', { n: aliveEnemySquads }) : t('end.enemiesLeft', { n: aliveBots }));
    $('me-stats').textContent = isDuo
      ? t('end.stats.duo', { kills: this.player.kills, result: resultText, credits: reward, xp: xpGain })
      : t('end.stats.br', { kills: this.player.kills, result: resultText, credits: reward, xp: xpGain });
    $('hud').classList.add('hidden');
    $('crosshair').classList.add('hidden');
    $('scope-overlay').classList.add('hidden');
    $('action-prompt').classList.add('hidden');
    $('scoreboard-overlay').classList.add('hidden');
    $('match-end').classList.remove('hidden');
  };

StrikeArenaGame.prototype._endRound = function (winner, reason) {
    if (this.phase === 'post') return;
    this.phase = 'post';
    this.phaseTimer = GAME_CONFIG.postRoundTime;
    this.score[winner]++;

    const loser = winner === 'CT' ? 'T' : 'CT';
    this.lossStreak[winner] = 0;
    this.lossStreak[loser] = Math.min(4, this.lossStreak[loser] + 1);

    for (const a of this.allActors) {
      if (a.team === winner) {
        a.money = Math.min(GAME_CONFIG.maxMoney, a.money + GAME_CONFIG.winReward);
      } else {
        const reward = GAME_CONFIG.lossRewardBase + (this.lossStreak[loser] - 1) * GAME_CONFIG.lossRewardStep;
        a.money = Math.min(GAME_CONFIG.maxMoney, a.money + reward);
      }
    }

    const playerWon = winner === this.player.team;
    if (this.profile) this._awardProgress(playerWon ? 80 : 35, playerWon ? 60 : 30);
    this.audio.playRoundResult(playerWon);
    this.announcer.say(playerWon ? 'Manche gagnée.' : 'Manche perdue.', { interrupt: true });
    this._showBanner(
      winner === 'CT' ? 'VICTOIRE ANTITERRORISTE' : 'VICTOIRE TERRORISTE',
      reason,
      3.8
    );
    this._updateHUD();
  };

StrikeArenaGame.prototype._finishMatch = function () {
    this._exitLock();
    this.screen = 'end';
    const winner = this.score.CT >= GAME_CONFIG.roundsToWin ? 'CT' : 'T';
    const won = winner === this.player.team;
    const reward = won ? 300 : 100;
    this._awardProgress(reward, won ? 220 : 90);
    this.profile?.recordMatch(won);
    this.announcer.say(won ? 'Victoire.' : 'Défaite.', { interrupt: true });
    $('me-kicker').textContent = won ? 'OPÉRATION RÉUSSIE' : 'OPÉRATION ÉCHOUÉE';
    $('me-title').textContent = won ? 'VICTOIRE' : 'DÉFAITE';
    $('me-title').style.color = won ? '#7ee787' : '#ff6b6b';
    $('me-score').textContent = `${this.score.CT} — ${this.score.T}`;
    $('me-stats').textContent = t('end.stats.mp', {
      kills: this.player.kills, deaths: this.player.deaths, money: this.player.money,
      credits: reward, xp: won ? 220 : 90,
    });
    $('hud').classList.add('hidden');
    $('crosshair').classList.add('hidden');
    $('scope-overlay').classList.add('hidden');
    $('action-prompt').classList.add('hidden');
    $('scoreboard-overlay').classList.add('hidden');
    $('match-end').classList.remove('hidden');
  };

StrikeArenaGame.prototype._updateTimers = function (dt) {
    if (this.bannerTimer > 0) {
      this.bannerTimer -= dt;
      if (this.bannerTimer <= 0) $('round-banner').classList.add('hidden');
    }
    if (this.hitmarkerTimer > 0) {
      this.hitmarkerTimer -= dt;
      if (this.hitmarkerTimer <= 0) $('hitmarker').classList.add('hidden');
    }
    if (this.flashIntensity > 0) {
      this.flashIntensity = Math.max(0, this.flashIntensity - dt * 0.42);
      $('flash-overlay').style.opacity = Math.min(1, this.flashIntensity);
    }
    if (this.damageVignette > 0) {
      this.damageVignette = Math.max(0, this.damageVignette - dt * 1.9);
      $('damage-vignette').style.opacity = this.damageVignette;
    }
    this._updateDamageDirection(dt);

    // Ombres dynamiques (bots, joueur) : rafraîchies à ~7 Hz au lieu de
    // chaque frame pour garder le rendu fluide.
    this._shadowTimer = (this._shadowTimer || 0) + dt;
    if (this._shadowTimer >= 0.15) {
      this._shadowTimer = 0;
      this.renderer.shadowMap.needsUpdate = true;
    }

    // Phase de round (modes Battle Royale FFA / Duo uniquement — pas de manches)
    if (this._isBRMode()) {
      if (this.brCalmTimer > 0) this.brCalmTimer = Math.max(0, this.brCalmTimer - dt);
      if (this.phase === 'live') this._updateGas(dt);
    } else {
      if (this.phase === 'buy') {
        this.phaseTimer -= dt;
        if (this.phaseTimer <= 0) {
          this.phase = 'live';
          this.phaseTimer = GAME_CONFIG.roundTime;
          if (this.screen === 'buy') this._closeBuyMenu(true);
          this._showBanner('GO ! GO ! GO !', 'Manche en cours', 1.4);
          this.announcer.say('Go go go.', { interrupt: true });
        }
      } else if (this.phase === 'live') {
        if (this.bombState.planted && !this.bombState.defused && !this.bombState.exploded) {
          this.bombState.timer -= dt;
          const urgency = 1 - Math.max(0, this.bombState.timer / GAME_CONFIG.bombTimer);
          const interval = Math.max(0.14, 1.0 - urgency * 0.88);
          this.bombState.beepAcc += dt;
          if (this.bombState.beepAcc >= interval) {
            this.bombState.beepAcc = 0;
            this.bombState.led.visible = !this.bombState.led.visible;
            this.audio.playBombBeep(urgency);
          }
          if (this.bombState.timer <= 0) {
            this.bombState.exploded = true;
            this.bombState.mesh.visible = false;
            this.audio.playExplosion();
            this.announcer.say('C4 détruite.', { interrupt: true });
            this._spawnParticles(this.bombState.pos, 0xff7722, 42, 16);
            this._spawnParticles(this.bombState.pos, 0x333333, 28, 10);
            // Dégâts de zone C4
            for (const a of this.allActors) {
              if (!a.alive) continue;
              const d = a.pos.distanceTo(this.bombState.pos);
              if (d < 22) {
                const dmg = Math.round(180 * (1 - d / 24));
                if (a.isPlayer) this._damagePlayer(dmg, null, { name: 'Bombe C4' }, false);
                else {
                  const killed = a.takeDamage(dmg, false);
                  if (killed) this._onKill(null, a, { name: 'Bombe C4', killReward: 0 }, false);
                }
              }
            }
            this._endRound('T', 'La cible a été détruite !');
          }
        } else {
          this.phaseTimer -= dt;
          if (this.phaseTimer <= 0) {
            this._endRound('CT', 'Temps écoulé !');
          }
        }
      } else if (this.phase === 'post') {
        this.phaseTimer -= dt;
        if (this.phaseTimer <= 0) {
          if (this.score.CT >= GAME_CONFIG.roundsToWin || this.score.T >= GAME_CONFIG.roundsToWin) {
            this._finishMatch();
          } else {
            this.roundNumber++;
            this._startRound();
          }
        }
      }
    }
  };

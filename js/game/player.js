// Joueur : entrées, déplacement, armes et rafraîchissement
import * as THREE from 'three';
import { StrikeArenaGame } from './StrikeArenaGame.js';
import { $ } from '../ui/dom.js';
import { GAME_CONFIG, WEAPONS } from '../core/config.js';
import { GP } from '../core/gamepad.js';

StrikeArenaGame.prototype._respawnPlayer = function (spawnPos) {
    const p = this.player;
    p.alive = true;
    p.hp = 100;
    p.pos.copy(spawnPos);
    p.velY = 0;
    p.onGround = true;
    if (this.playerShadow) {
      this.playerShadow.visible = true;
      this.playerShadow.position.set(p.pos.x, p.pos.y, p.pos.z);
      this.playerShadow.scale.y = 1;
    }
    p.climbLadder = null;
    p.climbDist = 0;
    // Fin d'un éventuel largage en parachute / vol en avion
    this._clearPlaneRide();
    p.dropState = null;
    p.dropAlt = 0;
    p.dropCutCooldown = 0;
    if (this.canopyMesh) this.canopyMesh.visible = false;
    $('drop-hud').classList.add('hidden');
    $('weapon-strip').classList.remove('hidden');
    $('ammo-panel').classList.remove('hidden');
    p.yaw = Number.isFinite(spawnPos.x) && Number.isFinite(spawnPos.z)
      ? Math.atan2(spawnPos.x, spawnPos.z) // Face au centre de la carte
      : Math.PI;
    p.pitch = 0;
    p.recoilPitch = 0;
    p.recoilYaw = 0;
    p.scoped = false;
    p.ads = false;
    this.aimHeld = false;
    p.sprinting = false;
    p.tacticalSprint = false;
    p.tacSprintActive = false;
    p.tacSprintStamina = GAME_CONFIG.tacSprintDuration;
    p.tacSprintSource = null;
    this._lastSprintTap = -1e9;
    this.gpScopedByPad = false;
    this.gpCrouchToggle = false;
    this.gpWalkToggle = false;
    p.reloadTimer = 0;
    p.fireCooldown = 0.25;
    p.plateTimer = 0;
    p.plates = 0;
    p.plantProgress = 0;
    p.defuseProgress = 0;
    p.timeSinceDamage = 0;
    this.camera.fov = 72;
    this.camera.updateProjectionMatrix();
    $('scope-overlay').classList.add('hidden');
    if (this.screen === 'playing') $('crosshair').classList.remove('hidden');

    // Recharge munitions
    for (const [wid, st] of Object.entries(p.ammo)) {
      const w = WEAPONS[wid];
      if (w) {
        st.mag = w.magSize;
        st.res = w.reserveAmmo;
      }
    }
    this._equipWeapon(p.primaryId || p.pistolId);
    this.viewModel.setVisible(true);
  };

StrikeArenaGame.prototype._startMantle = function (ledge) {
    const p = this.player;
    p.mantleTimer = 0.32;
    p.mantleDuration = 0.32;
    p.mantleFrom = p.pos.clone();
    p.mantleTo = new THREE.Vector3(ledge.x, ledge.y + 0.02, ledge.z);
    p.velY = 0;
    p.onGround = false;
    p.ads = false;
    this.audio.playFootstep('stone', null, 0.5);
  };

// Plafonne la hauteur du joueur sous le linteau quand il saute à travers une
// fenêtre : sans ça, la tête tape le mur au-dessus et le mouvement est ralenti.
StrikeArenaGame.prototype._clampWindowHeight = function (p) {
    const panes = this.map?.glassPanes;
    if (!panes) return;
    const r = GAME_CONFIG.playerRadius + 0.2;
    const h = p.crouching ? 1.26 : GAME_CONFIG.playerHeight;
    for (const mesh of panes) {
      const hx = mesh.scale.x * 0.5;
      const hy = mesh.scale.y * 0.5;
      const hz = mesh.scale.z * 0.5;
      const x = mesh.position.x;
      const y = mesh.position.y;
      const z = mesh.position.z;
      if (p.pos.x + r < x - hx || p.pos.x - r > x + hx) continue;
      if (p.pos.z + r < z - hz || p.pos.z - r > z + hz) continue;
      if (p.pos.y + h <= y - hy) continue; // sous la fenêtre
      const top = y + hy;
      if (p.pos.y > top + 0.3) continue; // au-dessus (toit)
      const allowed = top - h - 0.06;
      // On ne rabat le joueur que s'il est proche du plafond de l'ouverture
      // (évite de le téléporter vers le bas s'il tombe depuis le toit).
      if (p.pos.y > allowed && p.pos.y - allowed < 0.7) {
        p.pos.y = allowed;
        if (p.velY > 0) p.velY = 0;
      }
    }
  };

StrikeArenaGame.prototype._equipWeapon = function (id) {
    if (id === 'he' && this.player.heCount <= 0) return;
    if (id === 'flash' && this.player.flashCount <= 0) return;
    if (id !== this.player.activeId) this.player.lastId = this.player.activeId;
    this.player.activeId = id;
    this.player.reloadTimer = 0;
    this.player.scoped = false;
    this.player.ads = false;
    this.camera.fov = 72;
    this.camera.updateProjectionMatrix();
    $('scope-overlay').classList.add('hidden');
    if (this.screen === 'playing') $('crosshair').classList.remove('hidden');
    this.viewModel.setWeapon(id);
    this.viewModel.setVisible(true);
    this._updateHUD();
  };

StrikeArenaGame.prototype._cycleWeapon = function (dir) {
    const slots = this._getAvailableSlots();
    const idx = slots.indexOf(this.player.activeId);
    const next = (idx + dir + slots.length) % slots.length;
    this._equipWeapon(slots[next]);
  };

StrikeArenaGame.prototype._getAvailableSlots = function () {
    const list = [];
    if (this.player.primaryId) list.push(this.player.primaryId);
    list.push(this.player.pistolId, 'knife');
    if (this.player.heCount > 0) list.push('he');
    if (this.player.flashCount > 0) list.push('flash');
    return list;
  };

StrikeArenaGame.prototype._onKeyDown = function (e) {
    if (['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Space', 'Tab', 'AltLeft', 'AltRight'].includes(e.code)) {
      e.preventDefault();
    }
    this.keys.add(e.code);

    // Musique : N (M est réservé à la carte tactique)
    if (e.code === 'KeyN') {
      const muted = this.audio.toggleMusicMute();
      this._showBanner(muted ? 'MUSIQUE COUPÉE' : 'MUSIQUE ACTIVE', '', 1.0);
      return;
    }

    // Carte tactique ouverte : M / Échap la referme, le reste est ignoré
    if (this.mapOpen) {
      if (e.code === 'KeyM' || e.code === 'Escape') this._toggleTacMap(false);
      return;
    }

    if (this.screen === 'buy') {
      if (e.code === 'KeyB' || e.code === 'Escape') this._closeBuyMenu();
      return;
    }

    if (this.screen === 'paused') {
      if (e.code === 'Escape') this._resumePlay();
      return;
    }

    if (this.screen !== 'playing') return;

    // Carte tactique (M)
    if (e.code === 'KeyM' && !e.repeat) {
      this._toggleTacMap(true);
      return;
    }

    // Double appui sur Shift : sprint tactique (style Warzone)
    if (!e.repeat && (e.code === 'ShiftLeft' || e.code === 'ShiftRight')) {
      const now = performance.now();
      if (now - this._lastSprintTap < 340) this._tryStartTacticalSprint('key');
      this._lastSprintTap = now;
    }

    if (e.code === 'Escape') {
      this._openPause();
      return;
    }

    if (e.code === 'Tab') {
      this._renderScoreboard();
      $('scoreboard-overlay').classList.remove('hidden');
      return;
    }

    if (e.code === 'KeyB') {
      this._openBuyMenu();
      return;
    }

    if (!this.player.alive) return;

    // Pendant le largage : Espace ouvre / largue le parachute, le reste est ignoré
    if (this.player.dropState) {
      if (e.code === 'Space' && !e.repeat) this._toggleParachute();
      return;
    }

    if (e.code === 'Digit1' && this.player.primaryId) this._equipWeapon(this.player.primaryId);
    else if (e.code === 'Digit2') this._equipWeapon(this.player.pistolId);
    else if (e.code === 'Digit3') this._equipWeapon('knife');
    else if (e.code === 'Digit4' && this.player.heCount > 0) this._equipWeapon('he');
    else if (e.code === 'Digit5' && this.player.flashCount > 0) this._equipWeapon('flash');
    if (e.code === 'KeyF') {
      if (this._getAvailableSlots().includes(this.player.lastId)) {
        this._equipWeapon(this.player.lastId);
      }
    } else if (e.code === 'KeyR') {
      this._startReload();
    } else if (e.code === 'KeyV' && !e.repeat) {
      this._startPlate();
    } else if (e.code === 'Space' && this.player.onGround && this.phase !== 'buy') {
      this.player.velY = GAME_CONFIG.jumpVelocity;
      this.player.onGround = false;
      this.audio.playJump();
    }
  };

// La manette prend le dessus sur la souris en jeu (le clavier reste actif),
// mais la souris reste disponible dans les menus (pause, achat, caserne).
StrikeArenaGame.prototype._mouseDisabled = function () {
    return this.screen === 'playing' && !!(this.gamepad && this.gamepad.connected);
  };

StrikeArenaGame.prototype._onMouseMove = function (e) {
    if (this._mouseDisabled()) return;
    if (this.screen !== 'playing' || this.mapOpen || !this.pointerLocked || !this.player.alive) return;
    this.lastStartedWithGamepad = false;
    // Sensibilité réduite proportionnellement au zoom (ADS / lunette)
    const adsFactor = this.player.ads ? Math.max(0.4, this.camera.fov / 72) : 1;
    const sens = 0.0021 * adsFactor;
    this.player.yaw -= e.movementX * sens;
    this.player.pitch -= e.movementY * sens;
    this.player.pitch = Math.max(-1.42, Math.min(1.42, this.player.pitch));
    this.viewModel.addSway(e.movementX, e.movementY);
  };

StrikeArenaGame.prototype._onMouseDown = function (e) {
    if (this._mouseDisabled()) return;
    if (this.screen !== 'playing' || this.mapOpen || !this.player.alive) return;
    if (!this.pointerLocked) {
      this._requestLock();
      return;
    }
    if (this.player.dropState) return; // pas de combat pendant le largage
    this.audio.ensureContext();
    if (e.button === 0) {
      // Clic sur une caisse / une arme au sol = ramasser (avant de tirer)
      if (this._tryLootInteraction()) return;
      if (this.player.activeId === 'he' || this.player.activeId === 'flash') {
        this._throwGrenade(this.player.activeId);
        return;
      }
      this.mouseDown = true;
      this._tryPlayerFire();
    } else if (e.button === 2) {
      // Visée (ADS) : maintenir clic droit pour toutes les armes (lunette pour l'AWP)
      this.aimHeld = true;
    }
  };

StrikeArenaGame.prototype._startPlate = function () {
  const p = this.player;
  if (!p.alive || p.dropState || p.plateTimer > 0) return;
  if (p.plates <= 0 || p.armor >= 100) return;
  p.plateTimer = GAME_CONFIG.plateTime;
  p.reloadTimer = 0;
  this.audio.playPlateStart();
};

StrikeArenaGame.prototype._startReload = function () {
    const w = WEAPONS[this.player.activeId];
    if (!w || w.magSize <= 0 || this.player.reloadTimer > 0) return;
    const st = this.player.ammo[w.id];
    if (!st || st.mag >= w.magSize || st.res <= 0) return;
    this.player.reloadTimer = w.reloadTime;
    this.player.scoped = false;
    this.player.ads = false;
    this.camera.fov = 72;
    this.camera.updateProjectionMatrix();
    $('scope-overlay').classList.add('hidden');
    $('crosshair').classList.remove('hidden');
    this.viewModel.setVisible(true);
    this.viewModel.triggerReload(w.reloadTime);
    this.audio.playReload(w.category);
  };

StrikeArenaGame.prototype._tryStartTacticalSprint = function (source = 'key') {
    const p = this.player;
    if (!p || !p.alive || this.screen !== 'playing' || this.phase === 'buy') return;
    if (p.tacSprintActive || p.tacSprintStamina < 1.0 || p.crouching || p.walking || p.scoped || p.ads) return;
    if (source === 'pad') {
      if (!this.gamepad.connected || this.gamepad.move.mag < 0.3 || -this.gamepad.move.y < 0.15) return;
    } else {
      const fwdKey = this.keys.has('KeyW') || this.keys.has('KeyZ') || this.keys.has('ArrowUp');
      if (!fwdKey) return;
    }
    p.tacSprintActive = true;
    p.tacSprintSource = source;
  };

StrikeArenaGame.prototype._updatePlayer = function (dt) {
    const p = this.player;
    this._playerSpeed = 0;
    if (this.gamepad.connected && !p.alive) {
      if (this.gamepad.pressed(GP.START)) {
        this._openPause();
        return;
      }
      if (this.gamepad.held(GP.SELECT)) {
        this._renderScoreboard();
        $('scoreboard-overlay').classList.remove('hidden');
      } else if (!this.keys.has('Tab')) {
        $('scoreboard-overlay').classList.add('hidden');
      }
    }
    if (!p.alive) {
      this.audio.stopTacSprintLoop();
      if (this.playerShadow) this.playerShadow.visible = false;
      // Killcam : point de vue du tueur pendant quelques secondes, puis fin
      // de partie (BR) ou passage au coéquipier / autre bot (Duo).
      if (this.killCamTimer > 0) {
        this.killCamTimer = Math.max(0, this.killCamTimer - dt);
        if (this.killCamTimer === 0) {
          this.killCamMode = false;
          this._disposeKillCamCorpse();
          if (this.mode === 'duo') {
            const mate = this.bots.find((b) => b.alive && b.squadId === p.squadId);
            if (mate) this.spectateBot = mate;
          }
          this._checkRoundEnd();
        }
      }
      // Cadavre du joueur : chute animée pendant la killcam
      const corpse = this.killCamCorpse;
      if (corpse) {
        if (corpse.mixer) corpse.mixer.update(dt);
        if (!corpse.actions.Death) {
          corpse.deathTimer += dt;
          const k = Math.min(1, corpse.deathTimer / 0.5);
          corpse.group.rotation.x = -k * (Math.PI / 2);
          corpse.group.position.y = corpse.pos.y + Math.sin(k * Math.PI) * 0.12;
        }
      }
      // Caméra spectateur / Killcam
      if (!this.spectateBot || !this.spectateBot.alive) {
        this.spectateBot = this.bots.find((b) => this._isAllyActor(b, p) && b.alive) || this.bots.find((b) => b.alive) || null;
        this.killCamMode = false;
      }
      if (this.spectateBot) {
        if (this.killCamMode) {
          // Killcam façon Warzone : caméra épaule à l'extérieur du tueur (jamais
          // dans le modèle), orientée le long de sa visée.
          const eyePos = this.spectateBot.getEyePos();
          const pitch = this.spectateBot.pitch ?? 0;
          const yaw = this.spectateBot.yaw;

          if (Number.isFinite(eyePos.x) && Number.isFinite(eyePos.y) && Number.isFinite(eyePos.z) &&
            Number.isFinite(pitch) && Number.isFinite(yaw)) {
            const fx = Math.sin(yaw);
            const fz = Math.cos(yaw);
            const rx = Math.cos(yaw);
            const rz = -Math.sin(yaw);
            // Recul derrière le tueur, sans traverser un mur
            const backDir = new THREE.Vector3(-fx, 0, -fz);
            const free = this.map.raycastColliders(eyePos, backDir, 3.4);
            const back = Math.max(1.1, Math.min(3.4, free - 0.3));
            this.camera.position.set(
              eyePos.x - fx * back + rx * 0.6,
              eyePos.y + 0.55,
              eyePos.z - fz * back + rz * 0.6
            );
            // Regarde le long de la visée du tueur (pitch inclus)
            const look = new THREE.Vector3(
              fx * Math.cos(pitch),
              Math.sin(pitch),
              fz * Math.cos(pitch)
            ).multiplyScalar(14).add(eyePos);
            this.camera.lookAt(look);
          } else {
            // Données du tueur invalides, fallback spectateur 3ème personne
            this.killCamMode = false;
          }
        }

        if (!this.killCamMode) {
          // Troisième personne spectateur
          const back = new THREE.Vector3(-Math.sin(this.spectateBot.yaw), 0.45, -Math.cos(this.spectateBot.yaw));
          this.camera.position.copy(this.spectateBot.pos).addScaledVector(back, 3.6).add(new THREE.Vector3(0, 2.0, 0));
          this.camera.lookAt(this.spectateBot.pos.x, this.spectateBot.pos.y + 1.4, this.spectateBot.pos.z);
        }
      }
      return;
    }

    // Ombre portée du joueur (masquée pendant le largage en parachute)
    if (this.playerShadow) {
      this.playerShadow.visible = !p.dropState;
      if (!p.dropState) {
        this.playerShadow.position.set(p.pos.x, p.pos.y, p.pos.z);
        this.playerShadow.scale.y = p.crouching ? 0.72 : 1;
      }
    }

    // Largage en parachute : physique dédiée, pas de combat tant qu'on est en l'air
    if (p.dropState) {
      this._updateDrop(dt);
      return;
    }

    // Régénération lente de la vie (style Warzone) après un délai sans dégât
    p.timeSinceDamage += dt;
    if (p.hp < 100 && p.timeSinceDamage >= GAME_CONFIG.healthRegenDelay) {
      p.hp = Math.min(100, p.hp + GAME_CONFIG.healthRegenRate * dt);
    }

    // Rechargement / cadences
    if (p.fireCooldown > 0) p.fireCooldown -= dt;
    // Pose d'une plaque d'armure (style Warzone)
    if (p.plateTimer > 0) {
      p.plateTimer -= dt;
      if (p.plateTimer <= 0) {
        p.plateTimer = 0;
        if (p.plates > 0 && p.armor < 100) {
          p.plates--;
          p.armor = Math.min(100, p.armor + 50);
          this.audio.playPlate();
          this._updateHUD();
        }
      }
    }
    if (p.reloadTimer > 0) {
      p.reloadTimer -= dt;
      if (p.reloadTimer <= 0) {
        const w = WEAPONS[p.activeId];
        const st = p.ammo[w.id];
        if (w && st) {
          const take = Math.min(w.magSize - st.mag, st.res);
          st.mag += take;
          st.res -= take;
        }
        this._updateHUD();
      }
    }

    // Tir automatique (souris verrouillée ou gâchette droite manette)
    if (this.mouseDown && this.pointerLocked) {
      const w = WEAPONS[p.activeId];
      if (w && w.auto && p.fireCooldown <= 0 && p.reloadTimer <= 0) {
        this._tryPlayerFire();
      }
    }

    // === ENTRÉES MANETTE EN JEU ===
    const gpConnected = this.gamepad.connected;
    let gpMoveFwd = 0;
    let gpMoveStrafe = 0;
    let gpPlantHold = false;

    if (gpConnected) {
      // Aim-assist léger (ralentissement + attraction douce vers ennemi proche du centre)
      let aimSlow = 1.0;
      const lookDir = new THREE.Vector3(0, 0, -1).applyQuaternion(this.camera.quaternion).normalize();
      if (this.gpAimAssist && this.gamepad.isRecentlyActive()) {
        let bestDot = 0.965; // ~15° cône
        let bestTarget = null;
        for (const b of this.bots) {
          if (!b.alive) continue;
          if (this._isAllyActor(b, p)) continue;
          const bPos = b.getEyePos().add(new THREE.Vector3(0, -0.22, 0));
          const toB = bPos.clone().sub(this.camera.position);
          const dist = toB.length();
          if (dist > 55) continue;
          toB.divideScalar(dist);
          const dot = lookDir.dot(toB);
          if (dot > bestDot && this.map.hasLineOfSight(this.camera.position, bPos)) {
            bestDot = dot;
            bestTarget = bPos;
          }
        }
        if (bestTarget) {
          aimSlow = 0.56;
          if (this.gamepad.look.mag > 0.05 || this.gamepad.move.mag > 0.1) {
            const desired = bestTarget.clone().sub(this.camera.position).normalize();
            const dYaw = Math.atan2(-desired.x, -desired.z);
            let diffY = dYaw - p.yaw;
            while (diffY > Math.PI) diffY -= Math.PI * 2;
            while (diffY < -Math.PI) diffY += Math.PI * 2;
            const dPitch = Math.asin(Math.max(-1, Math.min(1, desired.y)));
            const assist = Math.min(1, dt * 3.8);
            p.yaw += diffY * assist * 0.5;
            p.pitch += (dPitch - p.pitch) * assist * 0.35;
          }
        }
      }

      // Stick droit : visée
      if (this.gamepad.look.mag > 0) {
        const scopeMult = p.scoped ? 0.38 : p.ads ? Math.max(0.5, (WEAPONS[p.activeId]?.adsFov || 72) / 72) : 1.0;
        const speedRad = this.gpSens * scopeMult * aimSlow;
        p.yaw -= this.gamepad.look.x * speedRad * dt;
        p.pitch -= this.gamepad.look.y * speedRad * 0.78 * dt;
        p.pitch = Math.max(-1.42, Math.min(1.42, p.pitch));
        this.viewModel.addSway(this.gamepad.look.x * 16, this.gamepad.look.y * 16);
      }

      // Stick gauche : déplacement analogique
      gpMoveStrafe = this.gamepad.move.x;
      gpMoveFwd = -this.gamepad.move.y;

      // Gâchette RT (R2) : tirer / lancer grenade / couteau
      if (this.gamepad.pressed(GP.RT)) {
        this.audio.ensureContext();
        if (p.activeId === 'he' || p.activeId === 'flash') {
          this._throwGrenade(p.activeId);
        } else {
          this._tryPlayerFire();
        }
      } else if (this.gamepad.held(GP.RT)) {
        const wNow = WEAPONS[p.activeId];
        if (wNow && wNow.auto && p.fireCooldown <= 0 && p.reloadTimer <= 0) {
          this._tryPlayerFire();
        }
      }

      // RB / LB : changer d'arme
      if (this.gamepad.pressed(GP.RB)) this._cycleWeapon(1);
      if (this.gamepad.pressed(GP.LB)) this._cycleWeapon(-1);

      // Croix directionnelle : accès rapide armes
      if (this.gamepad.pressed(GP.DPAD_UP) && p.primaryId) this._equipWeapon(p.primaryId);
      if (this.gamepad.pressed(GP.DPAD_RIGHT)) this._equipWeapon(p.pistolId);
      if (this.gamepad.pressed(GP.DPAD_DOWN)) this._equipWeapon('knife');
      if (this.gamepad.pressed(GP.DPAD_LEFT)) {
        if (p.activeId !== 'he' && p.heCount > 0) this._equipWeapon('he');
        else if (p.flashCount > 0) this._equipWeapon('flash');
      }

      // A : saut | B : toggle accroupi | L3 : sprint tactique (style Warzone)
      if (this.gamepad.pressed(GP.A) && p.onGround && this.phase !== 'buy') {
        p.velY = GAME_CONFIG.jumpVelocity;
        p.onGround = false;
        this.audio.playJump();
      }
      if (this.gamepad.pressed(GP.B)) {
        this.gpCrouchToggle = !this.gpCrouchToggle;
      }
      if (this.gamepad.pressed(GP.L3)) {
        this._tryStartTacticalSprint('pad');
      }

      // X : contextuel — maintenir pour planter/désamorcer la C4, sinon recharger
      const canPlant = p.team === 'T' && p.hasBomb && !this.bombState.planted && !!this.map.getBombSiteAt(p.pos) && this.phase === 'live';
      const canDefuse = p.team === 'CT' && this.bombState.planted && !this.bombState.defused && p.pos.distanceTo(this.bombState.pos) < 3.0;
      if (canPlant || canDefuse) {
        gpPlantHold = this.gamepad.held(GP.X);
      } else if (this.gamepad.pressed(GP.X)) {
        if (!this._tryLootInteraction()) this._startReload();
      }

      // Y : Menu d'achat (4v4) ou pose d'une plaque d'armure (Battle Royale)
      if (this.gamepad.pressed(GP.Y)) {
        if (this._isBRMode() && this.player.plates > 0 && this.player.armor < 100) this._startPlate();
        else this._openBuyMenu(true);
        return;
      }

      // Select / Share : tableau des scores
      if (this.gamepad.held(GP.SELECT)) {
        this._renderScoreboard();
        $('scoreboard-overlay').classList.remove('hidden');
      } else if (!this.keys.has('Tab')) {
        $('scoreboard-overlay').classList.add('hidden');
      }

      // R3 : carte tactique
      if (this.gamepad.pressed(GP.R3)) {
        this._toggleTacMap(true);
        return;
      }

      // Start / Options : Pause
      if (this.gamepad.pressed(GP.START)) {
        this._openPause();
        return;
      }
    }

    // Récupération recul
    p.recoilPitch = THREE.MathUtils.lerp(p.recoilPitch, 0, Math.min(1, dt * 8.5));
    p.recoilYaw = THREE.MathUtils.lerp(p.recoilYaw, 0, Math.min(1, dt * 8.5));
    p.spreadExtra = THREE.MathUtils.lerp(p.spreadExtra, 0, Math.min(1, dt * 5.2));

    // Mouvement physique ZQSD (AZERTY) + WASD (QWERTY) + Flèches + Stick gauche
    // Course par défaut, Shift = sprint, double-Shift = sprint tactique, Alt = marche tactique silencieuse
    let kbFwd = 0;
    let kbStrafe = 0;
    if (this.keys.has('KeyW') || this.keys.has('KeyZ') || this.keys.has('ArrowUp')) kbFwd += 1;
    if (this.keys.has('KeyS') || this.keys.has('ArrowDown')) kbFwd -= 1;
    if (this.keys.has('KeyD') || this.keys.has('ArrowRight')) kbStrafe += 1;
    if (this.keys.has('KeyA') || this.keys.has('KeyQ') || this.keys.has('ArrowLeft')) kbStrafe -= 1;
    const kbMoving = Math.abs(kbFwd) + Math.abs(kbStrafe) > 0;

    let fwd = gpMoveFwd + kbFwd;
    let strafe = gpMoveStrafe + kbStrafe;

    const padMag = Math.hypot(gpMoveFwd, gpMoveStrafe);
    const padMoving = padMag > 0.04;
    const padSilentWalk = padMoving && !kbMoving && padMag < 0.62;
    const padSprint = padMoving && !kbMoving && padMag >= 0.8;
    const shiftHeld = this.keys.has('ShiftLeft') || this.keys.has('ShiftRight');
    const altHeld = this.keys.has('AltLeft') || this.keys.has('AltRight');

    // Figé pendant la phase d'achat (on peut viser/acheter, pas se déplacer)
    if (this.phase === 'buy') {
      fwd = 0;
      strafe = 0;
    }

    p.crouching = this.keys.has('ControlLeft') || this.keys.has('KeyC') || this.gpCrouchToggle;
    p.walking = altHeld || padSilentWalk;

    // Visée (ADS) : maintien clic droit / LT pour toutes les armes (lunette complète pour l'AWP)
    const w = WEAPONS[p.activeId];
    const adsInput = this.aimHeld || (this.gamepad.connected && this.gamepad.held(GP.LT));
    const adsWanted = !!(w && w.adsFov) && adsInput && p.reloadTimer <= 0;
    p.ads = adsWanted;
    if (p.ads) p.tacSprintActive = false;
    const wantScoped = p.ads && !!w && !!w.hasScope;
    if (wantScoped !== p.scoped) {
      p.scoped = wantScoped;
      $('scope-overlay').classList.toggle('hidden', !p.scoped);
      $('crosshair').classList.toggle('hidden', p.scoped);
      this.viewModel.setVisible(!p.scoped);
    }

    const rawLen = Math.hypot(fwd, strafe);
    const isMoving = rawLen > 0.04;
    const forwardInput = fwd > 0.15;

    // Gestion du sprint tactique (double-Shift / L3) : durée limitée + recharge progressive
    if (p.tacSprintActive) {
      if (p.crouching || p.walking || p.scoped || !forwardInput) {
        p.tacSprintActive = false;
      } else if (p.tacSprintSource === 'key' && !shiftHeld) {
        p.tacSprintActive = false;
      } else if (p.tacSprintSource === 'pad' && padMag < 0.3) {
        p.tacSprintActive = false;
      }
    }
    if (p.tacSprintActive) {
      p.tacSprintStamina = Math.max(0, p.tacSprintStamina - dt);
      if (p.tacSprintStamina <= 0) p.tacSprintActive = false;
    } else {
      p.tacSprintStamina = Math.min(
        GAME_CONFIG.tacSprintDuration,
        p.tacSprintStamina + GAME_CONFIG.tacSprintRecharge * dt
      );
    }
    p.tacticalSprint = p.tacSprintActive && isMoving && forwardInput && !p.crouching && !p.walking && !p.ads;
    p.sprinting = !p.tacticalSprint && isMoving && forwardInput && !p.crouching && !p.walking && !p.ads && (shiftHeld || padSprint);

    // Souffle de course pendant le sprint tactique
    if (p.tacticalSprint) this.audio.startTacSprintLoop(0.7);
    else this.audio.stopTacSprintLoop();

    let speed;
    if (p.crouching) speed = GAME_CONFIG.crouchSpeed;
    else if (p.walking) speed = GAME_CONFIG.tacticalWalkSpeed;
    else if (p.tacticalSprint) speed = GAME_CONFIG.tacticalSprintSpeed;
    else if (p.sprinting) speed = GAME_CONFIG.sprintSpeed;
    else speed = GAME_CONFIG.runSpeed;
    speed *= w ? w.moveSpeedMult : 1;
    if (p.scoped) speed *= 0.55;
    else if (p.ads) speed *= 0.68;

    let moveNorm = 0;
    if (rawLen > 0.04) {
      const clampedLen = Math.min(1, rawLen);
      fwd /= rawLen;
      strafe /= rawLen;
      const sin = Math.sin(p.yaw);
      const cos = Math.cos(p.yaw);
      const dx = (-sin * fwd + cos * strafe) * speed * clampedLen * dt;
      const dz = (-cos * fwd - sin * strafe) * speed * clampedLen * dt;
      p.pos.x += dx;
      p.pos.z += dz;
      this._playerSpeed = Math.hypot(dx, dz) / dt;
      moveNorm = (speed * clampedLen) / GAME_CONFIG.runSpeed;

      if (p.onGround && !p.walking && !p.crouching && clampedLen > 0.55) {
        this.stepDist += Math.hypot(dx, dz);
        const stepThreshold = p.tacticalSprint ? 2.9 : p.sprinting ? 2.6 : 2.3;
        if (this.stepDist > stepThreshold) {
          this.stepDist = 0;
          const zone = this.map.getZoneName(p.pos);
          const surf = zone !== 'Sable II' ? 'stone' : 'sand';
          const vol = p.tacticalSprint ? 1.25 : p.sprinting ? 1.1 : 1.0;
          this.audio.playFootstep(surf, null, vol);
        }
      }
    }

    // Hissage (mantle) façon Warzone : saut contre un rebord → on se hisse dessus
    const sinY = Math.sin(p.yaw);
    const cosY = Math.cos(p.yaw);
    const moveDirX = -sinY * fwd + cosY * strafe;
    const moveDirZ = -cosY * fwd - sinY * strafe;

    // === Échelles : montée automatique en marchant vers l'échelle (aucun bouton) ===
    let onLadder = false;
    const ladderHere = this.map.getLadderAt(p.pos);
    if (ladderHere && p.mantleTimer <= 0) {
      const toward = moveDirX * ladderHere.inX + moveDirZ * ladderHere.inZ;
      if (p.climbLadder === ladderHere || (rawLen > 0.2 && toward > 0.25)) {
        p.climbLadder = ladderHere;
      }
    }
    if (p.climbLadder) {
      const l = p.climbLadder;
      if (ladderHere === l && p.mantleTimer <= 0) {
        onLadder = true;
        // Se coller au plan de l'échelle : la composante normale est verrouillée
        // (pas de traversée du mur), le recentrage latéral reste progressif.
        const offX = p.pos.x - l.x;
        const offZ = p.pos.z - l.z;
        const offN = offX * l.inX + offZ * l.inZ;
        p.pos.x -= l.inX * offN;
        p.pos.z -= l.inZ * offN;
        const k = Math.min(1, dt * 12);
        p.pos.x += (l.x - p.pos.x) * k;
        p.pos.z += (l.z - p.pos.z) * k;
        // Monter / descendre selon la direction de déplacement (avant / arrière)
        const toward = moveDirX * l.inX + moveDirZ * l.inZ;
        const climb = toward > 0.2 ? 1 : toward < -0.2 ? -1 : 0;
        if (climb !== 0) {
          p.pos.y = Math.max(l.baseY, Math.min(l.topY, p.pos.y + climb * GAME_CONFIG.ladderSpeed * dt));
          p.climbDist += GAME_CONFIG.ladderSpeed * dt;
          if (p.climbDist > 0.8) {
            p.climbDist = 0;
            this.audio.playFootstep('metal', null, 0.55);
          }
        }
        p.velY = 0;
        p.onGround = false;
        p.sprinting = false;
        p.tacticalSprint = false;
        p.tacSprintActive = false;
        if (p.pos.y >= l.topY - 0.01) {
          // Haut de l'échelle : bascule automatique sur le toit
          this._startMantle({ x: l.exitX, z: l.exitZ, y: l.exitY });
          p.climbLadder = null;
          onLadder = false;
        } else if (p.pos.y <= l.baseY + 0.01 && climb < 0) {
          p.climbLadder = null;
          onLadder = false;
        }
      } else {
        p.climbLadder = null;
      }
    }

    if (p.mantleTimer > 0) {
      p.mantleTimer = Math.max(0, p.mantleTimer - dt);
      const t = 1 - p.mantleTimer / p.mantleDuration;
      const k = t * t * (3 - 2 * t); // smoothstep
      p.pos.x = p.mantleFrom.x + (p.mantleTo.x - p.mantleFrom.x) * k;
      p.pos.z = p.mantleFrom.z + (p.mantleTo.z - p.mantleFrom.z) * k;
      p.pos.y = p.mantleFrom.y + (p.mantleTo.y - p.mantleFrom.y) * Math.min(1, k * 1.35);
      p.velY = 0;
      if (p.mantleTimer <= 0) {
        p.pos.copy(p.mantleTo);
        p.onGround = true;
      }
    } else if (!onLadder && !p.onGround && rawLen > 0.2 && p.velY <= 2.5) {
      const ledge = this.map.findMantleLedge(
        p.pos, GAME_CONFIG.playerRadius, GAME_CONFIG.playerHeight, 1.05,
        { x: moveDirX, z: moveDirZ }
      );
      if (ledge) this._startMantle(ledge);
    }

    // Gravité & collisions
    if (p.mantleTimer <= 0 && !onLadder) {
      p.velY -= GAME_CONFIG.gravity * dt;
      p.pos.y += p.velY * dt;
      this._clampWindowHeight(p);
      const h = p.crouching ? 1.26 : GAME_CONFIG.playerHeight;
      const col = this.map.resolvePosition(p.pos, GAME_CONFIG.playerRadius, h, p.velY);
      if (col.onGround) {
        p.velY = 0;
        p.onGround = true;
      }
    }

    // Ramasser bombe tombée (si T)
    if (p.team === 'T' && this.bombState.dropped && !this.bombState.planted) {
      if (p.pos.distanceTo(this.bombState.pos) < 1.8) {
        p.hasBomb = true;
        this.bombState.dropped = false;
        this.bombState.mesh.visible = false;
        this._showBanner('C4 RÉCUPÉRÉE', 'Direction Site A ou B', 1.5);
      }
    }

    // Interaction E / X (manette) : Planter / Désamorcer
    const holdingE = this.keys.has('KeyE') || gpPlantHold;
    const actionKeyLabel = this.gamepad.isRecentlyActive() ? '[X]' : '[E]';
    const siteAt = this.map.getBombSiteAt(p.pos);
    let promptText = '';
    let progress = -1;

    if (p.team === 'T' && p.hasBomb && !this.bombState.planted && siteAt && this.phase === 'live') {
      if (holdingE) {
        p.plantProgress += dt / GAME_CONFIG.plantTime;
        promptText = `AMORÇAGE C4 — ${siteAt.label}...`;
        progress = p.plantProgress;
        if (p.plantProgress >= 1) {
          p.plantProgress = 0;
          this._plantBomb(p, siteAt.id);
        }
      } else {
        p.plantProgress = 0;
        promptText = `Maintenez ${actionKeyLabel} pour amorcer la C4 (${siteAt.label})`;
      }
    } else if (p.team === 'CT' && this.bombState.planted && !this.bombState.defused && p.pos.distanceTo(this.bombState.pos) < 3.0) {
      if (holdingE) {
        p.defuseProgress += dt / GAME_CONFIG.defuseTime;
        promptText = 'DÉSAMORÇAGE C4...';
        progress = p.defuseProgress;
        if (p.defuseProgress >= 1) {
          p.defuseProgress = 0;
          this._defuseBomb(p);
        }
      } else {
        p.defuseProgress = 0;
        promptText = `Maintenez ${actionKeyLabel} pour désamorcer la C4`;
      }
    } else {
      p.plantProgress = 0;
      p.defuseProgress = 0;
      if (this.phase === 'buy') {
        promptText = this.gamepad.isRecentlyActive()
          ? 'Appuyez sur [Y] pour ouvrir le menu d’achat'
          : 'Appuyez sur [B] pour ouvrir le menu d’achat';
      }
    }

    // Pose d'une plaque d'armure en cours
    if (p.plateTimer > 0) {
      promptText = 'POSE D’UNE PLAQUE D’ARMURE...';
      progress = 1 - p.plateTimer / GAME_CONFIG.plateTime;
    }

    // Invite de ramassage quand on vise une caisse, une arme ou des munitions au sol
    if (!promptText && this.screen === 'playing') {
      const tl = this._getTargetedLoot();
      if (tl) {
        const key = this.gamepad.isRecentlyActive() ? '[X]' : '[Clic G]';
        if (tl.type === 'plate') {
          promptText = `Plaques d’armure ${key}`;
        } else if (tl.type === 'ammo') {
          promptText = `Munitions ${key}`;
        } else {
          const lw = WEAPONS[tl.weaponId];
          if (lw) promptText = `${tl.type === 'crate' ? 'Ouvrir la caisse' : 'Ramasser'} — ${lw.name} ${key}`;
        }
      }
    }

    const ap = $('action-prompt');
    if (promptText) {
      ap.classList.remove('hidden');
      $('action-text').textContent = promptText;
      $('action-bar-wrap').classList.toggle('hidden', progress < 0);
      if (progress >= 0) $('action-bar').style.width = `${Math.min(100, progress * 100)}%`;
    } else {
      ap.classList.add('hidden');
    }

    // Traversée d'une vitre : elle se casse au contact
    this._checkGlassCollision();

    // Position caméra & rotation
    const eyeH = p.crouching ? GAME_CONFIG.playerCrouchEyeHeight : GAME_CONFIG.playerEyeHeight;
    this.camera.position.set(p.pos.x, p.pos.y + eyeH, p.pos.z);
    const euler = new THREE.Euler(
      Math.max(-1.45, Math.min(1.45, p.pitch + p.recoilPitch)),
      p.yaw + p.recoilYaw,
      0,
      'YXZ'
    );
    this.camera.quaternion.setFromEuler(euler);

    // Champ de vision : sprint (élargi), visée ADS (zoom), lunette AWP (22°)
    let targetFov;
    if (p.scoped) targetFov = 22;
    else if (p.ads) targetFov = (w && w.adsFov) || 50;
    else targetFov = 72 + (p.tacticalSprint ? 6 : p.sprinting ? 3 : 0);
    if (Math.abs(this.camera.fov - targetFov) > 0.05) {
      const k = (targetFov === 22 || this.camera.fov === 22) ? 1 : Math.min(1, dt * 12);
      this.camera.fov += (targetFov - this.camera.fov) * k;
      if (Math.abs(this.camera.fov - targetFov) < 0.06) this.camera.fov = targetFov;
      this.camera.updateProjectionMatrix();
    }

    // Animation arme + écartement dynamique du réticule (resserré en visée)
    this.viewModel.update(dt, p.onGround ? Math.min(1.6, moveNorm) : 0.15, p.ads && !p.scoped);
    const gapBase = 5 + moveNorm * 9 + p.spreadExtra * 260 + (p.onGround ? 0 : 12);
    const gap = p.ads && !p.scoped ? gapBase * 0.45 : gapBase;
    $('crosshair').style.setProperty('--gap', `${gap.toFixed(1)}px`);
  };

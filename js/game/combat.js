// Tir, grenades, dégâts, effets visuels et contexte des bots
import * as THREE from 'three';
import { StrikeArenaGame } from './StrikeArenaGame.js';
import { $ } from '../ui/dom.js';
import { GAME_CONFIG, WEAPONS } from '../core/config.js';
import { tr } from '../core/i18n.js';
import { mat } from '../entities/weapons/helpers.js';
import { characterVoiceKind } from '../entities/bots/constants.js';
import { BotAgent } from '../entities/bots/index.js';
import { ITEM_BY_ID } from '../core/profile.js';

StrikeArenaGame.prototype._tryPlayerFire = function () {
    if (this.phase !== 'live') return;
    const p = this.player;
    if (p.dropState) return; // pas de tir pendant le largage
    if (p.plateTimer > 0) return; // pas de tir pendant la pose d'une plaque
    const w = WEAPONS[p.activeId];
    if (!w || p.fireCooldown > 0 || p.reloadTimer > 0) return;
    // Tirer interrompt le sprint (tactique)
    p.tacSprintActive = false;
    p.tacticalSprint = false;
    p.sprinting = false;

    if (w.category === 'melee') {
      p.fireCooldown = w.fireRate;
      this.viewModel.triggerFire(true);
      this.audio.playGunshot('knife');
      this._performRaycastShot(w, true);
      return;
    }

    const st = p.ammo[w.id];
    if (!st || st.mag <= 0) {
      this.audio.playEmptyClick();
      p.fireCooldown = 0.25;
      if (st && st.res > 0) this._startReload();
      return;
    }

    st.mag--;
    p.fireCooldown = w.fireRate;
    this.audio.playGunshot(w.sound);
    this.viewModel.triggerFire(false);
    this._spawnShellCasing(w);
    if (this.gamepad.isRecentlyActive()) {
      const heavy = w.category === 'sniper' ? 0.9 : w.id === 'deagle' ? 0.68 : w.category === 'rifle' ? 0.42 : 0.25;
      this.gamepad.rumble(w.category === 'sniper' ? 140 : 65, heavy * 0.6, heavy);
    }

    if (w.projectile) {
      this._fireRocket(w);
    } else {
      // Chevrotine : plusieurs rayons avec dispersion pour le fusil à pompe
      const pellets = w.pellets || 1;
      for (let i = 0; i < pellets; i++) {
        this._performRaycastShot(w, false, pellets > 1 ? (w.pelletSpread || 0.05) : 0);
      }
    }

    // Recul progressif
    p.recoilPitch = Math.min(0.18, p.recoilPitch + w.recoilPitch);
    p.recoilYaw += (Math.random() - 0.5) * w.recoilYaw * 2;
    p.spreadExtra = Math.min(0.04, p.spreadExtra + w.recoilPitch * 0.3);

    if (st.mag === 0 && st.res > 0) {
      this._startReload();
    }
    this._updateHUD();
  };

StrikeArenaGame.prototype._performRaycastShot = function (w, isMelee, extraSpread = 0) {
    const p = this.player;
    // Origine et direction calculées depuis l'état de visée courant (et non depuis
    // la caméra, mise à jour en fin de frame) : le tir part exactement là où pointe
    // le réticule au moment du clic / de la gâchette, même en flick rapide.
    const eyeH = p.crouching ? GAME_CONFIG.playerCrouchEyeHeight : GAME_CONFIG.playerEyeHeight;
    const origin = new THREE.Vector3(p.pos.x, p.pos.y + eyeH, p.pos.z);
    const aimEuler = new THREE.Euler(
      Math.max(-1.45, Math.min(1.45, p.pitch + p.recoilPitch)),
      p.yaw + p.recoilYaw,
      0,
      'YXZ'
    );
    const dir = new THREE.Vector3(0, 0, -1).applyEuler(aimEuler).normalize();

    if (!isMelee) {
      const moving = this.keys.has('KeyW') || this.keys.has('KeyZ') || this.keys.has('KeyS')
        || this.keys.has('KeyA') || this.keys.has('KeyQ') || this.keys.has('KeyD')
        || this.keys.has('ArrowUp') || this.keys.has('ArrowDown') || this.keys.has('ArrowLeft') || this.keys.has('ArrowRight')
        || (this.gamepad.connected && this.gamepad.move.mag > 0.05);
      let spread = w.baseSpread + p.spreadExtra;
      if (moving && !p.crouching) {
        let movePenalty = w.moveSpread;
        if (p.walking) movePenalty *= 0.35;
        else if (p.tacticalSprint) movePenalty *= 1.9;
        else if (p.sprinting) movePenalty *= 1.35;
        // La lunette stabilise le tir : pénalité de déplacement fortement réduite
        if (p.scoped) movePenalty *= w.category === 'sniper' ? 0.08 : 0.3;
        spread += movePenalty;
      }
      if (w.hasScope && !p.scoped) spread += w.unscopedSpread;
      if (!p.onGround) spread += p.scoped ? (w.category === 'sniper' ? 0.008 : 0.02) : 0.055;
      // Visée (ADS) : précision accrue (la lunette AWP a déjà son propre réglage)
      if (p.ads && !p.scoped) spread *= 0.45;
      spread += extraSpread;
      dir.x += (Math.random() - 0.5) * spread;
      dir.y += (Math.random() - 0.5) * spread;
      dir.z += (Math.random() - 0.5) * spread;
      dir.normalize();
    }

    this.raycaster.set(origin, dir);
    this.raycaster.far = w.range;

    const enemyMeshes = [];
    for (const b of this.bots) {
      if (!b.alive) continue;
      if (this._isAllyActor(b, p)) continue;
      enemyMeshes.push(...b.hitMeshes);
    }

    // En mêlée comme au tir, les murs bloquent le projectile
    const targets = [...this.map.shootMeshes, ...enemyMeshes];
    const hits = this.raycaster.intersectObjects(targets, false);

    let endPt = origin.clone().addScaledVector(dir, isMelee ? 2.4 : 95);

    if (hits.length > 0) {
      const hit = hits[0];
      endPt = hit.point;
      const botId = hit.object.userData?.botId;
      if (botId !== undefined) {
        const bot = this.bots.find((b) => b.id === botId);
        if (bot && bot.alive) {
          const isHead = !!hit.object.userData.isHead;
          const dmg = Math.round(w.damage * (isHead ? w.headshotMult : 1));
          const killed = bot.takeDamage(dmg, isHead);
          this._spawnParticles(hit.point, 0xc93030, 7, 3.2);
          this._spawnFloatingText(hit.point, `${dmg}`, isHead ? '#ff5a4a' : '#ffffff', { yOffset: 0.5, life: 0.65, scale: isHead ? 1.1 : 0.85 });
          this.audio.playHit(isHead);
          this._triggerHitmarker(isHead);
          if (this.gamepad.isRecentlyActive()) {
            this.gamepad.rumble(isHead ? 105 : 45, isHead ? 0.45 : 0.15, isHead ? 0.72 : 0.22);
          }
          if (killed) {
            this._onKill(p, bot, w, isHead);
          }
        }
      } else if (hit.object.userData?.breakable === 'glass') {
        this._breakGlass(hit.object, hit.point);
      } else if (!isMelee) {
        this._spawnBulletHole(hit.point, hit.face?.normal);
        const surface = hit.object.userData?.surface;
        if (surface === 'metal') {
          this.audio.playMetalImpact({ pos: hit.point, ...this._getListenerInfo() });
          this._spawnParticles(hit.point, 0xffd27a, 6, 3.4);
        } else {
          this._spawnParticles(hit.point, surface === 'wood' ? 0xb0844f : 0xdccaa4, 5, 2.6);
        }
      }
    }

    if (!isMelee) {
      const muzzleWorld = new THREE.Vector3();
      this.viewModel.muzzleFlash.getWorldPosition(muzzleWorld);
      this._spawnTracer(muzzleWorld, endPt, 0xffe49e);
    }
  };

StrikeArenaGame.prototype._throwGrenade = function (type) {
    if (this.phase !== 'live') return;
    const p = this.player;
    if (p.dropState) return; // pas de grenade pendant le largage
    if (type === 'he' && p.heCount <= 0) return;
    if (type === 'flash' && p.flashCount <= 0) return;
    if (type === 'he') p.heCount--;
    else p.flashCount--;
    this.audio.playGrenadeThrow?.();

    const mesh = new THREE.Mesh(
      new THREE.SphereGeometry(0.11, 10, 8),
      new THREE.MeshStandardMaterial({ color: type === 'he' ? 0x3b4e32 : 0xc0c8d0, roughness: 0.4, metalness: 0.4 })
    );
    const start = this.camera.position.clone();
    const dir = new THREE.Vector3(0, 0, -1).applyQuaternion(this.camera.quaternion).normalize();
    start.addScaledVector(dir, 0.7);
    mesh.position.copy(start);
    this.scene.add(mesh);

    const vel = dir.multiplyScalar(17.5);
    vel.y += 4.2;

    this.grenades.push({ type, mesh, vel, timer: 1.55, owner: p });
    this._equipWeapon(p.primaryId || p.pistolId);
  };

// Roquette : projectile rapide qui explose à l'impact
StrikeArenaGame.prototype._fireRocket = function (w) {
    const p = this.player;
    const euler = new THREE.Euler(
      Math.max(-1.45, Math.min(1.45, p.pitch + p.recoilPitch)),
      p.yaw + p.recoilYaw, 0, 'YXZ'
    );
    const dir = new THREE.Vector3(0, 0, -1).applyEuler(euler).normalize();
    const mesh = new THREE.Mesh(
      new THREE.CylinderGeometry(0.05, 0.09, 0.5, 8),
      new THREE.MeshStandardMaterial({ color: 0x6b5a3a, roughness: 0.5, metalness: 0.4 })
    );
    mesh.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), dir);
    mesh.position.copy(this.camera.position).addScaledVector(dir, 0.9);
    this.scene.add(mesh);
    this.grenades.push({
      type: 'he', rocket: true, weaponName: 'Roquette', mesh,
      vel: dir.clone().multiplyScalar(w.projectileSpeed || 55),
      timer: 4, owner: p, blastRadius: 8, blastDamage: 130,
    });
  };

StrikeArenaGame.prototype._detonateGrenade = function (g) {
    const pos = g.mesh.position.clone();
    this.scene.remove(g.mesh);
    g.mesh.geometry?.dispose();
    g.mesh.material?.dispose();
    const listener = this._getListenerInfo();

    if (g.type === 'he') {
      this.audio.playExplosion({ pos, ...listener });
      if (this.gamepad.isRecentlyActive() && pos.distanceTo(this.camera.position) < 26) {
        this.gamepad.rumble(260, 0.75, 0.95);
      }
      this._spawnParticles(pos, 0xff8c2b, 26, 10.5);
      this._spawnParticles(pos, 0x444444, 18, 5.5);

      const radius = g.blastRadius || 9.5;
      for (const a of this.allActors) {
        if (!a.alive) continue;
        const dist = pos.distanceTo(a.pos.clone().add(new THREE.Vector3(0, 1.0, 0)));
        if (dist < radius) {
          const dmg = Math.round((g.blastDamage || 98) * (1 - dist / radius));
          if (a.isPlayer) {
            if (a !== g.owner && this._isAllyActor(a, g.owner)) continue;
            this._damagePlayer(dmg, g.owner, { name: 'Grenade HE', killReward: 300 }, false, pos);
          } else if (a !== g.owner && !this._isAllyActor(a, g.owner)) {
            const killed = a.takeDamage(dmg, false);
            if (killed) this._onKill(g.owner, a, { name: 'Grenade HE', killReward: 300 }, false);
          }
        }
      }
    } else {
      // Flashbang
      const distPlayer = pos.distanceTo(this.camera.position);
      const lookDir = new THREE.Vector3(0, 0, -1).applyQuaternion(this.camera.quaternion);
      const toFlash = pos.clone().sub(this.camera.position).normalize();
      const facing = Math.max(0, lookDir.dot(toFlash));
      const los = this.map.hasLineOfSight(this.camera.position, pos);
      const intensity = los && distPlayer < 32 ? Math.min(1, (1 - distPlayer / 32) * (0.45 + facing * 0.9)) : 0;
      if (intensity > 0.1) {
        this.flashIntensity = Math.max(this.flashIntensity, intensity * 1.15);
      }
      this.audio.playFlashbang(intensity);
      this._spawnParticles(pos, 0xffffff, 18, 6.0);

      for (const b of this.bots) {
        if (!b.alive) continue;
        const d = pos.distanceTo(b.getEyePos());
        if (d < 22 && this.map.hasLineOfSight(b.getEyePos(), pos)) {
          b.blindTimer = Math.max(b.blindTimer, 2.8 * (1 - d / 24));
        }
      }
    }
  };

StrikeArenaGame.prototype._spawnTracer = function (start, end, color) {
    const geo = new THREE.BufferGeometry().setFromPoints([start, end]);
    const mat = new THREE.LineBasicMaterial({ color, transparent: true, opacity: 0.78 });
    const line = new THREE.Line(geo, mat);
    this.scene.add(line);
    this.tracers.push({ mesh: line, life: 0.065 });
  };

StrikeArenaGame.prototype._spawnBulletHole = function (pos, normal) {
    if (!normal) return;
    const hole = new THREE.Mesh(
      new THREE.CircleGeometry(0.06, 6),
      new THREE.MeshBasicMaterial({ color: 0x1a1714, depthWrite: false })
    );
    hole.position.copy(pos).addScaledVector(normal, 0.015);
    hole.lookAt(pos.clone().add(normal));
    this.scene.add(hole);
    this.bulletHoles.push(hole);
    if (this.bulletHoles.length > 55) {
      const old = this.bulletHoles.shift();
      this.scene.remove(old);
      old.geometry?.dispose();
      old.material?.dispose();
    }
  };

StrikeArenaGame.prototype._spawnParticles = function (pos, color, count, speed) {
    const geo = new THREE.BoxGeometry(0.11, 0.11, 0.11);
    for (let i = 0; i < count; i++) {
      const mat = new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.95 });
      const mesh = new THREE.Mesh(geo, mat);
      mesh.position.copy(pos);
      const vel = new THREE.Vector3(
        (Math.random() - 0.5) * speed * 2,
        Math.random() * speed * 1.1 + 0.8,
        (Math.random() - 0.5) * speed * 2
      );
      this.scene.add(mesh);
      this.particles.push({ mesh, vel, life: 0.35 + Math.random() * 0.35, maxLife: 0.7 });
    }
  };

// Vitre cassée : retirée du décor et du raycast, avec éclats animés + son
StrikeArenaGame.prototype._breakGlass = function (mesh, point) {
  if (mesh.userData.broken) return;
  mesh.userData.broken = true;
  const idx = this.map.shootMeshes.indexOf(mesh);
  if (idx >= 0) this.map.shootMeshes.splice(idx, 1);
  this.map.group.remove(mesh);
  this.audio.playGlassBreak({ pos: point, ...this._getListenerInfo() });
  this._alertBotsNear(point);
  this._spawnGlassShards(point);
};

// Le bruit d'une vitre cassée alerte les bots proches : ils viennent voir.
StrikeArenaGame.prototype._alertBotsNear = function (point, radius = 30) {
  for (const b of this.bots) {
    if (!b.alive) continue;
    if (b.pos.distanceTo(point) > radius) continue;
    // Ne perturbe pas un bot qui a déjà une cible visible
    if (b.enemyTarget) continue;
    b.lastKnownEnemyPos = point.clone();
    b.chaseTimer = Math.max(b.chaseTimer || 0, 5);
    b.holdTimer = 0;
  }
};

// Traversée d'une vitre (marche, saut, mantle) : le verre se casse au contact.
StrikeArenaGame.prototype._checkGlassCollision = function () {
  const p = this.player;
  const panes = this.map?.glassPanes;
  if (!p.alive || !panes) return;
  const r = GAME_CONFIG.playerRadius;
  const h = p.crouching ? 1.26 : GAME_CONFIG.playerHeight;
  for (const mesh of panes) {
    if (mesh.userData.broken) continue;
    const hx = mesh.scale.x * 0.5;
    const hy = mesh.scale.y * 0.5;
    const hz = mesh.scale.z * 0.5;
    const x = mesh.position.x;
    const y = mesh.position.y;
    const z = mesh.position.z;
    if (p.pos.x + r < x - hx || p.pos.x - r > x + hx) continue;
    if (p.pos.z + r < z - hz || p.pos.z - r > z + hz) continue;
    if (p.pos.y + h < y - hy || p.pos.y > y + hy) continue;
    // Point d'impact approximatif sur la vitre (pour le son)
    const point = new THREE.Vector3(
      Math.max(x - hx, Math.min(p.pos.x, x + hx)),
      Math.max(y - hy, Math.min(p.pos.y + h * 0.5, y + hy)),
      Math.max(z - hz, Math.min(p.pos.z, z + hz))
    );
    this._breakGlass(mesh, point);
  }
};

// Éclats de verre : petits morceaux projetés qui tournent et retombent
StrikeArenaGame.prototype._spawnGlassShards = function (point) {
  this._glassShardGeo ||= new THREE.BoxGeometry(0.1, 0.015, 0.14);
  for (let i = 0; i < 16; i++) {
    const material = new THREE.MeshBasicMaterial({
      color: 0xcdeef5,
      transparent: true,
      opacity: 0.85,
      side: THREE.DoubleSide,
    });
    const shard = new THREE.Mesh(this._glassShardGeo, material);
    shard.position.copy(point).add(new THREE.Vector3(
      (Math.random() - 0.5) * 0.6,
      (Math.random() - 0.5) * 0.7,
      (Math.random() - 0.5) * 0.6
    ));
    shard.rotation.set(Math.random() * Math.PI, Math.random() * Math.PI, Math.random() * Math.PI);
    this.scene.add(shard);
    this.particles.push({
      mesh: shard,
      vel: new THREE.Vector3(
        (Math.random() - 0.5) * 3.6,
        Math.random() * 2.6 + 0.6,
        (Math.random() - 0.5) * 3.6
      ),
      spin: new THREE.Vector3(
        (Math.random() - 0.5) * 12,
        (Math.random() - 0.5) * 12,
        (Math.random() - 0.5) * 12
      ),
      life: 0.7 + Math.random() * 0.5,
      maxLife: 1.2,
    });
  }
};

// Douille éjectée à chaque tir : petite animation physique, retirée après
// quelques secondes (et les plus anciennes au-delà d'un plafond).
StrikeArenaGame.prototype._spawnShellCasing = function (weapon) {
  if (!this.viewModel?.ejectPort) return;
  const cat = weapon?.category;
  if (cat === 'launcher' || cat === 'melee') return;

  const pos = new THREE.Vector3();
  this.viewModel.ejectPort.getWorldPosition(pos);

  this._shellGeo ||= new THREE.CylinderGeometry(0.011, 0.013, 0.034, 6);
  this._shellMat ||= new THREE.MeshStandardMaterial({ color: 0xc9a227, roughness: 0.35, metalness: 0.85 });

  const shell = new THREE.Mesh(this._shellGeo, this._shellMat);
  const big = cat === 'sniper' ? 1.5 : cat === 'shotgun' ? 1.35 : cat === 'pistol' ? 0.85 : 1;
  shell.scale.setScalar(big);
  shell.position.copy(pos);
  shell.rotation.set(Math.random() * Math.PI, Math.random() * Math.PI, Math.random() * Math.PI);
  this.scene.add(shell);

  // Éjection vers la droite et le haut, dans le repère de la caméra
  const right = new THREE.Vector3(1, 0, 0).applyQuaternion(this.camera.quaternion);
  const up = new THREE.Vector3(0, 1, 0).applyQuaternion(this.camera.quaternion);
  const back = new THREE.Vector3(0, 0, 1).applyQuaternion(this.camera.quaternion);
  const vel = right.multiplyScalar(1.5 + Math.random() * 1.2)
    .add(up.multiplyScalar(1.0 + Math.random() * 0.8))
    .add(back.multiplyScalar(0.25 + Math.random() * 0.35));

  this.shellCasings.push({
    mesh: shell,
    vel,
    spin: new THREE.Vector3(
      (Math.random() - 0.5) * 26,
      (Math.random() - 0.5) * 26,
      (Math.random() - 0.5) * 26
    ),
    life: 1.2 + Math.random() * 0.4,
  });

  while (this.shellCasings.length > 36) {
    const old = this.shellCasings.shift();
    this.scene.remove(old.mesh);
  }
};

StrikeArenaGame.prototype._updateShellCasings = function (dt) {
  for (let i = this.shellCasings.length - 1; i >= 0; i--) {
    const s = this.shellCasings[i];
    s.life -= dt;
    s.vel.y -= 12 * dt;
    s.mesh.position.addScaledVector(s.vel, dt);
    s.mesh.rotation.x += s.spin.x * dt;
    s.mesh.rotation.y += s.spin.y * dt;
    s.mesh.rotation.z += s.spin.z * dt;
    // Rebond au sol
    if (s.mesh.position.y < 0.02) {
      s.mesh.position.y = 0.02;
      s.vel.y *= -0.35;
      s.vel.x *= 0.6;
      s.vel.z *= 0.6;
      s.spin.multiplyScalar(0.6);
    }
    if (s.life <= 0) {
      this.scene.remove(s.mesh);
      this.shellCasings.splice(i, 1);
    }
  }
};

StrikeArenaGame.prototype._triggerHitmarker = function (isHead) {
    const el = $('hitmarker');
    el.classList.remove('hidden');
    el.classList.toggle('headshot', isHead);
    this.hitmarkerTimer = 0.16;
  };

StrikeArenaGame.prototype._showBanner = function (title, sub, duration = 2.6) {
    $('round-banner-title').textContent = tr(title);
    $('round-banner-sub').textContent = sub ? tr(sub) : '';
    $('round-banner').classList.remove('hidden');
    this.bannerTimer = duration;
  };

StrikeArenaGame.prototype._addKillFeed = function (killer, victim, weaponName, isHead) {
    const kf = $('killfeed');
    const div = document.createElement('div');
    const isPlayerInvolved = killer?.isPlayer || victim?.isPlayer;
    div.className = `kf-item${isPlayerInvolved ? ' player-kill' : ''}`;
    const kCls = killer?.team === 'CT' ? 'kf-ct' : 'kf-t';
    const vCls = victim?.team === 'CT' ? 'kf-ct' : 'kf-t';
    div.innerHTML = `<span class="${kCls}">${killer ? killer.name : 'C4'}</span><span class="kf-wpn">[${weaponName}]</span>${isHead ? '<span class="kf-hs">✦HS</span>' : ''}<span class="${vCls}">${victim.name}</span>`;
    kf.prepend(div);
    setTimeout(() => div.remove(), 6500);
    while (kf.children.length > 5) kf.lastChild.remove();
  };

StrikeArenaGame.prototype._onKill = function (killer, victim, weapon, isHead) {
    if (killer && killer !== victim) {
      killer.kills++;
      killer.money = Math.min(GAME_CONFIG.maxMoney, killer.money + (weapon.killReward || 300));
    }
    this._addKillFeed(killer, victim, weapon.name, isHead);

    // Carrière : éliminations du joueur et morts
    if (this.profile) {
      if (killer && killer.isPlayer && victim !== killer) {
        this.profile.recordKill(!!isHead);
        this._awardProgress(isHead ? 18 : 12, isHead ? 40 : 25);
        // XP d'arme : fait monter le niveau de l'arme utilisée (débloque les accessoires)
        if (WEAPONS[this.player.activeId]) this.profile.addWeaponXp(this.player.activeId, isHead ? 40 : 25);
        // Retour visuel au-dessus de la victime, façon Warzone
        this._spawnFloatingText(victim.pos, `+${isHead ? 40 : 25} XP`, '#ffd75e', { yOffset: 2.5, life: 1.25, scale: 1.15 });
      }
      if (victim.isPlayer) this.profile.recordDeath();
    }

    // Cri de mort des bots (voix féminine / masculine / monstre selon le personnage)
    if (!victim.isPlayer && victim.modelVariant) {
      this.audio.playBotDeath(characterVoiceKind(victim.modelVariant), {
        pos: victim.pos,
        ...this._getListenerInfo(),
      });
    }

    if (victim.isPlayer) {
      this.announcer.say('Vous êtes éliminé.', { interrupt: true });
    } else if (killer === this.player) {
      this.announcer.say('Ennemi éliminé.', { key: 'kill', cooldown: 1200 });
    }

    // Si le porteur de C4 meurt avant la pose, la bombe tombe au sol ! (mode tactique legacy uniquement)
    if (!this._isBRMode() && victim.team === 'T' && !this.bombState.planted) {
      const anyTHasBomb = this.allActors.some((a) => a.team === 'T' && a.alive && a.hasBomb);
      if (!anyTHasBomb && !this.bombState.dropped) {
        this.bombState.dropped = true;
        this.bombState.pos.set(victim.pos.x, victim.pos.y, victim.pos.z);
        this.bombState.mesh.position.copy(this.bombState.pos);
        this.bombState.mesh.visible = true;
      }
    }

    // L'arme et les munitions de l'ennemi mort tombent au sol et peuvent être ramassées
    if (!victim.isPlayer) {
      const vw = WEAPONS[victim.weaponId];
      if (vw && (vw.slot === 1 || vw.slot === 2)) {
        this._spawnWeaponLoot(victim.weaponId, victim.mag, victim.reserve, victim.pos.clone());
      }
      this._spawnAmmoLoot(victim.pos.clone().add(new THREE.Vector3(
        (Math.random() - 0.5) * 1.6, 0, (Math.random() - 0.5) * 1.6
      )));
    }

    if (victim.isPlayer) {
      this.audio.playPlayerDeath();
      this.viewModel.setVisible(false);
      this.player.scoped = false;
      this.player.ads = false;
      this.aimHeld = false;
      this.damageVignette = 0; // Reset visual damage effect
      $('scope-overlay').classList.add('hidden');
      $('crosshair').classList.add('hidden');

      // Killcam (Battle Royale / Duo) : bref point de vue du tueur avant la fin
      // de partie ou le passage au spectateur.
      const killerBot = this._isBRMode() && killer && !killer.isPlayer && killer.alive ? killer : null;
      if (this._isBRMode()) {
        this.killCamMode = !!killerBot;
        this.killCamTimer = killerBot ? GAME_CONFIG.killCamTime : 0;
        // On a pu mourir en visée ou à la lunette : la killcam repart en FOV normal
        this.camera.fov = 72;
        this.camera.updateProjectionMatrix();
      }

      if (killerBot) {
        this._spawnKillCamCorpse();
        this.spectateBot = killerBot;
        this._showBanner('KILLCAM', `Éliminé par ${killer.name}`, 2.4);
      } else if (this.mode === 'duo') {
        // Duo : si le coéquipier est encore en vie, on le suit en spectateur
        const mate = this.bots.find((b) => b.alive && b.squadId === this.player.squadId);
        this.killCamMode = false;
        this.spectateBot = mate || null;
        if (mate) {
          this._showBanner('ÉLIMINÉ', `Éliminé par ${killer ? killer.name : 'la zone'} — ${mate.name} continue le combat !`, 3.0);
        } else {
          this._showBanner('ÉLIMINÉ', `Éliminé par ${killer ? killer.name : 'la zone'} — ${this.player.kills} élimination(s)`, 2.6);
        }
      } else if (this.mode === 'br') {
        this._showBanner('ÉLIMINÉ', `Éliminé par ${killer ? killer.name : 'la zone'} — ${this.player.kills} élimination(s)`, 2.6);
      } else if (killer && killer !== this.player && killer.alive) {
        this.spectateBot = killer;
        this.killCamMode = true;
        this._showBanner('VICTIME DE', `${killer.name}`, 3.0);
      } else {
        this.spectateBot = this.bots.find((b) => b.team === this.player.team && b.alive)
          || this.bots.find((b) => b.alive) || null;
        this._showBanner('ÉLIMINÉ', this.spectateBot ? `Observation : ${this.spectateBot.name}` : 'En attente de la prochaine manche...', 2.6);
        this.killCamMode = false;
      }
    }

    this._checkRoundEnd();
  };

// Cadavre du joueur visible pendant la killcam : un personnage animé (chute /
// clip Death) placé à l'endroit de la mort, avec l'apparence de l'opérateur équipé.
StrikeArenaGame.prototype._spawnKillCamCorpse = function () {
    this._disposeKillCamCorpse();
    const p = this.player;
    const opId = this.profile?.equippedOf?.('operator');
    const variant = opId ? ITEM_BY_ID.get(opId)?.variant : null;
    try {
      const corpse = new BotAgent(
        9999,
        this.profile?.data?.name || 'Opérateur',
        'BR',
        this.scene,
        this.map,
        this.difficulty,
        this.textures,
        this.models,
        this.modelAnimations,
        null,
        variant || null
      );
      corpse.pos.set(p.pos.x, p.pos.y, p.pos.z);
      // Le modèle bot regarde vers +Z ; la caméra du joueur regarde vers -Z
      corpse.yaw = p.yaw + Math.PI;
      corpse.group.position.copy(corpse.pos);
      corpse.group.rotation.set(0, corpse.yaw, 0);
      corpse.die();
      this.killCamCorpse = corpse;
    } catch {
      this.killCamCorpse = null;
    }
  };

StrikeArenaGame.prototype._disposeKillCamCorpse = function () {
    const corpse = this.killCamCorpse;
    if (!corpse) return;
    this.killCamCorpse = null;
    try {
      corpse.mixer?.stopAllAction();
      corpse.dispose();
    } catch {
      // déjà retiré de la scène
    }
  };

// Récompenses de carrière : crédits et XP du profil persistant
StrikeArenaGame.prototype._awardProgress = function (coins, xp) {
    if (!this.profile) return;
    this.profile.addCoins(coins);
    this.profile.addXp(xp);
    if (this._refreshLobbyHeader) this._refreshLobbyHeader();
};

StrikeArenaGame.prototype._damagePlayer = function (amount, attacker, weapon, isHead, sourcePos = null) {
    const p = this.player;
    if (!p.alive) return;
    p.timeSinceDamage = 0;
    // Indicateur directionnel : d'où vient le tir
    if (attacker && attacker !== p) this._showDamageDirection(sourcePos || attacker.pos);
    let dmg = amount;
    // Style Warzone : l'armure encaisse tout tant qu'elle n'est pas à 0
    if (p.armor > 0) {
      const absorbed = Math.min(p.armor, dmg);
      p.armor -= absorbed;
      dmg -= absorbed;
    }
    if (dmg > 0) p.hp = Math.max(0, p.hp - dmg);
    if (p.hp > 0 && p.hp < 30) {
      this.announcer.say('Santé critique.', { key: 'lowhp', cooldown: 8000 });
    }
    this.damageVignette = Math.min(1, this.damageVignette + 0.65);
    this.audio.playBodyHit();
    if (this.gamepad.isRecentlyActive()) {
      this.gamepad.rumble(135, 0.35, 0.78);
    }

    if (p.hp <= 0) {
      p.alive = false;
      p.deaths++;
      p.hasBomb = false;
      p.armor = 0;
      p.hasHelmet = false;
      // Mort en plein largage : on coupe le parachute / l'avion et on masque l'interface dédiée
      if (p.dropState) {
        this._clearPlaneRide();
        p.dropState = null;
        if (this.canopyMesh) this.canopyMesh.visible = false;
        $('drop-hud').classList.add('hidden');
        $('weapon-strip').classList.remove('hidden');
        $('ammo-panel').classList.remove('hidden');
      }
      this._onKill(attacker, p, weapon, isHead);
    }
    this._updateHUD();
  };

StrikeArenaGame.prototype._getListenerInfo = function () {
    const right = new THREE.Vector3(1, 0, 0).applyQuaternion(this.camera.quaternion);
    right.y = 0;
    if (right.lengthSq() < 1e-6) {
      right.set(1, 0, 0); // Fallback si la caméra regarde au zénith/nadir
    } else {
      right.normalize();
    }
    return { listenerPos: this.camera.position, listenerRight: right };
  };

  // Contexte exposé aux bots
StrikeArenaGame.prototype._botContext = function () {
    return {
      phase: this.phase,
      mode: this.mode,
      playerPos: this.player.pos,
      playerSquadId: this.player.squadId,
      poiNodes: this.map.poiNodes,
      bombState: this.bombState,
      roundSiteTarget: this.roundSiteTarget,
      zone: this.zone,
      lootPickups: this.lootPickups,
      // Trêve de largage en Battle Royale : les bots en profitent pour s'équiper
      calmActive: (this.mode === 'br' || this.mode === 'duo') && this.brCalmTimer > 0,
      consumeLoot: (l) => this._consumeLootPickup(l),
      openCrate: (bot, crate) => this._openLootCrate(crate, bot.pos),
      // Pass calling bot as second argument to getEnemies, allowing self-exclusion
      getEnemies: (team, caller) => this.getEnemies(team, caller),
      plantBomb: (bot, siteId) => this._plantBomb(bot, siteId),
      defuseBomb: (bot) => this._defuseBomb(bot),
      pickupBomb: (bot) => {
        if (this.mode === 'br' || this.mode === 'duo' || this.bombState.planted || !this.bombState.dropped) return;
        this.bombState.dropped = false;
        this.bombState.mesh.visible = false;
        bot.hasBomb = true;
        if (bot.c4Pack) bot.c4Pack.visible = true;
      },
      playBotFootstep: (bot) => {
        const listener = this._getListenerInfo();
        const zone = this.map.getZoneName(bot.pos);
        const surf = zone !== 'Sable II' ? 'stone' : 'sand';
        this.audio.playFootstep(surf, { pos: bot.pos, ...listener });
      },
      playParachuteOpened: (bot) => {
        const listener = this._getListenerInfo();
        this.audio.playParachuteOpened({ pos: bot.pos, ...listener });
      },
      handleBotShot: (bot, w, origin, dir) => {
        const listener = this._getListenerInfo();
        this.audio.playGunshot(w.sound, { pos: origin, ...listener });

        const maxDist = this.map.raycastColliders(origin, dir, 110);

        let closestActor = null;
        let closestDist = maxDist;
        let isHeadHit = false;

        for (const a of this.allActors) {
          if (!a.alive) continue;
          if (a.id === bot.id) continue; // Not self
          if (this._isAllyActor(a, bot)) continue; // Not ally / squadmate
          const center = a.isPlayer
            ? new THREE.Vector3(a.pos.x, a.pos.y + 1.05, a.pos.z)
            : new THREE.Vector3(a.pos.x, a.pos.y + 1.05, a.pos.z);
          const toA = center.sub(origin);
          const proj = toA.dot(dir);
          if (proj < 0 || proj > closestDist) continue;
          const perp = toA.clone().addScaledVector(dir, -proj).length();
          // Un joueur qui se déplace est plus dur à toucher (les bots ne mènent pas leur tir)
          const evade = a.isPlayer ? Math.max(0.55, 1 - (this._playerSpeed || 0) * 0.055) : 1;
          if (perp < 0.48 * evade) {
            closestDist = proj;
            closestActor = a;
            const headPos = new THREE.Vector3(a.pos.x, a.pos.y + 1.54, a.pos.z);
            const hTo = headPos.sub(origin);
            const hProj = hTo.dot(dir);
            isHeadHit = hTo.addScaledVector(dir, -hProj).length() < 0.24;
          }
        }

        const endPt = origin.clone().addScaledVector(dir, closestDist);
        this._spawnTracer(origin.clone().add(new THREE.Vector3(0, -0.18, 0)), endPt, 0xffd07a);

        if (closestActor) {
          // Les bots s'entretuent moins vite qu'ils ne blessent le joueur
          const victimMult = closestActor.isPlayer ? 1 : 0.55;
          const dmg = Math.round(w.damage * (isHeadHit ? 2.1 : 1) * victimMult * (bot.difficultyKey === 'easy' ? 0.58 : bot.difficultyKey === 'normal' ? 0.72 : 0.9));
          if (closestActor.isPlayer) {
            this._damagePlayer(dmg, bot, w, isHeadHit);
          } else {
            const killed = closestActor.takeDamage(dmg, isHeadHit);
            if (killed) this._onKill(bot, closestActor, w, isHeadHit);
          }
        }
      },
    };
  };

// Texte flottant au-dessus des ennemis (dégâts, XP) façon Warzone
StrikeArenaGame.prototype._floatTextTexture = function (text, color) {
  this._floatTextCache ||= new Map();
  const key = `${text}|${color}`;
  const cached = this._floatTextCache.get(key);
  if (cached) return cached;

  const canvas = document.createElement('canvas');
  canvas.width = 256;
  canvas.height = 96;
  const ctx = canvas.getContext('2d');
  ctx.font = 'bold 62px Arial, sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.lineWidth = 10;
  ctx.strokeStyle = 'rgba(0,0,0,0.85)';
  ctx.strokeText(text, 128, 50);
  ctx.fillStyle = color;
  ctx.fillText(text, 128, 50);

  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  if (this._floatTextCache.size > 220) this._floatTextCache.clear();
  this._floatTextCache.set(key, tex);
  return tex;
};

StrikeArenaGame.prototype._spawnFloatingText = function (pos, text, color = '#ffffff', opts = {}) {
  if (!this.floatingTexts || !this.scene || !pos) return;
  const map = this._floatTextTexture(text, color);
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({
    map, transparent: true, depthTest: false, depthWrite: false,
  }));
  const scale = opts.scale || 1;
  sprite.scale.set(1.5 * scale, 0.56 * scale, 1);
  sprite.position.set(
    pos.x + (Math.random() - 0.5) * 0.35,
    pos.y + (opts.yOffset ?? 2.0),
    pos.z + (Math.random() - 0.5) * 0.35
  );
  sprite.renderOrder = 30;
  this.scene.add(sprite);
  const life = opts.life || 0.85;
  this.floatingTexts.push({ sprite, life, maxLife: life, vy: opts.vy || 1.15 });
};

StrikeArenaGame.prototype._updateFX = function (dt) {
    this._updateShellCasings(dt);
    for (let i = this.tracers.length - 1; i >= 0; i--) {
      const t = this.tracers[i];
      t.life -= dt;
      t.mesh.material.opacity = Math.max(0, t.life / 0.065);
      if (t.life <= 0) {
        this.scene.remove(t.mesh);
        t.mesh.geometry?.dispose();
        t.mesh.material?.dispose();
        this.tracers.splice(i, 1);
      }
    }

    for (let i = this.particles.length - 1; i >= 0; i--) {
      const p = this.particles[i];
      p.life -= dt;
      p.vel.y -= 14 * dt;
      p.mesh.position.addScaledVector(p.vel, dt);
      if (p.spin) {
        p.mesh.rotation.x += p.spin.x * dt;
        p.mesh.rotation.y += p.spin.y * dt;
        p.mesh.rotation.z += p.spin.z * dt;
      }
      if (p.mesh.position.y < 0.05) {
        p.mesh.position.y = 0.05;
        p.vel.y *= -0.3;
        p.vel.x *= 0.7;
        p.vel.z *= 0.7;
      }
      p.mesh.material.opacity = Math.max(0, p.life / p.maxLife);
      if (p.life <= 0) {
        this.scene.remove(p.mesh);
        p.mesh.material?.dispose();
        this.particles.splice(i, 1);
      }
    }

    // Textes flottants (dégâts / XP)
    for (let i = this.floatingTexts.length - 1; i >= 0; i--) {
      const t = this.floatingTexts[i];
      t.life -= dt;
      t.sprite.position.y += t.vy * dt;
      const k = Math.max(0, t.life / t.maxLife);
      t.sprite.material.opacity = k;
      if (t.life <= 0) {
        this.scene.remove(t.sprite);
        t.sprite.material?.dispose();
        this.floatingTexts.splice(i, 1);
      }
    }

    for (let i = this.grenades.length - 1; i >= 0; i--) {
      const g = this.grenades[i];
      g.timer -= dt;
      if (g.rocket) {
        // Roquette : pas de gravité, explose au premier contact
        g.mesh.position.addScaledVector(g.vel, dt);
        const px = g.mesh.position.x;
        const pz = g.mesh.position.z;
        const py = g.mesh.position.y;
        this.map.resolvePosition(g.mesh.position, 0.15, 0.25, g.vel.y);
        const touched = Math.abs(g.mesh.position.x - px) > 0.001
          || Math.abs(g.mesh.position.z - pz) > 0.001
          || g.mesh.position.y < 0.2;
        g.mesh.position.y = Math.max(0.2, g.mesh.position.y);
        if (touched || g.timer <= 0 || g.mesh.position.y < py - 0.001) {
          this._detonateGrenade(g);
          this.grenades.splice(i, 1);
        }
        continue;
      }
      g.vel.y -= 18 * dt;
      g.mesh.position.addScaledVector(g.vel, dt);
      // Rebond sol
      if (g.mesh.position.y < 0.12) {
        g.mesh.position.y = 0.12;
        g.vel.y *= -0.45;
        g.vel.x *= 0.72;
        g.vel.z *= 0.72;
      }
      // Rebond murs
      const prevX = g.mesh.position.x;
      const prevZ = g.mesh.position.z;
      this.map.resolvePosition(g.mesh.position, 0.15, 0.25, g.vel.y);
      if (Math.abs(g.mesh.position.x - prevX) > 0.001) g.vel.x *= -0.5;
      if (Math.abs(g.mesh.position.z - prevZ) > 0.001) g.vel.z *= -0.5;

      if (g.timer <= 0) {
        this._detonateGrenade(g);
        this.grenades.splice(i, 1);
      }
    }
  };

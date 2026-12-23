// Largage en parachute (style Warzone) : vol en avion, chute libre pilotée puis voile
import * as THREE from 'three';
import { StrikeArenaGame } from './StrikeArenaGame.js';
import { $ } from '../ui/dom.js';
import { DROP_CONFIG, GAME_CONFIG } from '../core/config.js';
import { GP } from '../core/gamepad.js';

// Voile de parachute visible à la première personne (attachée à la caméra)
StrikeArenaGame.prototype._initCanopyVisual = function () {
  if (this.canopyMesh) return;
  const geo = new THREE.SphereGeometry(3.4, 16, 8, 0, Math.PI * 2, 0, Math.PI / 2);
  const mat = new THREE.MeshStandardMaterial({
    color: 0x5c7454,
    roughness: 0.9,
    emissive: 0x1c2618,
    side: THREE.DoubleSide,
  });
  this.canopyMesh = new THREE.Mesh(geo, mat);
  this.canopyMesh.scale.set(1, 0.3, 1);
  this.canopyMesh.position.set(0, 1.9, 0.35);
  this.canopyMesh.visible = false;
  this.canopyMesh.frustumCulled = false;
  this.camera.add(this.canopyMesh);
};

// Avion de largage (low-poly, nez vers +Z local)
StrikeArenaGame.prototype._ensurePlaneVisual = function () {
  if (this._planeMesh) return this._planeMesh;
  const g = new THREE.Group();
  const body = new THREE.MeshStandardMaterial({ color: 0xd8dce0, roughness: 0.5, metalness: 0.3 });
  const stripe = new THREE.MeshStandardMaterial({ color: 0x9c3a30, roughness: 0.6, metalness: 0.2 });
  const dark = new THREE.MeshStandardMaterial({ color: 0x232a30, roughness: 0.55, metalness: 0.4 });
  const add = (geo, mat, x, y, z, rx = 0) => {
    const m = new THREE.Mesh(geo, mat);
    m.position.set(x, y, z);
    m.rotation.x = rx;
    g.add(m);
    return m;
  };
  add(new THREE.CylinderGeometry(1.45, 1.45, 13, 12), body, 0, 0, 0, Math.PI / 2);
  add(new THREE.ConeGeometry(1.45, 3.2, 12), body, 0, 0, 8.1, Math.PI / 2);
  add(new THREE.ConeGeometry(1.2, 2.6, 12), body, 0, 0.2, -7.8, -Math.PI / 2);
  add(new THREE.BoxGeometry(19, 0.3, 3.2), body, 0, -0.2, -0.6);
  add(new THREE.BoxGeometry(7.5, 0.24, 2.0), body, 0, 0.35, -6.6);
  add(new THREE.BoxGeometry(0.32, 3.2, 2.6), stripe, 0, 1.9, -6.8);
  add(new THREE.BoxGeometry(2.9, 0.22, 12.2), stripe, 0, 0.05, -0.4);
  const props = [];
  for (const sx of [-4.8, 4.8]) {
    add(new THREE.CylinderGeometry(0.65, 0.65, 2.6, 10), dark, sx, -0.25, 0.8, Math.PI / 2);
    const prop = add(new THREE.BoxGeometry(0.22, 3.0, 0.1), dark, sx, -0.25, 2.35);
    props.push(prop);
  }
  g.visible = false;
  g.userData.props = props;
  this.scene.add(g);
  this._planeMesh = g;
  return g;
};

// Trajectoire rectiligne aléatoire traversant toute la carte
StrikeArenaGame.prototype._createPlaneRide = function () {
  const cfg = DROP_CONFIG;
  const half = cfg.planeHalfSpan;
  const ang = Math.random() * Math.PI * 2;
  const dx = Math.cos(ang);
  const dz = Math.sin(ang);
  const off = (Math.random() * 2 - 1) * cfg.planeMaxOffset;
  const ox = -dz * off;
  const oz = dx * off;
  let tmin = -Infinity;
  let tmax = Infinity;
  for (const [oc, dc] of [[ox, dx], [oz, dz]]) {
    if (Math.abs(dc) < 1e-6) continue;
    let a = (-half - oc) / dc;
    let b = (half - oc) / dc;
    if (a > b) [a, b] = [b, a];
    tmin = Math.max(tmin, a);
    tmax = Math.min(tmax, b);
  }
  const len = Math.max(120, tmax - tmin);
  return {
    x: ox + dx * tmin,
    y: cfg.startAltitude,
    z: oz + dz * tmin,
    dx,
    dz,
    len,
    dist: 0,
  };
};

StrikeArenaGame.prototype._clearPlaneRide = function () {
  this._planeRide = null;
  if (this._planeMesh) this._planeMesh.visible = false;
  if (this.audio) {
    this.audio.stopPlaneLoop();
    this.audio.stopWindLoop();
  }
};

// Démarre un largage : le joueur monte dans l'avion qui traverse la carte.
// Il saute quand il veut (Espace / A) ; arrivé au bout du trajet, saut forcé.
StrikeArenaGame.prototype._startDrop = function (spawnPos) {
  const p = this.player;
  const cfg = DROP_CONFIG;
  this._initCanopyVisual();

  const ride = this._createPlaneRide();
  this._planeRide = ride;
  p.dropState = 'plane';
  p.dropAlt = cfg.startAltitude;
  p.dropCutCooldown = 0;
  p.pos.set(ride.x, ride.y, ride.z);
  p.velY = 0;
  p.onGround = false;
  p.ads = false;
  p.scoped = false;
  p.recoilPitch = 0;
  p.recoilYaw = 0;
  p.yaw = Math.atan2(-ride.dx, -ride.dz);
  p.pitch = -0.28;

  const mesh = this._ensurePlaneVisual();
  mesh.visible = true;
  mesh.position.set(ride.x, ride.y, ride.z);
  mesh.rotation.set(0, Math.atan2(ride.dx, ride.dz), 0);

  this.camera.fov = 76;
  this.camera.updateProjectionMatrix();
  $('scope-overlay').classList.add('hidden');
  $('crosshair').classList.add('hidden');
  $('action-prompt').classList.add('hidden');
  $('drop-hud').classList.remove('hidden');
  $('weapon-strip').classList.add('hidden');
  $('ammo-panel').classList.add('hidden');
  this.viewModel.setVisible(false);
  this.audio.startPlaneLoop();
  this._setHudText('drop-hint', "ESPACE / A : sauter — souris / stick D : vue");
};

// Saut volontaire ou automatique (fin du trajet) : passage en chute libre
StrikeArenaGame.prototype._jumpFromPlane = function (auto = false) {
  const p = this.player;
  if (p.dropState !== 'plane') return;
  const cfg = DROP_CONFIG;
  const ride = this._planeRide;
  const x = ride ? ride.x : p.pos.x;
  const z = ride ? ride.z : p.pos.z;
  const dx = ride ? ride.dx : 0;
  const dz = ride ? ride.dz : -1;

  p.dropState = 'freefall';
  p.pos.set(x, cfg.startAltitude, z);
  p.velY = -cfg.freefallMinSpeed * 0.5;
  p.dropAlt = cfg.startAltitude;
  p.dropCutCooldown = 0;
  p.onGround = false;
  p.yaw = Math.atan2(-dx, -dz); // regarde dans le sens du vol
  p.pitch = -0.35;

  this._clearPlaneRide();
  if (this.canopyMesh) this.canopyMesh.visible = false;
  this._setHudText('drop-hint', 'ESPACE / A : ouvrir le parachute');
  if (auto) this._showBanner('LARGAGE AUTOMATIQUE', "Fin du trajet : saut de l'avion", 1.8);
};

// Vol à bord de l'avion : caméra de poursuite, HUD et saut volontaire
StrikeArenaGame.prototype._updatePlaneRide = function (dt) {
  const p = this.player;
  const ride = this._planeRide;
  const cfg = DROP_CONFIG;
  if (!ride) {
    this._jumpFromPlane(true);
    return;
  }

  if (this.gamepad.connected) {
    // Stick droit : orientation libre de la vue autour de l'avion
    if (this.gamepad.look.mag > 0) {
      const speedRad = this.gpSens;
      p.yaw -= this.gamepad.look.x * speedRad * dt;
      p.pitch -= this.gamepad.look.y * speedRad * 0.78 * dt;
      p.pitch = Math.max(-1.35, Math.min(1.35, p.pitch));
    }
    if (this.gamepad.pressed(GP.START)) {
      this._openPause();
      return;
    }
    if (this.gamepad.pressed(GP.A)) {
      this._jumpFromPlane(false);
      return;
    }
  }

  const step = Math.min(cfg.planeSpeed * dt, Math.max(0, ride.len - ride.dist));
  ride.dist += step;
  ride.x += ride.dx * step;
  ride.z += ride.dz * step;
  p.pos.set(ride.x, ride.y, ride.z);
  p.dropAlt = ride.y;

  const mesh = this._ensurePlaneVisual();
  mesh.visible = true;
  mesh.position.set(ride.x, ride.y, ride.z);
  mesh.rotation.set(0, Math.atan2(ride.dx, ride.dz), 0);
  for (const prop of mesh.userData.props || []) prop.rotation.z += dt * 38;

  // Caméra orbitale libre autour de l'avion (souris / stick droit), avion au centre
  const pitch = Math.max(-1.35, Math.min(1.35, p.pitch));
  const radius = 26;
  const cp = Math.cos(pitch);
  const fx = -Math.sin(p.yaw) * cp;
  const fy = Math.sin(pitch);
  const fz = -Math.cos(p.yaw) * cp;
  this.camera.position.set(ride.x - fx * radius, ride.y - fy * radius, ride.z - fz * radius);
  this.camera.up.set(0, 1, 0);
  this.camera.quaternion.setFromEuler(new THREE.Euler(pitch, p.yaw, 0, 'YXZ'));
  const targetFov = 74;
  if (Math.abs(this.camera.fov - targetFov) > 0.05) {
    this.camera.fov += (targetFov - this.camera.fov) * Math.min(1, dt * 5);
    this.camera.updateProjectionMatrix();
  }

  // Bout du trajet atteint sans sauter : largage automatique
  if (ride.dist >= ride.len - 1e-3) {
    this._jumpFromPlane(true);
    return;
  }

  const remaining = Math.max(1, Math.ceil((ride.len - ride.dist) / cfg.planeSpeed));
  this._setHudText('drop-altitude', `${Math.round(ride.y)} m`);
  this._setHudText('drop-speed', `${Math.round(cfg.planeSpeed)} m/s`);
  this._setHudText(
    'drop-hint',
    `ESPACE / A : sauter — souris / stick D : vue — auto dans ${remaining} s`
  );
};

StrikeArenaGame.prototype._toggleParachute = function () {
  const p = this.player;
  if (!p.dropState) return;
  if (p.dropState === 'plane') {
    this._jumpFromPlane(false);
    return;
  }
  if (p.dropState === 'freefall') {
    p.dropState = 'canopy';
    // Frein immédiat à l'ouverture : la voile ne conserve pas la vitesse de chute libre
    p.velY = Math.max(p.velY, -DROP_CONFIG.chuteFallSpeed);
    if (this.canopyMesh) this.canopyMesh.visible = true;
    this.audio.playParachuteOpened();
    this.gamepad.rumble(70, 0.2, 0.3);
  } else {
    // Trop près du sol, larguer la voile est un aller simple au crash : on ignore
    if (p.dropAlt > 0 && p.dropAlt < 15) return;
    p.dropState = 'freefall';
    p.dropCutCooldown = 2.0; // empêche une réouverture automatique immédiate
    if (this.canopyMesh) this.canopyMesh.visible = false;
    this.audio.playParachute(false);
    this.gamepad.rumble(45, 0.12, 0.2);
  }
};

// Physique du largage. Appelée à chaque frame depuis _updatePlayer tant que
// le joueur est en l'air (avion, chute libre ou voile ouverte).
StrikeArenaGame.prototype._updateDrop = function (dt) {
  const p = this.player;
  const cfg = DROP_CONFIG;

  // À bord de l'avion : vol le long de la trajectoire jusqu'au saut
  if (p.dropState === 'plane') {
    this._updatePlaneRide(dt);
    return;
  }

  // Vent de chute libre : boucle tant que le parachute n'est pas ouvert
  if (p.dropState === 'freefall') this.audio.startWindLoop();
  else this.audio.stopWindLoop();

  // Altitude au-dessus du sol, mise à jour avant les entrées : sert à l'ouverture
  // automatique, au HUD et à la garde de largage volontaire.
  const ground = Math.max(0, this.map.rampHeightAt(p.pos.x, p.pos.z));
  const alt = Math.max(0, p.pos.y - ground);
  p.dropAlt = alt;

  // Manette : stick droit = caméra, Start = pause (la branche manette habituelle
  // de _updatePlayer n'est pas atteinte pendant le largage)
  if (this.gamepad.connected) {
    if (this.gamepad.look.mag > 0) {
      const speedRad = this.gpSens;
      p.yaw -= this.gamepad.look.x * speedRad * dt;
      p.pitch -= this.gamepad.look.y * speedRad * 0.78 * dt;
      p.pitch = Math.max(-1.42, Math.min(1.42, p.pitch));
    }
    if (this.gamepad.pressed(GP.START)) {
      this._openPause();
      return;
    }
  }

  // Entrées : mêmes touches que le jeu + stick gauche
  let fwd = 0;
  let strafe = 0;
  if (this.keys.has('KeyW') || this.keys.has('KeyZ') || this.keys.has('ArrowUp')) fwd += 1;
  if (this.keys.has('KeyS') || this.keys.has('ArrowDown')) fwd -= 1;
  if (this.keys.has('KeyD') || this.keys.has('ArrowRight')) strafe += 1;
  if (this.keys.has('KeyA') || this.keys.has('KeyQ') || this.keys.has('ArrowLeft')) strafe -= 1;
  if (this.gamepad.connected) {
    fwd += -this.gamepad.move.y;
    strafe += this.gamepad.move.x;
    if (this.gamepad.pressed(GP.A)) this._toggleParachute();
  }
  fwd = Math.max(-1, Math.min(1, fwd));
  strafe = Math.max(-1, Math.min(1, strafe));

  const fx = -Math.sin(p.yaw);
  const fz = -Math.cos(p.yaw);
  const rx = Math.cos(p.yaw);
  const rz = -Math.sin(p.yaw);

  if (p.dropCutCooldown > 0) p.dropCutCooldown = Math.max(0, p.dropCutCooldown - dt);

  if (p.dropState === 'canopy') {
    // Voile : descente lente, avance permanente, virage/décalage au stick.
    // Regard vers le sol = piqué ; tirer le stick en arrière freine (flair) pour
    // poser plus doucement.
    const dive = Math.max(-0.6, Math.min(1, -p.pitch / 1.2));
    const flare = fwd < 0 ? -fwd : 0;
    const targetFall = cfg.chuteFallSpeed * Math.max(0.45, 1 + dive * 0.85 - flare * 0.4);
    p.velY += (-targetFall - p.velY) * Math.min(1, dt * 3);
    const spd = Math.max(2.5, cfg.chuteForwardSpeed + fwd * 7 + dive * 4);
    p.pos.x += (fx * spd + rx * strafe * cfg.chuteStrafe) * dt;
    p.pos.z += (fz * spd + rz * strafe * cfg.chuteStrafe) * dt;
  } else {
    // Chute libre : piquer accélère la descente et réduit la portance
    const dive = Math.max(0, Math.min(1, -p.pitch / 1.2));
    const fall = cfg.freefallMinSpeed + (cfg.freefallMaxSpeed - cfg.freefallMinSpeed) * dive;
    p.velY += (-fall - p.velY) * Math.min(1, dt * 2.2);
    const glide = cfg.freefallGlideSpeed - (cfg.freefallGlideSpeed - cfg.freefallDiveGlide) * dive;
    const hs = glide + fwd * 6;
    p.pos.x += (fx * hs + rx * strafe * cfg.freefallStrafe) * dt;
    p.pos.z += (fz * hs + rz * strafe * cfg.freefallStrafe) * dt;

    // Ouverture automatique près du sol (sauf juste après un largage volontaire)
    if (alt < cfg.autoDeployAltitude && p.dropCutCooldown <= 0) this._toggleParachute();
  }

  // Intégration verticale par petits pas pour ne pas traverser les toits à grande vitesse
  const fallDist = Math.abs(p.velY) * dt;
  const steps = Math.max(1, Math.min(24, Math.ceil(fallDist / 1.2)));
  const sdt = dt / steps;
  const impact = -p.velY;
  for (let i = 0; i < steps; i++) {
    p.pos.y += p.velY * sdt;
    const col = this.map.resolvePosition(p.pos, GAME_CONFIG.playerRadius, GAME_CONFIG.playerHeight, p.velY);
    if (col.onGround) {
      this._landDrop(impact);
      return;
    }
  }

  // Caméra première personne pendant la descente
  this.camera.position.set(p.pos.x, p.pos.y + GAME_CONFIG.playerEyeHeight, p.pos.z);
  const euler = new THREE.Euler(
    Math.max(-1.45, Math.min(1.45, p.pitch)),
    p.yaw,
    0,
    'YXZ'
  );
  this.camera.quaternion.setFromEuler(euler);

  // FOV dynamique : plus large en chute libre pour la sensation de vitesse
  const targetFov = p.dropState === 'canopy' ? 74 : 80;
  if (Math.abs(this.camera.fov - targetFov) > 0.05) {
    this.camera.fov += (targetFov - this.camera.fov) * Math.min(1, dt * 5);
    this.camera.updateProjectionMatrix();
  }

  // HUD de largage
  this._setHudText('drop-altitude', `${Math.round(alt)} m`);
  this._setHudText('drop-speed', `${Math.round(Math.abs(p.velY))} m/s`);
  this._setHudText(
    'drop-hint',
    p.dropState === 'canopy'
      ? 'ESPACE / A : larguer le parachute'
      : 'ESPACE / A : ouvrir le parachute'
  );
};

StrikeArenaGame.prototype._landDrop = function (impact) {
  const p = this.player;
  const wasCanopy = p.dropState === 'canopy';

  this._clearPlaneRide();
  p.dropState = null;
  p.dropAlt = 0;
  p.dropCutCooldown = 0;
  p.velY = 0;
  p.onGround = true;
  if (this.canopyMesh) this.canopyMesh.visible = false;
  $('drop-hud').classList.add('hidden');
  $('weapon-strip').classList.remove('hidden');
  $('ammo-panel').classList.remove('hidden');

  this._spawnParticles(new THREE.Vector3(p.pos.x, p.pos.y + 0.2, p.pos.z), 0xc2ab84, 12, 3.5);
  // Atterrissage en douceur sous voile : son dédié
  if (wasCanopy) this.audio.playParachuteLanding();

  // Pas de dégâts sous voile ; la chute libre non freinée est punie
  if (!wasCanopy && impact > 25) {
    this._damagePlayer(999, null, { name: 'Chute libre' }, false);
  } else if (!wasCanopy && impact > 14) {
    this._damagePlayer(Math.round((impact - 14) * 6), null, { name: 'Atterrissage manqué' }, false);
  }

  if (p.alive) {
    this.viewModel.setVisible(true);
    $('crosshair').classList.remove('hidden');
    this.audio.playFootstep('sand', null, 0.8);
  }
};

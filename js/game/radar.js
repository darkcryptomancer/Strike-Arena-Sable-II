// Radar 2D
import { StrikeArenaGame } from './StrikeArenaGame.js';
import { door } from '../world/map/openings.js';

StrikeArenaGame.prototype._renderRadar = function () {
    const ctx = this.radarCtx;
    const S = 168;
    const cx = S / 2;
    const cy = S / 2;
    const scale = 1.9;

    ctx.clearRect(0, 0, S, S);
    ctx.fillStyle = '#182028';
    ctx.fillRect(0, 0, S, S);

    ctx.save();
    ctx.translate(cx, cy);
    // Rotation pour que l'avant du joueur soit en haut
    ctx.rotate(this.player.yaw);

    const px = this.player.pos.x;
    const pz = this.player.pos.z;

    // Murs / caisses (ne dessine que ceux proches du radar : rayon visible ≈ 44 m)
    const RADAR_CULL = 60;
    for (const w of this.map.radarWalls) {
      const rx = w.x - px;
      const rz = w.z - pz;
      if (rx > RADAR_CULL || rx + w.w < -RADAR_CULL || rz > RADAR_CULL || rz + w.d < -RADAR_CULL) continue;
      ctx.fillStyle = w.kind === 'crate' ? '#8b6a43' : w.kind === 'door' ? '#9e5c3f' : '#3a4652';
      ctx.fillRect(rx * scale, rz * scale, w.w * scale, w.d * scale);
    }

    // Sites A & B
    ctx.font = 'bold 11px sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    for (const s of this.map.bombSites) {
      const sx = (s.center.x - px) * scale;
      const sz = (s.center.z - pz) * scale;
      ctx.fillStyle = 'rgba(235, 88, 65, 0.25)';
      ctx.beginPath();
      ctx.arc(sx, sz, s.radius * scale, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = '#ff8a65';
      ctx.fillText(s.id, sx, sz);
    }

    // Bombe C4
    if (this.bombState.planted || this.bombState.dropped) {
      const bx = (this.bombState.pos.x - px) * scale;
      const bz = (this.bombState.pos.z - pz) * scale;
      ctx.fillStyle = '#ff2222';
      ctx.fillRect(bx - 3.5, bz - 3.5, 7, 7);
    }

    // Zone de gaz (cercle sûr) : assombrit l'extérieur et trace la limite
    if (this.zone) {
      const zx = (this.zone.center.x - px) * scale;
      const zz = (this.zone.center.z - pz) * scale;
      const zr = this.zone.radius * scale;
      ctx.beginPath();
      ctx.rect(-S, -S, S * 2, S * 2);
      ctx.arc(zx, zz, zr, 0, Math.PI * 2);
      ctx.fillStyle = 'rgba(96, 190, 110, 0.22)';
      ctx.fill('evenodd');
      ctx.beginPath();
      ctx.arc(zx, zz, zr, 0, Math.PI * 2);
      ctx.strokeStyle = 'rgba(140, 235, 150, 0.85)';
      ctx.lineWidth = 1.5;
      ctx.stroke();
    }

    // Bots
    const isBR = this.mode === 'br';
    for (const b of this.bots) {
      if (!b.alive) continue;
      const isAlly = !isBR && b.team === this.player.team;
      const dist = b.pos.distanceTo(this.player.pos);
      let bx = (b.pos.x - px) * scale;
      let bz = (b.pos.z - pz) * scale;

      if (isBR) {
        // Battle Royale : tous les bots sont indiqués, ceux hors du radar
        // sont ramenés sur le bord dans leur direction.
        const R = 78;
        const d = Math.hypot(bx, bz);
        if (d > R) {
          bx = (bx / d) * R;
          bz = (bz / d) * R;
        }
      } else {
        if (dist > 44) continue; // hors du cercle du radar : rien à dessiner
        // Les ennemis n'apparaissent que s'ils sont proches ou visibles
        // (test de ligne de vue mis en cache 0.25 s)
        if (!isAlly && dist > 28) {
          const now = performance.now();
          if (!b._radarLos || now - b._radarLos.t > 250) {
            b._radarLos = { t: now, vis: this.map.hasLineOfSight(this.camera.position, b.getEyePos()) };
          }
          if (!b._radarLos.vis) continue;
        }
      }

      const color = isAlly ? '#5ca9e6'
        : isBR && b._tintColor ? `#${b._tintColor().toString(16).padStart(6, '0')}`
        : '#ef5350';
      ctx.fillStyle = color;
      ctx.beginPath();
      ctx.arc(bx, bz, Math.hypot(bx, bz) >= 77.5 ? 2.6 : 3.6, 0, Math.PI * 2);
      ctx.fill();
    }

    ctx.restore();

    // Cône joueur
    ctx.fillStyle = '#fff';
    ctx.beginPath();
    ctx.moveTo(cx, cy - 6);
    ctx.lineTo(cx - 4, cy + 4);
    ctx.lineTo(cx + 4, cy + 4);
    ctx.closePath();
    ctx.fill();
  };

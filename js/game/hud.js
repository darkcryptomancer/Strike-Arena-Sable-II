// HUD : compteurs, barre d’armes et tableau des scores
import { StrikeArenaGame } from './StrikeArenaGame.js';
import { $ } from '../ui/dom.js';
import { WEAPONS } from '../core/config.js';

StrikeArenaGame.prototype._setHudText = function (id, value) {
    const el = $(id);
    const s = String(value);
    if (el.textContent !== s) el.textContent = s;
  };

StrikeArenaGame.prototype._updateHUD = function () {
    const p = this.player;
    const isBR = this._isBRMode();
    const tEl = $('round-timer');
    $('bomb-badge').classList.toggle('hidden', !this.bombState.planted);

    if (isBR) {
      const aliveBots = this.bots.filter((b) => b.alive).length;
      const eliminated = this.bots.length - aliveBots;
      $('ct-score').textContent = p.kills;
      $('t-score').textContent = eliminated;
      $('ct-alive').textContent = p.alive ? 1 : 0;
      $('t-alive').textContent = aliveBots;
      const timeTxt = `👥 ${(p.alive ? 1 : 0) + aliveBots}`;
      if (tEl.textContent !== timeTxt) tEl.textContent = timeTxt;
      tEl.classList.remove('danger');
      $('round-phase').textContent = this.mode === 'duo' ? 'BATTLE ROYALE DUO' : 'BATTLE ROYALE';
      const gasEl = $('gas-info');
      if (this.zone && this.zone.mode !== 'final') {
        const sec = Math.max(0, Math.ceil(this.zone.timer));
        const mm = Math.floor(sec / 60);
        const ss = String(sec % 60).padStart(2, '0');
        gasEl.classList.remove('hidden');
        gasEl.textContent = this.zone.mode === 'shrink'
          ? '☣ GAZ : RÉTRÉCISSEMENT'
          : `☣ ZONE DANS ${mm}:${ss}`;
        gasEl.classList.toggle('danger', this.zone.mode === 'shrink');
      } else {
        gasEl.classList.add('hidden');
      }
    } else {
      $('ct-score').textContent = this.score.CT;
      $('t-score').textContent = this.score.T;
      $('ct-alive').textContent = this.allActors.filter((a) => a.team === 'CT' && a.alive).length;
      $('t-alive').textContent = this.allActors.filter((a) => a.team === 'T' && a.alive).length;

      const timerSec = this.bombState.planted ? Math.max(0, this.bombState.timer) : Math.max(0, this.phaseTimer);
      const mm = String(Math.floor(timerSec / 60)).padStart(2, '0');
      const ss = String(Math.floor(timerSec % 60)).padStart(2, '0');
      const timeTxt = `${mm}:${ss}`;
      if (tEl.textContent !== timeTxt) tEl.textContent = timeTxt;
      tEl.classList.toggle('danger', this.bombState.planted || timerSec <= 15);
      $('round-phase').textContent =
        this.phase === 'buy' ? 'ACHAT' : this.phase === 'post' ? 'FIN ROUND' : `ROUND ${this.roundNumber}`;
    }

    const hpEl = $('hp-value');
    const hpTxt = String(Math.ceil(p.hp));
    if (hpEl.textContent !== hpTxt) hpEl.textContent = hpTxt;
    hpEl.classList.toggle('low', p.hp <= 25);
    this._setHudText('armor-value', Math.round(p.armor));
    this._setHudText('plate-count', `×${p.plates || 0}`);
    $('plate-count').classList.toggle('low', p.armor < 50 && (p.plates || 0) > 0);
    this._setHudText('money-value', `$${p.money}`);
    $('bomb-carry-badge').classList.toggle('hidden', !p.hasBomb);
    this._setHudText('zone-label', this.map.getZoneName(p.pos));

    const w = WEAPONS[p.activeId];
    if (w) {
      this._setHudText('weapon-name', w.name);
      const st = p.ammo[w.id];
      this._setHudText('ammo-mag', w.magSize > 0 ? (st ? st.mag : 0) : '∞');
      this._setHudText('ammo-res', w.magSize > 0 ? (st ? st.res : 0) : '—');
    } else if (p.activeId === 'he') {
      this._setHudText('weapon-name', 'Grenade HE');
      this._setHudText('ammo-mag', p.heCount);
      this._setHudText('ammo-res', '1');
    } else if (p.activeId === 'flash') {
      this._setHudText('weapon-name', 'Flashbang');
      this._setHudText('ammo-mag', p.flashCount);
      this._setHudText('ammo-res', '2');
    }

    // Barre d'armes (reconstruite uniquement si son contenu change)
    const strip = $('weapon-strip');
    const entries = [
      p.primaryId ? { key: '1', id: p.primaryId, label: WEAPONS[p.primaryId].name } : null,
      { key: '2', id: p.pistolId, label: WEAPONS[p.pistolId].name },
      { key: '3', id: 'knife', label: 'Couteau' },
      p.heCount > 0 ? { key: '4', id: 'he', label: `HE (${p.heCount})` } : null,
      p.flashCount > 0 ? { key: '5', id: 'flash', label: `Flash (${p.flashCount})` } : null,
    ].filter(Boolean);
    const stripSig = `${p.activeId}|${entries.map((e) => `${e.key}:${e.id}:${e.label}`).join('|')}`;
    if (stripSig !== this._stripSig) {
      this._stripSig = stripSig;
      strip.innerHTML = '';
      for (const en of entries) {
        const div = document.createElement('div');
        div.className = `ws-item${p.activeId === en.id ? ' active' : ''}`;
        div.innerHTML = `<span class="ws-key">${en.key}</span>${en.label}`;
        strip.appendChild(div);
      }
    }
  };

StrikeArenaGame.prototype._renderScoreboard = function () {
    const ctHead = document.querySelector('.score-header .sh-team.ct');
    const tHead = document.querySelector('.score-header .sh-team.t');
    const midHead = document.querySelector('.score-header .sh-mid');
    const fillRows = (rows, bodyId) => {
      const tbody = $(bodyId);
      tbody.innerHTML = '';
      for (const a of rows) {
        const tr = document.createElement('tr');
        tr.className = `${a.isPlayer ? 'is-player' : ''} ${a.alive ? '' : 'dead'}`;
        tr.innerHTML = `<td>${a.name}${a.hasBomb ? ' [C4]' : ''}</td><td>${a.alive ? 'Vivant' : 'Mort'}</td><td>${a.kills}</td><td>${a.deaths}</td><td>$${a.money}</td>`;
        tbody.appendChild(tr);
      }
    };

    if (this._isBRMode()) {
      const aliveBots = this.bots.filter((b) => b.alive).length;
      const aliveTotal = (this.player.alive ? 1 : 0) + aliveBots;
      if (ctHead) ctHead.innerHTML = `BATTLE ROYALE — <span id="sb-full-ct">${aliveTotal} SURVIVANT(S)</span>`;
      if (tHead) tHead.innerHTML = `<span id="sb-full-t">${this.player.kills}</span> — VOS ÉLIMINATIONS`;
      if (midHead) midHead.innerHTML = this.mode === 'duo' ? 'SABLE II • DUOS' : 'SABLE II • FREE-FOR-ALL';
      const rows = [...this.allActors].sort((a, b) => b.kills - a.kills || a.deaths - b.deaths);
      fillRows(rows, 'sb-ct-body');
      fillRows([], 'sb-t-body');
      return;
    }

    if (ctHead) ctHead.innerHTML = `DÉFENSEURS — <span id="sb-full-ct">${this.score.CT}</span>`;
    if (tHead) tHead.innerHTML = `<span id="sb-full-t">${this.score.T}</span> — ASSAILLANTS`;
    if (midHead) midHead.innerHTML = `SABLE II • ROUND <span id="sb-full-round">${this.roundNumber}</span>`;
    fillRows(
      this.allActors.filter((a) => a.team === 'CT').sort((a, b) => b.kills - a.kills || a.deaths - b.deaths),
      'sb-ct-body'
    );
    fillRows(
      this.allActors.filter((a) => a.team === 'T').sort((a, b) => b.kills - a.kills || a.deaths - b.deaths),
      'sb-t-body'
    );
  };

// Indicateur de direction des dégâts (demi-cercle + flèche, style Warzone) :
// la source est mémorisée en monde et l'angle est recalculé avec la visée.
StrikeArenaGame.prototype._showDamageDirection = function (sourcePos) {
    if (!sourcePos) return;
    this.damageDirSource = sourcePos.clone();
    this.damageDirTimer = 1.15;
    const el = $('damage-dir');
    if (el) {
      el.classList.remove('hidden');
      el.style.opacity = 1;
    }
  };

StrikeArenaGame.prototype._updateDamageDirection = function (dt) {
    if (!(this.damageDirTimer > 0)) return;
    this.damageDirTimer = Math.max(0, this.damageDirTimer - dt);
    const el = $('damage-dir');
    if (!el) return;
    const p = this.player;
    const s = this.damageDirSource;
    if (s) {
      const dx = s.x - p.pos.x;
      const dz = s.z - p.pos.z;
      // Repère caméra : avant = -Z tourné par yaw, droite = +X tourné par yaw
      const fwd = -dx * Math.sin(p.yaw) - dz * Math.cos(p.yaw);
      const right = dx * Math.cos(p.yaw) - dz * Math.sin(p.yaw);
      el.style.transform = `rotate(${Math.atan2(right, fwd)}rad)`;
    }
    el.style.opacity = Math.min(1, this.damageDirTimer / 0.7);
    if (this.damageDirTimer === 0) el.classList.add('hidden');
  };

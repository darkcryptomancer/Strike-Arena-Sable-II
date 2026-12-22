// Gestionnaire de manette (Web Gamepad API — mapping standard Xbox / PlayStation / générique)

export const GP = {
  A: 0,           // Croix (PS) / A (Xbox)
  B: 1,           // Rond (PS) / B (Xbox)
  X: 2,           // Carré (PS) / X (Xbox)
  Y: 3,           // Triangle (PS) / Y (Xbox)
  LB: 4,          // L1 / LB
  RB: 5,          // R1 / RB
  LT: 6,          // L2 / LT (gâchette gauche)
  RT: 7,          // R2 / RT (gâchette droite)
  SELECT: 8,      // Share / View / Back
  START: 9,       // Options / Menu / Start
  L3: 10,         // Clic stick gauche
  R3: 11,         // Clic stick droit
  DPAD_UP: 12,
  DPAD_DOWN: 13,
  DPAD_LEFT: 14,
  DPAD_RIGHT: 15,
};

function applyRadialDeadzone(x, y, deadzone = 0.16, exponent = 1.65) {
  const mag = Math.hypot(x, y);
  if (mag < deadzone) return { x: 0, y: 0, mag: 0 };
  const clamped = Math.min(1, (mag - deadzone) / (1 - deadzone));
  const curved = Math.pow(clamped, exponent);
  const scale = curved / mag;
  return { x: x * scale, y: y * scale, mag: curved };
}

// Zone morte généreuse sur le stick droit : les manettes usées ont souvent un
// léger décalage au repos qui faisait dériver la visée (et gardait la manette
// "active" en permanence).
const MOVE_DEADZONE = 0.2;
const LOOK_DEADZONE = 0.14;

export class GamepadManager {
  constructor(onStatusChange) {
    this.onStatusChange = onStatusChange;
    this.connected = false;
    this.padName = '';
    this.padIndex = null;

    this.prevButtons = new Array(20).fill(false);
    this.currButtons = new Array(20).fill(false);
    this.buttonValues = new Array(20).fill(0);

    this.move = { x: 0, y: 0, mag: 0 };
    this.look = { x: 0, y: 0, mag: 0 };
    // Point de repos appris du stick droit (compense la dérive d'une manette usée)
    this.lookBias = { x: 0, y: 0 };
    this.lookCalibrated = false;
    this.lastUsedTime = 0;

    window.addEventListener('gamepadconnected', (e) => {
      this.padIndex = e.gamepad.index;
      this.connected = true;
      this.padName = this._formatName(e.gamepad.id);
      this.lookCalibrated = false;
      this.lookBias.x = 0;
      this.lookBias.y = 0;
      this.onStatusChange?.(true, this.padName);
    });

    window.addEventListener('gamepaddisconnected', (e) => {
      if (this.padIndex === e.gamepad.index) {
        this.connected = false;
        this.padName = '';
        this.padIndex = null;
        this.lookCalibrated = false;
        this.onStatusChange?.(false, '');
      }
    });
  }

  _formatName(rawId) {
    if (!rawId) return 'Manette standard';
    const short = rawId.split('(')[0].trim();
    return short.length > 34 ? `${short.slice(0, 32)}…` : short;
  }

  _getPad() {
    if (!navigator.getGamepads) return null;
    const pads = navigator.getGamepads();
    if (!pads) return null;
    if (this.padIndex !== null && pads[this.padIndex] && pads[this.padIndex].connected) {
      return pads[this.padIndex];
    }
    for (const p of pads) {
      if (p && p.connected) {
        this.padIndex = p.index;
        if (!this.connected) {
          this.connected = true;
          this.padName = this._formatName(p.id);
          this.onStatusChange?.(true, this.padName);
        }
        return p;
      }
    }
    if (this.connected) {
      this.connected = false;
      this.padName = '';
      this.padIndex = null;
      this.onStatusChange?.(false, '');
    }
    return null;
  }

  poll() {
    const pad = this._getPad();
    // Sauvegarde état précédent
    for (let i = 0; i < 20; i++) {
      this.prevButtons[i] = this.currButtons[i];
      this.currButtons[i] = false;
      this.buttonValues[i] = 0;
    }
    this.move.x = 0;
    this.move.y = 0;
    this.move.mag = 0;
    this.look.x = 0;
    this.look.y = 0;
    this.look.mag = 0;

    if (!pad) return false;

    let anyInput = false;
    const nBtn = Math.min(20, pad.buttons.length);
    for (let i = 0; i < nBtn; i++) {
      const b = pad.buttons[i];
      const val = typeof b === 'number' ? b : b.value;
      const isPressed = typeof b === 'number' ? b > 0.45 : b.pressed || val > 0.45;
      this.currButtons[i] = isPressed;
      this.buttonValues[i] = val;
      if (isPressed) anyInput = true;
    }

    const lx = pad.axes[0] || 0;
    const ly = pad.axes[1] || 0;
    const rx = pad.axes[2] || 0;
    const ry = pad.axes[3] || 0;

    this.move = applyRadialDeadzone(lx, ly, MOVE_DEADZONE, 1.35);

    // Stick droit : apprend le point de repos puis applique la zone morte sur
    // l'écart au repos. Une dérive de manette usée ne fait donc plus tourner la vue.
    const rawLookMag = Math.hypot(rx, ry);
    if (!this.lookCalibrated) {
      if (rawLookMag < 0.45) {
        this.lookBias.x = rx;
        this.lookBias.y = ry;
        this.lookCalibrated = true;
      }
    } else if (rawLookMag < 0.3) {
      // Près du repos : suit lentement la dérive. Si le stick revient au vrai
      // centre (valeur quasi nulle), oublie vite l'ancien décalage.
      const rate = rawLookMag < 0.08 ? 0.01 : 0.0008;
      this.lookBias.x += (rx - this.lookBias.x) * rate;
      this.lookBias.y += (ry - this.lookBias.y) * rate;
    }
    this.look = applyRadialDeadzone(rx - this.lookBias.x, ry - this.lookBias.y, LOOK_DEADZONE, 1.6);
    if (this.look.mag < 0.012) this.look = { x: 0, y: 0, mag: 0 };

    if (this.move.mag > 0 || this.look.mag > 0) anyInput = true;
    if (anyInput) this.lastUsedTime = performance.now();
    return true;
  }

  held(btn) {
    return !!this.currButtons[btn];
  }

  pressed(btn) {
    return !!this.currButtons[btn] && !this.prevButtons[btn];
  }

  released(btn) {
    return !this.currButtons[btn] && !!this.prevButtons[btn];
  }

  value(btn) {
    return this.buttonValues[btn] || 0;
  }

  isRecentlyActive() {
    return this.connected && performance.now() - this.lastUsedTime < 8000;
  }

  rumble(durationMs = 80, weak = 0.25, strong = 0.45) {
    const pad = this._getPad();
    if (!pad || !pad.vibrationActuator || !pad.vibrationActuator.playEffect) return;
    pad.vibrationActuator
      .playEffect('dual-rumble', {
        startDelay: 0,
        duration: durationMs,
        weakMagnitude: Math.max(0, Math.min(1, weak)),
        strongMagnitude: Math.max(0, Math.min(1, strong)),
      })
      .catch(() => {});
  }
}

// ==UserScript==
// @name         SaidDeveloper07 - Kour.io REAL
// @namespace    saiddeveloper07
// @version      2.0.0
// @description  SaidDeveloper07 real Aimbot + ESP for Kour.io
// @author       SaidDeveloper07
// @match        *://kour.io/*
// @match        *://*.kour.io/*
// @run-at       document-start
// @grant        none
// ==/UserScript==

(function () {
  'use strict';

  const S = {
    aim: false,
    esp: false,
    fov: 140,
    smooth: 2.8,
    color: { r: 255, g: 0, b: 0 }
  };

  // player mesh triangle ranges (Kour)
  const RANGES = [
    [1481, 1483], [1553, 1555], [5615, 5617], [3875, 3877],
    [239, 242], [1096, 1102], [1190, 1310], [1980, 2220],
    [2980, 3220], [400, 450], [800, 900], [1600, 1700]
  ];

  let gl = null;

  // preserve buffer for readPixels
  const _gc = HTMLCanvasElement.prototype.getContext;
  HTMLCanvasElement.prototype.getContext = function (t, a) {
    if (t === 'webgl' || t === 'webgl2' || t === 'experimental-webgl') {
      a = Object.assign({}, a || {}, { preserveDrawingBuffer: true });
    }
    return _gc.call(this, t, a);
  };

  function inRange(c) {
    for (let i = 0; i < RANGES.length; i++) {
      if (c >= RANGES[i][0] && c <= RANGES[i][1]) return true;
    }
    return false;
  }

  function cond(v) {
    return RANGES.map(r => '(' + v + '>=' + r[0] + '.0&&' + v + '<=' + r[1] + '.0)').join('||');
  }

  function hook(proto) {
    if (!proto || proto._said) return;
    proto._said = 1;

    const _ss = proto.shaderSource;
    proto.shaderSource = function (sh, src) {
      if (typeof src === 'string') {
        if (src.indexOf('gl_Position') !== -1) {
          const c = cond('vertexCount');
          src = src.replace(/void\s+main\s*\(\s*\)\s*\{/,
            'uniform float vertexCount,espToggle,gnilgnim;out float vVC;uniform vec3 espColor;void main(){vVC=vertexCount;');
          src = src.replace(/(gl_Position\s*=.+;)/,
            '$1\nif(espToggle>0.5&&(' + c + '))gl_Position.z=0.01+gl_Position.z*0.1;');
        }
        if (src.indexOf('SV_Target0') !== -1 || src.indexOf('gl_FragColor') !== -1) {
          const c = cond('vVC');
          src = src.replace(/void\s+main\s*\(\s*\)\s*\{/,
            'uniform float espToggle,gnilgnim;in float vVC;uniform vec3 espColor;void main(){');
          if (src.indexOf('SV_Target0') !== -1) {
            src = src.replace(/return;/,
              'if(espToggle>0.5&&(' + c + ')&&SV_Target0.a>0.4)SV_Target0=vec4(espColor,1.0);\nreturn;');
          }
        }
      }
      return _ss.call(this, sh, src);
    };

    function wrap(fn) {
      return function () {
        const count = arguments[1];
        try {
          const p = this.getParameter(this.CURRENT_PROGRAM);
          if (p) {
            if (!p._u) {
              p._u = {
                vc: this.getUniformLocation(p, 'vertexCount'),
                et: this.getUniformLocation(p, 'espToggle'),
                gn: this.getUniformLocation(p, 'gnilgnim'),
                ec: this.getUniformLocation(p, 'espColor')
              };
            }
            if (p._u.vc) this.uniform1f(p._u.vc, count || 0);
            if (p._u.et) this.uniform1f(p._u.et, S.esp ? 1 : 0);
            if (p._u.gn) this.uniform1f(p._u.gn, 13371337);
            if (p._u.ec) this.uniform3f(p._u.ec, S.color.r / 255, S.color.g / 255, S.color.b / 255);
          }
          gl = this;
        } catch (e) {}
        return fn.apply(this, arguments);
      };
    }

    if (proto.drawElements) proto.drawElements = wrap(proto.drawElements);
    if (proto.drawElementsInstanced) proto.drawElementsInstanced = wrap(proto.drawElementsInstanced);
    if (proto.drawArrays) proto.drawArrays = wrap(proto.drawArrays);
    if (proto.drawArraysInstanced) proto.drawArraysInstanced = wrap(proto.drawArraysInstanced);
  }

  hook(WebGLRenderingContext.prototype);
  if (window.WebGL2RenderingContext) hook(WebGL2RenderingContext.prototype);

  // Aimbot: read red ESP pixels and move mouse
  function aim() {
    if (!S.aim || !gl || !gl.canvas) return;
    const c = gl.canvas;
    const w = c.width, h = c.height;
    if (w < 40 || h < 40) return;

    const fov = Math.min(S.fov, (w >> 1) - 2, (h >> 1) - 2);
    const sw = fov * 2, sh = fov * 2;
    const cx = w >> 1, cy = h >> 1;
    const sx = cx - fov;
    const ry = h - (cy + fov);

    let buf;
    try {
      buf = new Uint8Array(sw * sh * 4);
      gl.readPixels(sx, ry, sw, sh, gl.RGBA, gl.UNSIGNED_BYTE, buf);
    } catch (e) { return; }

    let best = 1e9, bdx = 0, bdy = 0;
    const cr = S.color.r, cg = S.color.g, cb = S.color.b;
    for (let i = 0; i < buf.length; i += 4) {
      const r = buf[i], g = buf[i + 1], b = buf[i + 2], a = buf[i + 3];
      if (a < 20) continue;
      const dr = r - cr, dg = g - cg, db = b - cb;
      if (dr * dr + dg * dg + db * db > 2500) continue;
      const idx = i >> 2;
      const x = idx % sw;
      const y = (idx / sw) | 0;
      const px = sx + x;
      const py = h - (ry + y) - 1;
      const dx = px - cx, dy = py - cy;
      const d = Math.sqrt(dx * dx + dy * dy);
      if (d < best && d <= fov) { best = d; bdx = dx; bdy = dy; }
    }
    if (best < 1e9 && best > 3) {
      const f = S.smooth * 0.4;
      try {
        c.dispatchEvent(new MouseEvent('mousemove', {
          movementX: bdx * f,
          movementY: bdy * f,
          bubbles: true, cancelable: true, composed: true
        }));
      } catch (e) {}
    }
  }

  // FOV circle overlay
  const ov = document.createElement('canvas');
  ov.style.cssText = 'position:fixed;inset:0;width:100%;height:100%;pointer-events:none;z-index:99990';
  function drawFov() {
    if (!ov.parentNode) return;
    ov.width = innerWidth; ov.height = innerHeight;
    const ctx = ov.getContext('2d');
    ctx.clearRect(0, 0, ov.width, ov.height);
    if (!S.aim) return;
    ctx.beginPath();
    ctx.arc(ov.width / 2, ov.height / 2, S.fov, 0, Math.PI * 2);
    ctx.strokeStyle = 'rgba(255,255,255,0.45)';
    ctx.lineWidth = 1.5;
    ctx.stroke();
  }

  // ========== SaidDeveloper07 Menu ==========
  function buildMenu() {
    if (document.getElementById('said-dev-root')) return;

    const root = document.createElement('div');
    root.id = 'said-dev-root';
    root.innerHTML = `
      <style>
        #said-dev-root{all:initial;font-family:Segoe UI,system-ui,sans-serif;position:fixed;z-index:2147483647;top:0;left:0;pointer-events:none}
        #said-circle{position:absolute;width:58px;height:58px;border-radius:50%;background:#0a0a0a;border:2px solid #fff;color:#fff;display:flex;align-items:center;justify-content:center;font-size:13px;font-weight:700;cursor:grab;pointer-events:auto;user-select:none;box-shadow:0 4px 18px rgba(0,0,0,.7);left:20px;top:120px}
        #said-panel{position:absolute;width:280px;background:#0a0a0a;border:1px solid #222;border-radius:10px;color:#fff;pointer-events:auto;box-shadow:0 12px 40px rgba(0,0,0,.85);overflow:hidden;display:none;user-select:none;left:20px;top:80px}
        #said-header{background:#111;padding:12px 14px;font-size:14px;font-weight:700;border-bottom:1px solid #222;cursor:grab;display:flex;justify-content:space-between;align-items:center}
        #said-close{width:22px;height:22px;border-radius:4px;background:#1a1a1a;border:1px solid #333;color:#fff;display:flex;align-items:center;justify-content:center;cursor:pointer}
        #said-body{padding:10px 12px 14px}
        .said-section-title{font-size:11px;text-transform:uppercase;letter-spacing:1px;color:#888;margin-bottom:6px}
        .said-row{display:flex;align-items:center;justify-content:space-between;padding:8px 10px;background:#111;border-radius:6px;margin-bottom:5px;border:1px solid #1a1a1a}
        .said-row label{font-size:13px;color:#eee;flex:1}
        .said-toggle{width:40px;height:22px;background:#222;border-radius:11px;position:relative;cursor:pointer;border:1px solid #333}
        .said-toggle.on{background:#fff}
        .said-toggle::after{content:'';position:absolute;width:16px;height:16px;border-radius:50%;background:#fff;top:2px;left:3px;transition:transform .2s}
        .said-toggle.on::after{transform:translateX(16px);background:#000}
        .said-slider-row{padding:8px 10px;background:#111;border-radius:6px;margin-bottom:5px;border:1px solid #1a1a1a}
        .said-slider-row .top{display:flex;justify-content:space-between;margin-bottom:6px;font-size:13px}
        .said-slider-row input[type=range]{width:100%;accent-color:#fff}
        #said-footer{padding:8px 12px;font-size:10px;color:#555;border-top:1px solid #1a1a1a;text-align:center}
      </style>
      <div id="said-circle"><span>Said</span></div>
      <div id="said-panel">
        <div id="said-header"><span>SaidDeveloper07</span><div id="said-close">×</div></div>
        <div id="said-body">
          <div class="said-section-title">Kour.io — Aimbot</div>
          <div class="said-row"><label>Aimbot</label><div class="said-toggle" id="t_aim"></div></div>
          <div class="said-slider-row"><div class="top"><span>FOV</span><span id="v_fov">140</span></div><input type="range" id="s_fov" min="50" max="250" value="140"></div>
          <div class="said-slider-row"><div class="top"><span>Smooth</span><span id="v_smooth">2.8</span></div><input type="range" id="s_smooth" min="5" max="60" value="28"></div>
          <div class="said-section-title">ESP</div>
          <div class="said-row"><label>ESP (Red)</label><div class="said-toggle" id="t_esp"></div></div>
        </div>
        <div id="said-footer">SaidDeveloper07 • Kour REAL</div>
      </div>`;
    document.documentElement.appendChild(root);
    if (!ov.parentNode) document.documentElement.appendChild(ov);

    const circle = document.getElementById('said-circle');
    const panel = document.getElementById('said-panel');
    const header = document.getElementById('said-header');

    function makeDrag(el, moveFn) {
      let d = false, ox, oy;
      el.addEventListener('pointerdown', e => {
        if (e.button) return;
        d = true; el.setPointerCapture(e.pointerId);
        const r = el.getBoundingClientRect();
        ox = e.clientX - r.left; oy = e.clientY - r.top;
      });
      el.addEventListener('pointermove', e => {
        if (!d) return;
        moveFn(e.clientX - ox, e.clientY - oy);
      });
      el.addEventListener('pointerup', () => d = false);
    }
    makeDrag(circle, (x, y) => {
      circle.style.left = Math.max(0, Math.min(innerWidth - 60, x)) + 'px';
      circle.style.top = Math.max(0, Math.min(innerHeight - 60, y)) + 'px';
    });
    makeDrag(header, (x, y) => {
      panel.style.left = Math.max(0, Math.min(innerWidth - 280, x)) + 'px';
      panel.style.top = Math.max(0, Math.min(innerHeight - 100, y)) + 'px';
    });

    circle.addEventListener('click', () => {
      panel.style.display = 'block';
      circle.style.display = 'none';
      panel.style.left = circle.style.left;
      panel.style.top = circle.style.top;
    });
    document.getElementById('said-close').onclick = () => {
      panel.style.display = 'none';
      circle.style.display = 'flex';
      circle.style.left = panel.style.left;
      circle.style.top = panel.style.top;
    };
    window.addEventListener('keydown', e => {
      if (e.code === 'Insert' || e.code === 'ShiftRight') {
        if (panel.style.display === 'block') {
          panel.style.display = 'none';
          circle.style.display = 'flex';
        } else {
          panel.style.display = 'block';
          circle.style.display = 'none';
        }
      }
    });

    const tAim = document.getElementById('t_aim');
    const tEsp = document.getElementById('t_esp');
    tAim.onclick = () => { S.aim = !S.aim; tAim.classList.toggle('on', S.aim); };
    tEsp.onclick = () => { S.esp = !S.esp; tEsp.classList.toggle('on', S.esp); };
    document.getElementById('s_fov').oninput = e => {
      S.fov = +e.target.value;
      document.getElementById('v_fov').textContent = e.target.value;
    };
    document.getElementById('s_smooth').oninput = e => {
      S.smooth = +e.target.value / 10;
      document.getElementById('v_smooth').textContent = S.smooth.toFixed(1);
    };
  }

  function loop() {
    aim();
    drawFov();
    requestAnimationFrame(loop);
  }

  function boot() {
    buildMenu();
    loop();
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();

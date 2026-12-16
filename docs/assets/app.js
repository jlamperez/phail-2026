// Charts and the episode grid of the write-up page. Data: assets/data.json (site_src/make_data.py).
const C = { m5: 'var(--series-1)', m6: 'var(--series-2)', ink: 'var(--text-secondary)', grid: 'var(--grid)' };
const NS = 'http://www.w3.org/2000/svg';
const el = (tag, attrs = {}, parent) => {
  const e = document.createElementNS(NS, tag);
  for (const [k, v] of Object.entries(attrs)) e.setAttribute(k, v);
  if (parent) parent.appendChild(e);
  return e;
};
const lang = () => document.documentElement.dataset.lang;
const T = (en, es) => (lang() === 'es' ? es : en);
const tip = document.getElementById('tip');
function showTip(ev, html) {
  tip.innerHTML = html; tip.hidden = false;
  const r = tip.getBoundingClientRect();
  let x = ev.clientX + 14, y = ev.clientY + 14;
  if (x + r.width > innerWidth - 8) x = ev.clientX - r.width - 14;
  if (y + r.height > innerHeight - 8) y = ev.clientY - r.height - 14;
  tip.style.left = x + 'px'; tip.style.top = y + 'px';
}
const hideTip = () => { tip.hidden = true; };
const fmt = (x, d = 3) => (lang() === 'es' ? x.toFixed(d).replace('.', ',') : x.toFixed(d));

function axes(svg, W, H, m, x, y, xt, yt, ylab) {
  for (const v of yt) {
    el('line', { x1: m.l, x2: W - m.r, y1: y(v), y2: y(v), stroke: C.grid, 'stroke-width': 1 }, svg);
    el('text', { x: m.l - 8, y: y(v) + 4, 'text-anchor': 'end', class: 'tick' }, svg).textContent = ylab ? ylab(v) : v;
  }
  for (const [v, s] of xt) el('text', { x: x(v), y: H - m.b + 18, 'text-anchor': 'middle', class: 'tick' }, svg).textContent = s;
}

// 1. Platform Total of each stage-2 submission.
function chartSubs(D) {
  const box = document.getElementById('chart-subs'); box.innerHTML = '';
  const W = box.clientWidth || 900, H = 300, m = { l: 48, r: 16, t: 28, b: 30 };
  const svg = el('svg', { viewBox: `0 0 ${W} ${H}`, role: 'img' }, box);
  const ts = D.subs.map(s => Date.parse(s.t + 'Z'));
  const t0 = Math.min(...ts) - 864e5 / 2, t1 = Math.max(...ts) + 864e5 / 2;
  const x = t => m.l + (t - t0) / (t1 - t0) * (W - m.l - m.r);
  const y = v => m.t + (0.65 - v) / (0.65 - 0.25) * (H - m.t - m.b);
  const days = []; for (let t = Date.parse('2026-11-26'); t <= t1; t += 2 * 864e5) days.push([t, new Date(t).toISOString().slice(5, 10)]);
  // Family bands: one label per stage of the data, no categorical colour.
  const family = s => s.label.startsWith('FLUX') ? T('no fine-tune', 'sin ajuste') : s.label.split(' ')[0];
  const fam = []; D.subs.forEach((s, i) => { const f = fam[fam.length - 1]; if (!f || f.label !== family(s)) fam.push({ label: family(s), a: ts[i], b: ts[i] }); else f.b = ts[i]; });
  fam.forEach((f, i) => {
    const xa = x(f.a) - 8, xb = x(f.b) + 8;
    el('rect', { x: xa, y: m.t - 20, width: xb - xa, height: H - m.b - m.t + 20, fill: i % 2 ? 'var(--band)' : 'transparent', rx: 4 }, svg);
    el('text', { x: (xa + xb) / 2, y: m.t - 8, 'text-anchor': 'middle', class: 'band-label' }, svg).textContent = f.label;
  });
  axes(svg, W, H, m, x, y, days, [0.3, 0.4, 0.5, 0.6], null, v => fmt(v, 1));
  D.subs.forEach((s, i) => {
    const fin = s.id === '4a6a8078a644666c';
    const c = el('circle', { cx: x(ts[i]), cy: y(s.total), r: fin ? 7 : 5, fill: fin ? C.m6 : 'var(--dot)', stroke: 'var(--surface-1)', 'stroke-width': 2 }, svg);
    const hit = el('circle', { cx: x(ts[i]), cy: y(s.total), r: 12, fill: 'transparent' }, svg);
    hit.addEventListener('mousemove', e => showTip(e, `<b>${fmt(s.total)}</b> · ${s.label}<br>${s.t.replace('T', ' ')} UTC<br><code>${s.id}</code>${fin ? '<br>' + T('final entry', 'entrada final') : ''}`));
    hit.addEventListener('mouseleave', hideTip);
    if (fin) el('text', { x: x(ts[i]) - 10, y: y(s.total) - 12, 'text-anchor': 'end', class: 'direct' }, svg).textContent = T('final entry 0.607', 'entrada final 0,607');
  });
  const tb = document.getElementById('table-subs');
  tb.innerHTML = `<table><tr><th>${T('Sent (UTC)', 'Enviado (UTC)')}</th><th>${T('Policy', 'Política')}</th><th class="n">molmo<br>stage_2</th><th class="n">molmo<br>lab_v5</th><th class="n">robolab<br>lab_v5</th><th class="n">robolab<br>stage_2</th><th class="n">Total</th><th>ID</th></tr>` +
    D.subs.map(s => `<tr><td>${s.t.replace('T', ' ').slice(5)}</td><td>${s.label}</td>${s.parts.map(v => `<td class="n">${fmt(v)}</td>`).join('')}<td class="n"><b>${fmt(s.total)}</b></td><td><code>${s.id}</code></td></tr>`).join('') + '</table>';
}

// 2. Gripper command over one episode, mix5 against mix6, same task.
const PAIRS = ['move-bottle-right', 'spoon-off-the-plate', 'open-the-drawer', 'bottle-in-the-bowl', 'green-block-in-bowl', 'block-on-the-plate'];
function chartGrip(D, task) {
  const box = document.getElementById('chart-grip'); box.innerHTML = '';
  const eps = ['mix5', 'mix6'].map(mo => D.episodes.filter(e => e.model === mo && e.task === task).slice(-1)[0]).filter(Boolean);
  const W = box.clientWidth || 900, H = 260, m = { l: 48, r: 90, t: 14, b: 30 };
  const svg = el('svg', { viewBox: `0 0 ${W} ${H}` }, box);
  const x = t => m.l + t / 90 * (W - m.l - m.r), y = v => m.t + (1.05 - v) / 1.1 * (H - m.t - m.b);
  axes(svg, W, H, m, x, y, [0, 15, 30, 45, 60, 75, 90].map(t => [t, t + ' s']), [0, 0.5, 1], null, v => fmt(v, 1));
  el('line', { x1: m.l, x2: W - m.r, y1: y(0.5), y2: y(0.5), stroke: C.ink, 'stroke-dasharray': '4 4', 'stroke-width': 1 }, svg);
  eps.forEach(e => {
    const col = e.model === 'mix5' ? C.m5 : C.m6;
    el('path', { d: 'M' + e.grip.map(([t, v]) => `${x(t).toFixed(1)},${y(v).toFixed(1)}`).join('L'), fill: 'none', stroke: col, 'stroke-width': 2, 'stroke-linejoin': 'round' }, svg);
    const last = e.grip[e.grip.length - 1];
    el('text', { x: x(last[0]) + 6, y: y(last[1]) + 4, class: 'direct' }, svg).textContent = `${e.model} ${e.outcome === 'success' ? '✓' : '✗'}`;
  });
  const cross = el('line', { y1: m.t, y2: H - m.b, stroke: C.ink, 'stroke-width': 1, opacity: 0 }, svg);
  const hit = el('rect', { x: m.l, y: m.t, width: W - m.l - m.r, height: H - m.t - m.b, fill: 'transparent' }, svg);
  hit.addEventListener('mousemove', ev => {
    const p = svg.createSVGPoint(); p.x = ev.clientX; p.y = ev.clientY;
    const t = ((p.matrixTransform(svg.getScreenCTM().inverse()).x - m.l) / (W - m.l - m.r)) * 90;
    cross.setAttribute('x1', x(t)); cross.setAttribute('x2', x(t)); cross.setAttribute('opacity', 0.6);
    showTip(ev, `${fmt(t, 1)} s<br>` + eps.map(e => { const s = e.grip.reduce((a, b) => (Math.abs(b[0] - t) < Math.abs(a[0] - t) ? b : a)); return `${e.model}: <b>${t > e.duration ? '—' : fmt(s[1], 2)}</b>`; }).join('<br>'));
  });
  hit.addEventListener('mouseleave', () => { cross.setAttribute('opacity', 0); hideTip(); });
}

// 3. Where the gripper goes when it closes, by data source (small multiples, one hue).
function chartHist(D) {
  const box = document.getElementById('chart-hist'); box.innerHTML = '';
  for (const [name, h] of Object.entries(D.hist)) {
    const phail = name.startsWith('phail');
    const card = document.createElement('figure'); card.className = 'mini' + (phail ? ' hot' : '');
    const W = 220, H = 120, m = { l: 6, r: 6, t: 8, b: 20 };
    const svg = el('svg', { viewBox: `0 0 ${W} ${H}` }, card);
    const n = h.share.length, bw = (W - m.l - m.r) / n;
    h.share.forEach((s, i) => {
      const bh = s * (H - m.t - m.b);
      const r = el('rect', { x: m.l + i * bw + 1, y: H - m.b - bh, width: bw - 2, height: Math.max(bh, 0.5), rx: 2, fill: phail ? C.m6 : C.m5 }, svg);
      r.addEventListener('mousemove', e => showTip(e, `${name}<br>${fmt(h.bins[i], 2)}–${fmt(Math.min(h.bins[i + 1], 1), 2)}: <b>${fmt(100 * s, 1)} %</b>`));
      r.addEventListener('mouseleave', hideTip);
    });
    ['0.2', '0.6', '1.0'].forEach((s, i) => el('text', { x: [m.l + 2 * bw, m.l + 6 * bw, W - m.r - 6][i], y: H - 5, 'text-anchor': 'middle', class: 'tick' }, svg).textContent = lang() === 'es' ? s.replace('.', ',') : s);
    const cap = document.createElement('figcaption'); cap.textContent = name; card.appendChild(cap);
    box.appendChild(card);
  }
}

// 4. Every real-robot episode.
let filt = 'all';
function grid(D) {
  const g = document.getElementById('grid'); g.innerHTML = '';
  D.episodes.filter(e => filt === 'all' || e.model === filt).forEach(e => {
    const b = document.createElement('button'); b.className = `ep ${e.model} ${e.outcome}`;
    b.innerHTML = `<span class="badge">${e.outcome === 'success' ? '✓' : e.outcome === 'unscored' ? '?' : '✗'}</span><span class="m">${e.model}</span><span class="t">${e.task}</span><span class="d">${fmt(e.duration, 0)} s · ${T('max grip', 'pinza máx.')} ${fmt(e.grip_max, 2)}</span>`;
    b.onclick = () => {
      document.querySelectorAll('.ep.on').forEach(x => x.classList.remove('on')); b.classList.add('on');
      const v = document.getElementById('player'); v.src = 'assets/video/' + e.video; v.play();
      document.getElementById('player-cap').textContent = `${e.model} · ${e.task} · ${e.outcome} · ${fmt(e.duration, 0)} s`;
    };
    g.appendChild(b);
  });
}

let DATA, QUEUE;
function render() {
  if (QUEUE) { chartQueue(QUEUE); chartQueueTime(QUEUE, document.querySelector('[data-qt].on')?.dataset.qt || 'worst'); }
  chartSubs(DATA);
  chartGrip(DATA, document.getElementById('grip-task').value);
  chartHist(DATA); grid(DATA);
}
fetch('assets/queue.json').then(r => r.json()).then(Q => { QUEUE = Q; if (DATA) render(); });
document.querySelectorAll('[data-qt]').forEach(b => b.onclick = () => { document.querySelectorAll('[data-qt]').forEach(x => x.classList.toggle('on', x === b)); chartQueueTime(QUEUE, b.dataset.qt); });
fetch('assets/data.json').then(r => r.json()).then(D => {
  DATA = D;
  const sel = document.getElementById('grip-task');
  PAIRS.forEach(t => { const o = document.createElement('option'); o.value = o.textContent = t; sel.appendChild(o); });
  sel.onchange = () => chartGrip(DATA, sel.value);
  document.querySelectorAll('[data-filter]').forEach(b => b.onclick = () => {
    filt = b.dataset.filter; document.querySelectorAll('[data-filter]').forEach(x => x.classList.toggle('on', x === b)); grid(DATA);
  });
  render();
});
document.querySelectorAll('[data-setlang]').forEach(b => b.onclick = () => {
  document.documentElement.dataset.lang = b.dataset.setlang; document.documentElement.lang = b.dataset.setlang;
  localStorage.setItem('lang', b.dataset.setlang); if (DATA) render();
});
const saved = localStorage.getItem('lang') || (navigator.language.startsWith('es') ? 'es' : 'en');
document.documentElement.dataset.lang = saved; document.documentElement.lang = saved;
let rt; addEventListener('resize', () => { clearTimeout(rt); rt = setTimeout(() => DATA && render(), 150); });

// 5. Queue: share of episodes with a median queue of 1 s or more, against the Total, for each submission.
function chartQueue(Q) {
  const box = document.getElementById('chart-queue'); box.innerHTML = '';
  const W = box.clientWidth || 900, H = 300, m = { l: 48, r: 16, t: 14, b: 40 };
  const svg = el('svg', { viewBox: `0 0 ${W} ${H}` }, box);
  const x = v => m.l + v / 0.5 * (W - m.l - m.r), y = v => m.t + (0.65 - v) / 0.3 * (H - m.t - m.b);
  axes(svg, W, H, m, x, y, [0, 0.1, 0.2, 0.3, 0.4, 0.5].map(v => [v, (v * 100).toFixed(0) + ' %']), [0.4, 0.5, 0.6], null, v => fmt(v, 1));
  el('text', { x: (W + m.l) / 2, y: H - 4, 'text-anchor': 'middle', class: 'tick' }, svg).textContent = T('episodes with a median queue ≥ 1 s', 'episodios con cola mediana ≥ 1 s');
  const PAIRS = [['12443800ada67a42', '5b1a0127a111b889'], ['7fae3674fbb792e5', '65abe16b4b7eb0ab'], ['4a6a8078a644666c', '24554b82e209ef00']];
  const by = Object.fromEntries(Q.points.map(p => [p.id, p]));
  PAIRS.forEach(([a, b]) => el('line', { x1: x(by[a].queued), y1: y(by[a].total), x2: x(by[b].queued), y2: y(by[b].total), stroke: C.m6, 'stroke-width': 2, 'stroke-dasharray': '3 3' }, svg));
  const paired = new Set(PAIRS.flat());
  Q.points.forEach(p => {
    el('circle', { cx: x(p.queued), cy: y(p.total), r: paired.has(p.id) ? 6 : 4.5, fill: paired.has(p.id) ? C.m6 : 'var(--dot)', stroke: 'var(--surface-1)', 'stroke-width': 2 }, svg);
    const hit = el('circle', { cx: x(p.queued), cy: y(p.total), r: 11, fill: 'transparent' }, svg);
    hit.addEventListener('mousemove', e => showTip(e, `<b>${fmt(p.total)}</b> · ${p.label}<br>${T('queued episodes', 'episodios con cola')}: ${fmt(100 * p.queued, 1)} %<br>${T('robot idle', 'robot parado')}: ${fmt(100 * p.idle, 1)} %<br><code>${p.id}</code>`));
    hit.addEventListener('mouseleave', hideTip);
  });
  el('text', { x: x(0) + 10, y: y(0.607) + 4, class: 'direct' }, svg).textContent = T('final entry: no queued episode', 'entrada final: ningún episodio con cola');
}

// 6. Queue of each minute in one submission.
function chartQueueTime(Q, which) {
  const box = document.getElementById('chart-qtime'); box.innerHTML = '';
  const tl = Q[which], W = box.clientWidth || 900, H = 220, m = { l: 48, r: 60, t: 14, b: 30 };
  const svg = el('svg', { viewBox: `0 0 ${W} ${H}` }, box);
  const tmax = tl[tl.length - 1][0] + 1;
  const x = v => m.l + v / tmax * (W - m.l - m.r), y = v => m.t + (2800 - v) / 2800 * (H - m.t - m.b);
  const xt = []; for (let t = 0; t <= tmax; t += 15) xt.push([t, t + ' min']);
  axes(svg, W, H, m, x, y, xt, [0, 1000, 2000], null, v => fmt(v / 1000, 0) + ' s');
  [[1, C.m5, 'p50'], [2, C.m6, 'p90']].forEach(([k, col, name]) => {
    el('path', { d: 'M' + tl.map(r => `${x(r[0]).toFixed(1)},${y(r[k]).toFixed(1)}`).join('L'), fill: 'none', stroke: col, 'stroke-width': 2 }, svg);
    const last = tl[tl.length - 1]; el('text', { x: W - m.r + 6, y: y(Math.max(...tl.map(r => r[k]))) + 4, class: 'direct' }, svg).textContent = name;
  });
  const hit = el('rect', { x: m.l, y: m.t, width: W - m.l - m.r, height: H - m.t - m.b, fill: 'transparent' }, svg);
  hit.addEventListener('mousemove', ev => {
    const p = svg.createSVGPoint(); p.x = ev.clientX; p.y = ev.clientY;
    const t = Math.round((p.matrixTransform(svg.getScreenCTM().inverse()).x - m.l) / (W - m.l - m.r) * tmax);
    const r = tl.find(r => r[0] === t); if (r) showTip(ev, `${T('minute', 'minuto')} ${t}<br>p50 <b>${r[1]} ms</b> · p90 <b>${r[2]} ms</b><br>${T('open sessions', 'sesiones abiertas')}: ${r[3]}`);
  });
  hit.addEventListener('mouseleave', hideTip);
}

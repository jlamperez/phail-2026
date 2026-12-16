"""Build docs/assets/data.json from the downloaded real-robot runs, the datasets and the submission table."""
import glob, json, random, sys
from pathlib import Path
import numpy as np, pyarrow.parquet as pq

B = Path(sys.argv[1]); OUT = Path(sys.argv[2]); SUBS = Path(sys.argv[3])
PLANS = [('2f03ad794eb21e', 'mix5'), ('5a7a27cb0c3c6493', 'mix5'), ('256a8b8fe555c0ff', 'mix6'), ('4f193a19e55a5eec', 'mix6')]

def sig(d, name):
    t = pq.read_table(d / f'{name}.parquet').to_pydict()
    return np.array(t['ts.harness.wall'], float), np.array(t['value'], float)

def last_outcome(d):
    """The last verdict in the episode's edits: 'success', 'fail' or 'unscored'."""
    out = 'unscored'
    if (d / 'edits.jsonl').exists():
        for line in (d / 'edits.jsonl').read_text().splitlines():
            data = json.loads(line).get('data', {})
            v = data.get('eval.outcome') or (data.get('eval.final_label') or {}).get('outcome')
            if v:
                out = {'Success': 'success', 'UNSCORED': 'unscored'}.get(v, 'fail')
    return out

episodes = []
for plan, model in PLANS:
    res = json.loads((B / 'real_runs' / plan / 'result.json').read_text())
    per_task = res['scores']['per_task']
    n_task = {}
    for d in (B / 'real_runs' / plan / 'attempts').glob('*/episodes/*/*/'):
        t = json.loads((d / 'static.json').read_text())['eval.task_id']; n_task[t] = n_task.get(t, 0) + 1
    vids = sorted((B / 'real_runs' / plan / 'videos').glob('ep*.mp4'), key=lambda p: int(p.name[2:].split('_')[0]))
    for k, d in enumerate(sorted((B / 'real_runs' / plan / 'attempts').glob('*/episodes/*/*/'), key=lambda p: int(p.parts[-4]))):
        st = json.loads((d / 'static.json').read_text())
        outcome = last_outcome(d)
        if outcome == 'unscored' and per_task.get(st['eval.task_id'], {}).get('trials', 0) >= n_task[st['eval.task_id']]:
            outcome = 'fail'
        ts, g = sig(d, 'target_grip'); g = g.ravel()
        t = (ts - ts[0]) / 1e9
        step = max(1, len(t) // 300)
        vid = [vids[k]]
        assert vid[0].stem.split('_', 1)[1] == st['eval.task_id'], (vid, st['eval.task_id'])
        episodes.append(dict(plan=plan, model=model, task=st['eval.task_id'], outcome=outcome,
                             duration=round(float(t[-1]), 1), grip_max=round(float(g.max()), 2),
                             grip=[[round(float(a), 2), round(float(b), 3)] for a, b in zip(t[::step], g[::step])],
                             video=f'{plan[:6]}_{len(episodes):02d}.mp4'))

D = B / 'finetune/data'
srcs = {'mix5 (simulation)': [D / 'mix5'], 'phail_human': [D / 'phail_human'], 'phail_fluxmimic': [D / 'phail_fluxmimic']}
for n in ('hardholo', 'night_a', 'night_b', 'day', 'mbrarepick'):
    srcs[n] = sorted((D / f'{n}_shards').iterdir())
random.seed(0); bins = [0, .1, .2, .3, .4, .5, .6, .7, .8, .9, .95, 1.01]
hist = {}
for n, roots in srcs.items():
    files = [f for r in roots for f in r.glob('data/*/*.parquet')]; random.shuffle(files)
    g = np.concatenate([np.stack(pq.read_table(f, columns=['action']).column('action').to_numpy(zero_copy_only=False))[:, 7] for f in files[:40]])
    closed = g[g > 0.2]
    h, _ = np.histogram(closed, bins=bins)
    hist[n] = dict(bins=bins, share=[round(float(x), 4) for x in h / max(1, h.sum())], n=int(len(g)))

subs = []
parts = {l.split('\t')[0]: [round(float(v), 3) for v in l.split('\t')[1:]] for l in (Path(sys.argv[3]).parent / 'parts.tsv').read_text().splitlines()}
for line in SUBS.read_text().splitlines():
    sid, t, tot, label = line.split('\t')
    subs.append(dict(id=sid, t=t, total=float(tot), label=label, parts=parts[sid]))
OUT.write_text(json.dumps(dict(episodes=episodes, hist=hist, subs=subs)))
print(len(episodes), 'episodes', len(subs), 'subs')

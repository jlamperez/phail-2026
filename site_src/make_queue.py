"""Build docs/assets/queue.json from the per-submission queue data (diag/platform_analysis/page/data_<id>.json)."""
import glob, json, sys
from pathlib import Path
import numpy as np

src, subs_tsv, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
subs = {l.split('\t')[0]: (float(l.split('\t')[2]), l.split('\t')[3], l.split('\t')[1]) for l in subs_tsv.read_text().splitlines()}
points = []
for f in sorted(src.glob('data_*.json')):
    sid = f.stem[5:]
    if sid not in subs:
        continue
    eps = json.loads(f.read_text())['eps']
    points.append(dict(id=sid, total=subs[sid][0], label=subs[sid][1], t=subs[sid][2],
                       queued=round(float(np.mean([e['q50'] >= 1000 for e in eps])), 3),
                       idle=round(float(np.mean([e['idle'] for e in eps])), 3)))
worst = json.loads((src / 'data_277cb28614d43d54.json').read_text())['timeline']
final = json.loads((src / 'data_4a6a8078a644666c.json').read_text())['timeline']
pick = lambda tl: [[x['m'], x['q50'], x['q90'], x.get('o', 0)] for x in tl]
out.write_text(json.dumps(dict(points=points, worst=pick(worst), final=pick(final))))
print(len(points), 'points')

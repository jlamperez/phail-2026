#!/usr/bin/env bash
# User, 12-07 and 12-08: finetune/data/mix6 = mix5 (first, so that the indices of finetune/mix4_exclude.json stay) +
# phail_human + phail_fluxmimic + the Holodeck demos (hardholo) + all the shards of the new lab and RoboLab demos
# (night_a to night_d, day, short, utbox) + all the rare-object pick demos of MolmoBot-Data (mbrarepick). No block
# has an extra weight. Training data only.
B=${B:?set B to the root folder of the work tree}
cd $B
. lerobot-flux/.venv/bin/activate
[ -e finetune/data/mix6 ] && { echo "finetune/data/mix6 is there: stop"; exit 1; }
python - <<'PY'
from pathlib import Path
from lerobot.datasets.aggregate import aggregate_datasets
B = Path('${B}')
ids = ['local/flux_mix5', 'local/flux_phail_human', 'local/flux_phail_fluxmimic']
roots = [B / 'finetune/data/mix5', B / 'finetune/data/phail_human', B / 'finetune/data/phail_fluxmimic']
blocks = ('hardholo', 'night_a', 'night_b', 'night_c', 'night_d', 'day', 'short', 'utbox', 'mbrarepick')
for n in blocks:
    shards = sorted((B / f'finetune/data/{n}_shards').iterdir(), key=lambda p: int(p.name))
    ids += [f'local/flux_{n}_{p.name}' for p in shards]
    roots += shards
aggregate_datasets(ids, 'local/flux_mix6', roots=roots, aggr_root=B / 'finetune/data/mix6')
PY
echo "$(date +%H:%M) joined into finetune/data/mix6 (exit $?)"

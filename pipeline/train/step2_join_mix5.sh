#!/usr/bin/env bash
# User, 12-05: finetune/data/mix5 = mix4 (first, so that the indices of finetune/mix4_exclude.json stay) + all the
# shards of the Hard demos (hard) + shards 0 and 1 of 4 of each MolmoBot-Data block (mbcolor2, mbpnp, mbnextto), which
# keeps the lab frames at about 36 %. Training data only.
B=${B:?set B to the root folder of the work tree}
cd $B
. lerobot-flux/.venv/bin/activate
[ -e finetune/data/mix5 ] && { echo "finetune/data/mix5 is there: stop"; exit 1; }
python - <<'PY'
from pathlib import Path
from lerobot.datasets.aggregate import aggregate_datasets
B = Path('${B}')
ids, roots = ['local/flux_mix4'], [B / 'finetune/data/mix4']
for n, shards in (('hard', range(4)), ('mbcolor2', range(2)), ('mbpnp', range(2)), ('mbnextto', range(2))):
    ids += [f'local/flux_{n}_{k}' for k in shards]
    roots += [B / f'finetune/data/{n}_shards/{k}' for k in shards]
aggregate_datasets(ids, 'local/flux_mix5', roots=roots, aggr_root=B / 'finetune/data/mix5')
PY
echo "$(date +%H:%M) joined into finetune/data/mix5 (exit $?)"

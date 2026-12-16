#!/usr/bin/env bash
# User, 12-05: blocks for finetune/data/mix5. Convert each tree in 4 shards (CPU):
#   hard      train/hard_tree (our Hard demos of 12-04/05: pick with a 2 s hold, pick-and-place, next-to)
#   mbcolor2  train/mbdata_rare1/tree_color (MolmoBot-Data color, 1,554)
#   mbpnp     train/mbdata_pnp2/tree_pnp (MolmoBot-Data pick-and-place, 1,500)
#   mbnextto  500 of train/mbdata_pnp2/tree_nextto_fix (MolmoBot-Data next-to)
# The join into mix5 is a different step: it takes all or a part of the shards of each block. Training data only.
B=${B:?set B to the root folder of the work tree}
N=4
cd $B
. lerobot-flux/.venv/bin/activate
convert() {  # <name> <tree> [limit]
  for k in $(seq 0 $((N - 1))); do
    nice -n 10 python positronic/experiments/flux_to_lerobot.py --tree $2 --dst finetune/data/$1_shards/$k \
      --repo_id local/flux_$1_$k --shard $k/$N ${3:+--limit $3} > finetune/logs/step2_$1_shard_$k.log 2>&1 &
  done
}
echo "$(date +%H:%M) convert hard, mbcolor2, mbpnp, mbnextto"
convert hard train/hard_tree/train
convert mbcolor2 train/mbdata_rare1/tree_color/train
convert mbpnp train/mbdata_pnp2/tree_pnp/train
convert mbnextto train/mbdata_pnp2/tree_nextto_fix/train 500
wait
for n in hard mbcolor2 mbpnp mbnextto; do
  echo "$(date +%H:%M) $n: $(grep -h 'episodes in' finetune/logs/step2_${n}_shard_*.log | awk '{s+=$1} END {print s}') episodes"
done

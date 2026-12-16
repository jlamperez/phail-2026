#!/usr/bin/env bash
# Download 300 MolmoBot-Data Franka pick packages and 300 color packages (train/mbdata_rare1/picks.txt, seeded random
# choice) of houses that no local benchmark and no other train/mbdata_*/picks.txt holds: trajectories, both random
# cameras, the DROID shoulder and the wrist, as the anchor.
# Demos with Objaverse objects for the FLUX fine-tune mix. CPU and network only.
B=${B:?set B to the root folder of the work tree}
D=$B/train/mbdata_rare1
mkdir -p $D/raw
fetch() {
  cfg=$1 path=$2 shard=$3 off=$4 size=$5
  out=$D/raw/${path%.tar.zst}
  [ -f $out/.done ] && return
  mkdir -p $out
  curl -sfL -H "Authorization: Bearer $(cat $HOME/.cache/huggingface/token)" -H "Range: bytes=$off-$((off + size - 1))" \
    "https://huggingface.co/datasets/allenai/molmobot-data/resolve/main/$cfg/train_shards/$(printf %05d $shard).tar" \
    | zstd -dcq | tar -x -C $out --wildcards '*/trajectories_batch_*.h5' '*_randomized_zed2_analogue_1_batch_*' '*_randomized_zed2_analogue_2_batch_*' \
      '*_droid_shoulder_light_randomization_batch_*' '*_wrist_camera_zed_mini_batch_*' \
    && touch $out/.done && echo "ok $path" || echo "FAIL $path"
}
export -f fetch; export B D
start=$(date +%s)
xargs -P 4 -L 1 bash -c 'fetch "$@"' _ < $D/picks.txt
echo "$(grep -c . $D/picks.txt) packages, $(ls -d $D/raw/*/ | wc -l) dirs, $(find $D/raw -name .done | wc -l) done, $(( $(date +%s) - start )) s, $(du -sh $D/raw | cut -f1)"
echo "download done"

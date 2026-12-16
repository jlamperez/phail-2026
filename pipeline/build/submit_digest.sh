#!/usr/bin/env bash
# Submit an image of the private repo docker.io/jlamperez/phail by digest to competition.sim_stage_2_v5, and watch it.
# Usage: submit_digest.sh <sha256:digest> <transaction key>
B=${B:?set B to the root folder of the work tree}
D=$1 K=$2 CLI=$HOME/.local/bin/positronic
cd $B/positronic
$CLI eval run --eval=competition.sim_stage_2_v5 --policy-image=docker.io/jlamperez/phail@$D \
  --registry-username=jlamperez --registry-password-file=$HOME/.config/positronic-platform/registry-password \
  --transaction-key="$K" > $B/diag/submit_$K.log 2>&1
id=$(grep -o 'submission [0-9a-f]*' $B/diag/submit_$K.log | head -1 | awk '{print $2}')
echo "$(date +%H:%M) $K submitted ${id:-NONE}"
[ -n "$id" ] || { echo "refused:"; grep -v -i -E "token|http" $B/diag/submit_$K.log | tail -5; exit 1; }
nohup setsid bash $B/diag/watch_v5.sh $id $K > $B/diag/watch_$K.out 2>&1 &

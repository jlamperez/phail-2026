#!/usr/bin/env bash
# Build and push the image of one checkpoint of the Nebius run sd_mix6_h100 (copy of ftsd_mix5_build.sh). The script
# waits for the checkpoint on the VM, downloads the weights, exports the EMA LoRA (CPU), builds the image (FP8r,
# 8 latents, 1 flow step), checks that the repo is private, pushes the image and writes the digest to
# diag/ftsd_<name>.digest. A local image that exists is used as it is.
# Usage: ftsd_mix6_build.sh <checkpoint, 6 digits>
B=${B:?set B to the root folder of the work tree}
CK=$1 RUN=$B/finetune/runs/sd_mix6_h100 VM=${VM:?set VM to user@host of the training machine}
S=${CK:0:3}k NAME=mix6_h100_${CK:0:3}k
T=docker.io/jlamperez/phail:flux3-ftsd-mix6-h100-$S-v1
cd $B
[ -s diag/ftsd_$NAME.digest ] && { echo "$(date +%H:%M) $NAME has a digest"; exit 0; }
SRC=$(docker images --format '{{.Repository}}:{{.Tag}}' "flux3-ftsd-$NAME-local" | head -1)
if [ -z "$SRC" ]; then
  if [ ! -e $RUN/checkpoints/$CK/pretrained_model_ema/adapter_config.json ]; then
    until ssh -o BatchMode=yes -o ConnectTimeout=10 $VM "test -e $RUN/checkpoints/$CK/pretrained_model_ema/adapter_config.json \
      && test -e $RUN/checkpoints/$CK/training_state/training_step.json" 2>/dev/null; do sleep 120; done
    mkdir -p $RUN/checkpoints/$CK
    rsync -a $VM:$RUN/checkpoints/$CK/pretrained_model $VM:$RUN/checkpoints/$CK/pretrained_model_ema $RUN/checkpoints/$CK/ \
      || { echo "download failed"; exit 1; }
  fi
  echo "$(date +%H:%M) downloaded $(du -sh $RUN/checkpoints/$CK | cut -f1)"
  . lerobot-flux/.venv/bin/activate
  CUDA_VISIBLE_DEVICES= python positronic/experiments/flux_lora_export.py --variant sd \
    --adapter $RUN/checkpoints/$CK/pretrained_model_ema \
    --bf16 finetune/models/flux-3-action-droid/variants/sd --encoders finetune/models/flux-3-action-base \
    --stage models/flux3-sd-stage --flux_action flux-action --out finetune/stage/$NAME \
    > finetune/logs/export_$NAME.log 2>&1 || { echo "export $NAME failed"; tail -3 finetune/logs/export_$NAME.log; exit 1; }
  deactivate
  echo "$(date +%H:%M) export $NAME: $(tail -1 finetune/logs/export_$NAME.log)"
  VARIANT=ftsd FT_STAGE=../finetune/stage/$NAME FT_NAME=$NAME bash diag/flux_thin_build.sh || exit 1
  SRC=$(docker images --format '{{.Repository}}:{{.Tag}}' "flux3-ftsd-$NAME-local" | head -1)
fi
[ -n "$SRC" ] || { echo "no image"; exit 1; }
echo "$(date +%H:%M) image $SRC"
code=$(curl -s -o /dev/null -w '%{http_code}' https://registry-1.docker.io/v2/jlamperez/phail/tags/list)
[ "$code" = 401 ] || { echo "repo not private: stop"; exit 1; }
docker tag $SRC $T && docker push $T > diag/push_ftsd_$NAME.log 2>&1 || { echo "push failed"; tail -3 diag/push_ftsd_$NAME.log; exit 1; }
D=$(grep -o 'digest: sha256:[0-9a-f]*' diag/push_ftsd_$NAME.log | tail -1 | cut -d' ' -f2)
[ -n "$D" ] || { echo "no digest"; exit 1; }
echo $D > diag/ftsd_$NAME.digest
echo "$(date +%H:%M) pushed $T $D"

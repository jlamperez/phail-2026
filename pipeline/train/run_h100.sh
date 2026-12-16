#!/usr/bin/env bash
# LoRA run on the Nebius H100 VM: no gradient checkpointing, metrics on wandb.
# Each update of the weights uses 8 samples. On 1 GPU that is batch 2 x accumulation 4, because batch 4 and batch 8
# do not fit in the 80 GB of one H100: one step is 2 samples. On more GPUs the batch for each GPU is 8 divided by
# the number of GPUs, with no accumulation: one step is 8 samples.
# TODO: a checkpoint does not keep its step count in samples when it resumes on a different number of GPUs.
# The script starts the run, or resumes it from `checkpoints/last` when that exists, so the same command serves the
# first start and each start after a preemption. A loop deletes the checkpoints that are not a multiple of
# KEEP_EVERY steps and are not one of the two newest.
# EXCLUDE is a JSON file with the list of the episodes that the training does not use.
# Usage: [NAME=..] [DATA=..] [STEPS=..] [SAVE_FREQ=..] [KEEP_EVERY=..] [BATCH=..] [ACCUM=..] [EXCLUDE=..] [EXTRA=..]
#   [WANDB=true|false] run_h100.sh
# TODO: test the start with 8 GPUs and the resume on a different number of GPUs.
B=${B:?set B to the root folder of the work tree}
NAME=${NAME:-sd_mix3_h100} STEPS=${STEPS:-200000} SAVE_FREQ=${SAVE_FREQ:-1000} KEEP_EVERY=${KEEP_EVERY:-25000}
WANDB=${WANDB:-true} DATA=${DATA:-mix3} EXTRA=${EXTRA:-}
[ -n "${EXCLUDE:-}" ] && EXTRA="$EXTRA --dataset.exclude_episodes=$(tr -d ' \n' < $EXCLUDE)"
NGPU=$(nvidia-smi -L | wc -l)
if [ "$NGPU" -gt 1 ]; then BATCH=${BATCH:-$((8 / NGPU))} ACCUM=${ACCUM:-1}; else BATCH=${BATCH:-2} ACCUM=${ACCUM:-4}; fi
M=$B/finetune/models RUN=$B/finetune/runs/$NAME LOG=$B/finetune/logs/train_$NAME.log
export FLUX3_TEXT_CACHE_DIR=$B/finetune/text_cache FLUX3_TEXT_ENCODER_CPU=1 PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True
cd $B/lerobot-flux && . .venv/bin/activate
if [ "$NGPU" -gt 1 ]; then
  TRAIN="torchrun --nproc-per-node=$NGPU --module lerobot.scripts.lerobot_train"
else
  TRAIN="python -m lerobot.scripts.lerobot_train"
fi
SIZE="--batch_size=$BATCH --accelerator.gradient_accumulation.steps=$ACCUM --parallelism.dp_replicate=$NGPU"

prune() {
  while sleep 300; do
    newest=$(ls -d $RUN/checkpoints/[0-9]* 2>/dev/null | sort | tail -2)
    for d in $(ls -d $RUN/checkpoints/[0-9]* 2>/dev/null); do
      step=$((10#$(basename $d)))
      [ $((step % KEEP_EVERY)) -eq 0 ] && continue
      echo "$newest" | grep -qx "$d" && continue
      rm -rf "$d"
    done
  done
}
prune &
PRUNE=$!
trap 'kill $PRUNE' EXIT

WB="--wandb.enable=$WANDB --wandb.project=flux-finetune --wandb.disable_artifact=true --wandb.run_id=$NAME --wandb.resume=allow"
if [ -e $RUN/checkpoints/last/training_state/training_step.json ]; then
  step=$(python -c "import json;print(json.load(open('$RUN/checkpoints/last/training_state/training_step.json'))['step'])")
  [ "$step" -ge "$STEPS" ] && { echo "$(date -Is) run $NAME is complete at step $step" >> $LOG; exit 0; }
  echo "$(date -Is) resume $NAME from step $step on $NGPU GPU, batch $BATCH x accumulation $ACCUM" >> $LOG
  $TRAIN --resume=true \
    --config_path=$RUN/checkpoints/last/pretrained_model/train_config.json $SIZE --steps=$STEPS --job_name=$NAME $WB >> $LOG 2>&1
else
  echo "$(date -Is) start $NAME on $NGPU GPU, batch $BATCH x accumulation $ACCUM" >> $LOG
  $TRAIN \
    --config_path=$M/flux-3-action-droid/variants/sd/lora.json \
    --policy.path=$M/flux-3-action-droid/variants/sd --policy.device=cuda \
    --policy.video_vae_id=$M/flux-3-action-base/video_vae.safetensors \
    --policy.text_encoder_id=$M/flux-3-action-base/text_encoder \
    --policy.gradient_checkpointing=false \
    --dataset.repo_id=local/flux_$DATA --dataset.root=$B/finetune/data/$DATA --dataset.eval_split=0 --eval_steps=0 \
    $SIZE --steps=$STEPS $EXTRA \
    --save_freq=$SAVE_FREQ --log_freq=50 --num_workers=8 \
    --output_dir=$RUN --job_name=$NAME $WB >> $LOG 2>&1
fi
echo "$(date -Is) lerobot_train exit $?" >> $LOG

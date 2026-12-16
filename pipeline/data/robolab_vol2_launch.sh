#!/bin/bash
# Volume batch of the night of 2026-12-07 on the RoboLab table. Code: worktree positronic_vol1 at 72df5185 plus the working tree files of experiments/.
# Usage: launch.sh NAME SEED TOTAL [generator options]
set -eu
ROOT=${B}
NAME=$1; SEED=$2; TOTAL=$3; shift 3
cd "$ROOT/positronic_vol1"
export MLSPACES_ASSETS_DIR=$ROOT/datagen/assets_test MLSPACES_CACHE_DIR=$ROOT/molmospaces/cache MUJOCO_GL=egl
exec "$HOME/.cache/positronic/molmospaces/src/.venv/bin/python" -I experiments/generate_lab_demos.py \
  --out "$ROOT/datagen/robolab_vol2/$NAME" --total "$TOTAL" --batch 10 --seed "$SEED" \
  --scene robolab_table --pickup_library robolab_objects \
  --block_share 0 --stack_share 0 --pair_share 0 --drawer_share 0 --content_share 0 --lid_share 0 \
  --flip_share 0 --turn_share 0 --thin_share 0 --group_share 0 --nest_share 0 --transfer_share 0 "$@"

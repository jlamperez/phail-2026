#!/usr/bin/env bash
# User, 11-26: the FLUX image of flux3-gd2-rtc-v1 (gd-fp8r, 2 flow steps, droid_3cam, our RTC hold with blend 0.5 s
# and the next call 1.0 s after the chunk starts) on the thin server of positro/flux3-action:55f0de8 (BFL aea7863).
# Build only (CPU), no push. VARIANT=sd (user, 11-27): variants/sd-fp8r from models/flux3-sd-stage with 1 flow step,
# image flux3-sd1-hold-thin-local; the default is gd (gd-fp8r, 2 steps). VARIANT=ft (user, 11-28): a fine-tuned gd-fp8r
# from FT_STAGE (a folder of positronic/experiments/flux_lora_export.py), 2 steps, image flux3-ft-<FT_NAME>-local.
# VARIANT=ftsd (user, 11-29): a fine-tuned sd-fp8r from FT_STAGE (`--variant sd`), 1 step, image flux3-ftsd-<FT_NAME>-local.
B=${B:?set B to the root folder of the work tree}
REV=$(git -C $B/positronic rev-parse --short HEAD)
case ${VARIANT:-gd} in
  gd) SUB=variants/gd-fp8r STEPS=2 STAGE=flux3-gd-stage IMG=flux3-gd2-hold-thin-local:$REV;;
  sd) SUB=variants/sd-fp8r STEPS=1 STAGE=flux3-sd-stage IMG=flux3-sd1-hold-thin-local:$REV;;
  ft) SUB=variants/gd-fp8r STEPS=2 STAGE=${FT_STAGE:?} IMG=flux3-ft-${FT_NAME:?}-local:$REV;;
  ftsd) SUB=variants/sd-fp8r STEPS=1 STAGE=${FT_STAGE:?} IMG=flux3-ftsd-${FT_NAME:?}-local:$REV;;
  *) echo "VARIANT is gd, sd, ft or ftsd"; exit 1;;
esac
cd $B/positronic
echo "$(date +%H:%M) build $IMG"
docker buildx build --platform linux/amd64 --provenance=false --sbom=false \
  --build-arg FLUX_POLICY_SUBFOLDER=$SUB --build-arg FLUX_SERVER_COMMAND=droid_3cam_rtc_hold \
  --build-arg FLUX_SERVER_ARGS="--num_inference_steps=$STEPS --gpu_mem_gb=24 ${EXTRA_SERVER_ARGS:-}" \
  --build-context variant=$(realpath -m $B/models/$STAGE) \
  -f docker/Dockerfile.serve-flux3-action-sd -t $IMG --load . > $B/diag/flux_thin_build.log 2>&1 \
  || { echo "build of $IMG failed"; tail -5 $B/diag/flux_thin_build.log; exit 1; }
docker inspect $IMG --format '{{range .Config.Env}}{{println .}}{{end}}' | grep -E "FLUX_(SERVER_COMMAND|SERVER_ARGS|POLICY_SUBFOLDER)"
docker run --rm --entrypoint sh $IMG -c 'ls -L /opt/hf-home/hub/models--black-forest-labs--flux-3-action-droid/snapshots/*/variants/'
for f in hold.py native.py server.py recipe.py keys.py; do
  docker run --rm --entrypoint cat $IMG /opt/positronic-vendors/flux3_serving/$f \
    | cmp -s - positronic/vendors/flux3_action/serving/$f && echo "same $f" || echo "DIFFERENT $f"
done
docker run --rm --entrypoint cat $IMG /opt/flux-action/.venv/lib/python3.12/site-packages/positronic_model_server/server.py \
  | cmp -s - model_server/positronic_model_server/server.py && echo "same model server" || echo "DIFFERENT model server"
docker images $IMG --format '{{.Repository}}:{{.Tag}} {{.ID}} {{.Size}}'
echo "$(date +%H:%M) build done"

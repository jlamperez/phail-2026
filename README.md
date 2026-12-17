# phail-2026

Code of the final entry of the team `jlamperez` in the
[Physical AI Competition](https://competition.phail.ai) (PhAIL, Nebius × Positronic Robotics, 2026).

- Final entry: image `jlamperez/phail@sha256:d531f4cbf272fe42666a9c334a95815334442bc7760b55491feed2e2a5642e79`
  (`mix6`, LoRA checkpoint of 250,000 steps), platform Total 0.607. The image is public on Docker Hub:
  `docker pull docker.io/jlamperez/phail:flux3-ftsd-mix6-h100-250k-v1`.
- LoRA of the final entry (EMA weights, 250,000 steps, FLUX Kommunity License):
  <https://huggingface.co/jlamperez/phail-2026-mix6-250k>
- LoRA of `mix5` 100k (not the final entry; 8 of 16 grasps in my own real-robot runs, against 3 of 14 for `mix6` 250k):
  <https://huggingface.co/jlamperez/phail-2026-mix5-100k>
- Policy: [FLUX 3 Action DROID](https://huggingface.co/black-forest-labs/flux-3-action-droid) (`sd` variant, FP8 per row,
  1 flow step) with a LoRA fine-tuned on about 23,000 demonstrations.
- Write-up (English and Spanish): <https://jlamperez.github.io/phail-2026/>. The source of the page is in `docs/`.
- Dataset of my generated demos (14,363 episodes, LeRobot v3, CC BY-NC 4.0): <https://huggingface.co/datasets/jlamperez/phail-2026>

## Contents

| Path | What it is |
|---|---|
| `positronic/` | Submodule: [Positronic-Robotics/positronic](https://github.com/Positronic-Robotics/positronic) at `5ee8433` |
| `patches/positronic.patch` | Our changes to positronic: the policy server of the image, the demo generators and the dataset converters |
| `patches/lerobot.patch` | Our changes to [LeRobot](https://github.com/huggingface/lerobot) at `f6c0f192` for the LoRA training |
| `pipeline/data/` | Data scripts: PhAIL episode converter, MolmoBot-Data download, RoboLab and Holodeck demo runs |
| `pipeline/train/` | Dataset join (`mix5`, `mix6`), text cache, training on one H100 (Nebius), VM creation |
| `pipeline/build/` | LoRA export, image build and submission |

## Build the image

```bash
git clone --recursive https://github.com/jlamperez/phail-2026 && cd phail-2026
git -C positronic apply ../patches/positronic.patch
export B=$(pwd)/..        # the root folder that holds positronic, lerobot-flux, flux-action, finetune and models
bash pipeline/build/ftsd_mix6_build.sh 250000
```

The build needs the LoRA checkpoint, the FLUX 3 Action weights and
the base image `positro/flux3-action@sha256:fe404b9a…` (pinned in `docker/Dockerfile.serve-flux3-action-sd`).
Download the LoRA into the folder that the script reads:

```bash
hf download jlamperez/phail-2026-mix6-250k --local-dir $B/finetune/runs/sd_mix6_h100/checkpoints/250000/pretrained_model_ema
```

The FLUX 3 Action repo on Hugging Face is gated: accept its license first. The scripts were written for one work tree; set `B`, `VM` and the other variables that each script names.

## Licence

The code of this repository is under the Apache License 2.0 ([LICENSE](LICENSE)), like positronic, LeRobot and
flux-action. The FLUX 3 Action weights are under the FLUX Kommunity License v1.0 (non-commercial) and are not in this
repository. The LoRA and the Docker image contain a Derivative of the FLUX Model and are distributed under that license,
for non-commercial use only:

> This FLUX Model is licensed by Black Forest Labs Inc. under the FLUX Kommunity License. Copyright Black Forest Labs
> Inc. IN NO EVENT SHALL BLACK FOREST LABS INC. BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN
> ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH USE OF THIS MODEL.

I modified the FLUX Model with a LoRA fine-tune. The LoRA and the image are not official products of Black Forest Labs
Inc., and Black Forest Labs Inc. did not endorse, approve or validate them. The datasets are not in this repository. The PhAIL data has its own licence.

## Thanks

Thanks to Nebius and Positronic Robotics for the competition, and to Positronic for the credits that paid for the
real-robot runs.

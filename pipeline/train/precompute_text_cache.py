"""Encode every caption of a LeRobot dataset with the FLUX 3 text encoder on the GPU, into FLUX3_TEXT_CACHE_DIR.

The LoRA run keeps the text encoder on the CPU (FLUX3_TEXT_ENCODER_CPU=1), about 4 s per new caption. With the files
of this script, `Flux3Policy._context` reads each context from the disk (HACK in lerobot-flux, see
positronic/experiments/lerobot_flux3_text_encoder_cpu.patch). Run it before the training, with the GPU free:

    FLUX3_TEXT_CACHE_DIR=<dir> lerobot-flux/.venv/bin/python finetune/precompute_text_cache.py <dataset root> <variant dir>
"""

import os
import sys
import time
from pathlib import Path

import pandas as pd
import torch
from lerobot.configs.policies import PreTrainedConfig
from lerobot.policies.flux3.f3.packing import CAPTION_SEPARATOR
from lerobot.policies.flux3.modeling_flux3 import Flux3Policy

B = Path('${B}')
root, variant = Path(sys.argv[1]), Path(sys.argv[2])
assert os.environ.get('FLUX3_TEXT_CACHE_DIR') and os.environ.get('FLUX3_TEXT_ENCODER_CPU') != '1'
os.makedirs(os.environ['FLUX3_TEXT_CACHE_DIR'], exist_ok=True)
tasks = pd.read_parquet(root / 'meta' / 'tasks.parquet')
names = list(tasks.index) if tasks.index.dtype == object else list(tasks.iloc[:, 0])
captions = sorted({c for t in names for c in str(t).split(CAPTION_SEPARATOR)})
config = PreTrainedConfig.from_pretrained(variant)
config.device = 'cpu'
config.video_vae_id = str(B / 'finetune/models/flux-3-action-base/video_vae.safetensors')
config.text_encoder_id = str(B / 'finetune/models/flux-3-action-base/text_encoder')
policy = Flux3Policy.from_pretrained(variant, config=config)
policy.frozen.text_encoder.to('cuda')
t0 = time.time()
with torch.no_grad():
    for i, caption in enumerate(captions):
        policy._context(caption, torch.device('cpu'))
        if len(policy._ctx_cache) > 64:
            policy._ctx_cache.clear()
        if (i + 1) % 500 == 0:
            print(f'{i + 1}/{len(captions)} in {time.time() - t0:.0f} s', flush=True)
print(f'{len(captions)} captions in {time.time() - t0:.0f} s into {os.environ["FLUX3_TEXT_CACHE_DIR"]}')

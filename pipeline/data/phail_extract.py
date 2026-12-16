"""Step 1 of the PhAIL benchmark conversion: extract the chosen episodes (.rrd) into 15 Hz steps and their videos.

Run: uv run --locked --with 'datafusion>=50,<51' python -I diag/phail_extract.py --rows <droid_rows.json>
         --check_tasks <tasks.tsv> --out <dir> [--limit n] [--workers n]

Chosen: the successes of the human operator and of FLUX-mimic-x. Held out: the tasks of the real-robot check and
`--heldout` other tasks, drawn with `--seed`; `heldout.json` keeps them. Each episode gives `<out>/<id>/`: the three
camera videos as stored, `steps.npz` (state, action, frame index per camera) and `meta.json`. Step 2 is
`phail_to_lerobot.py`.

State `i` is the joint state and the grip at time `i / 15` s; action `i` is the state `i + 1`. The steps stop at the
success mark. A frame index is the last frame of the camera at or before the time of the step.
"""

import argparse
import json
import multiprocessing
import random
import urllib.request
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
import pyarrow as pa
import rerun as rr

FPS = 15
MODELS = ('Human operator', 'mimic FLUX-mimic-x')
CAMERAS = ('image.exterior', 'image.exterior_2', 'image.wrist')
INDEX = 'harness.world'


def fetch(url: str, dst: Path) -> None:
    if not dst.exists():
        req = urllib.request.Request('https://phail.ai' + url, headers={'User-Agent': 'curl/8'})
        tmp = dst.with_suffix('.part')
        tmp.write_bytes(urllib.request.urlopen(req, timeout=120).read())
        tmp.rename(dst)


def times(table: pa.Table) -> np.ndarray:
    return table[INDEX].cast(pa.int64()).to_numpy() / 1e9


def last_at_or_before(t: np.ndarray, grid: np.ndarray) -> np.ndarray:
    return np.clip(np.searchsorted(t, grid, side='right') - 1, 0, len(t) - 1)


def filled(table: pa.Table, column: str) -> tuple[np.ndarray, np.ndarray]:
    values = table[column].combine_chunks()
    present = values.is_valid().to_numpy(zero_copy_only=False)
    flat = np.array([v[0] for v in values.filter(values.is_valid()).to_pylist()], np.float64)
    return times(table)[present], flat


def extract(row: dict, out: Path, port: int) -> str:
    ep = out / row['id']
    if (ep / 'meta.json').exists():
        return f'{row["id"]} done before'
    ep.mkdir(parents=True, exist_ok=True)
    rrd = ep / 'episode.rrd'
    fetch(row['rrd'], rrd)
    with rr.server.Server(port=port, datasets={'e': [str(rrd)]}) as srv:
        ds = srv.client().get_dataset('e')
        sig = ds.filter_contents(['/signals/**']).reader(index=INDEX).to_arrow_table()
        t0 = times(sig)[0]
        grid = t0 + np.arange(int(row['success_s'] * FPS) + 2) / FPS
        cols = []
        for j in range(7):
            t, v = filled(sig, f'/signals/robot_state.q/{j}:Scalars:scalars')
            cols.append(v[last_at_or_before(t, grid)])
        t, v = filled(sig, '/signals/grip:Scalars:scalars')
        cols.append(v[last_at_or_before(t, grid)])
        state = np.stack(cols, axis=1).astype(np.float32)
        frames = {}
        for cam in CAMERAS:
            blob = ds.filter_contents([f'/{cam}']).reader(index=None).to_arrow_table()[f'/{cam}:AssetVideo:blob'][0]
            (ep / f'{cam}.mp4').write_bytes(np.asarray(blob.values.values, np.uint8).tobytes())
            refs = ds.filter_contents([f'/{cam}']).reader(index=INDEX).to_arrow_table()
            refs = refs.filter(refs[f'/{cam}:VideoFrameReference:timestamp'].is_valid())
            pts = np.array([v[0] for v in refs[f'/{cam}:VideoFrameReference:timestamp'].to_pylist()])
            order = np.argsort(pts)
            frame_t = times(refs)[order]
            frames[cam] = last_at_or_before(frame_t, grid)
    np.savez(ep / 'steps.npz', state=state[:-1], action=state[1:], **{f'frame.{c}': f[:-1] for c, f in frames.items()})
    rrd.unlink()
    meta = {
        'id': row['id'], 'task': row['values']['task']['text'], 'model': row['values']['model']['key'],
        'difficulty': row['values']['difficulty']['text'], 'success_s': row['success_s'], 'steps': len(state) - 1,
    }
    (ep / 'meta.json').write_text(json.dumps(meta))
    return f'{row["id"]} {meta["steps"]} steps {meta["model"]}: {meta["task"]}'


def main():
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument('--rows', type=Path, required=True)
    p.add_argument('--check_tasks', type=Path, required=True)
    p.add_argument('--out', type=Path, required=True)
    p.add_argument('--heldout', type=int, default=50)
    p.add_argument('--seed', type=int, default=0)
    p.add_argument('--limit', type=int, default=None)
    p.add_argument('--workers', type=int, default=4)
    args = p.parse_args()
    rows = json.loads(args.rows.read_text())['rows']
    chosen = [r for r in rows if r['values']['model']['key'] in MODELS and r['values']['result']['key'] == 'Success']
    check = sorted({line.split('\t')[1] for line in args.check_tasks.read_text().splitlines()[1:]})
    others = sorted({r['values']['task']['text'] for r in chosen} - set(check))
    heldout = sorted(random.Random(args.seed).sample(others, args.heldout))
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / 'heldout.json').write_text(json.dumps({'check': check, 'drawn': heldout, 'seed': args.seed}, indent=1))
    keep = set(check) | set(heldout)
    train = sorted((r for r in chosen if r['values']['task']['text'] not in keep), key=lambda r: r['id'])
    if args.limit is not None:
        train = train[: args.limit]
    print(f'{len(chosen)} chosen, {len(train)} for training, {len(keep)} tasks held out', flush=True)
    # rerun starts threads in the parent, and a forked child of a threaded parent hangs.
    with ProcessPoolExecutor(args.workers, mp_context=multiprocessing.get_context('spawn')) as pool:
        jobs = [pool.submit(extract, r, args.out, 9880 + i) for i, r in enumerate(train)]
        for n, job in enumerate(jobs, 1):
            print(f'{n}/{len(jobs)} {job.result()}', flush=True)


if __name__ == '__main__':
    main()

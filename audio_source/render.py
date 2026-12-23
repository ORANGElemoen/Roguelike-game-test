import json, os, sys, subprocess, zlib
import numpy as np, soundfile as sf
sys.path.insert(0, os.path.dirname(__file__))
import synth as S
from recipes import R
repo = sys.argv[1]; only = sys.argv[2:] 
q = json.load(open(os.path.join(repo, "documentation/asset_queue/cloud_sfx.json")))
tmp = "/tmp/sfx_wav"; os.makedirs(tmp, exist_ok=True)
missing = []
TARGET = {}
for l in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "placeholder_rms.txt")):
    k, r, pk = l.split()
    if r != 'none': TARGET[k] = float(r)

for it in q["items"]:
    key = it["key"]
    if key.startswith("ambience/"): continue
    if only and key not in only: continue
    if key not in R: missing.append(key); continue
    fn, peak = R[key]
    for v, path in enumerate(it["files"]):
        S.seed(zlib.crc32(("%s%d" % (key, v)).encode()))
        x = np.asarray(fn(v), dtype=float)
        x = np.nan_to_num(x)
        loops = it["loops"].lower().startswith("y")
        if not loops:
            x = S.fade(S.trim(x, 3e-4), 0.0005, 0.008)
        x = S.norm(x, 1.0)
        if key in TARGET:
            rms = np.sqrt(np.mean(x ** 2)) + 1e-9
            x = x * TARGET[key] / rms
        if np.max(np.abs(x)) > 0.95: x = S.norm(x, 0.95)
        wav = os.path.join(tmp, os.path.basename(path).replace(".ogg", ".wav"))
        sf.write(wav, x.astype(np.float32), S.SR, subtype="PCM_16")
        out = os.path.join(repo, path)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "6", out], check=True)
        print("%-34s %5.2fs" % (os.path.basename(out), len(x) / S.SR))
print("MISSING RECIPES:", missing)

import sys, glob, os, numpy as np, soundfile as sf, subprocess
import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
files = sorted(sys.argv[2:]); out = sys.argv[1]
cols = 6; rows = (len(files) + cols - 1) // cols
fig, axes = plt.subplots(rows, cols, figsize=(cols * 3.2, rows * 1.9))
for ax in axes.flat: ax.axis("off")
for ax, f in zip(axes.flat, files):
    wav = "/tmp/_s.wav"; subprocess.run(["ffmpeg","-y","-loglevel","error","-i",f,wav],check=True)
    x, sr = sf.read(wav)
    if x.ndim > 1: x = x.mean(1)
    ax.specgram(x + 1e-9, NFFT=512, Fs=sr, noverlap=384, cmap="magma", vmin=-110)
    ax.set_ylim(0, 12000); ax.set_title("%s  %.2fs  rms %.0f dB" % (os.path.basename(f)[:-4], len(x)/sr, 20*np.log10(np.sqrt(np.mean(x**2))+1e-9)), fontsize=7)
plt.tight_layout(); plt.savefig(out, dpi=70)

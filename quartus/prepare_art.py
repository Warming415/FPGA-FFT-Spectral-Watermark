from PIL import Image
import numpy as np
im = Image.open("emblem.png").convert("RGB").resize((384,384), Image.Resampling.LANCZOS)
# 16 antialiased shades from white to the supplied university blue.
ink = np.clip(np.rint((255 - np.asarray(im)[:,:,0].astype(float))*15/230),0,15).astype(int)
np.savetxt("detail.hex",ink.ravel(),fmt="%x")
np.savetxt("mask.txt",np.rint(np.rint(ink*13/15).reshape(64,6,64,6).mean((1,3))),fmt="%d")

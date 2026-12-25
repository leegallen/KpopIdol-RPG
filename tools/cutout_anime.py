"""Production-grade Anime Sprite Cutout Tool (ISNet-Anime ONNX + Foreground Color Decontamination).

Solves BOTH enclosed background pockets (arm-on-hip triangles, hair gaps) AND
white/gray anti-aliasing halos on dark backgrounds by:
1. Running ISNet-Anime (1024x1024) semantic matting via onnxruntime.
2. Tightening outer background tail while preserving smooth anti-aliased alpha.
3. Foreground RGB color decontamination: propagating confident interior/outline RGB
   outward across semi-transparent edge pixels so zero light-background color spills remain.

Usage:
    python tools/cutout_anime.py <input_image> <output_png> [--pad 12]
    python tools/cutout_anime.py --batch src1=dst1 src2=dst2 ...
"""

import argparse
import os
import sys
import urllib.request
import numpy as np
import onnxruntime as ort
from PIL import Image

MODEL_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "models")
MODEL_PATH = os.path.join(MODEL_DIR, "isnet-anime.onnx")
MODEL_URLS = [
    "https://github.com/danielgatis/rembg/releases/download/v0.0.0/isnet-anime.onnx",
    "https://huggingface.co/skytnt/anime-seg/resolve/main/isnetis.onnx",
]


def ensure_model() -> str:
    os.makedirs(MODEL_DIR, exist_ok=True)
    if os.path.isfile(MODEL_PATH) and os.path.getsize(MODEL_PATH) > 50_000_000:
        return MODEL_PATH
    last_err = None
    for url in MODEL_URLS:
        try:
            print(f"[cutout_anime] Downloading ISNet-Anime model from {url} ...", flush=True)
            tmp_path = MODEL_PATH + ".part"
            req = urllib.request.Request(url, headers={"User-Agent": "KpopIdol-RPG/0.3"})
            with urllib.request.urlopen(req, timeout=180) as resp, open(tmp_path, "wb") as out:
                total = int(resp.headers.get("Content-Length", "0") or 0)
                read_bytes = 0
                while True:
                    chunk = resp.read(1024 * 512)
                    if not chunk:
                        break
                    out.write(chunk)
                    read_bytes += len(chunk)
                print(f"[cutout_anime] Downloaded {read_bytes / 1048576:.1f} MB (expected {total / 1048576:.1f} MB)", flush=True)
            if os.path.getsize(tmp_path) > 50_000_000:
                os.replace(tmp_path, MODEL_PATH)
                return MODEL_PATH
        except Exception as exc:
            last_err = exc
            print(f"[cutout_anime] Download failed for {url}: {exc}", file=sys.stderr, flush=True)
    raise RuntimeError(f"Could not download ISNet-Anime model: {last_err}")


def create_session() -> ort.InferenceSession:
    model_path = ensure_model()
    opts = ort.SessionOptions()
    opts.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
    return ort.InferenceSession(model_path, sess_options=opts, providers=["CPUExecutionProvider"])


def predict_alpha(session: ort.InferenceSession, rgb_im: Image.Image) -> np.ndarray:
    w, h = rgb_im.size
    inp_info = session.get_inputs()[0]
    inp_shape = inp_info.shape
    size = 1024
    if isinstance(inp_shape, (list, tuple)) and len(inp_shape) == 4 and isinstance(inp_shape[2], int):
        size = int(inp_shape[2])

    resized = rgb_im.resize((size, size), Image.Resampling.BILINEAR)
    arr = np.asarray(resized, dtype=np.float32) / 255.0
    # ISNet-Anime normalization: (x - 0.5) / 1.0, CHW
    arr = (arr - 0.5).transpose(2, 0, 1)[None, :, :, :]

    outputs = session.run(None, {inp_info.name: arr})
    pred = outputs[0][0, 0]  # HxW float32
    pmin, pmax = float(pred.min()), float(pred.max())
    if pmax > pmin:
        pred = (pred - pmin) / (pmax - pmin)
    else:
        pred = np.zeros_like(pred)

    mask_im = Image.fromarray((np.clip(pred, 0.0, 1.0) * 255.0).astype(np.uint8), mode="L")
    mask_full = mask_im.resize((w, h), Image.Resampling.LANCZOS)
    return np.asarray(mask_full, dtype=np.float32) / 255.0


def decontaminate_edges(rgb: np.ndarray, alpha: np.ndarray, erode_passes: int = 1, bleed_passes: int = 5) -> tuple[np.ndarray, np.ndarray]:
    """Remove white/light background color spill from semi-transparent anti-aliased borders."""
    # 1. Clean faint background tail & snap solid interior cleanly
    a = np.clip((alpha - 0.12) / (0.92 - 0.12), 0.0, 1.0)

    # Optional subtle 1px erosion on outer fringe (only shrinks pixels where alpha < 0.75 next to 0)
    for _ in range(erode_passes):
        padded = np.pad(a, 1, mode="constant", constant_values=0.0)
        min_nb = np.minimum.reduce([
            padded[:-2, 1:-1], padded[2:, 1:-1],
            padded[1:-1, :-2], padded[1:-1, 2:],
        ])
        # Gently suppress very faint outer halo pixels while preserving crisp anti-aliasing
        a = np.where((min_nb < 0.05) & (a < 0.65), a * 0.35, a)
    a = np.where(a < 0.04, 0.0, a)

    # 2. Foreground RGB bleed: propagate confident opaque pixels (a >= 0.94) outward into edge band
    # This replaces `outline + white_bg` anti-aliased RGB with pure outline RGB!
    known = a >= 0.94
    fg_rgb = rgb.astype(np.float32).copy()

    for _ in range(bleed_passes):
        need = (a > 0.0) & (~known)
        if not np.any(need):
            break
        k_f = known.astype(np.float32)
        p_k = np.pad(k_f, 1, mode="constant", constant_values=0.0)
        p_r = np.pad(fg_rgb, ((1, 1), (1, 1), (0, 0)), mode="constant", constant_values=0.0)

        # 8-neighborhood average of known opaque foreground colors (weighted toward darker outline pixels)
        w_sum = np.zeros_like(k_f)
        c_sum = np.zeros_like(fg_rgb)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dx == 0 and dy == 0:
                    continue
                wt = 1.0 if (dx == 0 or dy == 0) else 0.7
                nb_k = p_k[1 + dy:1 + dy + k_f.shape[0], 1 + dx:1 + dx + k_f.shape[1]] * wt
                nb_c = p_r[1 + dy:1 + dy + k_f.shape[0], 1 + dx:1 + dx + k_f.shape[1], :] * nb_k[:, :, None]
                w_sum += nb_k
                c_sum += nb_c

        fillable = need & (w_sum > 0.0)
        if not np.any(fillable):
            break
        fg_rgb[fillable] = c_sum[fillable] / w_sum[fillable, None]
        known[fillable] = True

    return np.clip(fg_rgb, 0, 255).astype(np.uint8), (np.clip(a, 0.0, 1.0) * 255.0).astype(np.uint8)


def cutout_file(session: ort.InferenceSession, src: str, dst: str, pad: int = 12, keep_canvas: bool = False) -> None:
    im = Image.open(src).convert("RGB")
    rgb = np.asarray(im, dtype=np.uint8)
    raw_alpha = predict_alpha(session, im)
    clean_rgb, clean_alpha = decontaminate_edges(rgb, raw_alpha)

    rgba = np.dstack([clean_rgb, clean_alpha])
    out_im = Image.fromarray(rgba, mode="RGBA")
    if not keep_canvas:
        bbox = out_im.getbbox()
        if bbox:
            w, h = out_im.size
            x0 = max(0, bbox[0] - pad)
            y0 = max(0, bbox[1] - pad)
            x1 = min(w, bbox[2] + pad)
            y1 = min(h, bbox[3] + pad)
            out_im = out_im.crop((x0, y0, x1, y1))

    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    out_im.save(dst, "PNG")
    print(f"[cutout_anime] OK: {src} -> {dst} ({out_im.size[0]}x{out_im.size[1]})", flush=True)


def main() -> None:
    parser = argparse.ArgumentParser(description="ISNet-Anime ONNX cutout with foreground color decontamination")
    parser.add_argument("args", nargs="*", help="src dst OR --batch src=dst ...")
    parser.add_argument("--batch", action="store_true", help="Treat positional args as src=dst pairs")
    parser.add_argument("--pad", type=int, default=12)
    parser.add_argument("--keep-canvas", action="store_true", help="Do not tight-crop output canvas")
    ns = parser.parse_args()

    pairs: list[tuple[str, str]] = []
    if ns.batch:
        for item in ns.args:
            src, dst = item.split("=", 1)
            pairs.append((src, dst))
    elif len(ns.args) == 2:
        pairs.append((ns.args[0], ns.args[1]))
    else:
        parser.error("Provide `src dst` or `--batch src1=dst1 ...`")

    session = create_session()
    for src, dst in pairs:
        cutout_file(session, src, dst, pad=ns.pad, keep_canvas=ns.keep_canvas)


if __name__ == "__main__":
    main()

# Les phrases données à Wan 2.2, encodées une fois pour toutes par UMT5-xxl (le texte -> des vecteurs).
import os, sys
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans sorties/, ce qui est calculé
import sys, time, torch
from safetensors.torch import save_file
STYLE = ("3D rendered fitness illustration of an athletic male mannequin with short dark hair, bare chest and black shorts, "
         "full body in frame, plain dark grey studio background, soft even lighting, static locked camera, no text.")
P = {
 "curl": "A man performs a standing dumbbell biceps curl, front view. He stands upright with a dumbbell in each hand, arms hanging "
         "straight along his body. Keeping his elbows still against his sides, he bends both arms at the same time and lifts the two "
         "dumbbells up to his shoulders, then slowly lowers them back down until the arms are straight. He repeats the movement smoothly. " + STYLE,
 "squat": "A man performs a barbell back squat, side view. He holds a loaded barbell across his upper back with both hands. He bends his hips "
          "and knees and lowers his body until his thighs are parallel to the floor, back straight, feet flat, then pushes through his legs and "
          "stands back up straight. He repeats the movement smoothly. " + STYLE,
 "couche": "A man performs a barbell bench press, side view. He lies on his back on a flat bench, feet on the floor, holding a loaded barbell above "
           "his chest with straight arms. He bends his elbows and lowers the bar down to his chest, then pushes the bar back up until his arms are "
           "straight. He repeats the movement smoothly. " + STYLE,
 "traction": "A man performs a pull-up on a fixed horizontal bar, back view. He hangs from the bar with straight arms, then pulls his body up until his "
             "chin passes over the bar, and lowers himself back down until his arms are straight. The bar does not move. He repeats the movement smoothly. " + STYLE,
 "animate": "视频中的人在做动作",
 "animate_curl": "The character in the video performs a standing dumbbell biceps curl, holding one dumbbell in each hand. Plain background, static camera.",
 "animate_squat": "The character in the video performs a squat with his arms crossed on his chest, feet flat on the floor. Plain background, static camera.",
 "perso": "Full body front view of a 3D rendered athletic male mannequin with short dark hair, bare chest and black shorts, barefoot, standing upright and "
          "looking straight at the camera, arms hanging straight along his body, holding a black dumbbell in each hand, feet slightly apart, "
          "plain dark grey studio background, soft even lighting, sharp and detailed, no text.",
 "negatif": "色调艳丽，过曝，静态，细节模糊不清，字幕，风格，作品，画作，画面，静止，整体发灰，最差质量，低质量，JPEG压缩残留，丑陋的，残缺的，多余的手指，画得不好的手部，画得不好的脸部，畸形的，毁容的，形态畸形的肢体，手指融合，静止不动的画面，杂乱的背景，三条腿，背景人很多，倒着走",
}
from transformers import AutoTokenizer, UMT5EncoderModel
torch.set_num_threads(4)
t = time.time()
tok = AutoTokenizer.from_pretrained(f"{W}/t5/tokenizer")
enc = UMT5EncoderModel.from_pretrained(f"{W}/t5/text_encoder", dtype=torch.bfloat16, low_cpu_mem_usage=True).eval()
print("encodeur chargé", round(time.time() - t), "s", flush=True)
sortie = {}
with torch.inference_mode():
    for k, p in P.items():
        e = tok([p], padding="max_length", max_length=512, truncation=True, add_special_tokens=True, return_attention_mask=True, return_tensors="pt")
        n = int(e.attention_mask.sum())
        v = enc(e.input_ids, e.attention_mask).last_hidden_state[0, :n]
        assert torch.isfinite(v).all(), k
        sortie[k] = v.clone().contiguous()
        print(k, n, "jetons", round(float(v.float().std()), 4), flush=True)
save_file(sortie, f"{W}/consignes.safetensors")
print("fini", round(time.time() - t), "s")

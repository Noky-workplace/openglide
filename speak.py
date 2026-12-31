import json, os, sys, time, traceback
sys.path.insert(0, os.getcwd())
root=os.environ['ROOT']; out=root+'/voice'; os.makedirs(out, exist_ok=True)
from indextts.infer_v2_5 import IndexTTS2
tts=IndexTTS2(cfg_path="checkpoints/config.yaml", model_dir="checkpoints", use_bf16=False)
for i,l in enumerate(json.load(open(root+'/lines.json'))):
    if i%4 != int(os.environ['PART']): continue
    t=time.time(); tts.infer(spk_audio_prompt=root+'/ref.wav', text=l, lang="ZH", output_path=f"{out}/v{i}.wav"); print(i, round(time.time()-t), 's', flush=True)

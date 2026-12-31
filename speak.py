import json,os,time,torch,soundfile as sf
from qwen_tts import Qwen3TTSModel
torch.set_num_threads(4)
m=Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign",device_map="cpu",dtype=torch.float32)
R=os.environ["ROOT"]; job=json.load(open(R+"/lines.json")); v=os.environ["VOICE"]
for k in range(2):
    torch.manual_seed(k+1); a=time.time(); w,sr=m.generate_voice_design(text=job["text"],language="Chinese",instruct=job["style"][v]); sf.write(f"{R}/voice/{v}-{k}.wav",w[0],sr); print(v,k,round(time.time()-a),"s",flush=True)

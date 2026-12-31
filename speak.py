import json,os,time,torch,soundfile as sf
from qwen_tts import Qwen3TTSModel
torch.set_num_threads(4)
m=Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice",device_map="cpu",dtype=torch.float32)
R=os.environ["ROOT"]; job=json.load(open(R+"/lines.json")); v=os.environ["VOICE"]
for i,t in enumerate(job["lines"]):
    if i%int(os.environ.get("OF","1"))!=int(os.environ.get("PART","0")): continue
    a=time.time(); w,sr=m.generate_custom_voice(text=t,language="Chinese",speaker=v,instruct=job["style"][v]); sf.write(f"{R}/voice/{v}-{i}.wav",w[0],sr); print(v,i,round(time.time()-a),"s",flush=True)

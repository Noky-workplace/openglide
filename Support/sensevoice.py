"""Warm SenseVoice for OpenGlide: Mandarin, Cantonese and English, also mixed. The same pipe as parakeet.py.
Request: uint32 id, uint32 sample count, then float32 samples at 16 kHz mono. Answer: one JSON line.
Runs offline on the processor, saves nothing, and exits when OpenGlide closes the pipe."""
import json, re, struct, sys
out, sys.stdout = sys.stdout, sys.stderr   # library prints must not reach OpenGlide
import numpy as np
import sherpa_onnx

folder = sys.argv[1]
other = re.compile("[\u3040-\u30ff\uac00-\ud7af]")   # Kana and Hangul
ear = sherpa_onnx.OfflineRecognizer.from_sense_voice(model=folder + "/model.int8.onnx", tokens=folder + "/tokens.txt", num_threads=4, use_itn=True, language="auto")

def hear(samples):
    s = ear.create_stream()
    s.accept_waveform(16000, samples)
    ear.decode_stream(s)
    # It writes noise as one Korean or Japanese syllable. OpenGlide offers neither language with this model.
    return "" if s.result.lang in ("<|ko|>", "<|ja|>") or not any(c.isalnum() for c in s.result.text) or other.search(s.result.text) else s.result.text.strip()

def send(**row):
    out.write(json.dumps(row) + "\n"); out.flush()

hear(np.zeros(16000, np.float32))
send(ready=True)
pipe = sys.stdin.buffer
while len(head := pipe.read(8)) == 8:
    number, count = struct.unpack("<II", head)
    data = pipe.read(count * 4)
    if len(data) < count * 4: break
    try: send(id=number, text=hear(np.frombuffer(data, "<f4")))
    except Exception: send(id=number, error=True)

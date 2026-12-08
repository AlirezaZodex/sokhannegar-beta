import subprocess, sys, os
sys.path.insert(0, os.path.dirname(__file__))
from ass_reference import build, EFFECTS
W, H = 540, 960
segs = [{"start": 0.2, "end": 2.2, "text": "به SokhanNegar خوش آمدید"}, {"start": 2.4, "end": 4.4, "text": "Smart subtitles in seconds"}]
os.makedirs("/tmp/rt", exist_ok=True)
subprocess.run(["ffmpeg","-y","-loglevel","error","-f","lavfi","-i",f"testsrc2=s={W}x{H}:d=5:r=25","-f","lavfi","-i","sine=d=5","-shortest","-pix_fmt","yuv420p","/tmp/rt/in.mp4"],check=True)
ok=[]
for eff in EFFECTS:
    open(f"/tmp/rt/{eff}.ass","w",encoding="utf-8").write(build(segs,W,H,eff,speed=1.0))
    for ts,tag in ((1.6,"fa"),(3.9,"en")):
        r=subprocess.run(["ffmpeg","-y","-loglevel","error","-i","/tmp/rt/in.mp4","-ss",str(ts),"-vf",f"ass=/tmp/rt/{eff}.ass","-frames:v","1",f"/tmp/rt/{eff}_{tag}.png"],capture_output=True,text=True)
        ok.append((eff,tag,r.returncode==0 and os.path.exists(f"/tmp/rt/{eff}_{tag}.png"),r.stderr[:80]))
bad=[o for o in ok if not o[2]]
print("rendered",len(ok)-len(bad),"/",len(ok),"failures:",bad)
# full encode with a complex effect to confirm audio sync / output validity
r=subprocess.run(["ffmpeg","-y","-loglevel","error","-i","/tmp/rt/in.mp4","-vf","ass=/tmp/rt/hormozi.ass","-c:v","libx264","-preset","veryfast","-c:a","copy","/tmp/rt/out.mp4"],capture_output=True,text=True)
print("encode rc",r.returncode,r.stderr[:100])
p=subprocess.run(["ffprobe","-v","error","-show_entries","stream=codec_type,duration","-of","csv=p=0","/tmp/rt/out.mp4"],capture_output=True,text=True);print(p.stdout.strip())

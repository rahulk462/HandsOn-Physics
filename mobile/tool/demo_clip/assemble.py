import json, subprocess
d = json.load(open('frames.json'))
fr = d['frames']; t0 = fr[0]['t']
with open('concat.txt', 'w') as f:
    for a, b in zip(fr, fr[1:] + [{'t': fr[-1]['t'] + 0.5}]):
        f.write(f"file '{a['name']}'\nduration {max(b['t'] - a['t'], 0.001):.4f}\n")
    f.write(f"file '{fr[-1]['name']}'\n")
marks = {m['label']: round(m['t'] - t0, 2) for m in d['marks']}
json.dump(marks, open('marks.json', 'w'))
print(marks, 'total', fr[-1]['t'] - t0)
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', 'concat.txt', '-vf', 'fps=30,format=yuv420p', '-c:v', 'libx264', '-crf', '18', 'raw.mp4'], check=True)

import json, plistlib, struct, zipfile, pathlib
root=pathlib.Path(__file__).resolve().parents[1]
out=root/'.build/Windows/PetCursor'
assets=root/'Sources/PetCursor/Sprites/Preview'
clips=json.loads((assets/'clips.json').read_bytes())
assert len(clips)==16
frames=[]
for coat in ['black','orange']:
    for clip in clips:
        for d in range(8):
            images=plistlib.loads((assets/f"{coat}-{clip['name']}-{d}.plist").read_bytes())['frames']
            assert len(images)==clip['count'] and all(i.startswith(b'\x89PNG') for i in images)
            frames.extend(images)
with (out/'PetCursor.dat').open('wb') as f:
    f.write(b'PET1')
    for c in clips: f.write(struct.pack('<If',c['count'],c['duration']))
    offset=132+4*(len(frames)+1)
    for image in frames:
        f.write(struct.pack('<I',offset))
        offset+=len(image)
    f.write(struct.pack('<I',offset))
    for image in frames:f.write(image)
exe=(out/'PetCursor.exe').read_bytes()
assert exe[:2]==b'MZ' and exe[struct.unpack_from('<I',exe,60)[0]:][:6]==b'PE\0\0d\x86'
with zipfile.ZipFile(out.parent/'PetCursor-Windows-x64.zip','w',zipfile.ZIP_DEFLATED,compresslevel=2) as z:
    for name in ('PetCursor.exe','PetCursor.dat'):z.write(out/name,'PetCursor/'+name)
print(len(frames),'frames')

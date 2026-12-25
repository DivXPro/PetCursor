import json, struct, zipfile, pathlib
root=pathlib.Path(__file__).resolve().parents[1]
out=root/'.build/Windows/PetCursor'
assets=root/'Sources/PetCursor/Sprites/Preview'
clips=json.loads((assets/'clips.json').read_bytes())
assert len(clips)==16
rig=(root/'Windows/rig.bin').read_bytes()
frog=(root/'Windows/frog.png').read_bytes()
with (out/'PetCursor.dat').open('wb') as f:
    f.write(b'RIG1')
    for c in clips: f.write(struct.pack('<If',c['count'],c['duration']))
    f.write(rig)
    f.write(struct.pack('<I',len(frog)))
    f.write(frog)
exe=(out/'PetCursor.exe').read_bytes()
assert exe[:2]==b'MZ' and exe[struct.unpack_from('<I',exe,60)[0]:][:6]==b'PE\0\0d\x86'
with zipfile.ZipFile(out.parent/'PetCursor-Windows-x64.zip','w',zipfile.ZIP_DEFLATED,compresslevel=9) as z:
    for name in ('PetCursor.exe','PetCursor.dat'):z.write(out/name,'PetCursor/'+name)

import pathlib, subprocess, wave
out=pathlib.Path('.build/win')
out.mkdir(parents=True,exist_ok=True)
with (out/'sounds.inc').open('w') as rc:
    for i,name in enumerate(['pat','meow1','roll','fall','purr','drop'],101):
        src=pathlib.Path('Sources/PetCursor/Sprites/Preview')/(name+'.mp3')
        dest=out/(name+'.wav')
        filters='volume=0.32'
        if name=='purr': filters+=',atrim=end=2.6,afade=t=out:st=2.3:d=0.3'
        subprocess.run(['ffmpeg','-v','error','-y','-i',str(src),'-af',filters,'-ar','44100','-ac','1','-c:a','pcm_s16le',str(dest)],check=True)
        with wave.open(str(dest)) as f:
            assert f.getsampwidth()==2 and f.getnframes()>4000 and any(f.readframes(f.getnframes()))
        payload=dest.read_bytes()
        rc.write(f'static const char sound{i}[] =\n')
        for pos in range(0,len(payload),64):
            rc.write('"'+''.join(f'\\x{b:02x}' for b in payload[pos:pos+64])+'"\n')
        rc.write(';\n')
    rc.write('static const char* samples[]={sound101,sound102,sound103,sound104,sound105,sound106};\n')

version=pathlib.Path("VERSION").read_text().strip()
command=subprocess.list2cmdline(["powershell.exe","-NoProfile","-NonInteractive","-Command",pathlib.Path("Windows/update.ps1").read_text()])
(out/"version.inc").write_text('constexpr wchar_t version[]=L"'+version+'";\nwchar_t command[]=LR"PS('+command+')PS";\n')

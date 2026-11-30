from pathlib import Path
import hashlib, json, shutil, subprocess, zipfile
ROOT=Path(__file__).resolve().parents[1]
release=ROOT/'release'; release.mkdir(exist_ok=True)
exe=ROOT/'build/windows/GreyCrown.exe'
assert exe.is_file(), 'Export the Windows executable first'
docs=['START_HERE.md','README.md','CREDITS.md','LICENSE','GDD.md','STORY.md','DECISIONS.md','PROGRESS.md','ACCEPTANCE.md','ASSETS.md','ARCHITECTURE.md']
windows=release/'GreyCrown-Windows-x64-candidate.zip'
with zipfile.ZipFile(windows,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
    z.write(exe,'GreyCrown/GreyCrown.exe')
    for name in docs:z.write(ROOT/name,'GreyCrown/'+name)
    z.write(ROOT/'assets/fonts/OFL.txt','GreyCrown/OFL.txt')
    reports=['core_report.txt','flow_report.txt','story_report.json','font_report.json','assets_report.json','input_report.json','cpu_profile.json']
    for name in reports:
        p=ROOT/'tests'/name
        if p.is_file():z.write(p,'GreyCrown/verification/'+name)
    for name in ['release-visual.log','release-vulkan.log']:
        p=ROOT/'tests'/name
        if p.is_file():z.write(p,'GreyCrown/verification/'+name)
    for name in ['RENDER_DIAGNOSTICS.md','acceptance-map.md']:
        z.write(ROOT/'tests'/name,'GreyCrown/verification/'+name)
    for p in (ROOT/'tests/screenshots').glob('*.png'):z.write(p,'GreyCrown/screenshots/'+p.name)
source=release/'GreyCrown-Source.zip'
tracked=subprocess.check_output(['git','ls-files','-z'],cwd=ROOT).decode().split('\0')
with zipfile.ZipFile(source,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
    for name in tracked:
        if not name or name.startswith('.claude/') or name.startswith('codex-image-test-20261129/'):continue
        p=ROOT/name
        if p.is_file():z.write(p,'GreyCrown-Source/'+name)
report={}
for p in [windows,source,exe]:
    report[p.name]={'bytes':p.stat().st_size,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()}
(release/'SHA256.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps(report,indent=2))

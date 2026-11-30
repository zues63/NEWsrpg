from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools import subset
import re, json, shutil
ROOT=Path(__file__).resolve().parents[1]
source=ROOT/'downloads/noto-source/NotoSansCJKsc-Regular.otf'
text=''.join(chr(x) for x in range(32,127))+'←→↑↓◆◇·—×＋－％★☆♥◎○●□■：，。！？「」【】（）'
for folder in [ROOT/'game',ROOT/'assets',ROOT/'features']:
    for p in folder.rglob('*'):
        if p.suffix in ['.gd','.json','.md']:
            text+=p.read_text(encoding='utf-8')
text+=(ROOT/'GDD.md').read_text(encoding='utf-8')
font=TTFont(source); cmap=font.getBestCmap()
required={ord(c) for c in text if '一'<=c<='鿿'}
missing=sorted(required-set(cmap))
assert not missing, ''.join(map(chr,missing))
options=subset.Options(); options.name_IDs=['*']; options.name_legacy=True; options.name_languages=['*']
sub=subset.Subsetter(options=options); sub.populate(unicodes=set(map(ord,text))&set(cmap)); sub.subset(font)
out=ROOT/'assets/fonts'; out.mkdir(parents=True,exist_ok=True); font.save(out/'grey-crown.otf')
shutil.copy2(ROOT/'downloads/noto-source/LICENSE.txt',out/'OFL.txt')
check=TTFont(out/'grey-crown.otf').getBestCmap(); assert required.issubset(check)
(ROOT/'tests/font_report.json').write_text(json.dumps({'chinese_characters':len(required),'missing':missing,'subset_bytes':(out/'grey-crown.otf').stat().st_size},indent=2),encoding='utf-8')
print('Chinese glyphs verified:',len(required))

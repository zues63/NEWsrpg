from pathlib import Path
from hashlib import sha256
import json, re
ROOT=Path(__file__).resolve().parents[1]
s=(ROOT/'STORY.md').read_text(encoding='utf-8')
cast = {
    '旁白': ('narrator', ''),
    '艾伦': ('shen', 'shen'), '罗兰': ('lu', 'lu'), '莉娅': ('tang', 'tang'),
    '伊莱亚斯': ('wen', 'wen'), '塞德里克': ('chi', 'chi'), '芬恩': ('ruan', 'ruan'),
    '阿尔德里克': ('su', 'su'), '希尔维娅': ('ye', 'ye'), '赫伯特': ('pei', 'pei'),
    '奥雷利乌斯': ('qi', 'qi'), '收债队长': ('captain', 'captain'),
    '托马斯': ('thomas', 'civilian'), '港卫队长': ('harbor_captain', 'knight'),
    '玛莎大婶': ('civilian_0', 'civilian'), '维萨债官': ('visa_officer', 'civilian'),
}
emotions = {'正常': 'normal', '愤怒': 'angry', '悲伤': 'sad'}

def split_dialogue_chunks(text: str, max_chars: int = 42) -> list[str]:
    """将过长台词按自然标点拆成每屏 1~2 行（约 25~42 字）的短句，减轻阅读压迫感。"""
    text = text.strip()
    if len(text) <= max_chars:
        return [text]
    sentences = [p.strip() for p in re.findall(r'[^。！？；]+[。！？；]?[”’」』）】]?', text) if p.strip()]
    chunks: list[str] = []
    buf = ''
    for sent in sentences:
        if len(sent) > max_chars + 12:
            if buf:
                chunks.append(buf)
                buf = ''
            clauses = [c.strip() for c in re.findall(r'[^，、]+[，、]?', sent) if c.strip()]
            sub = ''
            for cl in clauses:
                if sub and len(sub) + len(cl) > max_chars:
                    chunks.append(sub)
                    sub = cl
                else:
                    sub += cl
            if sub:
                chunks.append(sub)
            continue
        if buf and len(buf) + len(sent) > max_chars:
            chunks.append(buf)
            buf = sent
        else:
            buf += sent
    if buf:
        chunks.append(buf)
    return chunks or [text]

scenes={}
for section in re.split(r'^## ',s,flags=re.M)[1:]:
    if not section.startswith('scene: '):
        continue
    heading,body=section.split('\n',1)
    name=heading.removeprefix('scene: ').strip()
    if name in scenes:
        raise ValueError(f'Duplicate scene: {name}')
    lines=[]; meta=''; condition='always'
    seen = set()
    for line in body.splitlines():
        if line.startswith('<!-- if:'):
            cond=re.fullmatch(r'<!-- if: (recruited|not_recruited|always) -->',line)
            if not cond:
                raise ValueError(f'{name}: unknown condition {line!r}')
            condition=cond.group(1)
        if line.startswith('**地点**'): meta=line
        m=re.match(r'^([^：*#|]{1,12})：(.+)$',line)
        if m:
            speaker,text=m.groups()
            if speaker not in cast:
                raise ValueError(f'{name}: unknown speaker {speaker!r}')
            speaker_id, portrait_id = cast[speaker]
            if speaker_id == 'ruan' and condition != 'recruited':
                raise ValueError(f'{name}: Finn must be gated by recruited')
            direction = re.search(re.escape(speaker) + r'(正常|愤怒|悲伤)(?:转(正常|愤怒|悲伤))?', meta.partition('**表情**：')[2])
            mood = emotions[direction[2] if direction[2] and speaker in seen else direction[1]] if direction else 'normal'
            for chunk in split_dialogue_chunks(text):
                digest = sha256(f'{speaker_id}\n{condition}\n{chunk}'.encode()).hexdigest()[:12]
                lines.append({'id': f'{name}_{len(lines):03}_{digest}', 'speaker': speaker,
                              'speaker_id': speaker_id, 'portrait_id': portrait_id,
                              'emotion': mood, 'text': chunk, 'condition': condition})
            seen.add(speaker)
    location = meta.removeprefix('**地点**：').split(' **', 1)[0]
    scenes[name]={'meta':meta,'location':location,'lines':lines}
required='prologue pre1 event1 post1 pre2 event2 post2 pre3 choice order3 chaos3 event3 post3order post3chaos pre4order pre4chaos event4order event4chaos post4 pre5 event5 post5 endingOrder endingChaos'.split()
assert list(scenes) == required and all(scene['lines'] for scene in scenes.values())
base='prologue pre1 event1 post1 pre2 event2 post2 pre3 choice event3 post4 pre5 event5 post5'.split()
counts={}
for route in ['order','chaos']:
    seq=base+[route+'3','post3'+route,'pre4'+route,'event4'+route,'ending'+route.title()]
    for recruited in [True,False]:
        count=sum(len(re.findall(r'[一-鿿]',ln['text'])) for k in seq if k!='event3' or recruited for ln in scenes[k]['lines'] if ln['condition']=='always' or (ln['condition']=='recruited')==recruited)
        counts[route+('_recruited' if recruited else '_without_recruit')]=count
        assert count>=7000,(route,recruited,count)
(ROOT/'assets').mkdir(exist_ok=True)
(ROOT/'assets/story.json').write_text(json.dumps(scenes,ensure_ascii=False,indent=2),encoding='utf-8')
(ROOT/'tests').mkdir(exist_ok=True)
(ROOT/'tests/story_report.json').write_text(json.dumps({'scenes':len(scenes),'lines':sum(len(v['lines']) for v in scenes.values()),'route_hanzi':counts,'minutes_at_300_hanzi_per_minute':{k:round(v/300,1) for k,v in counts.items()}},ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(counts,ensure_ascii=False))

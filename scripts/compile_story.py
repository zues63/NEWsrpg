from pathlib import Path
import json, re
ROOT=Path(__file__).resolve().parents[1]
s=(ROOT/'STORY.md').read_text(encoding='utf-8')
scenes={}
for section in re.split(r'^## scene: ',s,flags=re.M)[1:]:
    name,body=section.split('\n',1)
    lines=[]; meta=''; condition='always'
    for line in body.splitlines():
        cond=re.match(r'<!-- if: (recruited|not_recruited|always) -->',line)
        if cond: condition=cond.group(1)
        if line.startswith('**地点**'): meta=line
        m=re.match(r'^([^：*#|]{1,12})：(.+)$',line)
        if m:
            speaker,text=m.groups()
            lines.append({'id':f'{name}_{len(lines):03}', 'speaker':speaker,'text':text,'condition':condition})
    scenes[name.strip()]={'meta':meta,'lines':lines}
required='prologue pre1 event1 post1 pre2 event2 post2 pre3 choice order3 chaos3 event3 post3order post3chaos pre4order pre4chaos event4order event4chaos post4 pre5 event5 post5 endingOrder endingChaos'.split()
assert all(x in scenes and scenes[x]['lines'] for x in required)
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

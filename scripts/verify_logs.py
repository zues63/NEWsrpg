from pathlib import Path
import json, re
ROOT=Path(__file__).resolve().parents[1]
logs=['core-final','flow','ui','layout','audio','resources','invalid_save','story_conditions','failure_flow','route_configurations','settings-read','release_smoke']
report={'checks':{},'all_clean':True,'scope':'功能与headless测试汇总；不包含GPU渲染验收，不能据此声称最终图形验收通过'}
for name in logs:
    p=ROOT/'tests'/f'{name}.log'
    text=p.read_text(encoding='utf-8') if p.exists() else ''
    errors=re.findall(r'^.*(?:SCRIPT ERROR|SHADER ERROR|^ERROR:|FAILURES=[1-9]|errors=[1-9]|failed=[1-9]).*$',text,re.M)
    report['checks'][name]={'exists':p.exists(),'errors':errors,'summary':[s for s in text.splitlines() if 'RESULT' in s or '_OK' in s][-3:]}
    if errors or not p.exists():report['all_clean']=False
(ROOT/'tests/verification-summary.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(report,ensure_ascii=False,indent=2))
raise SystemExit(0 if report['all_clean'] else 1)

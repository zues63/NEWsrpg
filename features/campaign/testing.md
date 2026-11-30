# 战役测试

- [x] 24场景存在、每路线至少7000正文汉字(scripts/compile_story.py，tests/story_report.json)
- [x] 条件招募四路径分别计数(秩序12151/11022；混沌12240/11103，招募/未招募)
- [x] 真实新游戏到两个结局、每战保存读档后继续(tests/test_flow.gd，tests/flow_report.txt，普通合法动作)
- [x] route改变离队、新同伴、雪堡对手和结局(tests/test_core.gd test_campaigns)
- [x] 第三战未选择路线仍能预览进入选择页(tests/test_ui.gd)
- [x] 演出实际位移、旋转、临时演员清理，逻辑坐标不变(tests/view_smoke.gd)
- [x] 中文字体cmap覆盖且Godot Font.has_char确认(scripts/build_font.py；tests/test_resources.gd)
- [ ] 真人阅读与情感节奏评价(36.7–40.8分钟是300汉字/分钟推算，不是真人实测)

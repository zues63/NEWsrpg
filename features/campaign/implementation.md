# 战役实现

STORY.md是唯一正文源，scripts/compile_story.py编译24个scene至assets/story.json。line.condition为always/recruited/not_recruited，播放和统计采用同一条件。main.gd执行序章/地图/章节/战前/编队/战斗/战后/营地/结局状态；第三章独立choice调用Core.choose_route，不能靠跳台词自动选择。

战中事件与Core.flags对应：event1三次己方行动、event2五次、event3仅实际说服成功、event4第12总行动增援、event5第一阶段血量归零。场景里演员独立stage位置迈步转向，camera平滑移动，头像按元信息换表情，台词推进/自动/已读跳过与记录可用。end_cinematic恢复规则坐标不改战斗。

主地图game/world_map.gd绘制王国地形轮廓、水系、山脊与五个节点并支持当前地点点击。原文西北撤离格更正为规则的南侧出口；正文故事内容不变。未招募不软锁，后续阮渡台词过滤，最短路线仍超过7000汉字。

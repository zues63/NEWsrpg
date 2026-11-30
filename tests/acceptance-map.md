# 发布验收映射

本文件补充ACCEPTANCE.md，指出用户要求与可执行证明的对应，避免把设计文档当实现证据。

|用户要求|代码|验证|
|---|---|---|
|真实3D高度/像素广告牌|game/view.gd|view_smoke + GPU截图|
|四方向六动画|assets/sprites与view图集播放|assets_report内96帧、颜色、透明检查|
|景深/Bloom/光照/阴影/SSAO/体积光/天气/水/LUT|view + shaders|实际Forward+截图，非headless推测|
|11地形/跳跃/弓高差射线|data.make_map / core._paths / line_of_sight|test_paths与action_range断言|
|WT/朝向/元素/阵营/天气/卡/回溯|Core|test_formula/actions/wt_rewind/edges|
|8职业32主动与被动|GameData.CLASSES/SKILLS|test_data|
|经验/点数/技能/装备/商店/转职|Core成长函数|test_progression/edges，camp UI页签|
|说服与倒地/永久阵亡|perform_action/_advance|实际战役招募、三难度可选角色死亡断言|
|3种AI/治疗/高地/侧背|Core.ai_turn|合法动作四战役、范围合法性|
|大地图/营地/人物志|main + world_map|UI回归、截图|
|完整剧本和两个结局|STORY→story.json→main|四条件路径计数、test_flow实际推进|
|10角色至少6可操作|CHARACTERS/入队逻辑|路线同伴、迟墨、阮渡入队断言|
|5关至少3目标/增援/两阶段|Core目标与事件|test_campaigns/outcomes，test_failure_flow|
|8音乐25+音效|assets/audio/audio.gd|40文件无削波、audio playback tests|
|独立标题/暂停/设置/CRT|main + crt shader|UI、layout、settings跨进程、GPU四档|
|三槽和自动档/分支保存|Saves|roundtrip、backup、future拒绝、数字槽|
|全部中文无缺字|font compiler/OTF|fontTools cmap与Godot.has_char|
|许可合规|CREDITS/OFL/引擎法律页|来源清单，不使用商业拆包资产|
|可运行Windows成品|export_presets/GreyCrown.exe|实际导出、release smoke；最终图形日志见PROGRESS|

未证明项目：困难全战役、真人首次耗时和主观美术/音乐评价、不同显卡长期稳定、手柄。原生渲染报错追踪必须以最后实跑日志为准，不根据某次孤立干净运行宣称根治。

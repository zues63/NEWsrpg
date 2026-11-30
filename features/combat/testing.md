# 立体战斗测试

- [x] 公式、方向、元素、天气、预览与伤害来源一致(tests/test_core.gd test_formula/test_actions，实际Godot运行)
- [x] 高度与跳跃、障碍射线、所有地图骑士jump1连通(tests/test_core.gd test_paths)
- [x] WT排序、行动代价、回溯随机状态与次数(tests/test_core.gd test_wt_rewind/test_edges)
- [x] 三种目标、倒地复生、两阶段首领、招募和卡片(tests/test_core.gd test_outcomes/test_actions/test_campaigns)
- [x] 简单与普通两路线合法动作五关胜利(tests/core_report.txt，最新断言数量见报告，0失败；没有强制胜利)
- [x] GPU五关与CRT实际截图(tests/screenshots，Windows RTX4060 Laptop，Vulkan Forward+)
- [ ] 困难完整战役胜利(仅有困难属性、伤害、失败和回溯测试，未完成整战役体验)
- [ ] 首次玩家每关10–20分钟(设计目标，未进行真人计时试玩)

测试runner故意失败模式--verify-failure实际返回exit1，非假绿。零错误headless不足以证明GPU无错误；切换场景渲染资源问题单独在PROGRESS追踪。

# 立体战斗实现

`game/data.gd`定义地形、职业技能、五关及地图；`game/core.gd`是纯Dictionary规则，static入口和返回形状见ARCHITECTURE。`game/view.gd`负责Sprite3D、真实高度方块、灯光、SSAO、SSR、体积光、逐关LUT、粒子与动画，不修改规则坐标。

`Core.preview`是实际攻击和预测的唯一来源；`action_range`复用preview。Core.reachable用Dijkstra并按高度/跳跃、地形花费与占格过滤。ready_at绝对时间排序，稳定id打破同值。snapshot保留完整状态及rng但不返还rewinds_left。AI枚举合法位置/技能/目标，防守/护卫限制区域。

相对初版调参：难度最终系数和雪堡主阶部署见DECISIONS D-009。地图已有8种以上地形，雨/雪影响战斗。永久阵亡规则区分故事关键角色撤退与非关键单位；可选同伴阮渡不属于主线必需角色，普通/困难倒地计时耗尽会永久阵亡，后续条件台词不再播放；简单全部撤退。

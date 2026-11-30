# 成长系统实现

GameData.CLASSES八职业各四主动与一被动；SKILLS定义技能解释字段。Core.stats每次由模板、成长、自由点、装备和临时状态派生。grant_xp按职业成长并给自由点/技能点；allocate/reset_points、learn_skill/reset_skills、change_class与equip_item都检查消耗和适配，转职返还不兼容装备。

main.gd营地Control面板真实调用规则方法，未学习技能灰显；商店按章节tier解锁。set_deployed检查主角与上限，离队/死亡角色不参与出战。Saves负责版本化JSON、三个手动槽和auto、备份恢复与错误提示；user://不写安装目录。DisplayServer/AudioServer和全屏shader应用持久设置。

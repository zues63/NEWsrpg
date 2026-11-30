# Godot 实现接口约定

## 分层（D-008取代网页草案）

Godot 4.7.2 / GDScript / Forward+，Windows x86_64。无C#运行依赖。纯规则数据与Node视图分离。所有Dictionary值显式声明类型，不对Variant用:=推导。

- `game/data.gd` class_name GameData extends RefCounted：常量TERRAINS/CLASSES/CHARACTERS/SKILLS/ITEMS/LEVELS。
- `game/core.gd` class_name Core extends RefCounted：全部static方法，new_campaign(difficulty:String)、create_battle(campaign:Dictionary,index:int)、active_unit(b)、reachable(b,u)、preview(b,u,target,skill_id)、move_unit(b,u,x,z)、perform_action(b,u,target,skill_id)、end_turn(b,facing)、ai_turn(b)、rewind(b,steps=1)、outcome(b)、finish_battle(c,b)、choose_route(c,route)、stats(u)、grant_xp(u,amount)、change_class(c,id,class_id)、equip_item(c,id,item_id)、learn_skill(c,id,skill_id)、allocate(c,id,stat)、buy(c,item_id)、reset_points(c,id)。
- `game/save.gd` class_name Saves：static save_slot(slot:String,c:Dictionary)->bool、load_slot(slot)->Dictionary、save_settings(dict)、load_settings()->Dictionary。user://原子tmp+bak，版本校验。
- `game/view.gd` class_name BattleView extends Node3D：set_battle(b)、sync(b)、highlight(cells:Dictionary)、select_unit(u)、trajectory(a,t,valid)、effect(events:Array)、rotate_camera(dir:int)、zoom_camera(delta:float)、focus_tile(x,z)、apply_settings(s)、cinematic(char_id,emotion,index)。信号tile_clicked(x:int,z:int)、tile_hovered(x:int,z:int)。
- `game/audio.gd` class_name GameAudio extends Node：music(id)、sfx(id)、apply_settings(s)、duck(bool)。
- `game/world_map.gd`：Control绘制地理轮廓、水系、山脊与五个可达节点。
- `game/main.gd` extends Node：游戏流程、Control UI、剧情演出、营地、设置；规则更新后刷新HUD，不每帧重建。
- `assets/story.json`：STORY.md编译出的scene字典，每个scene含meta:String和lines:Array[{speaker,text,id}]。

## 固定数据协议

字段使用snake_case。格子`{x,z,h,type,obstacle}`。map`{width,height,tiles:Array[Dictionary],theme,weather}`，tiles按z*width+x排列。

unit`{id,char_id,name,class_id,team:'player'|'enemy'|'neutral',x,z,facing:0北/1东/2南/3西,level,base:{str,vit,int,spi,dex,agi},growth:{...},allocated:{...},hp,mp,xp,points,sp,skills:{id:rank},equipment:{weapon,armor,accessory},ready_at,status:{},down:0,removed:false,moved:false,acted:false,element,alignment,ai,boss:false,recruitable:false}`。stats返回六属性以及hp/mp/move/jump/power/defense/weight/range的最大/派生值，hp代表maxHP，mp代表maxMP。

battle`{level_index,map,units,active_id,time,turn,player_turns,rng,history:[],rewinds_left,cards:[],log:[],events:[],flags:{},goal:{},outcome:''}`。campaign`{version:1,chapter:0,route:'',difficulty:'easy'|'normal'|'hard',roster:[],deployed:[],inventory:{},gold,flags:{},read:[],log:[],phase:'world'}`。

reachable返回Dictionary，key字符串`x,z`，值`{x,z,cost,path:[{x,z}]}`。preview返回`{valid,reason,hit,damage,heal,kill,range,critical,element}`，非法也要包含这些字段以便UI。动作返回`{ok,reason,events:[]}`。events元素`{type:'move'|'attack'|'cast'|'hit'|'heal'|'down'|'card'|'recruit'|'level'|'phase',actor:id,target:id,amount:int,element:String}`。end_turn内部推进至下一个有效单位，自动处理倒地计数与MP回复；outcome返回空字符串/victory/defeat。ai_turn只执行当前单位一个完整行动（包括end_turn），可用于敌人和自动测试我方。

GameData.CLASSES[class_id]至少含name,base,growth,move,jump,delay,skills:Array[String],weapons:Array[String],armors:Array[String],passive:String。CHARACTERS[char_id]至少含name,class_id,element,alignment,age,bio。SKILLS至少含name,mp,range,power,type,element；普通攻击id='attack'、说服='persuade'、药='potion'、复苏药='revive_item'。ITEMS至少name,slot,kind,power,defense,weight,price,tier,bonus。LEVELS每项至少name,subtitle,objective,width,height,theme,weather。

## 资源协议

`res://assets/sprites/{char_id或class_id}.png`：768×192（32×48单帧，24列、4行；idle/walk/attack/cast/hit/down各4列，行北东南西）。头像`res://assets/portraits/{char_id}-{normal|angry|sad}.png`96×96。纹理`res://assets/tiles/{type}.png`32×32。音乐`res://assets/audio/{title|world|story|tension|battle|boss|victory|defeat}.wav`，SFX `res://assets/audio/sfx_{id}.wav`。字体`res://assets/fonts/grey-crown.otf`（子集）与OFL许可证。

追加公共API：Core.action_range复用preview计算精确范围；Core.lower_difficulty更新战斗及回溯历史；Core.set_deployed、reset_skills；BattleView.end_cinematic恢复镜头和舞台位置；Saves.last_error/used_backup告知恢复情况。Settings入口做类型与范围规范化，防坏配置导致索引错误。

## 验证

Godot --headless --import；规则tests/test_core.gd；实际图形运行自动截屏（RenderingServer.frame_post_draw后读取viewport）；脚本化UI输入/场景路径测试；release exe本身启动测试。运行日志SCRIPT ERROR与ERROR都需检查，退出码0不足以证明成功。调试入口仅--debug-game命令行显示，--autotest做自动演出和截图，不写正式存档。所有功能同一个项目交付，子代理只负责明确不重叠文件，不创建独立分支。

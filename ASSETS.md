# 资产制作清单与风格锁定

所有原创资产采用代码可重建管线；没有商业游戏拆包资源。最终构建前逐项自动验证，状态由生成结果更新，不把清单当完成证明。

## 画面技术框架

- Godot 4.7.2 Forward+，正交45°俯视，单位格1米，高度0.38米；Sprite3D角色立在格面中心，脚底为锚点。Blender 5.2.2后台生成建筑/道具glTF。
- 角色32×48，每向六状态，每状态4帧；合图768×192（横向24帧、纵向4方向）。PNG RGBA，nearest，无mipmap。
- 10位角色加8职业外观。角色：shen/lu/tang/wen/chi/ruan/su/ye/pei/qi。职业：swordsman/knight/archer/mage/cleric/rogue/oath/star。
- 头像96×96，normal/angry/sad三张。暗蓝轮廓、主色衣装、眼眉与姿态变化，不仅改底色。
- 地表32×32：grass/road/stone/forest/shallow/deep/swamp/sand/snow/wood/roof。草纤维、石缝、水波、泥点、沙纹、雪斑、木纹、瓦片必须有不同纹理节奏。
- 原创调色板：#111c2c #28394b #8ca9a3 #d4b079 #d5714d #ede2c8，并使用有限深浅阶；角色依身份配锈红、松绿、绀蓝、象牙、紫灰。
- 几何资产：码头桩、船、帆、仓库、屋顶、木桥、低墙、城垛、台阶、松树、阔叶树、旗帜、火盆、神殿柱、祭坛、战利品箱。运行时代码生成并提供真正材质/灯光。
- 特效：尘埃/落叶/萤火/雪/雨；斩击弧/箭矢弹道/六元素法术/治疗环/卡片漂浮/选中轮廓；水流法线与反射；每关独立色彩映射表。

## 音乐（原创，无第三方旋律）

|id|名|用途|音乐角色|
|---|---|---|---|
|title|灰冠序曲|标题|低弦+独笛+疏鼓|
|world|山河纸图|大地图|拨弦与中音弦，缓行|
|story|围炉旧事|营地与日常对白|短笛与柔和拨弦|
|tension|无声账册|紧张/悲伤/选择|暗调弦乐与单音钟|
|battle|余烬行军|普通战斗|低鼓+分解弦乐+号角|
|boss|空王座|首领|不协和持续音与强鼓|
|victory|归帆|胜利|上行弦与笛呼应|
|defeat|灯灭|失败|下行弦与空拍|

每首至少完整8小节循环（音乐生成器记录BPM和长度）；原始合成限制峰值，消除DC与端点点击，输出WAV。用峰值与RMS检查，不仅以文件名计数。

## 音效（至少25）

cursor、confirm、cancel、menu、stepGrass、stepStone、stepWater、sword、arrow、fire、water、wind、earth、light、dark、heal、critical、dodge、down、level、card、persuadeOk、persuadeNo、victory、defeat、shield、revive、rain、snow、bell、page、coin。

## 字体与第三方

Noto Sans SC（Google/Noto，OFL 1.1）作为主字体，构建中从完整源字体扫描所有实际中文文本，输出子集OTF并保留版权。Godot及运行时依赖完整许可证可在游戏内制作人员页查看；Blender仅作为制作工具。授权记录集中CREDITS.md，第三方下载放隔离目录，不执行所下载脚本。

## 已生成并检验的实际数量

assets/assets-manifest.json共113项原创资源：20角色/职业图集（含通用队长、乡民）、33三表情头像、11地表纹理、8音乐、32音效、9GLB模型。tests/assets_report.json逐项记录颜色、透明、尺寸、帧变化、WAV峰值/RMS和模型几何。字体与剧情JSON另有font_report/story_report，不混入原创美术计数。

## 验证清单

生成后保留机器可读assets-manifest.json，列尺寸、用途、来源、许可与验证状态。图片尺寸/透明/颜色、字体cmap覆盖、音频峰值/RMS、每关实机截图、CRT四档截图全部纳入验收报告。所有资产以实际加载并出现在游戏为准。

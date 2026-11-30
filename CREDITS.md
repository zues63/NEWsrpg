# 制作人员与素材署名

## 原创制作

《灰冠：余烬誓约》：原创世界观、剧情、玩法、程序和程序化美术/音乐。开发过程中使用AI辅助设计与代码创作；游戏运行时不调用生成式AI服务。未使用任何商业游戏的角色、台词、原始素材或音乐旋律。

原创像素图、场景几何、纹理、图标、乐曲和音效由本项目scripts中的确定性脚本及渲染代码生成。源码采用MIT；项目原创文本与生成图像/音频按CC0开放使用（仅覆盖作者可以授予的权利，不声称AI生成物必然享有版权）。

## 第三方素材与库

|名称|作者|来源|许可证|使用方式|
|---|---|---|---|---|
|Noto Sans CJK SC Regular|Noto Project / Google / Adobe|https://github.com/notofonts/noto-cjk/tree/main/Sans|SIL Open Font License 1.1|从完整OTF制作简体中文woff2子集，保留许可证，不以保留字体名称出售修改字体|
|Three.js r187|three.js authors / mrdoob and contributors|https://github.com/mrdoob/three.js|MIT|真实3D渲染、几何、材质、后处理；许可证随发布包|
|Vite|Vite contributors|https://github.com/vitejs/vite|MIT|构建与本地开发，不作为游戏素材|
|Playwright|Microsoft Corporation|https://github.com/microsoft/playwright|Apache-2.0|自动浏览器测试，不作为游戏运行依赖|
|Pillow|Alex Clark and contributors|https://python-pillow.org/|HPND|制作像素图，工具不打包到游戏|
|NumPy|NumPy developers|https://numpy.org/|BSD-3-Clause|音频合成和数值验证，工具不打包到游戏|
|fontTools|Just van Rossum, Behdad Esfahbod and contributors|https://github.com/fonttools/fonttools|MIT|字体覆盖扫描和子集化，工具不打包到游戏|

完整第三方运行时许可证放在public/licenses，构建时原样复制。没有使用素材聚合站中许可证不明的文件。用户浏览器/操作系统自身字体仅作加载失败时的系统回退，不从系统复制再分发。

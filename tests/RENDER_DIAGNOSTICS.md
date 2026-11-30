# 渲染诊断记录

## 已知事实

Windows11，NVIDIA GeForce RTX4060 Laptop，Godot4.7.2 Mono编辑器，Forward+。游戏逻辑、截图输出、输入与演出可以完成；快速切换关卡时偶发引擎原生ERROR：

```
Parameter "particles" is null.
particles_get_instance_buffer_motion_vectors_offsets
Parameter "multimesh" is null.
_multimesh_get_motion_vectors_offsets
```

没有证据证明这些错误来自游戏规则或某一个素材。单次干净运行不足以证明修复。

## 已排除作为充分修复的尝试

CPUParticles换GPU或普通Mesh；立即/延迟/不释放旧几何；TAA；禁SSR/SSAO/雾/阴影；隐藏Sprite；GLB清shadow_mesh/重建ArrayMesh/阴影代理/程序几何；小场景剔除单线程阈值。它们都未通过重复零错误标准，故最终恢复原完整视觉，而不是降质后虚报修复。

曾遇Malformed smolv shader缓存损坏；仅该游戏user://shader_cache保留改名为shader_cache_diagnostic_backup再重建，未碰存档或全局缓存。Malformed smolv消失，原生实例错误仍在，因此不是完整根因。

D3D12 Forward+：两轮每轮10切view_smoke全部断言通过且日志0错误；main --autotest仍有1次particles null。不能称D3D12已根治。最终标准release模板导出的EXE也直接运行了--autotest，完成全部五关/菜单/CRT截图与正常退出，但仍复现原生空引用（tests/release-visual.log）。因此此问题仍是M5发布验收阻塞，包标记为候选构建，不是全部验收通过。

## 当前代码

保留原GLB、CPUParticles、Sprite3D及全部光照效果；不启用TAA以保持像素清晰。退出清理shutdown已通过headless无泄漏；切图退休节点等待3渲染帧（headless等待process_frame），有退出时兜底清理。没有过滤或吞掉引擎错误日志。

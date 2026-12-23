# NightmareVision（Mew4Mew 还原版引擎）

基线：官方 `NMVTeam/NightmareVision` `0.2.7`（提交 `8033a59`）。

Mew4Mew 的发行包里带的是作者私有改动的引擎，原始 content 直接放到官方 0.2.7 上会编译失败。
这里把缺失的特性按官方源码风格补回，使**原始未经修改的 mod content** 可以直接加载。

## 补回的 6 项

| 位置 | 内容 |
|---|---|
| `source/funkin/data/ClientPrefs.hx` | `shaderIntensity:String='Heavy'`、`windowEffects:Bool=false`、`noteColors:Bool=true`、`scrollChanges:Bool=true`（`@saveVar` 自动存档） |
| `source/funkin/objects/note/PlayField.hx` | `showSustainSplashes(default,set)`，setter 同步 `grpSusSplashes` 的 visible/alpha；`spawnSusSplash()` 关闭时提前返回 |
| `source/funkin/game/huds/PsychHUD.hx` | `reverseIconAnimation:Bool=false`，`updateIconsAnimation()` 走 `1 - p`（玩家占优时播失败帧） |
| `source/funkin/scripting/PluginsManager.hx` | 新增最小插件注册表（mod 的 7 个脚本只 import 不调用） |

语义对照 mod 自己的注释核实：`reverseIconAnimation` = 反转血条图标动画方向；`showSustainSplashes` = 关掉 strum 上的长条溅射以规避透明叠加问题。

## 构建

`.github/workflows/build-windows.yml` 复刻上游 CI：hxpkg 装 `.hxpkg` 锁定的 12 个 fork → 重编 lime 原生库 → `lime build windows`。
产物在 Actions artifact `NMV-Mew4Mew-Windows`。

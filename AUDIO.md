# v0.12.2 声音清单

原有音效与三首配乐仍来自 web/clips.js，随本地页面分发，离线可播。v0.12.2 新增的 9 个提示音全部由 web/mixer.js 原生合成，不新增音频文件、模型或第三方素材。未打包语音或第三方歌曲。

| 触发 | 音轨 | 本地合成源 | Mirli 生成层 |
| --- | --- | --- | --- |
| 选择、招募、刷新 | coin | recruit | 无 |
| 编组、遗物、出发、治疗 | link | pair_link | 无 |
| 普攻、受伤 | hit | iron_guard | 无 |
| 雷术师普通行动 | zap | arc_chain | 无 |
| 获盾、格挡、落败 | block | iron_wall | buckler3，0.42 |
| 火花与引爆 | burn | ember_burst | ignition4，0.67 |
| 放电 | bolt | thunder_bolt | spark3，0.36 |
| 开箱撒币 | coins | 复用 coin 原声及 5 个变调声，错开播放 | 无 |
| 同名升阶、胜利 | level | rank_up | promote，0.53 |
| 支援组合 | pair | mixer.js 双音上行 | 无 |
| 相邻联动成立 | chain | mixer.js 三音上行 | 无 |
| 遣散 | sell | mixer.js 双音下行 | 无 |
| 商店切换 | tab | mixer.js 短点 | 无 |
| 首领登场 | bossIn | mixer.js 低频下滑三音 | 无 |
| 幕间过渡 | travel | mixer.js 滑音双音 | 无 |
| 公会升级 | guildUp | mixer.js 四音号角 | 无 |
| 勋章解锁 | badge | mixer.js 高频三连铃 | 无 |
| 通关 | clear | mixer.js 六音胜利句 | 无 |

- 像素声由 SFX API 参数合成。叠加的四个拟音由 Mirli 0.10.0 本地调用 Stable Audio 3 Small SFX 生成。公会与整备使用新曲《晨光驿站》guild，由 tools/prelude.cjs 直接合成，未使用预训练模型或外部采样。普通战《风铃原野》march、幕末《古龙之门》boss 均由 ACE-Step 1.5 Turbo 生成，源许可副本见 tools/ACE-Step-LICENSE.txt。此次未用 Stable Audio 音乐，三首配乐与原始音频均未改动。
- 原始 WAV、种子与生成记录在开发机 D:/Galgame/Mirli-Audio/RaidMatrix-Audition 内的 stable、music、synth 和 sfx.json。源码包已含渲染后的成品。仅重新混音时需要原始目录，用 python tools/audio11.py 原始目录 ffmpeg路径 重新编码，再运行 python pack.py。
- 44.1 kHz，音效单声道 80 kbps，配乐双声道 112 kbps，两段战斗曲首尾约 1.4 秒交叉淡化。新曲为 G 大调、16 小节、46.08 秒，尾音与反射声循环叠回开头，离开战斗时续播。单曲 FFmpeg volumedetect 实测均值 −22.8 dB、峰值 −7.9 dB。单独重建执行 node tools/prelude.cjs ffmpeg路径，再执行 python pack.py。

## 接口

- `mix.fx(name, volume = 0.6)`：`name` 新增 `pair`、`chain`、`sell`、`tab`、`bossIn`、`travel`、`guildUp`、`badge`、`clear`；原有 `coin`、`link`、`hit`、`zap`、`block`、`burn`、`bolt`、`coins`、`level` 不变。`volume` 为 0 到 1.5 的播放增益，超过 0.78 时音乐短暂压低。
- `mix.unlock()`、`mix.sync()`：保留首次交互解锁、切歌、暂停、失焦静音。设置里的音量改动调用 `mix.sync()` 立即生效。没有 `AudioContext` 时仍可进入设置，音频调用直接跳过。
- 新增提示音使用 OscillatorNode → GainNode → 音效总线，每个音效记 1 路。并发沿用原限制：命中与雷击最多 3 路，常规最多 6 路，同类默认间隔 80 ms（命中、雷击 110 ms）；`bossIn`、`travel`、`guildUp`、`badge`、`clear` 的同类间隔分别为 700、600、500、400、900 ms，避免重复触发时叠加。
- `prefs` 为全局 `const prefs = { music: 100, fx: 40, simple: false, vibrate: false }`，音量范围 0–100（以百分比应用，100 保持原总线响度）。旧版未标记的音效 100 按原默认值迁移为 40。新版手动调整音效后标记 fxSet，再调到 100 也会保留。`settings()` 绘制设置页：音乐/音效滑块、简化特效、可用时的震动开关，以及可折叠的玩法说明和版本制作信息（v0.12.2）。
- 音效总线 0.65 × `prefs.fx`，音乐 0.29 × `prefs.music`，关键提示按音效滑块比例短暂压低音乐，默认由 0.29 降至 0.234，音效满格时降至 0.15。静音按钮、标签页隐藏、窗口失焦仍强制静音；切回后恢复。`settings.js` 需在 mixer.js 之后、ui.js 之前加载，由 ui.js 负责首页 `#settings` 绑定、`save()` 和读取存档时恢复 `prefs`。
- `prefs.simple` 在系统启用 `prefers-reduced-motion: reduce` 时自动为 true，设置中显示为已勾选且禁用。震动默认关闭，避免高频打断。开启后仅在 `navigator.vibrate` 可用且 `prefs.vibrate` 为 true 时由 settings.js 随 `mix.fx` 触发，失焦、隐藏页面或关闭开关时停止；不依赖静音状态。
- v0.12.2 已验证桌面设置读写，手机 Edge 跑通九战，未做独立外放听评。v0.11 手机 Edge 实测 AudioContext 为 running，本次新曲用桌面 Edge 验证。桌面 Edge 离线解码 11 段，首通道最高绝对采样幅值 0.752，单段均非静音。该检查不等于外放听感验收，也无法保证所有混音组合没有失真。上线前用手机扬声器和耳机各听一轮，重点查四倍速雷火、新增提示音叠加与循环接缝。
- 本版用于本地评审。商用前应核实使用主体已完成[注册](https://stability.ai/community-license)，并按 [Stable Audio 3 Small SFX 许可](https://huggingface.co/stabilityai/stable-audio-3-small-sfx/blob/main/LICENSE.md)第 3 节复核收入条件与适用许可。未代办注册，也未核实用户自主注册结果。保留合成素材以便必要时移除四层生成声。

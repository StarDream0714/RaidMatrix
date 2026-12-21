# 《勇者挤一挤！》v0.12.3 试玩页与活动准备

本地候选包，未上传、未报名。英文名 Scoot Over, Heroes!，日文名 勇者さん、ちょっと詰めて！。保留 Raid Matrix H5 作为内部工程名。名称未做商标检索。

## 页面设置

- 使用自己的 itch.io 账号。项目类型选 HTML，开发状态选 In development，免费，允许评论。上传 build/Scoot-Over-Heroes-itch.zip 并设为浏览器内运行。它只含根目录 index.html。另一个 RaidMatrix-H5.zip 的入口在 web/，请留给原渠道。
- 推荐 Click to launch in fullscreen，勾选 Mobile friendly。手机优先竖屏，桌面可用横屏。若选择内嵌，建议先试 960 × 640，并允许全屏。不要强制自动播放。素材随包离线，声音在首次操作后启动。按[官方 HTML5 指南](https://itch.io/docs/creators/html5)验收实际预览。
- 语言选 English、简体中文、Japanese。标签优先 Auto Battler、Roguelite、Pixel Art、Singleplayer、Strategy，按站内实际可选项填写。使用 build/itch/cover.png 和 01 至 05 截图，正文可插入 battle.gif。截图使用真实游戏渲染，后期画面用模拟远征存档复现。
- 先存草稿，用手机和桌面分别预览。检查首次点击有声、触摸换位、战败重试、全屏返回、三语切换、刷新续局、禁用存储提示及 GIF 加载。浏览器分区存储可能让嵌入、独立窗口和本地文件分别存档。公开测试前用未登录窗口确认试玩者能进入游戏和评论。
- 按[生成式 AI 披露指南](https://itch.io/docs/creators/quality-guidelines)在页面编辑器勾选实际使用类别，包含 AI 辅助代码、文字翻译、美术绘制代码和音频。正文说明不能替代表单。公开前按 AUDIO.md 复核音乐和音效授权及注册状态。本轮没有核实注册结果。

## 可直接复制的英文介绍

**After your first defeat outside the tutorial, what did you change before retrying, and why?**

Six slots. A guild full of volunteers. One very annoyed dragon.

Scoot Over, Heroes! is a single-player pixel-art auto-battler. Put a fire mage beside a dancer to set off sparks, give your assassin a ranger for backup, or clear the field for a duelist who fights better alone.

For a short playtest, try the tutorial and play through the first three fights. If you never lose, tell me about the first time you moved someone on purpose.

- Drag a hero to swap positions. Drop them in the small slot below another hero to provide support.
- Tap a hero, then a matching hero to merge them. Drag someone back to the shop to sell.
- Pick relics, recruit allies and take on nine fights. At Guild Lv.2 you can lead the party with Hero, who gets stronger in a crowd.

Play in English, Simplified Chinese or Japanese. Portrait works best on phones. No account, ads or purchases in the game. Progress stays in your browser when storage is available.

Optional playtest stats are off by default. If you enable them in Settings, totals stay on this device. Nothing is sent automatically. You can copy the summary into a comment if you like. Turning stats off deletes them.

AI disclosure — A human-directed project built with Codex and DSH assistance for code, text, translation and procedural pixel art. Two battle tracks use ACE-Step 1.5 Turbo. Four sound effects include Stable Audio 3 Small SFX layers generated locally via Mirli. The guild theme and other effects use synthesis.

## 两个活动

以下按活动页面的 UTC 时间换算为北京时间。临近截止时以活动页倒计时为准。建议提前一天完成提交，别把草稿预览当作提交。先 Join jam，再按活动页流程提交游戏，最后检查 Submissions 里是否有作品。

1. [PlaytestSwap Jam #1](https://itch.io/jam/playtestly-swap-jam-1) 截止 2026 年 12 月 29 日 01:00。可投旧项目。把上面英文问题留在正文第一行，建议测试教程和前三战，控制在 20 分钟内。允许 AI 辅助，按站点要求披露。提交截止后至北京时间 2027 年 1 月 5 日 01:00，按随机队列试玩、评分并具体回应每位开发者的问题。
2. [Playtest & Feedback Exchange Jam #11](https://itch.io/jam/playtest-feedback-exchange-jam-11) 截止 2027 年 1 月 2 日 01:06 左右。开发者本人在一个月内至少试玩并反馈 3 个参赛作品，优先找缺反馈的作品。按作者要求留言或填写表单，之后在 Jam 评分项 “I have Playtested and Sent Feedback to this one” 选 1 到 5 星并保存。星数只做完成标记。建议投稿后尽早做完。主办方给 AI 代理另设身份披露、社区发帖、试玩人类作品和评分限制。建议你亲自参加和回评，勿用代理冒充真人或代打分。
3. 回评模板可写 “I played on [device] for [minutes]. When [moment] happened, I expected [X], tried [Y] and saw [Z]. My answer to your question is [answer].” 只写真实经历。未验证两个活动会带来多少玩家，也没有代投或代发评论。

## 反馈怎么读

先看演练结束后的首次主动换位。玩家如果能说出目标、操作和结果，记录是哪一条反馈帮到了他。若知道改哪里却拖不动，优先查触摸和命中区域。若能拖但说不出为何失败，优先查战报与联动提示。不要把“这局没输”计作“失败后没重试”。

统计只在玩家主动打开后累计，run 为开局，finish 为通关或耗尽重试后的终局，lesson 为完成演练，move 为非演练阵容移动，support 为编入支援，loss 与 retry 为正式战败与实际重试。记录动作次数，撤回不会抹除已经尝试的操作。没有账号、标识符、事件明细或后台统计。中途开关、撤回和自愿反馈造成的样本偏差，意味着这些总数无法计算真实留存率。

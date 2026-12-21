'use strict'
// Only translate the view. Stored reports, combat tags and save data keep their original keys.
const locales={zh:'中文',en:'English',ja:'日本語'}
let lang=navigator.language.split('-')[0]
try{lang=localStorage.getItem('raid-lang')||lang}catch{}
if(!Object.hasOwn(locales,lang))lang='en'
const words=new Map(),skills=new Map()
const rows=table=>table.split('\n').map(line=>line.split('|'))
for(const [key,en,ja] of rows(`勇者挤一挤！|Scoot Over, Heroes!|勇者さん、ちょっと詰めて！
施毒来源|poison sources|毒役
公会大厅：炉火、旗帜与龙首战利品|Guild hall with hearth, banners and dragon trophy|暖炉と旗と竜の戦利品があるギルド
远征小队|Party|パーティ
远征进行中|On a run|遠征中
已收藏赤焰古龙战利品|Elder Dragon trophy earned|古竜の戦利品を獲得
整装待发 · 已出征|Ready · Runs|出発準備完了 · 遠征
整装待发|Ready|準備完了
推荐先练习换位与支援|Try the swap & support tutorial|まずは配置と支援の練習から
设置|Settings|設定
游戏声音|Sound|サウンド
下一级|Next|次
公会已满级|Max guild level|ギルド最大レベル
挑战进阶|Try Hard|挑戦
降低难度|Easier|難易度を下げる
提高难度|Harder|難易度を上げる
通关逐级解锁进阶难度|Clear to unlock the next tier|クリアで次の難易度を解放
敌人生命|Enemy HP|敵HP
重温新手演练|Replay tutorial|もう一度練習
新手演练|Tutorial|練習
继续远征|Resume|遠征を続ける
开始远征|New run|遠征に出る
公会战绩|Records|戦績
图鉴|Codex|図鑑
结束本局|End run|遠征をやめる
存储不可用，关闭页面后进度会丢失|Storage blocked. Progress lasts until you close this page.|保存できません。ページを閉じると進行状況が失われます
返回公会|Guild|ギルドへ
返回|Back|戻る
最近五场|Last 5|直近５回
出征|Runs|遠征
凯旋|Clears|踏破
公会奖励 · 下次出征生效|Guild perks from your next run|次の遠征から有効なギルド特典
队长最高通关|Best clear by captain|隊長別の最高記録
尚未通关|No clear|未クリア
勋章|Medals|勲章
胜利 +2 声望，精英再 +1，首领再 +2 与进阶层数。每局首次失败 +1。|+2 fame per win. Elites add 1, bosses add 2 plus the tier. First loss per run grants 1.|勝利で名声+2。精鋭はさらに+1、ボスは+2と難易度分を加算。各遠征の初敗北で+1。
出战点亮 · 显示 1 级效果|Deploy to discover · Lv.1 shown|出撃で登録 · Lv.1の効果
携带参战后点亮|Bring to battle to discover|戦闘に持ち込むと登録
击败点亮 · 普通难度|Defeat to discover · Normal stats|撃破で登録 · 通常の能力
远征图鉴|Field guide|遠征図鑑
队员|Heroes|仲間
遗物|Relics|遺物
敌人|Foes|敵
选择队长|Pick a captain|隊長を選ぶ
三幕九战|3 acts · 9 fights|全３章・９戦
队友方案|Team|編成
解锁|Unlock|解放
满级|MAX|最大
队长|Captain|隊長
公会|Guild|ギルド
声望|Fame|名声
普通|Normal|通常
进阶|Hard|上級
风铃原野|Chime Field|風鈴の原
幽影森林|Duskwood|影の森
赤焰山脉|Fire Peaks|紅蓮山脈
开场获得 20 护盾|Start with 20 shield|開幕時に盾20
全队首次行动提前 1 秒|First actions 1s sooner|全員の初動が1秒早まる
全队灼烧伤害 +50%|Burn damage +50%|全員の炎上ダメージ+50%
过量治疗的 50% 转为护盾|50% overheal becomes shield|過剰回復の50%を盾に
全队攻速 +8%|Team speed +8%|全員の攻撃速度+8%
全队直接伤害 +12%|Team hit damage +12%|全員の直撃ダメージ+12%
与勇者队长相邻的主战攻速 +15%|Leads beside Hero gain 15% speed|勇者に隣接する前衛の攻撃速度+15%
铁壁军营|Barracks|鉄壁の兵舎
星火塔|Spark Spire|火花の塔
绿荫药房|Herbalist|薬草店
夜行公会|Night Guild|夜のギルド
晨曦圣堂|Chapel|礼拝堂
镜中集市|Mirrors|鏡の市場
复制在队职业，均为 1 级|Lv.1 copies of your heroes|仲間と同じ職をLv.1で募集
黑帆码头|Docks|黒帆の港
随机 2 级冒险者，每人 5 金|Random Lv.2 heroes, 5g each|ランダムなLv.2の仲間、各5金
遗物摊|Curios|遺物屋
任选一件遗物，需 5 金|Pick one relic for 5g|5金で遺物を１つ選ぶ
齿轮工坊|Workshop|歯車工房
请先返回招募所|Return to recruits first|先に募集所へ
金币不足|Not enough gold|金貨が足りません
向风铃许愿|A Wish on the Wind|風鈴に願いを
魔镜的另一面|Through the Mirror|魔鏡の向こう
落难的学徒|Stranded Apprentice|迷子の弟子
边境拍卖会|Border Auction|辺境の競売
古战场的回声|Echoes of War|古戦場のこだま
铁砧旁的赌约|Smith’s Wager|鍛冶屋の賭け
提升|Gain|強化
收下路费|Take the gold|旅費を受け取る
商旅通票|Trade Pass|行商の通行証
获得 3 次免费刷新|3 free rerolls|無料更新３回
献祭队员|Sacrifice|仲間を捧げる
，队长升|, captain +|、隊長+
无可遣散队员|Nobody to dismiss|別れられる仲間なし
磨练副手|Train supports|支援を鍛える
全体支援升 1 级|All supports +1 Lv.|全支援のLv.+1
回炉重锻|Reforge|鍛え直す
花费|Pay|支払う
队长不可遣散|Keep your captain|隊長は外せません
位置无效|Invalid slot|無効なマス
请选择主战|Choose a lead|前衛を選択
位置为空|Empty slot|空きマス
队长须任主战，可用整组换位|Captain must lead. Swap pairs.|隊長は前衛のみ。ペアで移動
队长须任主战|Captain must lead|隊長は前衛のみ
支援需要主战|Deploy a lead first|先に前衛を配置
该位置已满|Slot occupied|配置済み
无法购买|Cannot buy|購入できません
四位初始队长|Four starting captains|初期隊長４人
开局 +1 金、生命 +5|+1g & +5 HP|初期+1金・HP+5
解锁吟游诗人队长|Bard captain|吟遊詩人隊長を解放
免费刷新 +1、生命 +5|+1 free reroll & +5 HP|無料更新+1・HP+5
解锁铁匠队长|Smith captain|鍛冶屋隊長を解放
每局可重抽一次遗物|Reroll relics once per run|遠征ごとに遺物の再抽選１回
每位队长可选第二套队友|Alternate starting teams|初期編成Ｂを解放
开局 +1 金、免费刷新 +1|+1g & +1 free reroll|初期+1金・無料更新+1
二人远征|Duo|二人旅
仅两名主战通关|Clear with 2 leads|前衛２人で踏破
孤胆英雄|Lone hero|孤高の勇者
仅一名主战通关|Clear with 1 lead|前衛１人で踏破
黄金时代|Golden age|黄金時代
领取终战奖励前持有 20 金|Hold 20g before final loot|最終報酬前に20金
烈火燎原|Wildfire|猛火
单场叠至 50 层灼烧|50 burn in one fight|１戦で炎上50
剧毒蔓延|Outbreak|猛毒
单场叠至 50 层中毒|50 poison in one fight|１戦で毒50
不动如山|Rock solid|不動
单场抵挡 300 伤害|Block 300 in one fight|１戦で300防御
绝处逢生|Close call|九死に一生
剩余 5 生命以内取胜|Win with 5 HP or less|HP5以下で勝利
屡败屡战|Persistence|不屈
两次重整后通关|Clear after 2 retries|再挑戦２回で踏破
踏上旅程|First steps|旅立ち
首次战胜敌人|Win a fight|初勝利
披荆斩棘|Trailblazer|開拓者
累计击败三名精英|Beat 3 elites|精鋭を３体撃破
屠龙者|Slayer|竜殺し
完成九场讨伐|Win all 9 fights|９戦突破
一鼓作气|Flawless|一気呵成
无重整通关|Clear without retrying|再挑戦なしで踏破
六面旗帜|Six banners|六つの旗
六位队长都通关|Clear with the first 6 captains|初期の６隊長で踏破
登峰|Summit|頂点
通关进阶 V|Clear Hard V|上級Ⅴを踏破
全员集结|Roll call|全員集合
点亮全部英雄|Discover all heroes|全員を登録
遗物收藏家|Collector|収集家
点亮全部遗物|Discover all relics|全遺物を登録
出战阵容|Party|編成
撤回|Undo|戻す
空位|Empty|空き
继续战斗|Resume|再開
暂停战斗|Pause|一時停止
开始讨伐|Fight|戦闘開始
战斗中|Battle|戦闘中
拖动换位 · 下格支援 · 同名合并|Drag to swap · Tap twins to merge|移動・下段で支援・同名で合体
点亮格放置，或点返回取消|Tap a lit slot or go back|光るマスを選択、戻るで取消
战斗统计|Battle stats|戦闘記録
速度|Speed|速度
招募所|Recruit|募集所
专卖店|Shop|専門店
满员了 · 拖到下格做支援|Full! Drag below to support|満員！下の枠に置くと支援
拖到空位上阵|Drag to an empty slot|空きマスにドラッグ
刷新|Reroll|更新
免费|Free|無料
已招募|Taken|加入済
锁定此卡|Lock|固定
锁定|Held|固定
可升级|Merge|合体可
招募|Hire|募集
选择换位目标|Swap with…|移動先を選択
支援成员|Support|支援役
远征队长|Captain|隊長
主战成员|Lead|前衛
取消换位|Cancel|取消
整组换位|Swap pair|ペア移動
主援互换|Flip|前衛と交代
成长|Growth|成長
同名合并升级 · 下格可支援|Match to merge · Drop below to assist|同名で強化・下段で支援
拖回商店遣散 · 可撤回|Drag to shop to sell · Undo available|店にドラッグで売却・取消可
升至|To|強化
先选一名冒险者|Pick a hero first|先に仲間を選択
同名升阶|Merged|合体
阵容调整|Moved|配置変更
主战上阵|Deployed|出撃
机械成长|Power|機械強化
松手遣散|Release to sell|離して売却
拖到这里遣散|Drop to sell|ここで売却
松手后可撤回|Undo available|売却後に取消可能
拖到亮格预览联动|Drag over a slot to see links|光るマスで連携を確認
请按演练提示放置|Follow the tutorial|指示に従って配置
调整支援|Support|支援変更
独立上阵|Deploy|前衛に配置
背刺|Backstab|背撃
独行|Solo|単独
加速|Haste|加速
增伤|Power|強化
霜刃|Frost|氷刃
火花|Spark|火花
调和|Brew|調合
双生|Twins|双子
镜像|Mirror|鏡像
并肩|Rally|団結
联动|Links|連携
遣散|Sell|売却
本局|This run|今回
前往奇遇|Event|イベント
挑选商店|Visit shop|店へ
选择遗物|Pick a relic|遺物を選ぶ
远征凯旋|Run cleared!|遠征成功！
讨伐成功|Victory!|討伐成功！
九战通关|All 9 won|９戦突破
本场战绩|Battle stats|今回の戦績
远征纪念卡|Postcard|記念カード
同队长再战|Same captain|同じ隊長で再出発
查看阵容|Party|編成確認
等待播放完成|Waiting for video|動画の終了待ち
未完成观看，未消耗机会。|Video incomplete. No retry spent.|未視聴のため回数は減りません
本次远征生效|For this run|今回の遠征中有効
带队| leads|隊長
变阵|Formation|配置
战斗|Battle|戦闘
路边奇遇 · 择一|Event · Choose one|道中の出会い・１つ選択
岔路口|Crossroads|分かれ道
本幕第二战|Second fight|第２戦
稳步前行|Safe route|堅実に進む
选择专卖店|Pick a shop|専門店を選ぶ
重抽一次|Reroll|再抽選
重新出发？|End this run?|遠征をやめますか？
放弃本次阵容。声望、图鉴和战绩保留。|Lose this party. Fame, codex and records stay.|今の編成は失われます。名声、図鑑と戦績は残ります。
重新开始|End run|やめる
远征手册|How to play|遊び方
九战 · 共享|9 fights · Shared|９戦・共有
限时 45 秒|45s limit|制限45秒
主战按冷却行动。支援没有独立冷却，随主战行动触发，常驻效果持续生效。|Leads act on cooldown. Supports act with their lead or grant a passive bonus.|前衛は一定間隔で行動。支援は前衛と同時に発動するか、常に効果を発揮します。
拖主战换位，拖到下格支援，点同名合并。拖到商店可遣散，撤回可恢复。|Drag to swap. Drop below a lead to support. Tap a matching hero to merge. Drag to the shop to sell. Undo restores the hero.|ドラッグで移動、下段で支援、同名をタップで合体。店にドラッグすると売却。「戻す」で取り消せます。
灼烧、中毒每层每秒造成1点基础伤害，叠加到本战结束。上下左右相邻。绿线新增，红线断开。每局可重整两次。|Burn and poison stack until battle ends. Each stack deals 1 base damage per second. Only edges connect. Green adds a link, red breaks one. Two retries per run.|炎上と毒は戦闘終了まで蓄積し、１段階につき毎秒１ダメージ。上下左右で連携し、緑は追加、赤は解除。遠征ごとに２回再挑戦できます。
继续|Continue|続ける
重排或招募后再战|Regroup and retry|編成を変えて再挑戦
可拖动换位|Drag to swap|ドラッグで移動
胜|W|勝
败|L|敗
最近远征|Recent runs|遠征履歴
战止步|defeat|戦目で敗退
完成远征后，最近五次战绩会保存在这里。|Your last five completed runs will appear here.|遠征が終わると直近５回の戦績が残ります。
远 征 凯 旋|Run cleared!|遠征成功！
远 征 纪 念|Run postcard|遠征の記念
遗 物|Relics|遺物
已记录伤害|Tracked damage|記録ダメージ
累计伤害|Total damage|総ダメージ
最高灼烧|Peak burn|最大炎上
最高中毒|Peak poison|最大毒
的远征|expedition|の遠征
保存图片|Save image|画像保存
无法下载时可长按图片或截图|Long-press or take a screenshot if saving fails|保存できない場合は長押しかスクリーンショットをお試しください
直伤|Hit|直撃
直接伤害|Direct damage|直撃ダメージ
灼烧|Burn|炎上
中毒|Poison|毒
闪电|Bolt|雷撃
治疗|Heal|回復
护盾|Shield|盾
抵挡|Blocked|防御
受伤|Taken|被弾
自损|HP cost|自傷
反击|Counter|反撃
攻速|Speed|攻撃速度
减速|Slow|減速
耗盾|Spent|消費盾
伤害|DMG|ダメージ
点燃|Burn|炎上
施毒|Poison|毒
反伤|Reflect|反射
穿盾 · 余盾|Pierced · Shield left|貫通・残りの盾
每击有|Each hit bypasses|１撃ごとに
点无视护盾，可尝试加快治疗|shield. Heal faster.|点が盾を貫通。回復を早めよう
全队无伤害|No damage|ダメージなし
次行动，合计 0 伤害，试试招募输出角色|actions, 0 damage. Hire an attacker.|回行動、ダメージ０。攻撃役を募集しよう
主战尚未出手即倒下，可补护盾或治疗|Fell before acting. Try shields or heals.|行動前に全滅。盾か回復を追加しよう
组点燃来源，仅|burn sources, only|組の炎上役のうち
组施毒来源，仅|poison sources, only|組の毒役のうち
组相邻|adjacent|組だけ隣接
未在角落，少了 30% 直伤|Move to a corner for +30% hit damage.|隅に置くと直撃+30%
有支援，未触发双倍伤害|Remove support for double damage.|支援なしでダメージ２倍
放电|Discharge|放電
邻位有空缺，邻位行动可充能|Fill adjacent slots to charge faster.|隣の仲間が動くとチャージ
支援未齐|Missing support|支援不足
两名主战各有支援时，两人等级 +2|Give both leads a support for +2 levels each.|前衛２人に支援が揃うと両者Lv.+2
有效治疗|Actual healing|実回復
血术士每次血祭扣 10 生命，治疗未跟上，试试加快治疗|Warlock spends 10 HP per action. Heal faster.|血術士は毎回HP10を消費。回復を早めよう
超时 · 敌方剩|Timeout · Foe HP|時間切れ・敵HP
45 秒内造成|In 45s, dealt|45秒で
伤害，主战行动|damage in|ダメージ、前衛
次，试试补充持续伤害|actions. Try burn or poison.|回行動。炎上か毒を追加しよう
主力|MVP|主力
贡献|Dealt|貢献
次行动|actions|回行動
逆转胜利|Comeback|逆転勝利
上次敌人剩余|Last time, foe had|前回の敵残り
仅剩|Only|残り
火毒交织|Fire & venom|炎と毒
独自取胜|Solo win|単独勝利
铜墙铁壁|Iron wall|鉄壁
烈焰风暴|Firestorm|炎の嵐
致命剧毒|Deadly venom|猛毒
连锁爆发|Chain reaction|連鎖爆発
绝境救援|Lifesaver|救援
恢复|Restored|回復
闪电讨伐|Speed run|速攻
多造成|Gained|増加
少造成|Lost|減少
多坚持|Survived longer by|生存延長
伤害持平|Same damage|同じダメージ
讨伐失败|Defeat|討伐失敗
远征终止|Run over|遠征終了
剩余重试|Retries left|再挑戦残り
剩余|Foe HP|残り
同归于尽 · 小队须存活|Draw · Party must survive|相打ち・生存が必要
时间耗尽|Time up|時間切れ
队伍力竭|Party fell|全滅
比前次|vs last · |前回比 
调整阵容|Regroup|編成変更
再试一次|Retry|再挑戦
看广告|Watch ad|広告を見る
调整后重试|Regroup & retry|編成して再挑戦
随主战|On lead action|前衛と同時
常驻|Passive|常時
支援|Support|支援
主战|Lead|前衛
精英|Elite|精鋭
生命|HP|HP
获得|Gain|獲得
共|Total|合計
点|pts|点
次|×|回
秒|s|秒
层|stacks|段階
战|fights|戦
级|Lv.|レベル
金|g|金
第|No.|第
幕|Act|章
每|Every|毎
、|, |、
解锁勇者队长、开局 +1 金、生命 +5|Hero captain · +1g & +5 HP|勇者隊長・初期+1金・HP+5
演练|Practice|練習
退出演练|Exit|練習終了
认识阵容|Your party|編成を知ろう
点角色查看技能。空位上阵，同名升级，下格支援。|Tap for skills. Place in empty slots, merge matches or drop below to support.|タップで能力を確認。空きに配置、同名で合体、下段で支援。
战斗自动进行，先看看谁能触发火花。|Fights run automatically. Watch for Sparks.|戦闘は自動。火花が出るか見てみよう。
开始演练|Try it|練習開始
拖动换位|Swap places|配置を変えよう
把火法师拖到游侠身上，或依次点两人。|Drag Pyro onto Ranger, or tap both in order.|火術師をレンジャーにドラッグ、または順にタップ。
主战换位时，支援同行。|Supports move with their lead.|前衛と支援は一緒に移動。
等待换位|Swap first|移動しよう
火花已就绪|Spark ready|火花の準備完了
火法师每次点燃，旁边的焰舞者都会追加伤害。|When Pyro burns a foe, adjacent Blaze deals extra damage.|火術師が炎上させるたびに隣の炎舞者が追撃。
上下左右才算相邻。再试一次。|Only edges count. Try again!|上下左右のみ。もう一度！
重新挑战|Fight again|再挑戦
让游侠支援刺客|Support Assassin|アサシンを支援
各自上阵，守卫会剩|Apart, the guard keeps|別々だと石像の残りHPは
生命。|HP.|。
把游侠拖到刺客下方的「＋ 支援」。|Drag Ranger to + Support under Assassin.|レンジャーをアサシンの下の「＋支援」に移動。
等待支援|Add support|支援を配置
淬毒已就绪|Poison ready|毒の準備完了
支援没有独立冷却。|Supports share their lead’s timer.|支援は前衛と同時に発動。
刺客每次行动，游侠就施加|Each Assassin action adds poison|アサシンの行動ごとに毒を付与
挑战守卫|Fight guard|石像に挑む
点角色查看详情|Tap a hero for details|タップで詳細
刺客支援格|Assassin’s support|アサシンの支援枠
随主战行动施毒|Poison on each action|前衛と同時に毒を付与
收起详情|Back|閉じる
请拖到刺客下方的支援格|Drop below Assassin|アサシンの下の支援枠へ
请按演练提示操作|Follow the tutorial|指示に従って操作
还剩| has|の残り
火法师离焰舞者太远，没能触发火花。|Pyro was too far from Blaze to trigger Spark.|火術師が炎舞者から離れていて火花が出なかった。
演练完成|Tutorial complete|練習完了
击败狼王|Wolf King defeated|狼王を撃破
游侠随刺客行动，持续施毒。|Ranger now poisons on every Assassin action.|アサシンの行動ごとにレンジャーが毒を付与。
火花从 0 次变成|Sparks went from 0 to|火花が０回から
开始第一次远征|First run|初遠征へ
下一步 · 支援|Next · Support|次へ・支援
音乐|Music|音楽
音效|Effects|効果音
简化特效|Low FX|演出軽減
已跟随系统减少动态效果|System reduced motion|端末の設定に従う
减少粒子和动态效果|Fewer particles and animations|粒子と動きを減らす
震动|Haptics|振動
组合、升级与关键节点|Combos, upgrades & milestones|連携・強化・節目
玩法说明|How to play|遊び方
版本与制作信息|Credits|制作情報
纯本地 H5，无账号、广告或付费。像素画面由 Canvas 与 SVG 绘制。|Offline HTML5. No account, ads or purchases. Pixel art drawn with Canvas and SVG.|ローカル動作。アカウント・広告・課金なし。CanvasとSVGで描画。
公会曲《晨光驿站》 · 战斗曲《风铃原野》《古龙之门》|Music · Daybreak Inn, Chime Field, Dragon Gate|音楽・朝の宿、風鈴の原、古竜の門
静音后音乐与音效全部关闭，切到后台自动静音。|Mute silences all audio. Background tabs mute automatically.|消音で全音声を停止。バックグラウンドでは自動消音。
语言|Language|言語
全屏|Fullscreen|全画面
退出全屏|Exit fullscreen|全画面を終了
浏览器不支持全屏|Fullscreen unavailable|全画面にできません
苔原史莱姆|Tundra Slime|スライム
狼王|Wolf King|狼王
石像守卫|Stone Guard|石像の番人
幽林妖灵|Wood Wisp|森の妖精
风暴魔眼|Storm Eye|嵐の魔眼
幽影女王|Shade Queen|影の女王
炽火魔灵|Fire Fiend|炎の魔物
熔岩巨像|Lava Giant|溶岩巨人
赤焰古龙|Elder Dragon|炎の古竜
黏液撞击|Slime slam|体当たり
连爪|Claws|連爪
岩崩重击|Rockfall|落石
撕咬|Bite|噛みつき
雷霆俯冲|Dive|雷撃
暗影汲取|Drain|吸収
噬魂|Soul bite|魂喰い
熔岩拳|Lava fist|溶岩拳
龙息|Breath|竜の息
，其中| · |・うち
点无视护盾| pierces|点貫通
并回复自身| · heals |・自身回復
生命低于一半后攻速|under ½ HP speed |半分未満で攻撃速度
，半血增伤50%，21秒起翻倍| · +50% below ½ HP, ×2 at 21s|・半分で+50%、21秒から２倍
造成|Deals |与える
，|, |、
；| · |・
：| · |：
。|.|。`))words.set(key,[en,ja])
rows(`Bulwark|盾騎士|Deal @hit3L and gain @guard4L+2. When hit, deal @reflect equal to 6%×(Lv+1) of the damage blocked.|@hit3L、@guard4L+2を得る。被弾時、防いだ量の6%×(Lv+1)の@reflectを与える。|Gain @guard2L+1 each action.|行動ごとに@guard2L+1を得る。
Ranger|レンジャー|Deal @hit2L. If the enemy is already poisoned, add @hit1L.|@hit2Lを与える。敵がすでに毒状態なら、@hit1Lを追加。|Apply @poison半级 each action.|行動ごとに@poison半级を付与。
Pyro|火術師|Deal @hit6L and apply @fire等级.|@hit6Lを与え、@fire等级を付与。|Apply @fire半级 each action. If the enemy is already burning, @hit+10%×(Lv+1).|行動ごとに@fire半级を付与。敵がすでに炎上中なら@hit+10%×(Lv+1)。
Priest|司祭|Heal @heal7L+4.|@heal7L+4回復。|Heal @heal3L each action.|行動ごとに@heal3L回復。
Bard|吟遊詩人|Deal @hit2L. Adjacent leads @fast+10%×(Lv+1).|@hit2Lを与える。隣接する前衛の@fast+10%×(Lv+1)。|Lead gets @fast+8%×(Lv+1).|前衛の@fast+8%×(Lv+1)。
Assassin|アサシン|Deal @hit6L. Double if enemy HP is below 40%. While in a corner, @hit+30%.|@hit6Lを与える。敵HPが40%未満なら2倍。四隅にいる時@hit+30%。|If enemy HP is below 40%, lead gets @hit+20%×(Lv+1).|敵HPが40%未満なら、前衛の@hit+20%×(Lv+1)。
Smith|鍛冶師|Deal @hit4L. Adjacent leads @hit+8%×(Lv+1).|@hit4Lを与える。隣接する前衛の@hit+8%×(Lv+1)。|Lead gets @hit+9%×(Lv+1).|前衛の@hit+9%×(Lv+1)。
Ice Witch|氷巫女|Deal @hit4L. Adjacent leads @hit+4%×(Lv+1). Enemy attack interval + 8%×(Lv+1).|@hit4Lを与える。隣接する前衛の@hit+4%×(Lv+1)、敵の攻撃間隔を8%×(Lv+1)延長。|Enemy attack interval extended by 4%×(Lv+1).|敵の攻撃間隔を4%×(Lv+1)延長。
Poisoner|毒術師|Deal @hit3L and apply @poison等级.|@hit3Lを与え、@poison等级を付与。|If the enemy is already poisoned, lead gets @hit+10%×(Lv+1).|敵がすでに毒状態なら、前衛の@hit+10%×(Lv+1)。
Berserker|狂戦士|Deal @hit5L. Each 20 HP the party has lost adds @hit1L.|@hit5Lを与える。パーティが20HP失うごとに@hit1Lを追加。|Heal @heal equal to 6%×(Lv+1) of the lead's @hit.|前衛の@hitの6%×(Lv+1)分の@healを回復。
Tempest|雷術師|Deal @hit3L. Every 3 actions by adjacent leads, deal @bolt6L.|@hit3Lを与える。隣接する前衛が合計3回行動するごとに@bolt6Lを追加。|Every 3 actions, deal @hit6L and charge adjacent Tempests once.|3回行動するごとに@hit6Lを追加し、隣接する雷術師を1回チャージ。
Dragoon|竜騎士|Deal @hit7L. After each action, @hit+5%×(Lv+1) this battle.|@hit7Lを与える。行動のたびに、この戦闘中の@hit+5%×(Lv+1)。|After each action, lead gets @hit+4%×(Lv+1) this battle.|行動のたびに、この戦闘中は前衛の@hit+4%×(Lv+1)。
Blaze|炎舞者|Deal @hit3L plus fire damage equal to 1.5× current @fire stacks. When an adjacent group applies burn, deal @fire3L fire damage.|@hit3Lを与え、現在の@fireスタック数×1.5の炎ダメージを追加。隣接する組が炎上を付与した時、@fire3Lの炎ダメージを追加。|Apply @fire半级 each action.|行動ごとに@fire半级を付与。
Paladin|聖騎士|Deal @hit3L. Consume 25% of @guard and add @hit equal to 1.5× the amount consumed.|@hit3Lを与える。@guardの25%を消費し、消費量×1.5の@hitを追加。|Gain @guard6L every 2 actions.|2回行動するごとに@guard6Lを得る。
Alchemist|錬金術師|Deal @hit2L, apply @poison等级, and heal @heal2L. When an adjacent group applies poison, heal @heal2L again.|@hit2Lを与え、@poison等级を付与し、@heal2L回復。隣接する組が毒を付与した時、さらに@heal2L回復。|Apply @poison半级 and heal @heal2L each action.|行動ごとに@poison半级を付与し、@heal2L回復。
Duelist|決闘家|Deal @hit5L. Double with no support. Each adjacent empty slot gives @hit+20%.|@hit5Lを与える。支援なしなら2倍。隣接する空きマス1つにつき@hit+20%。|Lead gets @fast+10%×(Lv+1).|前衛の@fast+10%×(Lv+1)。
Warlock|血術士|Pay @cost10, leaving at least 1 HP. Deal @hit9L.|@cost10を消費し、HPを最低1残す。@hit9Lを与える。|When party HP is below 50%, heal @heal equal to 10%×(Lv+1) of the lead's @hit.|パーティHPが50%未満なら、前衛の@hitの10%×(Lv+1)分の@healを回復。
Engineer|機械師|Deal @hit3L. Each support adds @hit2L. When adjacent leads merge, each level of the lower one gives @hit+2 this run.|@hit3Lを与える。支援1名につき@hit2Lを追加。隣接する前衛が合体した時、低い方のレベルごとに遠征中の@hit+2。|Every 4 actions, deal @hit4L. Then base @hit+2L this battle.|4回行動するごとに@hit4Lを追加し、以後この戦闘中の基礎@hit+2L。
Hero|勇者|@hit4L plus @hit2L per adjacent lead.|@hit4L、隣の前衛ごとに@hit2L追加。|Each action adds @hit1L per lead beside the host.|行動ごとに支援先の隣の前衛１人につき@hit1L追加。`).forEach(([en,ja,main,jMain,sub,jSub],id)=>{
 const hero=Raid.heroes[id]
 words.set(hero.name,[en,ja])
 skills.set(hero.main,[main,jMain])
 skills.set(hero.sub,[sub,jSub])
})
for(const [name,en,ja,desc,jDesc] of rows(`孤军护符|Solo Amulet|孤軍の護符|A lead without support · direct damage +35%.|支援なしの前衛は直接ダメージ+35%。
协同徽记|Synergy Crest|協同の紋章|A lead with a support · attack speed +20%.|支援ありの前衛は攻撃速度+20%。
百艺纹章|Hundred Arts Crest|百芸の紋章|Each unique class on the team · all direct damage +4%.|チームにいる職業1種類ごとに、全体の直接ダメージ+4%。
空位战旗|Empty Slot Banner|空き枠の戦旗|Each empty lead slot · all direct damage +25%.|空き前衛枠1つごとに、全体の直接ダメージ+25%。
援护之盾|Escort Shield|援護の盾|Each support · 12 shield at battle start.|支援1体ごとに開戦時盾+12。
反震核心|Rebound Core|反震の核|When a lead gains shield by acting · deal 40% of that gain as damage.|前衛が行動で盾を得た時、その量の40%をダメージに。
圣光棱镜|Sacred Prism|聖光のプリズム|Each heal (overheal included) · 50% of the amount as damage.|回復量（過剰回復含む）の50%をダメージに。
毒息吊坠|Venom Pendant|毒息のペンダント|Each group applying poison heals 1 HP/s.|毒を付与した各グループは毎秒HP1回復。
炽焰之心|Blazing Heart|熾炎の心|Burn damage +60%.|炎上ダメージ+60%。
濒死狂怒|Dying Rage|瀕死の怒り|At 50% HP or less · attack speed +40%.|HPが半分以下のとき、攻撃速度+40%。
寒霜王冠|Frost Crown|寒霜の冠|With an Ice Witch on the team · all direct damage +25%.|チームに氷巫女がいる時、全体の直接ダメージ+25%。
八连战鼓|Eight-Beat Drum|八連の戦鼓|Teamwide, every 8th lead action deals its direct damage twice.|チーム通算で前衛の8回目の行動ごとに、その直接ダメージを追加で1回発生。
成长战刃|Growth Blade|成長の戦刃|Lead Lv.2+ · +10% direct damage per level above 1.|前衛はLv.2以上で、Lv.1を超える1レベルごとに直接ダメージ+10%。
导师印记|Mentor's Mark|導師の印|Support effects use Lv.+1.|支援効果のレベルを+1として扱う。
荆棘护甲|Thorn Armor|茨の鎧|Each enemy attack · reflect 15 damage.|敵の攻撃ごとに15の反撃ダメージ。
不灭之心|Undying Heart|不滅の心|First lethal hit · survive with 50 HP.|初回の致命ダメージをHP50で耐える。
镀金罗盘|Gilded Compass|金メッキの羅針盤|Gain 2 extra gold per victory.|勝利ごとに金貨を追加で2獲得。
行商印章|Merchant's Seal|行商の印|First reroll each round is free.|各ラウンドの初回リロールは無料。
旧日勋章|Bygone Medal|旧日の勲章|When obtained · captain +2 Lv.|取得時、隊長のLv.+2。
双面银币|Two-Faced Coin|両面の銀貨|First normal recruit each round costs 1 gold.|各ラウンドの通常募集1体目は金貨1。
孤王之冠|Lone King's Crown|孤王の冠|With exactly 1 lead · attack speed +100%, max HP +80.|前衛が1体のみのとき、攻撃速度+100%、最大HP+80。
双子星|Twin Stars|双子星|Exactly 2 leads share supports. With exactly 2 supports, both leads get +2 Lv.|前衛がちょうど2体のとき支援を共有し、支援も2体なら前衛2体のLv.+2。
双生契约|Twin Pact|双生の契約|A lead with an adjacent same-name lead gains half (rounded up) the highest adjacent base Lv as extra Lv.|隣に同名前衛がいる前衛は、隣接する同名前衛の元のレベルの最大値の半分（切り上げ）のLvを得る。
镜像棱镜|Mirror Prism|ミラープリズム|A support also buffs the lead to its right at half Lv (rounded up). Auras don't repeat.|支援は右隣の前衛にも半Lv（切り上げ）で作用し、オーラは重複しない。
永燃火种|Everburning Ember|永燃の火種|Each burn application adds 1 extra stack.|炎上を付与するたび、追加で1スタック。
熔盾炉|Shield Furnace|溶盾炉|Every 5s · consume all shield. Deal 180% of it as damage.|5秒ごとに盾を全消費し、その180%のダメージ。
鲜血圣杯|Blood Chalice|鮮血の聖杯|When HP is self-spent · deal 250% of the actual loss as damage.|HPを自傷したとき、実際の減少量の250%をダメージに。
逆转沙漏|Reversal Hourglass|逆転の砂時計|All leads start at -30% attack speed. Each lead's own actions add +8%, stacking.|前衛全員の初期攻撃速度-30%、自身の行動ごとに+8%ずつ累積。
黄金诅咒|Golden Curse|黄金の呪い|Gain 3 gold. Direct damage +10% per gold held.|金貨3を獲得。所持金1ごとに直接ダメージ+10%。`)){
 words.set(name,[en,ja])
 words.set(Camp.relics.find(r=>r[0]===name)[1],[desc,jDesc])
}
const pattern=new RegExp([...words.keys()].sort((a,b)=>b.length-a.length).map(k=>k.replace(/[.*+?^${}()|[\]\\]/g,'\\$&')).join('|'),'g')
function T(text){
 if(lang==='zh'||!text)return text
 return text.replace(pattern,key=>words.get(key)[Number(lang==='ja')])
}
function languageMenu(){
 return '<select class="language" aria-label="语言">'+Object.entries(locales).map(([k,v])=>'<option value="'+k+'" '+(lang===k?'selected':'')+'>'+v+'</option>').join('')+'</select>'
}
function applyLocale(){
 document.documentElement.lang=lang==='zh'?'zh-CN':lang
 document.title=T('勇者挤一挤！')+' · v0.12.3'
 document.querySelector('#logo b').textContent={zh:'勇者挤一挤！',en:'Scoot Over!',ja:'勇者さん！'}[lang]
 for(const [selector,label] of [['#audio','游戏声音'],['#help','玩法说明']])document.querySelector(selector).ariaLabel=T(label)
 for(const [selector,label] of [['#returnGuild','返回公会'],['#undo','↶ 撤回'],['.team strong',' 远征小队'],['#left label','出战阵容']])document.querySelector(selector).lastChild.textContent=T(label)
}
document.addEventListener('change',e=>{
 if(!e.target.matches('.language'))return
 const fromSettings=!!document.querySelector('#prefMusic')
 lang=e.target.value
 try{localStorage.setItem('raid-lang',lang)}catch{}
 applyLocale()
 render()
 if(fromSettings)settings()
 else home()
})
applyLocale()

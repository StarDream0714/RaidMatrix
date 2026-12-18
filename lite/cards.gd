extends RefCounted

const TAG := ["刃", "火", "盾", "星"]
const STAGES := ["苔岩守卫", "熔炉双翼", "蚀星龙王"]
# 名称、图标、发出、接收、间隔(0.1s)、主动、响应、邻格增幅
const LIST := [
	["连斩","twin_fangs",0,1,13,"hit",15,"hit",22,0],
	["星钢斧","core_cleave_axe",0,3,30,"hit",47,"grow",8,0],
	["城破","sunder_halberd",0,2,28,"bash",33,"charge",10,0],
	["烈刃","serrated_axe",0,0,21,"hit",27,"burn",2,0],
	["匕首","switchblade",0,2,10,"hit",9,"hit",24,0],
	["斩决","diamond_executioner",0,1,43,"burst",57,"grow",11,0],
	["战鼓","battle_drum",0,0,24,"hit",19,"shield",16,25],
	["银弩","buckshot_pistol",0,3,16,"hit",21,"charge",7,0],
	["虹吸刃","vamp_cleaver",0,0,26,"hit",39,"heal",18,0],
	["旋风","whirlwind_blade",0,2,36,"hit",60,"bash",18,0],
	["火种","ember_wand",1,0,19,"burn",2,"hit",18,0],
	["流星","meteor_tome",1,3,35,"hit",56,"burn",3,0],
	["火炮","grape_cannon",1,1,33,"burst",38,"charge",11,0],
	["火药桶","powder_horn",1,2,25,"burn",2,"burst",11,20],
	["余烬","frostfire_orb",1,1,16,"hit",17,"burn",2,0],
	["日冕","diamond_solaris",1,0,40,"burn",5,"charge",9,0],
	["燎原","flame_catalyst",1,3,18,"hit",19,"burst",12,0],
	["焊枪","weld_spark",1,2,13,"hit",14,"shield",15,0],
	["焚香","sunfire_censer",1,1,30,"burn",3,"heal",16,0],
	["熔核","arcane_mortar",1,0,38,"burst",50,"grow",10,0],
	["小圆盾","vanguard_buckler",2,3,18,"shield",14,"bash",16,0],
	["反击","retribution_plate",2,0,28,"bash",31,"shield",14,0],
	["堡垒","diamond_citadel",2,2,36,"shield",34,"grow",5,0],
	["熔铁","thorn_mail",2,1,24,"shield",18,"burn",2,0],
	["塔盾","core_frost_aegis",2,0,32,"shield",28,"charge",9,0],
	["盾击","shield_bash",2,2,24,"bash",24,"bash",15,0],
	["守护旗","phalanx_banner",2,3,27,"shield",16,"hit",17,25],
	["寒铁锤","frost_hammer",2,1,32,"hit",44,"burst",11,0],
	["镜盾","mirror_shield",2,2,16,"shield",11,"hit",22,0],
	["重拳","titan_gauntlet",2,0,38,"hit",60,"grow",10,0],
	["星矢","arcane_orb",3,2,15,"hit",19,"shield",14,0],
	["圣泉","life_spring",3,1,26,"heal",20,"hit",25,0],
	["钟摆","wind_hourglass",3,0,12,"hit",10,"grow",3,0],
	["极光","radiant_lance",3,3,29,"hit",44,"charge",12,0],
	["日晷","chrono_array",3,1,23,"hit",21,"charge",7,25],
	["灵灯","light_ward",3,0,25,"heal",16,"burn",2,0],
	["星环","judgment_halo",3,2,30,"bash",36,"grow",7,0],
	["回音","blessing_bell",3,3,18,"heal",12,"shield",16,0],
	["雷针","spark_coil",3,1,14,"hit",15,"burst",9,0],
	["星核","diamond_singularity",3,3,46,"hit",85,"hit",30,0]
]

static func card(id:int, lv:=1) -> Dictionary:
	var k:Array=LIST[id]
	var mul:=1.0+(lv-1)*0.55
	return {"id":id,"lv":lv,"name":k[0],"icon":k[1],"tag":k[2],"need":k[3],"cd":k[4],
		"act":k[5],"power":roundi(k[6]*mul),"bonus":k[7],"value":roundi(k[8]*mul),"aura":k[9]}

static func effect(kind:String,n:int) -> String:
	match kind:
		"hit": return "伤害 %d"%n
		"shield": return "护盾 +%d"%n
		"heal": return "治疗 %d"%n
		"burn": return "灼烧 +%d"%n
		"grow": return "本战威力 +%d"%n
		"charge": return "快进 %.1f 秒"%(n*0.1)
		"bash": return "%d + 盾×25%%"%n
		"burst": return "%d + 灼烧×2"%n
	return ""

static func matches(src:Dictionary,dst:Dictionary) -> bool:
	return not src.is_empty() and not dst.is_empty() and src.tag==dst.need

static func boss(i:int,players:int) -> Dictionary:
	return {"name":STAGES[i/2],"hp":([600,960,1300,1700,2100,2600] if players==1 else [700,1180,1680,2150,2750,3550])[i]*players,
		"damage":([42,47,51,54,58,62] if players==1 else [46,52,57,62,66,73])[i]*players,"interval":[32,30,29,28,27,26][i]}

static func team(players:int) -> int:
	return 260*players

extends RefCounted
# 在局部坐标下绘制三种对称的守关兽。
const INK := Color("111933")
const IVORY := Color("fff0bf")
const GOLD := Color("f7b755")
static func facet(c:CanvasItem,points:Array,col:Color):
	var p:=PackedVector2Array()
	for i in range(0,points.size(),2):p.append(Vector2(points[i],points[i+1]))
	c.draw_colored_polygon(p,col)
	p.append(p[0])
	c.draw_polyline(p,INK,2.4,true)

static func beast(c:CanvasItem,at:Vector2,k:int,zoom:float,t:float,flash:float):
	var light:Color=[Color("aafaad"),Color("ffb056"),Color("e2a9ff")][k]
	var mid:Color=[Color("22b990"),Color("ef5945"),Color("a464ff")][k].lerp(Color.WHITE,flash)
	var dark:Color=[Color("17636d"),Color("8f3242"),Color("4c3897")][k]
	var bob:=sin(t*2.2)*3
	c.draw_set_transform(at,0,Vector2.ONE*zoom)
	for i in [108,97,79]:
		c.draw_arc(Vector2.ZERO,i,0,TAU,96,Color(light,0.26),1.3,true)
	for i in 20:
		var dir:=Vector2.from_angle(t*0.15+i*TAU/20)
		c.draw_line(dir*93,dir*(105 if i%5==0 else 99),GOLD,1.8,true)
	for side in [-1,1]:
		var scale:=Vector2(side*zoom,zoom)
		c.draw_set_transform(at+Vector2(0,bob*zoom),side*bob*0.015,scale)
		if k==0:
			facet(c,[13,14,51,-43,97,-49,123,-18,110,22,66,42],dark)
			facet(c,[51,-43,93,-63,133,-35,107,-19,68,-16],light)
			facet(c,[107,-19,133,-35,127,6,95,40],mid)
			facet(c,[85,-12,109,-11,92,22,76,13],GOLD)
			facet(c,[43,-37,52,-75,85,-87,71,-59],mid)
		else:
			facet(c,[30,-4,83,-62,153,-81,119,-40,151,-29,108,-10,134,9,76,29,84,50,35,28],dark)
			facet(c,[29,-5,76,-72,157,-84,98,-55,68,-25],mid)
			facet(c,[74,-70,154,-84,101,-66,67,-46],IVORY)
			for j in 3:
				c.draw_line(Vector2(52,j*15),Vector2(121-j*9,-35+j*27),light,3,true)
		c.draw_set_transform(at+Vector2(0,bob*zoom),0,scale)
		facet(c,[0,21,54,-5,77,29,47,58,9,74,0,70],dark)
		facet(c,[0,40,67,13,48,47,0,68],mid)
		facet(c,[0,41,58,16,40,38,0,54],IVORY)
		facet(c,[15,-22,47,-45,65,-80,72,-39,57,-11,32,5],GOLD)
		facet(c,[47,-45,65,-80,63,-42,39,-22],IVORY)
		facet(c,[0,-58,33,-46,55,-18,40,17,0,42],mid)
		facet(c,[0,-46,24,-39,40,-25,8,-5,0,-11],light)
		facet(c,[0,-7,55,-28,43,9,0,34],INK)
		facet(c,[10,2,42,-15,32,1,16,8],Color.WHITE)
		facet(c,[0,29,53,4,46,27,16,43,0,39],light)
		if k==2:
			facet(c,[9,-43,19,-86,34,-47,30,-32],GOLD)
			facet(c,[18,31,32,25,22,52],IVORY)
	c.draw_set_transform(at+Vector2(0,bob*zoom),0,Vector2.ONE*zoom)
	facet(c,[0,-76,19,-48,0,-17,-19,-48],GOLD)
	facet(c,[0,-63,9,-48,0,-31,-9,-48],dark)
	facet(c,[0,6,13,22,0,45,-13,22],GOLD)
	c.draw_circle(Vector2(0,54),8,INK)
	c.draw_circle(Vector2(0,54),5,light)
	c.draw_set_transform(Vector2.ZERO)

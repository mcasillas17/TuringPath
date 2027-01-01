class_name SubworldAtlas
extends RefCounted
## Each map covers consecutive chapters in every tour. The two ferry
## itineraries share one painting and have their own legs between ports.
const Art := preload("res://journey/waymark.gd")
const NAMES := ["Home & Park","Eastside","Puget Sound","The Cascades","Canals & Plazas","Art & History","Highlands"]
const FILES := ["redmond","eastside","sound","cascades","canals","museo","highlands"]
const START := [0,2,4,8,10,12,14,16]
# Coordinates are measured on the 1024 × 1536 source art.
const PINS := {
	"home":Vector2(312,526),
	"park":Vector2(619,1234),
	"redmond":Vector2(692,486),
	"kirkland":Vector2(312,1183),
	"bainbridge":Vector2(231,448),
	"seattle":Vector2(767,443),
	"alki":Vector2(752,1148),
	"orcas":Vector2(229,1146),
	"snow":Vector2(309,418),
	"orchard":Vector2(609,1231),
	"xochimilco":Vector2(307,483),
	"coyoacan":Vector2(496,1209),
	"san_angel":Vector2(642,516),
	"museo":Vector2(380,1322),
	"ajusco":Vector2(289,441),
	"marquesa":Vector2(662,1156),
}
const ROADS := {
	"home_park":[
		Vector2(465,519),Vector2(571,524),Vector2(548,556),Vector2(453,609),Vector2(455,647),
		Vector2(586,700),Vector2(601,753),Vector2(518,750),Vector2(423,791),Vector2(370,859),
		Vector2(377,889),Vector2(445,929),Vector2(433,987),Vector2(335,1050),Vector2(335,1103),
		Vector2(380,1166),Vector2(360,1206),Vector2(458,1234),
	],
	"redmond_kirkland":[
		Vector2(533,458),Vector2(405,456),Vector2(317,453),Vector2(375,556),Vector2(375,602),
		Vector2(201,647),Vector2(176,692),Vector2(226,733),Vector2(395,776),Vector2(455,755),
		Vector2(478,786),Vector2(433,914),Vector2(569,980),Vector2(584,1017),Vector2(476,1110),
	],
	"bainbridge_seattle":[
		Vector2(287,518),Vector2(316,588),Vector2(455,617),Vector2(587,615),Vector2(713,588),Vector2(734,524),
	],
	"seattle_alki":[
		Vector2(735,512),Vector2(713,588),Vector2(735,667),Vector2(688,770),
		Vector2(652,896),Vector2(596,997),Vector2(619,1118),
	],
	"alki_orcas":[
		Vector2(760,1236),Vector2(805,1282),Vector2(750,1350),Vector2(611,1372),Vector2(458,1314),
		Vector2(342,1236),
	],
	"alki_bainbridge":[
		Vector2(634,1122),Vector2(516,1100),Vector2(478,1034),Vector2(560,892),
		Vector2(574,822),Vector2(388,739),Vector2(247,660),Vector2(234,546),
	],
	"bainbridge_orcas":[
		Vector2(156,496),Vector2(84,577),Vector2(23,682),Vector2(20,981),
		Vector2(57,1066),Vector2(114,1102),
	],
	"orchard_snow":[
		Vector2(398,1244),Vector2(262,1226),Vector2(287,1171),Vector2(483,1078),Vector2(486,995),
		Vector2(548,937),Vector2(664,891),Vector2(699,856),Vector2(873,796),Vector2(901,768),
		Vector2(813,725),Vector2(702,692),Vector2(591,680),Vector2(498,692),Vector2(589,655),
		Vector2(581,627),Vector2(443,587),Vector2(418,559),Vector2(465,516),Vector2(604,478),
		Vector2(639,448),Vector2(564,383),Vector2(468,398),
	],
	"xochimilco_coyoacan":[
		Vector2(148,466),Vector2(106,519),Vector2(136,572),Vector2(287,657),Vector2(312,718),
		Vector2(174,801),Vector2(209,891),Vector2(65,980),Vector2(73,1042),Vector2(118,1100),
		Vector2(91,1204),Vector2(159,1251),Vector2(312,1256),
	],
	"san_angel_museo":[
		Vector2(433,456),Vector2(455,491),Vector2(320,526),Vector2(314,587),Vector2(242,637),
		Vector2(269,690),Vector2(440,745),Vector2(425,778),Vector2(531,821),Vector2(647,786),
		Vector2(823,828),Vector2(913,879),Vector2(881,967),Vector2(893,1012),Vector2(999,1100),
		Vector2(964,1181),Vector2(883,1239),Vector2(745,1294),Vector2(757,1337),Vector2(639,1360),
	],
	"ajusco_marquesa":[
		Vector2(468,393),Vector2(496,415),Vector2(468,471),Vector2(569,519),Vector2(543,546),
		Vector2(443,592),Vector2(538,650),Vector2(375,697),Vector2(380,760),Vector2(516,836),
		Vector2(408,924),Vector2(478,1012),Vector2(443,1042),Vector2(516,1098),Vector2(470,1146),
	],
}
# Inclusive bend indices at the water's edge on the Sound painting.
const PIERS := {
	"bainbridge_seattle":Vector2i(1,4), "seattle_alki":Vector2i(1,4),
	"alki_orcas":Vector2i(1,5), "alki_bainbridge":Vector2i(0,7),
	"bainbridge_orcas":Vector2i(1,4)
}
const GLINTS := [
	[Vector2(782,415),Vector2(865,312),Vector2(239,730),Vector2(541,856),Vector2(377,924),Vector2(151,1050),Vector2(103,1105),Vector2(901,778)],
	[Vector2(782,149),Vector2(209,584),Vector2(106,690),Vector2(961,1219),Vector2(800,1340),Vector2(637,1415),Vector2(433,1370),Vector2(823,1108)],
	[Vector2(352,378),Vector2(556,436),Vector2(908,619),Vector2(433,612),Vector2(181,750),Vector2(196,962),Vector2(735,1377),Vector2(923,1151),Vector2(337,1491)],
	[Vector2(352,307),Vector2(581,249),Vector2(838,325),Vector2(858,519),Vector2(677,587),Vector2(382,886),Vector2(141,949),Vector2(780,833)],
	[Vector2(161,199),Vector2(350,254),Vector2(526,408),Vector2(780,272),Vector2(697,574),Vector2(873,562),Vector2(564,650),Vector2(840,1065)],
	[Vector2(234,1161),Vector2(320,1103),Vector2(360,1176),Vector2(667,899),Vector2(855,1392),Vector2(159,277),Vector2(855,398)],
	[Vector2(767,415),Vector2(697,612),Vector2(523,720),Vector2(277,891),Vector2(231,1231),Vector2(60,1163),Vector2(86,1304)],
]

static func index_for(slot: int) -> int:
	for i in FILES.size():
		if slot<START[i+1]:
			return i
	return FILES.size()-1

static func road(origin: String, destination: String) -> Array:
	return ROADS[origin+"_"+destination]

static func ambient(canvas: Control, area: int, scene: Rect2, time: float) -> void:
	var scale_by := clampf(scene.size.x/422,.8,1.8)
	if FILES[area]=="sound":
		# A small flock glides over the ferry lane, then the sky goes quiet.
		var f := fposmod(time/21+.12,1)
		if f<.55:
			for i in 3:
				var x := f*1.9-.035*i
				if x<=.02 or x>=.98:
					continue
				var p := scene.position+Vector2(x,.42+.017*i+.023*sin(f*10))*scene.size
				var wing := roundf(2+2*sin(time*4.8+i))
				for direction in [-1,1]:
					for k in 3:
						var a := (p+Vector2(direction*k*2,-wing*k*.5)*scale_by).round()
						canvas.draw_rect(Rect2(a,Vector2(3,3)*scale_by),Color("31455b"))
						canvas.draw_rect(Rect2(a,Vector2(3,2)*scale_by),Color("fffef6"))
		return
	var snowy: bool=FILES[area]=="cascades"
	var shade := Color(["fff6d8","ffb14c","ffffff","f2fdff","e5b2ff","ffacd7","ebdd89"][area])
	for i in (17 if snowy else 5):
		var t := fposmod(time/(6.5+fmod(i*3.4,4.1))+i*.613,1)
		var u := fposmod(i*.363+.09,1)+.018*sin(i+8*t)
		var v := t*.31 if snowy else .19+.52*fposmod(.162+i*.611,1)+.18*(t-.5)
		if u<.02 or u>.98:
			continue
		var pos := (scene.position+scene.size*Vector2(u,v)).round()
		var tint := Color(shade,sin(t*PI)*.91)
		canvas.draw_rect(Rect2(pos,Vector2.ONE*2.7*scale_by),tint)
		if not snowy:
			canvas.draw_rect(Rect2(pos+Vector2(2,2*signf(cos(17*t)))*scale_by,Vector2.ONE*2.2*scale_by),tint)
	if area in [0,4,5,6]:
		var f := fposmod(time/16+area*.32,1)
		if f<.46:
			var uv := Vector2(.28+f+.05*sin(f*20),.65-.44*f+.023*sin(f*39))
			var pos := (scene.position+scene.size*uv).round()
			var span := Vector2(19,15)*scale_by
			canvas.draw_texture_rect(Art.butterfly(int(time*7)%4,area==0),Rect2(pos-span*.5,span),false,Color(1,1,1,minf(1,5*sin(PI*f/.46))))

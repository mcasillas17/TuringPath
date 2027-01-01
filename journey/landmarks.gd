class_name PlaceLandmarks
extends RefCounted
## The art is one landscape per place. Each visit uncovers a band farther
## up that same painting. Coordinates are fractions of the source panel.
const PAIRS := [
	["home","redmond"],["kirkland","seattle"],["alki","bainbridge"],
	["orcas","orchard"],["snow","xochimilco"],["coyoacan","san_angel"],
	["museo","ajusco"],["marquesa"]
]
# First visit, left and right on the second, left and right on the third.
const NAMES := {
	"home":["The Lobby","Living Room","Kitchen","Roof Garden","Sun Deck"],
	"redmond":["Clock Plaza","Market Stalls","The Bakery","Pavilion","Old Depot"],
	"kirkland":["The Pier","Flower Market","Marina","Art Gallery","Gazebo"],
	"seattle":["Space Needle","Great Wheel","Pike Place","Ferry Dock","Skyline"],
	"alki":["Beach Volley","Tide Pools","Beach Shops","City View","Fishing Pier"],
	"bainbridge":["Ferry Landing","Main Street","Sailboats","Red Bridge","Island Cottage"],
	"orcas":["Lookout","Kayak Cove","Mountain Lake","Campsite","Falls"],
	"orchard":["Apple Stand","Red Barn","Cider Mill","Tractor Trail","Windmill","Pond"],
	"snow":["The Lodge","Sled Run","Frozen Lake","Ski Lift","Summit","Campfire"],
	"xochimilco":["Trajinera","Canal Path","Flower Beds","Fruit Market","Greenhouse","Chinampas"],
	"coyoacan":["Coyotes","Blue House","Ice Cream","The Church","Mercado"],
	"san_angel":["The Chapel","Bazaar","The Fountain","Art Studio","Courtyard"],
	"museo":["El Paraguas","Stone Heads","Sun Stone","Water Garden","Temple"],
	"ajusco":["Sheep Pen","Forest Gate","Lupines","Footbridge","Rocky Peak","Cabin"],
	"marquesa":["Pasture","Farmhouse","Stables","Picnic Spot","The Village","Cascade"],
	"park":["Fetch Field","Ring Meadow","Agility","Riverside","Digging Grounds","Forest Trails","Dog Beach"]
}
const PARK := [Vector2(.21,.548),Vector2(.47,.79),Vector2(.79,.548),
	Vector2(.24,.343),Vector2(.77,.343),Vector2(.22,.184),Vector2(.76,.184)]
const UPPER := [Vector2(.235,.538),Vector2(.765,.538),Vector2(.235,.237),Vector2(.765,.237)]

static func sections(chapters: Array[Dictionary], place: String) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	var names: Array=NAMES[place]
	var visit := 0
	for id in chapters.size():
		var c := chapters[id]
		if c.place!=place:
			continue
		var count := names.size()-4 if visit==0 else 2
		var start: int=c.start
		for k in count:
			var n := result.size()
			var last: int=c.start+floori(float(c.last-c.start+1)*(k+1)/count)-1
			var at := Vector2(.5,.884)
			if place=="park":
				at=PARK[n]
				if n==1:
					last=28 # Walk 30 introduces agility.
			elif visit>0:
				at=UPPER[(visit-1)*2+k]
			elif count==2:
				at=Vector2(.245 if k==0 else .755,.84)
			result.append({"name":names[n],"at":at,"start":start,"last":last,"chapter":id,"visit":visit})
			start=last+1
		visit+=1
	return result

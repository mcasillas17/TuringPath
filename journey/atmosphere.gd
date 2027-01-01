class_name PlaceAtmosphere
extends RefCounted
## Each glint is pinned to water or glass on its own painting. All other
## details live in world coordinates too, so they stay put during a pan.
const Art := preload("res://journey/waymark.gd")
const LIGHTS := {
	"park":[[.45,.516],[.34,.39],[.62,.29],[.93,.13]],
	"home":[[.46,.66],[.67,.65],[.26,.34]],
	"redmond":[[.47,.61],[.79,.43],[.29,.16]],
	"kirkland":[[.94,.86],[.18,.64],[.70,.57],[.86,.20]],
	"seattle":[[.14,.56],[.45,.87],[.08,.25],[.19,.39]],
	"alki":[[.26,.94],[.62,.97],[.33,.52],[.27,.18]],
	"bainbridge":[[.51,.90],[.66,.85],[.9,.55],[.41,.21]],
	"orcas":[[.07,.65],[.18,.47],[.83,.44],[.68,.22]],
	"orchard":[[.31,.70],[.57,.82],[.71,.2]],
	"snow":[[.67,.83],[.22,.41],[.48,.69]],
	"xochimilco":[[.19,.89],[.52,.845],[.48,.63],[.55,.26]],
	"coyoacan":[[.34,.77],[.61,.76],[.55,.71]],
	"san_angel":[[.6,.73],[.81,.47],[.79,.17]],
	"museo":[[.41,.86],[.58,.84],[.46,.73],[.18,.19]],
	"ajusco":[[.67,.52],[.88,.35],[.5,.72]],
	"marquesa":[[.50,.59],[.61,.29],[.71,.19]]
}
const PETALS := {
	"park":"fff4a6","redmond":"ff9581","orchard":"ffd8c5","coyoacan":"efbcff",
	"san_angel":"ff94cf","xochimilco":"ffcd56","museo":"e1b4ff","bainbridge":"ffa366"
}

static func draw(c: Control, place: String, scene: Rect2, t: float) -> void:
	var scale_by := clampf(scene.size.x/500.0,.8,1.4)
	var k := 0
	for point: Array in LIGHTS[place]:
		var center := scene.position+scene.size*Vector2(point[0],point[1])
		var phase := fposmod(t*(.21+k*.017)+.31*k,1)
		if phase<.22:
			c.glint(center,sin(phase*PI/.22)*5*scale_by,Color("fff8bc"))
		k+=1
	var snow := place=="snow"
	var indoors := place=="home"
	var count := 23 if snow else (8 if indoors else 4)
	for i in count:
		var f := fposmod(t/(7.9+fmod(i*3.7,6.1))+i*.667,1)
		var x := fposmod(i*.39+.11,1)+.032*sin(7*f+i)
		var y := f if snow else fposmod(i*.217+.57,1)+(.19 if indoors else .29)*(f-.5)
		var tint := Color(PETALS.get(place,"fffbd2"),(.55 if indoors else .9)*sin(PI*f))
		var a := (scene.position+scene.size*Vector2(x,y)).round()
		var unit := (2.8 if snow else 2.1)*scale_by
		c.draw_rect(Rect2(a,Vector2.ONE*unit),tint)
		if place in PETALS:
			c.draw_rect(Rect2(a+Vector2(unit,-unit*signf(cos(f*18))),Vector2.ONE*unit),tint)
	if place in ["park","ajusco","marquesa","orchard","redmond","orcas"]:
		var f := fposmod(t*.067+.07,1)
		if f<.54:
			var uv := Vector2(.29+.7*f+.03*cos(f*27),.79-.33*f+.02*sin(f*38))
			var pos := (scene.position+scene.size*uv).round()
			var span := Vector2(20,16)*scale_by
			c.draw_texture_rect(Art.butterfly(int(t*8)%4,place in ["orcas","redmond"]),Rect2(pos-span*.5,span),false,Color(1,1,1,minf(1,6*sin(f*PI/.54))))

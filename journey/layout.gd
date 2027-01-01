class_name AdaptiveLayout
extends RefCounted

## Fit the hands-on parts inside the safe area. A separating cutout takes
## precedence over the size heuristic. Otherwise a central gutter keeps a
## book-style screen's crease clear. Return rectangles in window pixels.
static func panes(frame: Rect2, cutouts: Array, tabletop: bool) -> Array[Rect2]:
	var pages: Array[Rect2] = []
	var mid := frame.get_center()
	var horizontal := tabletop
	var divider := mid.y if horizontal else mid.x
	var gutter := maxf(8,minf(frame.size.x,frame.size.y)*0.022)
	# Keep each column at 70% scale or larger for readable type, unless
	# the 700-unit portrait layout would shrink a short phone even more.
	var one_scale := frame.size.y/700.0
	var side_scale := (frame.size.x*0.5-gutter)/432.0
	var split := tabletop or (frame.size.x>=frame.size.y*0.80 and side_scale>=minf(0.70,one_scale))
	for cutout: Rect2 in cutouts:
		var r := frame.intersection(cutout)
		if not r.has_area():
			continue
		var v := r.size.y>frame.size.y*0.65 and absf(r.get_center().x-mid.x)<frame.size.x*0.18
		var h := r.size.x>frame.size.x*0.65 and absf(r.get_center().y-mid.y)<frame.size.y*0.18
		if v or h:
			split=true
			horizontal=h
			divider=r.get_center().y if h else r.get_center().x
			gutter+=(r.size.y if h else r.size.x)*0.5
			break
	if not split:
		pages.append(frame)
		return pages
	var first := frame
	var second := frame
	if horizontal:
		first.end.y=divider-gutter
		second.position.y=divider+gutter
		second.end=frame.end
	else:
		first.end.x=divider-gutter
		second.position.x=divider+gutter
		second.end=frame.end
	pages.append(second)
	pages.append(first)
	return pages

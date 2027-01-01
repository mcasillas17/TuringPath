extends SceneTree
## Measure the decisions along each certified route with a full move allowance.
## Run with -- /path/to/metrics.json. No saved games or editor overrides used.
const Solver := preload("res://core/solver.gd")
const Rules := Solver.Rules
const Catalog := preload("res://core/catalog.gd")
var levels := []
var results := []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or FileAccess.file_exists(args[0]):
		printerr("Supply a new absolute output file path.")
		quit(1)
		return
	levels=Catalog.campaign()
	results.resize(levels.size())
	var group := WorkerThreadPool.add_group_task(measure,levels.size(),4)
	WorkerThreadPool.wait_for_group_task_completion(group)
	if null in results:
		quit(1)
		return
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	if not file:
		quit(1)
		return
	file.store_string(JSON.stringify(results))
	file.close()
	print("Analyzed ",levels.size()," walks")
	quit()

func measure(i: int) -> void:
	Solver.solve(levels[i],inspect.bind(i))

func inspect(level: Dictionary, nodes: Array, edges: Dictionary, path: Array, limit: int, i: int) -> void:
	# Work backwards to get the shortest remaining route from each discovered
	# state. States beyond the move budget cannot count as recovery options.
	var parents := []
	parents.resize(nodes.size())
	for n in nodes.size():
		parents[n]=[]
	var queue: Array[int]=[]
	var dist := PackedInt32Array()
	dist.resize(nodes.size())
	dist.fill(10000)
	for src: int in edges:
		for dst: int in edges[src]:
			if dst>=0:
				parents[dst].append(src)
			elif dst==-1 and dist[src]>1:
				dist[src]=1
				queue.append(src)
	var head := 0
	while head<queue.size():
		var child := queue[head]
		head+=1
		for parent: int in parents[child]:
			if dist[parent]>dist[child]+1:
				dist[parent]=dist[child]+1
				queue.append(parent)
	assert(dist[0]==path.size())
	var id := 0
	var pressure := 0.0
	var optimal_pressure := 0.0
	var non_power_pressure := 0.0
	var forced := 0
	var branching := 0
	var dead := 0
	var viable := 0
	var split := 0
	var series := []
	for turn in path.size():
		var here: Array=nodes[id]
		var choices: Array=edges[id]
		var options := Rules.options(level,here[0],here[1]).keys()
		var good := 0
		var best := 0
		var normal_total := 0
		var normal_good := 0
		var remaining_opt := path.size()-turn
		for idx in choices.size():
			var dst: int=choices[idx]
			var is_good := dst==-1 or (dst>=0 and dist[dst]+1<=limit-turn)
			var is_best := (dst==-1 and remaining_opt==1) or (dst>=0 and dist[dst]+1==remaining_opt)
			if is_good:
				good+=1
			if is_best:
				best+=1
			if options[idx] < Rules.USE:
				normal_total+=1
				if is_good:
					normal_good+=1
		assert(good>0 and best>0)
		if choices.size()>1:
			branching+=1
			if good==1:
				forced+=1
		dead+=choices.size()-good
		viable+=good
		pressure+=log(float(choices.size())/good)/log(2.0)
		optimal_pressure+=log(float(choices.size())/best)/log(2.0)
		if normal_total>0 and normal_good>0:
			non_power_pressure+=log(float(normal_total)/normal_good)/log(2.0)
		series.append([choices.size(),good])
		id=choices[options.find(path[turn])]
		if id>=0 and nodes[id][0].x!=here[0].x:
			split=turn+1
	results[i]={"n":i+1,"minimum":path.size(),"extra":limit-path.size(),"moves":series,"decisions":branching,"pressure":snappedf(pressure,0.01),"optimal_pressure":snappedf(optimal_pressure,0.01),"non_power_pressure":snappedf(non_power_pressure,0.01),"forced":forced,"dead":dead,"viable":viable,"split":split}

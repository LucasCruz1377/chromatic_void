extends Node2D

const BATIDA := preload("res://Scripts/FraseContrafase.gd").BATIDA
const SOM := preload("res://Assets/Ensaio/pulso.wav")
const CIFRAS := ["Am7", "Dsus4", "Cmaj7", "E7", "Gadd9"]
const INTERVALOS := [[0,3,7,10,12], [0,5,7,12,17], [0,4,7,11,12], [0,4,7,10,12], [0,4,7,14,19]]
const RAIZES := [0, -7, -9, -5, -2] # semitons a partir de Lá
const CORES := [Color("#f79bda"),Color("#a3caff"),Color("#ffc88c"),Color("#d69eff"),Color("#8ff5df")]
const AVISO := BATIDA * 4
const DURACAO := BATIDA * 16

var caminhos: Array[NodePath] = []
var centro := Vector2.ZERO
var tempo := 0.0
var tipo := 0
var eixo := Vector2.RIGHT
var ultimo_pulso := -1
var proximo_dano := {}
var participantes: Array[Node2D] = []
var defesas: Array[float] = []
var segmentos := PackedVector2Array()
var acesos := PackedByteArray()

func configurar(conjunto: Array[Node2D], cifra: int, alvo: Vector2) -> void:
	tipo = cifra
	var area := Global.obter_retangulo_area_visivel()
	centro = alvo.clamp(area.position + area.size * 0.22, area.end - area.size * 0.22)
	eixo = conjunto[0].position.direction_to(centro)
	if eixo.length_squared() < 0.5:
		eixo = Vector2.RIGHT
	for musico in conjunto:
		caminhos.append(NodePath(str(musico.name)))
		participantes.append(musico)
		defesas.append(musico.get("multiplicador_dano_recebido"))
		musico.set("multiplicador_dano_recebido", defesas.back() * 0.45)
		musico.set("acorde", self)
		musico.set("preparando", false)
		musico.set("saltos", 0)
		musico.set("atraso_segundo", 0)
		musico.set("velocity", Vector2.ZERO)
		musico.set("recarga", musico.get("intervalo_acao"))

func _exit_tree() -> void:
	for i in participantes.size():
		var musico = participantes[i]
		if is_instance_valid(musico):
			musico.multiplicador_dano_recebido = defesas[i]
			musico.acorde = null

func _musico(i: int) -> Node2D:
	if i >= caminhos.size():
		return null
	var musico = get_parent().get_node_or_null(caminhos[i])
	if not is_instance_valid(musico) or musico.is_queued_for_deletion() or musico.morto:
		return null
	return musico

func _physics_process(delta: float) -> void:
	var autoridade := not Rede.modo_multiplayer or multiplayer.is_server()
	if autoridade:
		tempo += delta
		if tempo > AVISO + DURACAO or not _musico(0):
			queue_free()
			return
	_compor()
	_tocar()
	queue_redraw()
	if autoridade:
		for nave in get_tree().get_nodes_in_group("player"):
			if not nave.vivo or tempo < float(proximo_dano.get(nave, 0)):
				continue
			for i in acesos.size():
				if not acesos[i]:
					continue
				var perto := Geometry2D.get_closest_point_to_segment(nave.position, segmentos[2*i], segmentos[2*i+1])
				if perto.distance_squared_to(nave.position) < 15 * 15:
					nave.tomar_dano(_musico(0).get("Dano"), perto)
					proximo_dano[nave] = tempo + BATIDA * 2
					break

func _risco(a: Vector2, b: Vector2, soa: bool) -> void:
	segmentos.append(a)
	segmentos.append(b)
	acesos.append(1 if soa and tempo >= AVISO else 0)

func _compor() -> void:
	segmentos.clear()
	acesos.clear()
	var t := maxf(0, (tempo - AVISO) / BATIDA)
	var lateral := eixo.orthogonal()
	var alcance := minf(185, Global.obter_retangulo_area_visivel().size.y * 0.26)
	for i in caminhos.size():
		var musico := _musico(i)
		if not musico:
			continue
		var voz := float(i - 2)
		match tipo:
			0: # Arpejo de pinças. Cada par fecha no tempo da sua voz e reabre.
				var fase := fposmod(t - i * 0.8, 4) / 4
				var meio := centro + eixo * voz * alcance * 0.43
				var fenda := lerpf(alcance * 0.92, 12, sin(PI * fase))
				for lado in [-1, 1]:
					_risco(meio + lateral * lado * alcance, meio + lateral * lado * fenda, fase > 0.18 and fase < 0.77)
			1: # Suspensão. Martelos pendulares congelam no ápice e descem em cascata.
				var fase := fposmod(t - i * 0.66, 5) / 5
				var pivo := centro + lateral * voz * alcance * 0.46 - eixo * alcance * 0.64
				var ang := lerpf(-1.12, 1.12, smoothstep(0.2, 0.72, fase))
				var ponta := pivo + eixo.rotated(ang) * alcance * 1.35
				_risco(ponta - lateral * 12, ponta + lateral * 12, fase > 0.23 and fase < 0.73)
				_risco(pivo, ponta, false)
			2: # Cânone retrógrado. Cada voz toca sua frase e percorre a mesma curva de volta.
				var fase := fposmod(t - i * 0.72, 6) / 6
				var u := 1 - absf(2 * fase - 1)
				var base := centro + lateral * voz * alcance * 0.40
				var ponto := base + eixo * (2*u-1) * alcance + lateral * sin(u*TAU) * alcance*0.24
				_risco(ponto - eixo * 9, ponto + eixo * 9, fase > 0.08 and absf(fase-0.5)>0.07)
				for j in 10:
					var a := j / 10.0
					var b := (j + 1) / 10.0
					_risco(base + eixo*(2*a-1)*alcance + lateral*sin(a*TAU)*alcance*0.24, base + eixo*(2*b-1)*alcance + lateral*sin(b*TAU)*alcance*0.24, false)
			3: # Dominante. As cordas pinçadas estalam em direção à marca e recuam.
				var fase := fposmod(t - i * 0.71, 4) / 4
				var direcao := eixo.rotated(i * TAU / 5)
				var ponta := centro + direcao * alcance
				var arco := ponta - direcao * alcance * 0.95 * sin(PI * clampf((fase - 0.38)/0.40,0,1))
				_risco(ponta + direcao.orthogonal()*42, arco, fase >= 0.38 and fase < 0.78)
				_risco(arco, ponta - direcao.orthogonal()*42, fase >= 0.38 and fase < 0.78)
			4: # A nona acrescenta uma voz. Uma tecla cala enquanto as demais batem em pares.
				var passo := floori(t / 2)
				var fase := fmod(t, 2)/2
				var base := centro + lateral * voz * alcance * 0.43
				if i == (passo * 2) % 5:
					continue
				var ponta := base + eixo * lerpf(-alcance, alcance, smoothstep(0.25,0.93,fase)) * (1 if i % 2 == 0 else -1)
				_risco(ponta - lateral*alcance*0.19, ponta + lateral*alcance*0.19, fase > 0.25)

func _tocar() -> void:
	var pulso := floori(tempo/BATIDA)
	if pulso == ultimo_pulso:
		return
	ultimo_pulso = pulso
	var som := AudioStreamPlayer2D.new()
	som.stream = SOM
	som.bus = &"Sound"
	som.volume_db = -16
	som.pitch_scale = pow(2.0, (RAIZES[tipo] + INTERVALOS[tipo][pulso % 5])/12.0)
	add_child(som)
	som.position = centro
	som.finished.connect(som.queue_free)
	som.play()

func _draw() -> void:
	var cor: Color = CORES[tipo]
	for i in acesos.size():
		var a := segmentos[2*i]
		var b := segmentos[2*i+1]
		if acesos[i]:
			draw_line(a,b,Color(cor,0.28),12,true)
			draw_line(a,b,cor,5,true)
		else:
			draw_line(a,b,Color(cor,0.31),1.3,true)
	for i in caminhos.size():
		var musico := _musico(i)
		if musico:
			draw_arc(musico.position, 24 if i else 32, tempo + i, tempo + i + TAU * 0.86, 30, cor, 2, true)
	draw_string(ThemeDB.fallback_font, centro + Vector2(-15,-16), CIFRAS[tipo], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, cor)

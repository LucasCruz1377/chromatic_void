extends Node2D

const BATIDA := preload("res://Scripts/FraseContrafase.gd").BATIDA
const COR := Color("#eda1ff")
const SOM := preload("res://Assets/Ensaio/pulso.wav")
const NOTAS := [1.0, 1.189207, 1.498307] # Lá, dó, mi.

var regentes: Array[int] = []
var caminhos: Array[NodePath] = []
var centro := Vector2.ZERO
var tempo := -1.0
var montagem := 0.0
var ultimo_pulso := -1
var atingidos := {}

func configurar(trio: Array[Node2D]) -> void:
	var area := Global.obter_retangulo_area_visivel().grow(-24)
	var raio := minf(100, minf(area.size.x, area.size.y) * 0.23)
	for musico in trio:
		centro += musico.position / 3
	centro = centro.clamp(area.position + Vector2.ONE * raio, area.end - Vector2.ONE * raio)
	for i in trio.size():
		var musico = trio[i]
		if musico.estilo == InimigoSetorialBase.Estilo.CLAVE_DO:
			regentes.append(i)
		caminhos.append(NodePath(str(musico.name)))
		musico.acorde = self
		musico.destino_acorde = centro + Vector2.UP.rotated(i * TAU / 3) * raio
		musico.velocity = Vector2.ZERO
		musico.recarga = musico.intervalo_acao

func _musico(i: int) -> Node2D:
	if i >= caminhos.size():
		return null
	var musico = get_parent().get_node_or_null(caminhos[i])
	if not is_instance_valid(musico) or musico.is_queued_for_deletion() or musico.morto:
		return null
	return musico

func _physics_process(delta: float) -> void:
	queue_redraw()
	if Rede.modo_multiplayer and not multiplayer.is_server():
		_tocar_pulso()
		return
	var presentes := 0
	var prontos := 0
	for i in caminhos.size():
		var musico = _musico(i)
		if not musico:
			# A saída da regente desfaz a formação inteira.
			if i in regentes:
				queue_free()
				return
			continue
		presentes += 1
		if musico.position.distance_to(musico.destino_acorde) < 12:
			prontos += 1
	if presentes < 2:
		queue_free()
		return
	if tempo < 0:
		montagem += delta
		if prontos == presentes:
			tempo = 0
		elif montagem > 3:
			queue_free()
		return
	tempo += delta
	_tocar_pulso()
	if tempo >= BATIDA * 3:
		for i in 3:
			var a := _musico(i)
			var b := _musico((i + 1) % 3)
			if not a or not b:
				continue
			for nave in get_tree().get_nodes_in_group("player"):
				var ponto := Geometry2D.get_closest_point_to_segment(nave.global_position, a.global_position, b.global_position)
				if not atingidos.has(nave) and ponto.distance_to(nave.global_position) < 14:
					atingidos[nave] = true
					nave.tomar_dano(a.get("Dano"), ponto)
		if tempo >= BATIDA * 3 + 0.25:
			queue_free()

func _tocar_pulso() -> void:
	if tempo < 0:
		return
	var pulso := mini(3, floori(tempo / BATIDA))
	if pulso <= ultimo_pulso:
		return
	ultimo_pulso = pulso
	for i in 3:
		if (i == pulso or pulso == 3) and _musico(i):
			var som := AudioStreamPlayer2D.new()
			som.stream = SOM
			som.pitch_scale = NOTAS[i]
			som.volume_db = -16
			som.bus = &"Sound"
			add_child(som)
			som.global_position = _musico(i).global_position
			som.finished.connect(som.queue_free)
			som.play()

func _draw() -> void:
	if tempo < 0:
		return
	var ativo := tempo >= BATIDA * 3
	for i in 3:
		var a := _musico(i)
		var b := _musico((i + 1) % 3)
		if not a:
			continue
		if b:
			if ativo:
				draw_line(a.position, b.position, COR, 5, true)
			else:
				draw_dashed_line(a.position, b.position, Color(COR, 0.48), 1.5, 9, true, true)
		if floori(tempo / BATIDA) == i:
			draw_arc(a.position, 21 + fmod(tempo, BATIDA) * 22, 0, TAU, 28, COR, 2, true)
	draw_string(ThemeDB.fallback_font, centro + Vector2(-12, 5), "Am", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, COR)

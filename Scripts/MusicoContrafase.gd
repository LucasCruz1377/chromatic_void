extends "res://Scripts/InimigoSetorialBase.gd"

const Voz := preload("res://Scripts/TiroEnsaio.gd").Tipo
const TIRO := preload("res://Entities/TiroEnsaio.tscn")
const ACORDE := preload("res://Entities/AcordeEnsaio.tscn")
const BATIDA := preload("res://Scripts/FraseContrafase.gd").BATIDA

@export_enum("Semibreve", "Semicolcheias", "Fermata", "Bemol", "Sustenido", "Dobrado sustenido", "Clave de dó", "Clave de fá")
var figura := 0:
	set(valor):
		figura = valor
		estilo = (Estilo.SEMIBREVE + valor) as Estilo

var ponta_feixe := Vector2.ZERO
var sustentacao := 0.0
var atraso_segundo := 0.0
var saltos := 0
var destino_salto := Vector2.ZERO
var segundo_salto := Vector2.ZERO
var acorde: Node2D
var ultimo_acorde := -1
var acorde_grave := 0
var espera_acorde := 5.0
var atingidos := {}

func _ready() -> void:
	estilo = (Estilo.SEMIBREVE + figura) as Estilo
	super._ready()
	$Simbolo.modulate = cor_setor
	espera_acorde += randf_range(0.0, 4.0)

func _configurar_sincronizador_multiplayer() -> void:
	super._configurar_sincronizador_multiplayer()
	var sync := get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
	if sync:
		for campo in ["ponta_feixe", "sustentacao", "saltos", "destino_salto", "segundo_salto"]:
			var caminho := NodePath(".:" + campo)
			sync.replication_config.add_property(caminho)
			sync.replication_config.property_set_spawn(caminho, true)
			sync.replication_config.property_set_replication_mode(caminho, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)

func disponivel() -> bool:
	return not morto and not is_queued_for_deletion() and not is_instance_valid(acorde) and not preparando and sustentacao <= 0 and atraso_segundo <= 0 and saltos == 0 and not esta_atordoado()

func Mover(delta: float) -> void:
	queue_redraw()
	if is_instance_valid(acorde):
		velocity = Vector2.ZERO
		return
	if sustentacao > 0:
		sustentacao -= delta
		velocity = Vector2.ZERO
		ponta_feixe = _ponta_feixe()
		for nave in get_tree().get_nodes_in_group("player"):
			var perto := Geometry2D.get_closest_point_to_segment(nave.global_position, global_position, ponta_feixe)
			if perto.distance_to(nave.global_position) <= 13 and not atingidos.has(nave):
				atingidos[nave] = true
				nave.tomar_dano(Dano, global_position)
		return
	if atraso_segundo > 0:
		atraso_segundo -= delta
		if atraso_segundo <= 0 and is_instance_valid(player):
			_lancar(global_position.direction_to(player.global_position + player.velocity * 0.22), Voz.NOTA, 310)
		return
	if saltos > 0:
		velocity = (destino_salto - global_position).limit_length(380 * delta) / delta
		preparo -= delta
		if global_position.distance_to(destino_salto) < 5 or preparo <= 0:
			for lado in [-1, 1]:
				_lancar(direcao.orthogonal() * lado, Voz.NOTA, 300)
			saltos -= 1
			preparo = 0.4
			destino_salto = segundo_salto
		return
	espera_acorde -= delta
	if estilo == Estilo.CLAVE_DO and espera_acorde <= 0 and disponivel():
		espera_acorde = randf_range(6, 10)
		var arena := get_parent()
		if arena.get("proximo_nivel_boss") != null and is_instance_valid(player):
			var progresso: int = player.nivel_atual - (arena.proximo_nivel_boss - arena.INTERVALO_BOSS)
			if progresso >= 2 and _formar_acorde():
				return
	super.Mover(delta)
	if estilo == Estilo.SEMIBREVE and (preparando or sustentacao > 0):
		ponta_feixe = _ponta_feixe()

func obter_velocidade_maxima() -> float:
	return 380.0 if saltos > 0 else Velocidade

func _mover_especie(ate: Vector2, distancia: float, delta: float) -> void:
	var rumo := _distancia(ate, distancia, 200)
	velocity = velocity.move_toward(rumo * Velocidade, 320 * delta)

func _preparar() -> void:
	super._preparar()
	preparo = BATIDA * (3.0 if estilo == Estilo.SEMIBREVE else 1.5)
	velocity = Vector2.ZERO
	if estilo == Estilo.DOBRADO_SUSTENIDO:
		var area := Global.obter_retangulo_area_visivel().grow(-22)
		var asa := direcao.orthogonal() * 58 * (1 if randf() < 0.5 else -1)
		destino_salto = (global_position + direcao * 76 + asa).clamp(area.position,area.end)
		segundo_salto = (global_position + direcao * 152).clamp(area.position,area.end)

func _executar() -> void:
	match estilo:
		Estilo.SEMIBREVE:
			sustentacao = BATIDA * 4
			atingidos.clear()
		Estilo.SEMICOLCHEIAS:
			_lancar(direcao, Voz.NOTA, 310)
			atraso_segundo = BATIDA / 4
		Estilo.FERMATA:
			for i in range(-1, 2):
				_tiro_especial(direcao.rotated(i * 0.23), Voz.FERMATA)
		Estilo.BEMOL, Estilo.SUSTENIDO:
			if estilo == Estilo.BEMOL:
				for lado in [-1, 1]:
					_lancar(direcao, Voz.BEMOL, 210, lado)
			else:
				for voz in range(-1, 2):
					_lancar(direcao, Voz.SUSTENIDO, 240, voz)
		Estilo.DOBRADO_SUSTENIDO:
			saltos = 2
			preparo = 0.4
		Estilo.CLAVE_DO:
			if espera_acorde <= 1 and _formar_acorde():
				return
			_lancar(direcao, Voz.NOTA, 250)
		Estilo.CLAVE_FA:
			var cifras: Array = ACORDE_CIFRAS[acorde_grave % ACORDE_CIFRAS.size()]
			for voz in cifras.size():
				_lancar(direcao.rotated((voz - 1.0) * 0.27), Voz.CIFRA, 195 + 25 * voz, voz - 1, cifras[voz])
			acorde_grave += 1

const ACORDE_CIFRAS := [["F", "A", "C"], ["C", "E", "G"], ["D", "F", "A"]]

func _tiro_especial(rumo: Vector2, tipo: int) -> void:
	_lancar(rumo, tipo, 200)

func _lancar(rumo: Vector2, tipo: int, rapidez: float, voz := 0, cifra := "") -> void:
	var p := TIRO.instantiate() as ProjetilInimigo
	p.set("tipo", tipo)
	p.set("voz", voz)
	p.set("cifra", cifra)
	p.position = position + rumo * 18
	p.cor_visual_rede = cor_setor
	p.configurar(rumo, Dano, rapidez)
	get_parent().add_child(p, true)

func _formar_acorde() -> bool:
	if estilo != Estilo.CLAVE_DO or get_tree().has_group("acorde_ensaio"):
		return false
	var conjunto: Array[Node2D] = [self]
	for n in get_tree().get_nodes_in_group("musico_contrafase"):
		if n != self and n.get_parent() == get_parent() and not n.morto and not n.is_queued_for_deletion() and n.sustentacao <= 0:
			conjunto.append(n)
			if conjunto.size() == 5:
				break
	if conjunto.size() < 5:
		return false
	var novo := ACORDE.instantiate()
	ultimo_acorde = (ultimo_acorde + randi_range(1, 4)) % 5 if ultimo_acorde >= 0 else randi_range(0, 4)
	novo.configurar(conjunto, ultimo_acorde, player.global_position if is_instance_valid(player) else position)
	get_parent().add_child(novo, true)
	espera_acorde = 14
	return true

func _ponta_feixe() -> Vector2:
	var area := Global.obter_retangulo_area_visivel()
	var distancia := area.size.length() + 1.0
	for eixo in 2:
		if absf(direcao[eixo]) > 0.0001:
			var borda := area.end[eixo] if direcao[eixo] > 0 else area.position[eixo]
			distancia = minf(distancia, maxf(0, (borda - global_position[eixo]) / direcao[eixo]))
	var fim := global_position + direcao * distancia
	if distancia > 0.1:
		var consulta := PhysicsRayQueryParameters2D.create(global_position, fim, 1, [get_rid()])
		var impacto := get_world_2d().direct_space_state.intersect_ray(consulta)
		if not impacto.is_empty():
			return impacto.position
	return fim

func _process(delta: float) -> void:
	super._process(delta)
	if estilo != Estilo.SEMIBREVE:
		return
	var ativo := sustentacao > 0
	for linha in [$Halo, $Filamento, $Harmonico]:
		linha.visible = ativo or preparando
	if not ativo and not preparando:
		return
	var fim := to_local(ponta_feixe)
	var inicio := direcao * minf(15, fim.length())
	$Halo.points = PackedVector2Array([inicio, fim])
	$Halo.width = 19 if ativo else 1.5
	var onda := PackedVector2Array()
	var outra := PackedVector2Array()
	var carga := clampf(1 - preparo / (BATIDA * 3), 0, 1)
	var passos := maxi(2, ceili(fim.length() / 8))
	for i in passos + 1:
		var t := float(i) / passos
		var p := inicio.lerp(fim, t)
		var desvio := direcao.orthogonal() * sin(t * fim.length() / 17 - (sustentacao + preparo) * 18) * sin(PI*t) * (5.5 if ativo else carga * 1.8)
		onda.append(p + desvio)
		outra.append(p - desvio)
	$Filamento.width = 4 if ativo else 0.8
	$Harmonico.width = 2.5 if ativo else 0.8
	$Filamento.points = onda
	$Harmonico.points = outra

func _draw() -> void:
	if estilo in [Estilo.CLAVE_DO, Estilo.CLAVE_FA]:
		draw_arc(Vector2.ZERO, 29, -PI * 0.8, PI * 0.8, 40, Color(cor_setor, 0.42), 2, true)
		draw_arc(Vector2.ZERO, 29, -PI * 0.8, -PI * 0.8 + PI * 1.6 * clampf(Vida / maxf(1, obter_vida_maxima_atual()), 0, 1), 40, cor_setor, 3, true)
	if estilo == Estilo.DOBRADO_SUSTENIDO and (preparando or saltos > 0):
		draw_dashed_line(Vector2.ZERO,to_local(destino_salto),Color(cor_setor,0.55),1.3,5,true)
		draw_arc(to_local(destino_salto), 9, 0, TAU, 18, cor_setor, 1.5, true)
		if preparando or saltos == 2:
			draw_arc(to_local(segundo_salto), 9, 0, TAU, 18, cor_setor, 1.5, true)

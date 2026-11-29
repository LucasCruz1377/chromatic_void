extends "res://Scripts/InimigoSetorialBase.gd"

const TIRO := preload("res://Entities/TiroEnsaio.tscn")
const ACORDE := preload("res://Entities/AcordeEnsaio.tscn")
const BATIDA := preload("res://Scripts/FraseContrafase.gd").BATIDA

@export_enum("Semibreve", "Semicolcheias", "Fermata", "Bemol", "Sustenido", "Dobrado sustenido", "Clave de dó")
var figura := 0:
	set(valor):
		figura = valor
		estilo = (Estilo.SEMIBREVE + valor) as Estilo

var sustentacao := 0.0
var atraso_segundo := 0.0
var saltos := 0
var destino_salto := Vector2.ZERO
var acorde: Node2D
var destino_acorde := Vector2.ZERO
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
		for campo in ["sustentacao", "saltos", "destino_salto"]:
			var caminho := NodePath(".:" + campo)
			sync.replication_config.add_property(caminho)
			sync.replication_config.property_set_spawn(caminho, true)
			sync.replication_config.property_set_replication_mode(caminho, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)

func disponivel() -> bool:
	return not morto and not is_queued_for_deletion() and not is_instance_valid(acorde) and not preparando and sustentacao <= 0 and atraso_segundo <= 0 and saltos == 0 and not esta_atordoado()

func Mover(delta: float) -> void:
	queue_redraw()
	if is_instance_valid(acorde):
		velocity = (destino_acorde - global_position).limit_length(Velocidade * delta) / delta
		return
	if sustentacao > 0:
		sustentacao -= delta
		velocity = Vector2.ZERO
		for nave in get_tree().get_nodes_in_group("player"):
			var perto := Geometry2D.get_closest_point_to_segment(nave.global_position, global_position, global_position + direcao * 480)
			if perto.distance_to(nave.global_position) <= 13 and not atingidos.has(nave):
				atingidos[nave] = true
				nave.tomar_dano(Dano, global_position)
		return
	if atraso_segundo > 0:
		atraso_segundo -= delta
		if atraso_segundo <= 0 and is_instance_valid(player):
			_disparar(global_position.direction_to(player.global_position + player.velocity * 0.22), 310, Dano)
		return
	if saltos > 0:
		velocity = (destino_salto - global_position).limit_length(380 * delta) / delta
		preparo -= delta
		if global_position.distance_to(destino_salto) < 5 or preparo <= 0:
			_disparar(Vector2.RIGHT if direcao.x >= 0 else Vector2.LEFT, 330, Dano)
			saltos -= 1
			preparo = 0.4
			destino_salto += Vector2.UP * 46
		return
	espera_acorde -= delta
	if espera_acorde <= 0 and disponivel():
		espera_acorde = randf_range(6, 10)
		var arena := get_parent()
		if arena.get("proximo_nivel_boss") != null and is_instance_valid(player):
			var progresso: int = player.nivel_atual - (arena.proximo_nivel_boss - arena.INTERVALO_BOSS)
			if progresso >= 2 and _formar_acorde():
				return
	super.Mover(delta)

func obter_velocidade_maxima() -> float:
	return 380.0 if saltos > 0 else Velocidade

func _mover_especie(ate: Vector2, distancia: float, delta: float) -> void:
	var rumo := _distancia(ate, distancia, 200)
	if estilo == Estilo.DOBRADO_SUSTENIDO and global_position.y < Global.obter_retangulo_area_visivel().position.y + 130:
		rumo = Vector2.DOWN
	velocity = velocity.move_toward(rumo * Velocidade, 320 * delta)

func _preparar() -> void:
	if estilo == Estilo.DOBRADO_SUSTENIDO and global_position.y < Global.obter_retangulo_area_visivel().position.y + 125:
		return
	super._preparar()
	preparo = BATIDA * 1.5
	velocity = Vector2.ZERO
	destino_salto = global_position + Vector2.UP * 46

func _executar() -> void:
	match estilo:
		Estilo.SEMIBREVE:
			sustentacao = BATIDA * 4
			atingidos.clear()
		Estilo.SEMICOLCHEIAS:
			_disparar(direcao, 310, Dano)
			atraso_segundo = BATIDA / 4
		Estilo.FERMATA:
			for i in range(-1, 2):
				_tiro_especial(direcao.rotated(i * 0.23), 0)
		Estilo.BEMOL, Estilo.SUSTENIDO:
			_tiro_especial(direcao, 1 if estilo == Estilo.BEMOL else -1)
		Estilo.DOBRADO_SUSTENIDO:
			saltos = 2
			preparo = 0.4
		Estilo.CLAVE_DO:
			if not _formar_acorde():
				_disparar(direcao, 215, Dano)

func _tiro_especial(rumo: Vector2, degrau: int) -> void:
	var p := TIRO.instantiate() as ProjetilInimigo
	p.set("degrau", degrau)
	p.position = position + rumo * 18
	p.cor_visual_rede = cor_setor
	p.configurar(rumo, Dano, 200.0)
	get_parent().add_child(p, true)

func _formar_acorde() -> bool:
	if get_tree().get_first_node_in_group("acorde_ensaio") != null:
		return false
	var trio: Array[Node2D] = [self]
	for n in get_tree().get_nodes_in_group("musico_contrafase"):
		if n != self and n.get_parent() == get_parent() and n.disponivel() and position.distance_to(n.position) < 420:
			trio.append(n)
			if trio.size() == 3:
				break
	if trio.size() != 3:
		return false
	var novo := ACORDE.instantiate()
	novo.configurar(trio)
	get_parent().add_child(novo, true)
	return true

func _draw() -> void:
	if estilo == Estilo.SEMIBREVE and (preparando or sustentacao > 0):
		var ativo := sustentacao > 0
		draw_line(direcao * 16, direcao * 480, Color(cor_setor, 0.35), 9 if ativo else 1, true)
		if ativo:
			draw_line(direcao * 16, direcao * 480, cor_setor, 4, true)
	if estilo == Estilo.DOBRADO_SUSTENIDO and (preparando or saltos > 0):
		draw_arc(to_local(destino_salto), 9, 0, TAU, 18, cor_setor, 1.5, true)
		if preparando or saltos == 2:
			draw_arc(to_local(destino_salto) + Vector2.UP * 46, 9, 0, TAU, 18, cor_setor, 1.5, true)

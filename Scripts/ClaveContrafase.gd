extends Node2D

const Frase = preload("res://Scripts/FraseContrafase.gd")
const PAR = preload("res://Assets/Bosses/Contrafase/par_colcheias.svg")
const CLAVE = preload("res://Assets/Bosses/Contrafase/clave_fa.svg")
const VOO := 0.72
var distancia := 190.0
const FIM := 2.4
var idade := FIM
var origem := Vector2.ZERO
var direcao := Vector2.RIGHT
var numero := 0
var atingidos := {}
var som := AudioStreamPlayer.new()
const DISPARO = preload("res://sounds/Bosses/contrafase_disparo.ogg")
const ESTOURO = preload("res://sounds/Bosses/contrafase_estouro.ogg")


func _ready() -> void:
	som.bus = &"Sound"
	som.volume_db = -13.0
	add_child(som)
	top_level = true
	global_transform = Transform2D.IDENTITY
	set_physics_process(false)
	hide()


func disparar(pos: Vector2, alvo: Vector2, id: int) -> void:
	numero = id
	distancia = maxf(24.0, pos.distance_to(alvo))
	origem = pos
	direcao = pos.direction_to(alvo)
	if direcao.is_zero_approx():
		direcao = Vector2.RIGHT
	idade = 0.0
	atingidos.clear()
	_sonorizar(-1.0)
	show()
	set_physics_process(true)
	queue_redraw()


func encerrar() -> void:
	idade = FIM
	som.stop()
	hide()
	set_physics_process(false)


func capturar() -> Array:
	return [numero, idade, origem, direcao, distancia] if idade < FIM else []


func aplicar(estado: Array) -> void:
	if estado.is_empty():
		encerrar()
		return
	var nova := int(estado[0])
	var anterior := idade if nova == numero else -1.0
	idade = float(estado[1]) if nova != numero else maxf(idade, float(estado[1]))
	numero = nova
	origem = estado[2]
	direcao = estado[3]
	distancia = float(estado[4])
	_sonorizar(anterior)
	visible = idade < FIM
	set_physics_process(visible)
	queue_redraw()


func _sonorizar(anterior: float) -> void:
	if anterior < VOO and idade >= VOO and idade - VOO < ESTOURO.get_length():
		som.stream = ESTOURO
		som.play(idade - VOO)
	elif anterior < 0 and idade < DISPARO.get_length():
		som.stream = DISPARO
		som.play(idade)


func centro() -> Vector2:
	return origem + direcao * distancia


func fragmento(i: int, t: float) -> Vector2:
	var eixo := Vector2.RIGHT.rotated(i * PI / 2 + (PI / 4 if numero % 2 == 0 else 0.0))
	return centro() + eixo * 350.0 * t + eixo.orthogonal() * sin(t * TAU / 0.54) * smoothstep(0, 0.10, t) * 24.0


func _physics_process(delta: float) -> void:
	if Rede.pausa_do_host:
		return
	var anterior := idade
	idade += delta
	_sonorizar(anterior)
	if not Rede.modo_multiplayer or multiplayer.is_server():
		if anterior < VOO:
			_colidir(-1, origem.lerp(centro(), anterior / VOO), origem.lerp(centro(), minf(idade / VOO, 1.0)))
		if idade > VOO:
			for i in 4:
				_colidir(i, fragmento(i, maxf(0, anterior - VOO)), fragmento(i, idade - VOO))
	if idade >= FIM:
		encerrar()
	queue_redraw()


func _colidir(i: int, de: Vector2, ate: Vector2) -> void:
	if de.is_equal_approx(ate):
		return
	for nave in get_tree().get_nodes_in_group(&"player"):
		if not nave is Player or not nave.vivo:
			continue
		var chave := Vector2i(nave.peer_id_dono, i)
		if atingidos.has(chave):
			continue
		var perto := Geometry2D.get_closest_point_to_segment(nave.global_position, de, ate)
		if perto.distance_to(nave.global_position) <= Frase.RAIO_NAVE + 10:
			atingidos[chave] = true
			nave.tomar_dano(get_parent().Dano * 0.42, de)


func _draw() -> void:
	if idade < VOO:
		var pos := origem.lerp(centro(), idade / VOO)
		draw_texture(CLAVE, pos - CLAVE.get_size() / 2)
	elif idade < FIM:
		var t := idade - VOO
		if t < 0.25:
			draw_arc(centro(), 8 + t * 150, 0, TAU, 32, Color(1, 0.72, 0.85, 1 - t / 0.25), 2, true)
		for i in 4:
			draw_texture(PAR, fragmento(i, t) - PAR.get_size() / 2)

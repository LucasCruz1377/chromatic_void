extends Camera2D


@export var ShakeMax := 100.0
@export var ShakeFade := 10.0
@export var ShakeComumMax := 3.5
@export var ShakeForteMax := 18.0
@export_range(0.0, 0.08, 0.005) var zoom_punch_max := 0.055

var ForcaShake := 0.0
var alvo_seguido: Node2D
var limites_arena := Rect2(Vector2.ZERO, Global.TAMANHO_BASE_JOGO)
var tamanho_visivel := Global.TAMANHO_BASE_JOGO
var _zoom_base := Vector2.ONE
var _tween_zoom: Tween


func _ready() -> void:
	_zoom_base = zoom


func configurar_alvo(
	novo_alvo: Node2D, nova_area: Rect2, novo_tamanho_visivel: Vector2
) -> void:
	alvo_seguido = novo_alvo
	limites_arena = nova_area
	tamanho_visivel = novo_tamanho_visivel
	_atualizar_posicao_alvo(1.0, true)


func shake(magnitude := 25.0, forte := false) -> void:
	var intensidade := clampf(Global.tremor_tela, 0.0, 1.0)
	var limite := ShakeForteMax if forte else ShakeComumMax
	limite = minf(limite, ShakeMax)
	var alvo := minf(maxf(magnitude, 0.0), limite) * intensidade
	ForcaShake = maxf(ForcaShake, alvo)


func zoom_punch(intensidade := 0.025, duracao := 0.18) -> void:
	if _zoom_base == Vector2.ZERO:
		_zoom_base = zoom
	if _tween_zoom and _tween_zoom.is_valid():
		_tween_zoom.kill()
	var forca := clampf(intensidade, 0.0, zoom_punch_max)
	zoom = _zoom_base * (1.0 + forca)
	_tween_zoom = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween_zoom.tween_property(self, "zoom", _zoom_base, maxf(duracao, 0.06))


func _process(delta: float) -> void:
	_atualizar_posicao_alvo(delta)
	ForcaShake = move_toward(ForcaShake, 0.0, ShakeFade * delta)
	if ForcaShake > 0.0 and Global.tremor_tela > 0.0:
		offset = Vector2(
			randf_range(-ForcaShake, ForcaShake),
			randf_range(-ForcaShake, ForcaShake)
		)
	else:
		offset = Vector2.ZERO


func _atualizar_posicao_alvo(delta: float, imediato := false) -> void:
	if not is_instance_valid(alvo_seguido):
		return
	var metade := tamanho_visivel * 0.5
	var destino := alvo_seguido.global_position
	if limites_arena.size.x > tamanho_visivel.x:
		destino.x = clampf(destino.x, limites_arena.position.x + metade.x, limites_arena.end.x - metade.x)
	else:
		destino.x = limites_arena.get_center().x
	if limites_arena.size.y > tamanho_visivel.y:
		destino.y = clampf(destino.y, limites_arena.position.y + metade.y, limites_arena.end.y - metade.y)
	else:
		destino.y = limites_arena.get_center().y
	if imediato or global_position.distance_to(destino) > tamanho_visivel.length() * 0.65:
		global_position = destino
	else:
		global_position = global_position.lerp(destino, 1.0 - exp(-7.5 * delta))

extends ProjetilInimigo

var degrau := 0
var idade := 0.0
var suspenso := false

func _configurar_sincronizador_multiplayer() -> void:
	super._configurar_sincronizador_multiplayer()
	var sync := get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
	if sync:
		for campo in ["degrau", "idade", "suspenso"]:
			var caminho := NodePath(".:" + campo)
			sync.replication_config.add_property(caminho)
			sync.replication_config.property_set_spawn(caminho, true)
			sync.replication_config.property_set_replication_mode(caminho, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)

func _physics_process(delta: float) -> void:
	queue_redraw()
	if Rede.modo_multiplayer and not multiplayer.is_server():
		return
	var anterior := idade
	idade += delta
	if degrau == 0:
		suspenso = idade >= 0.5 and idade < 1.45
		if suspenso:
			return
		if anterior < 1.45 and idade >= 1.45:
			for corpo in get_overlapping_bodies():
				_on_body_entered(corpo)
				if is_queued_for_deletion():
					return
	else:
		var passo := clampf((idade - 0.55) / 0.22, 0, 1) - clampf((anterior - 0.55) / 0.22, 0, 1)
		position.y += 44 * degrau * passo
	super._physics_process(delta)

func _on_body_entered(body: Node2D) -> void:
	if not suspenso:
		super._on_body_entered(body)

func _draw() -> void:
	var cor := cor_visual_rede
	if suspenso:
		draw_arc(Vector2.ZERO, 6, 0, TAU, 16, cor, 2, true)
		if idade > 1.2:
			draw_circle(Vector2.ZERO, 3, Color.WHITE)
	else:
		draw_circle(Vector2.ZERO, 6, cor)
	if degrau != 0 and idade < 0.55:
		var marca := (Vector2.UP if degrau < 0 else Vector2.DOWN).rotated(-rotation)
		draw_line(marca * 9, marca * 16, cor, 2, true)

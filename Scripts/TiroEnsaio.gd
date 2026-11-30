extends ProjetilInimigo

enum Tipo { FERMATA, BEMOL, SUSTENIDO, NOTA, CIFRA }
var tipo := Tipo.FERMATA
var voz := 0
var cifra := ""
var marcada := Vector2.RIGHT
var idade := 0.0
var suspenso := false
var trilha := PackedVector2Array()

func _physics_process(delta: float) -> void:
	queue_redraw()
	if trilha.is_empty() or trilha[-1].distance_squared_to(position) > 7:
		trilha.append(position)
		if trilha.size() > 7:
			trilha.remove_at(0)
	if Rede.modo_multiplayer and not multiplayer.is_server():
		return
	var antes := idade
	idade += delta
	match tipo:
		Tipo.FERMATA:
			suspenso = idade >= 0.50 and idade < 1.45
			if suspenso:
				return
			if antes < 1.45 and idade >= 1.45:
				for corpo in get_overlapping_bodies():
					_on_body_entered(corpo)
					if is_queued_for_deletion():
						return
		Tipo.BEMOL:
			# Duas ligaduras se abrem e voltam a se unir. O meio abre uma passagem.
			var arco := sin(PI * minf(idade/1.55,1)) - sin(PI * minf(antes/1.55,1))
			position += direcao.orthogonal() * voz * 89.0 * arco
		Tipo.SUSTENIDO:
			# Trinado em três vozes. As pontas trocam de lugar no caminho.
			var trinado := sin(idade*5.4) - sin(antes*5.4)
			position += direcao.orthogonal() * voz * 48.0 * trinado
		Tipo.CIFRA:
			# Abre a tríade, fixa três miras e responde em arpejo.
			if antes < 0.65 and idade >= 0.65:
				marcada = direcao
				var distancia := INF
				for nave in get_tree().get_nodes_in_group("player"):
					var d := global_position.distance_squared_to(nave.global_position)
					if nave.vivo and d < distancia:
						distancia = d
						marcada = global_position.direction_to(nave.global_position)
			if idade >= 0.65:
				if idade < _entrada_cifra():
					return
				direcao = marcada
				rotation = direcao.angle()
				velocidade = 350
	super._physics_process(delta)

func _entrada_cifra() -> float:
	return 1.45 + (voz + 1) * 0.24

func _on_body_entered(body: Node2D) -> void:
	if not suspenso:
		super._on_body_entered(body)

func _draw() -> void:
	var cor := cor_visual_rede
	for i in range(1, trilha.size()):
		draw_line(to_local(trilha[i-1]),to_local(trilha[i]),Color(cor,0.31*i/trilha.size()),1.0+2.0*i/trilha.size(),true)
	draw_circle(Vector2.ZERO,9,Color(cor,0.15))
	if tipo == Tipo.CIFRA:
		if idade >= 0.65 and idade < _entrada_cifra():
			var mira := marcada.rotated(-rotation)
			draw_dashed_line(mira*12,mira*85,Color(cor,0.65),1.5,6,true)
			draw_arc(Vector2.ZERO,13,-PI/2,-PI/2+TAU*(idade-0.65)/(_entrada_cifra()-0.65),26,cor,1.8,true)
		draw_set_transform(Vector2.ZERO,-rotation)
		draw_string(ThemeDB.fallback_font,Vector2(-8,7),cifra,HORIZONTAL_ALIGNMENT_CENTER,16,18,cor)
	elif suspenso:
		draw_arc(Vector2.ZERO,6,0,TAU,20,cor,2,true)
		if idade > 1.2:
			draw_circle(Vector2.ZERO,2.5,Color.WHITE)
	else:
		draw_set_transform(Vector2.ZERO,-0.3,Vector2(1.2,0.8))
		draw_circle(Vector2.ZERO,4.6,cor)
		draw_line(Vector2(4,0),Vector2(4,-12),cor,1.9,true)
		if tipo == Tipo.SUSTENIDO or tipo == Tipo.NOTA:
			draw_line(Vector2(4,-12),Vector2(9,-8),cor,2,true)

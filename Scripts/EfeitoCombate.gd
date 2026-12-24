extends Node2D
class_name EfeitoCombate


enum Tipo {
	ACERTO,
	MORTE,
	DANO_PLAYER,
	AVISO,
	RASTRO,
}

static var _textura_particula: Texture2D

var tipo := Tipo.ACERTO
var cor := Color.WHITE
var intensidade := 1.0
var duracao := 0.22
var tempo := 0.0
var direcao := Vector2.RIGHT
var semente := 0
var anel: Line2D
var anel_secundario: Line2D
var particulas: GPUParticles2D


static func criar(
	pai: Node,
	posicao_global: Vector2,
	tipo_efeito: Tipo,
	cor_efeito: Color,
	intensidade_efeito := 1.0,
	direcao_efeito := Vector2.RIGHT,
	semente_efeito := -1,
	replicar_rede := true
) -> EfeitoCombate:
	if not is_instance_valid(pai):
		return null
	var limite := 90 if Global.dispositivo_mobile() else 180
	var existentes := pai.get_tree().get_nodes_in_group("efeito_combate_descartavel").size()
	if existentes >= limite:
		if tipo_efeito == Tipo.RASTRO or existentes >= limite + 24:
			return null

	var efeito := EfeitoCombate.new()
	efeito.add_to_group("efeito_combate_descartavel")
	efeito.tipo = tipo_efeito
	efeito.cor = cor_efeito
	efeito.intensidade = clampf(intensidade_efeito, 0.2, 2.2)
	efeito.direcao = direcao_efeito.normalized() if direcao_efeito.length_squared() > 0.001 else Vector2.RIGHT
	efeito.semente = randi() if semente_efeito < 0 else semente_efeito
	match tipo_efeito:
		Tipo.MORTE:
			efeito.duracao = 0.48
		Tipo.DANO_PLAYER:
			efeito.duracao = 0.36
		Tipo.AVISO:
			efeito.duracao = 0.42
		Tipo.RASTRO:
			efeito.duracao = 0.18
		_:
			efeito.duracao = 0.22
	pai.add_child(efeito)
	efeito.global_position = posicao_global

	if replicar_rede and Rede.esta_conectado() and pai.has_method("replicar_feedback_visual"):
		pai.call("replicar_feedback_visual", {
			"classe": &"efeito_combate",
			"posicao": posicao_global,
			"tipo": int(tipo_efeito),
			"cor": cor_efeito,
			"intensidade": efeito.intensidade,
			"direcao": efeito.direcao,
			"semente": efeito.semente,
		})
	return efeito


static func criar_particulas(
	pai: Node2D,
	cor_efeito: Color,
	quantidade: int,
	vida: float,
	velocidade_minima: float,
	velocidade_maxima: float,
	escala_minima: float,
	escala_maxima: float,
	direcao_emissao: Vector2 = Vector2.UP,
	dispersao: float = 180.0
) -> GPUParticles2D:
	if not is_instance_valid(pai):
		return null
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.direction = Vector3(direcao_emissao.x, direcao_emissao.y, 0.0)
	material.spread = dispersao
	material.initial_velocity_min = velocidade_minima
	material.initial_velocity_max = velocidade_maxima
	material.gravity = Vector3.ZERO
	material.scale_min = escala_minima
	material.scale_max = escala_maxima
	material.color = cor_efeito

	var emissor := GPUParticles2D.new()
	emissor.amount = clampi(quantidade, 1, 64)
	emissor.lifetime = maxf(vida, 0.08)
	emissor.one_shot = true
	emissor.explosiveness = 1.0
	emissor.randomness = 0.28
	emissor.fixed_fps = 30 if Global.dispositivo_mobile() else 0
	emissor.local_coords = true
	emissor.texture = _obter_textura_particula()
	emissor.process_material = material
	pai.add_child(emissor)
	emissor.emitting = true
	return emissor


static func criar_anel(
	pai: Node2D,
	cor_anel: Color,
	raio: float = 8.0,
	largura: float = 2.0
) -> Line2D:
	if not is_instance_valid(pai):
		return null
	var linha := Line2D.new()
	linha.width = largura
	linha.default_color = cor_anel
	linha.antialiased = true
	linha.closed = true
	var pontos := PackedVector2Array()
	for indice in range(33):
		pontos.append(Vector2.from_angle(TAU * float(indice) / 32.0) * raio)
	linha.points = pontos
	pai.add_child(linha)
	return linha


static func _obter_textura_particula() -> Texture2D:
	if is_instance_valid(_textura_particula):
		return _textura_particula
	var gradiente := Gradient.new()
	gradiente.set_color(0, Color.WHITE)
	gradiente.add_point(0.38, Color(1.0, 1.0, 1.0, 0.88))
	gradiente.add_point(1.0, Color(1.0, 1.0, 1.0, 0.0))
	var textura := GradientTexture2D.new()
	textura.width = 32
	textura.height = 32
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(0.5, 0.0)
	textura.gradient = gradiente
	_textura_particula = textura
	return _textura_particula


func _ready() -> void:
	var quantidade := 10
	var velocidade_minima := 55.0
	var velocidade_maxima := 120.0
	var escala_minima := 0.055
	var escala_maxima := 0.11
	var raio_final := 24.0
	var direcao_emissao := Vector2.UP
	var dispersao := 180.0

	match tipo:
		Tipo.MORTE:
			quantidade = 24
			velocidade_minima = 75.0
			velocidade_maxima = 175.0
			raio_final = 54.0
		Tipo.DANO_PLAYER:
			quantidade = 16
			velocidade_minima = 65.0
			velocidade_maxima = 135.0
			raio_final = 44.0
		Tipo.AVISO:
			quantidade = 7
			velocidade_minima = 30.0
			velocidade_maxima = 72.0
			raio_final = 34.0
		Tipo.RASTRO:
			quantidade = 3
			velocidade_minima = 10.0
			velocidade_maxima = 28.0
			escala_minima = 0.035
			escala_maxima = 0.07
			direcao_emissao = direcao
			dispersao = 24.0

	particulas = criar_particulas(
		self, cor, quantidade, duracao * 0.82,
		velocidade_minima * intensidade, velocidade_maxima * intensidade,
		escala_minima, escala_maxima, direcao_emissao, dispersao
	)
	if tipo != Tipo.RASTRO:
		anel = criar_anel(self, cor, 8.0, 2.2 if tipo == Tipo.MORTE else 1.7)
		if tipo in [Tipo.MORTE, Tipo.DANO_PLAYER]:
			anel_secundario = criar_anel(self, cor, 8.0, 1.1)
	z_index = 20


func _process(delta: float) -> void:
	tempo += delta
	var progresso := clampf(tempo / maxf(duracao, 0.01), 0.0, 1.0)
	var expansao := 1.0 - pow(1.0 - progresso, 2.4)
	if is_instance_valid(anel):
		var raio := 54.0 if tipo == Tipo.MORTE else (44.0 if tipo == Tipo.DANO_PLAYER else (34.0 if tipo == Tipo.AVISO else 24.0))
		anel.scale = Vector2.ONE * lerpf(0.28, raio / 8.0, expansao)
		anel.modulate.a = pow(1.0 - progresso, 1.35)
		anel.rotation += delta * 0.35
	if is_instance_valid(anel_secundario):
		var atraso := clampf((progresso - 0.16) / 0.84, 0.0, 1.0)
		anel_secundario.scale = Vector2.ONE * lerpf(0.28, 6.5, 1.0 - pow(1.0 - atraso, 2.0))
		anel_secundario.modulate.a = 0.65 * pow(1.0 - atraso, 1.5)
		anel_secundario.rotation -= delta * 0.22
	if tempo >= duracao:
		queue_free()

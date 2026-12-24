extends Node2D
class_name MonthlyBurst


const EfeitoCombateCena = preload("res://Scripts/EfeitoCombate.gd")

var cor := Color.WHITE
var intensidade := 1.0
var tempo := 0.0
var duracao := 0.58
var estilo: StringName = &""
var semente := 0
var anel: Line2D
var anel_secundario: Line2D
var particulas: GPUParticles2D


static func criar(
	pai: Node, posicao: Vector2, cor_efeito: Color, forca := 1.0,
	estilo_efeito: StringName = &"", semente_efeito := -1,
	replicar_rede := true
) -> MonthlyBurst:
	if not is_instance_valid(pai):
		return null
	var explosao := MonthlyBurst.new()
	explosao.cor = cor_efeito
	explosao.intensidade = clampf(forca, 0.25, 2.2)
	explosao.estilo = estilo_efeito
	explosao.semente = randi() if semente_efeito < 0 else semente_efeito
	pai.add_child(explosao)
	explosao.global_position = posicao
	if replicar_rede and Rede.esta_conectado() and pai.has_method("replicar_feedback_visual"):
		pai.call("replicar_feedback_visual", {
			"classe": &"monthly_burst",
			"posicao": posicao,
			"cor": cor_efeito,
			"intensidade": explosao.intensidade,
			"estilo": estilo_efeito,
			"semente": explosao.semente,
		})
	return explosao


func _ready() -> void:
	var quantidade := 18
	var velocidade_minima := 62.0
	var velocidade_maxima := 145.0
	var escala_minima := 0.045
	var escala_maxima := 0.105
	var raio := 34.0
	match estilo:
		&"onda":
			quantidade = 14
			velocidade_minima = 42.0
			velocidade_maxima = 92.0
			raio = 62.0
		&"tempestade":
			quantidade = 26
			velocidade_minima = 82.0
			velocidade_maxima = 170.0
			raio = 48.0
		&"natureza", &"florescimento":
			quantidade = 20
			escala_minima = 0.055
			escala_maxima = 0.12
		&"presente", &"recomeco", &"imaginacao":
			quantidade = 16
			velocidade_minima = 48.0
			velocidade_maxima = 125.0
		&"boss_death":
			quantidade = 40
			velocidade_minima = 110.0
			velocidade_maxima = 230.0
			escala_minima = 0.06
			escala_maxima = 0.14
			raio = 88.0

	particulas = EfeitoCombateCena.criar_particulas(
		self, cor, quantidade, duracao * 0.9,
		velocidade_minima * intensidade, velocidade_maxima * intensidade,
		escala_minima, escala_maxima, Vector2.UP, 180.0
	)
	anel = EfeitoCombateCena.criar_anel(self, cor, 8.0, 2.4)
	if estilo in [&"onda", &"tempestade", &"boss_death"]:
		anel_secundario = EfeitoCombateCena.criar_anel(self, cor, 8.0, 1.25)
	z_index = 24


func _process(delta: float) -> void:
	tempo += delta
	var progresso := clampf(tempo / duracao, 0.0, 1.0)
	var expansao := 1.0 - pow(1.0 - progresso, 2.2)
	var raio_final := 34.0
	if estilo == &"onda":
		raio_final = 62.0
	elif estilo == &"tempestade":
		raio_final = 48.0
	elif estilo == &"boss_death":
		raio_final = 88.0
	if is_instance_valid(anel):
		anel.scale = Vector2.ONE * lerpf(0.22, raio_final / 8.0, expansao)
		anel.modulate.a = pow(1.0 - progresso, 1.3)
		anel.rotation += delta * 0.4
	if is_instance_valid(anel_secundario):
		var atraso := clampf((progresso - 0.18) / 0.82, 0.0, 1.0)
		anel_secundario.scale = Vector2.ONE * lerpf(0.22, raio_final / 8.0, 1.0 - pow(1.0 - atraso, 2.0))
		anel_secundario.modulate.a = 0.62 * pow(1.0 - atraso, 1.45)
	if tempo >= duracao:
		queue_free()

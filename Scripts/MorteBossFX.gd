extends Node2D
class_name MorteBossFX


const EfeitoCombateCena = preload("res://Scripts/EfeitoCombate.gd")

var cor := Color.WHITE
var tempo := 0.0
var duracao := 1.15
var aneis: Array[Line2D] = []
var particulas: GPUParticles2D


static func criar(
	pai: Node, posicao: Vector2, cor_efeito: Color, replicar_rede := true
) -> MorteBossFX:
	if not is_instance_valid(pai):
		return null
	var efeito := MorteBossFX.new()
	efeito.cor = cor_efeito
	efeito.global_position = posicao
	efeito.z_index = 90
	pai.add_child(efeito)
	if replicar_rede and Rede.esta_conectado() and pai.has_method("replicar_feedback_visual"):
		pai.call("replicar_feedback_visual", {
			"classe": &"boss_death",
			"posicao": posicao,
			"cor": cor_efeito,
		})
	return efeito


func _ready() -> void:
	particulas = EfeitoCombateCena.criar_particulas(
		self, cor, 44, 0.98, 145.0, 285.0, 0.065, 0.15, Vector2.UP, 180.0
	)
	for indice in range(3):
		aneis.append(EfeitoCombateCena.criar_anel(self, cor, 9.0, 4.0 - float(indice) * 0.85))
		aneis[indice].modulate.a = 1.0 - float(indice) * 0.18


func _process(delta: float) -> void:
	tempo += delta
	var progresso := clampf(tempo / duracao, 0.0, 1.0)
	for indice in range(aneis.size()):
		var atraso := float(indice) * 0.12
		var p := clampf((progresso - atraso) / (1.0 - atraso), 0.0, 1.0)
		var alcance := 108.0 + float(indice) * 20.0
		aneis[indice].scale = Vector2.ONE * lerpf(0.25, alcance / 9.0, 1.0 - pow(1.0 - p, 2.0))
		aneis[indice].modulate.a = pow(1.0 - p, 1.4) * (1.0 - float(indice) * 0.16)
		aneis[indice].rotation = progresso * (0.45 if indice % 2 == 0 else -0.32)
	if tempo >= duracao:
		queue_free()

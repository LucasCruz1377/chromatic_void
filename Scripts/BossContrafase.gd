extends BossMensal
class_name BossContrafase

const INTERVALOS_CLAVE := [1.25, 0.8, 0.5]

@onready var partitura: PartituraContrafase = $Palco/Partitura
@onready var silhueta: CollisionPolygon2D = $Silhueta
@onready var duelo = $Duelo
const Clave = preload("res://Scripts/ClaveContrafase.gd")
var claves: Array[Clave] = []
var numero_clave := 0
const MARCOS := [0.75, 0.50, 0.25]
var claves_restantes := 0
var ultimo_especial := -1
var repeticoes := 0
var volta := 0
var camada_solida := 0
var mascara_solida := 0


func _ready() -> void:
	super._ready()
	# Um espaço extra cobre a ordem de processamento no tick de expiração.
	for i in ceili(Clave.FIM / INTERVALOS_CLAVE.min()) + 1:
		var tiro := Clave.new()
		tiro.add_to_group(&"visual_boss_local")
		add_child(tiro)
		claves.append(tiro)
	camada_solida = collision_layer
	mascara_solida = collision_mask
	if not Rede.modo_multiplayer or multiplayer.is_server():
		_sortear_rajada()
	partitura.fim_da_frase.connect(_retornar)


func Mover(delta: float) -> void:
	angulo_visual += delta
	if partitura.ativa or duelo.golpe != duelo.Golpe.LIVRE:
		velocity = Vector2.ZERO
		return
	rotation = -0.30 + 0.10 * sin(angulo_visual * 1.8)
	velocity = velocity.move_toward(Vector2.ZERO, delta * 160.0)
	if is_instance_valid(player):
		tempo_ataque -= delta
		if tempo_ataque > 0.0:
			return
		if claves_restantes > 0:
			numero_clave += 1
			claves[numero_clave % claves.size()].disparar(global_position, player.global_position, numero_clave)
			claves_restantes -= 1
			tempo_ataque = INTERVALOS_CLAVE[fase - 1]
			_enviar_estado_defesas_rede()
		else:
			var golpe := randi_range(duelo.Golpe.ACORDE, duelo.Golpe.FEIXE)
			if golpe == ultimo_especial and repeticoes >= 2:
				golpe = duelo.Golpe.FEIXE if golpe == duelo.Golpe.ACORDE else duelo.Golpe.ACORDE
			repeticoes = repeticoes + 1 if golpe == ultimo_especial else 1
			ultimo_especial = golpe
			_sortear_rajada()
			duelo.iniciar(golpe, fase, player.global_position)


func _sortear_rajada() -> void:
	claves_restantes = randi_range(2, 4)
	tempo_ataque = INTERVALOS_CLAVE[fase - 1]


func limite_vida_apos_dano() -> float:
	if volta >= MARCOS.size():
		return 0.0
	return minf(Vida, obter_vida_maxima_atual() * MARCOS[volta])


func iniciar_partitura() -> void:
	if morto or partitura.ativa or (Rede.modo_multiplayer and not multiplayer.is_server()):
		return
	if volta >= MARCOS.size() or Vida > obter_vida_maxima_atual() * MARCOS[volta]:
		return
	if duelo.golpe != duelo.Golpe.LIVRE:
		duelo.concluir()
	for tiro in claves:
		tiro.encerrar()
	volta += 1
	velocity = Vector2.ZERO
	partitura.iniciar(volta, volta, global_position, Dano * 0.38, -partitura.SAIDA, global_rotation)
	_definir_corpo(false)
	_enviar_estado_defesas_rede()


func _retornar() -> void:
	if Rede.modo_multiplayer and not multiplayer.is_server():
		return
	partitura.encerrar()
	_definir_corpo(true)
	_sortear_rajada()
	_enviar_estado_defesas_rede()


func _definir_corpo(presente: bool) -> void:
	visible = presente
	if presente and not is_in_group(&"inimigo"):
		add_to_group(&"inimigo")
	elif not presente and is_in_group(&"inimigo"):
		remove_from_group(&"inimigo")
	collision_layer = camada_solida if presente else 0
	collision_mask = mascara_solida if presente else 0
	silhueta.set_deferred("disabled", not presente)


func _mover_para_presente_misterioso(delta: float) -> bool:
	return false if partitura.ativa else super._mover_para_presente_misterioso(delta)


func tomarDano(valor: float) -> void:
	if not partitura.ativa:
		super.tomarDano(valor)


func receber_eco_laco(valor: float) -> void:
	if not partitura.ativa:
		super.receber_eco_laco(valor)
		if not morto and (not Rede.modo_multiplayer or multiplayer.is_server()):
			atualizar_fase()


func ao_colidir_com_player(alvo: Node) -> void:
	if not partitura.ativa:
		super.ao_colidir_com_player(alvo)


# O solo tem somente um ataque, inclusive quando cruza os limiares de vida.
func atualizar_fase() -> void:
	var proporcao := Vida / maxf(obter_vida_maxima_atual(), 1.0)
	var nova := 1
	if proporcao <= 0.34:
		nova = 3
	elif proporcao <= 0.68:
		nova = 2
	if nova > fase:
		fase = nova
		fase_alterada.emit(fase)
		_enviar_estado_defesas_rede()

	iniciar_partitura()


func obter_cor_feedback() -> Color:
	return cor_principal


func _capturar_estado_defesas_rede() -> Dictionary:
	var ativos := []
	for tiro in claves:
		if tiro.idade < Clave.FIM:
			ativos.append(tiro.capturar())
	return {
		"duelo": duelo.capturar(), "claves": ativos,
		"fase": fase, "volta": volta, "solo": partitura.ativa, "tempo": partitura.tempo,
		"pose": partitura.pose, "origem": partitura.origem, "dano": partitura.dano,
	}


func _aplicar_estado_defesas_rede(dados: Dictionary) -> void:
	if not dados.has("solo"):
		return
	var presentes := {}
	for estado in dados.get("claves", []):
		var id := int(estado[0])
		claves[id % claves.size()].aplicar(estado)
		numero_clave = maxi(numero_clave, id)
		presentes[id] = true
	for tiro in claves:
		if tiro.visible and not presentes.has(tiro.numero):
			tiro.encerrar()
	if dados.has("duelo"):
		duelo.aplicar(dados["duelo"])
	var nova_volta := int(dados["volta"])
	if bool(dados["solo"]):
		var instante := float(dados["tempo"])
		if not partitura.ativa or nova_volta != volta:
			volta = nova_volta
			partitura.iniciar(volta, volta, dados["origem"], float(dados["dano"]), instante, float(dados["pose"]))
			_definir_corpo(false)
		else:
			partitura.corrigir_tempo(instante)
	elif partitura.ativa:
		partitura.encerrar()
		_definir_corpo(true)

extends Node2D

const LASER = preload("res://FX/ContrafaseRaio.gdshader")
const CORES := [
	Color("#ff4e6e"),
	Color("#ff9f47"),
	Color("#73ceff"),
	Color("#c28aff"),
	Color("#7df1a4"),
]
const MARFIM := Color("#fff0d0")
const ROSA := Color("#f780bd")
var duelo
var raios: Array[Line2D] = []
var materiais: Array[ShaderMaterial] = []
var pista: AudioStreamPlayer
var carga: AudioStreamPlayer
var acorde: AudioStreamPlayer
const TONS_FEIXE := [1.0, 1.189207, 1.334840, 1.498307, 1.781797]
var ultimo_passo := -1


func configurar(controlador: Node2D) -> void:
	duelo = controlador
	z_index = 1
	add_to_group(&"visual_boss_local")
	for i in 3:
		_criar_raio()
	pista = _criar_audio(preload("res://sounds/Bosses/contrafase_feixe.ogg"))
	carga = _criar_audio(preload("res://sounds/Bosses/contrafase_carga.ogg"))
	acorde = _criar_audio(preload("res://sounds/Bosses/contrafase_impacto.ogg"))
	hide()


func _criar_audio(som: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = &"Sound"
	player.stream = som
	player.volume_db = -11.0
	add_child(player)
	return player


func _criar_raio() -> void:
	var linha := Line2D.new()
	var material_raio := ShaderMaterial.new()
	material_raio.shader = LASER
	material_raio.set_shader_parameter("tinta", CORES[0])
	linha.material = material_raio
	linha.width = 18
	linha.antialiased = true
	linha.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	linha.add_point(Vector2.ZERO)
	linha.add_point(Vector2.UP)
	linha.add_to_group(&"visual_boss_local")
	add_child(linha)
	linha.hide()
	raios.append(linha)
	materiais.append(material_raio)


func exibir() -> void:
	recolher()
	ultimo_passo = -1
	show()
	queue_redraw()


func recolher() -> void:
	for linha in raios:
		linha.hide()
	pista.stop()
	acorde.stop()
	carga.stop()
	hide()


func atualizar() -> void:
	if duelo.golpe == duelo.Golpe.FEIXE:
		_atualizar_raios()
		_sonorizar_feixe()
	else:
		_sonorizar_acorde()
	queue_redraw()


func _atualizar_raios() -> void:
	var regra: int = duelo.regra_da_etapa(duelo.etapa_cor())
	var tinta: Color = CORES[regra]
	var intensidade := 1.0 if duelo.feixe_ativo() else 0.48
	if duelo.antecipando_cor():
		var progresso: float = (duelo.tempo - duelo.inicio_cor(duelo.etapa_cor() + 1) + duelo.AVISO_COR) / duelo.AVISO_COR
		intensidade -= 0.18 * sin(PI * progresso)
	for i in raios.size():
		var linha := raios[i]
		linha.visible = duelo.tempo >= duelo.PRELUDIO and i < duelo.fase_inicial
		if not linha.visible:
			continue
		linha.set_point_position(0, to_local(duelo.origem_raio(i)))
		linha.set_point_position(1, to_local(duelo.fim_raio(i)))
		linha.width = duelo.MEIA_LARGURA * 3.6 if duelo.feixe_ativo() else 6.0
		var material_raio := materiais[i]
		material_raio.set_shader_parameter("relogio", duelo.tempo)
		material_raio.set_shader_parameter("tinta", tinta)
		material_raio.set_shader_parameter("intensidade", intensidade)


func _sonorizar_feixe() -> void:
	if duelo.tempo < duelo.PRELUDIO:
		return
	var passo: int = duelo.etapa_cor()
	pista.pitch_scale = TONS_FEIXE[duelo.regra_da_etapa(passo)] * Engine.time_scale
	pista.volume_db = lerpf(-27.0, -16.0, smoothstep(0, duelo.TROCA_SUAVE, duelo.tempo_da_cor()))
	if not pista.playing:
		pista.play()


func _sonorizar_acorde() -> void:
	if duelo.tempo < duelo.CARGA:
		var pos: float = duelo.tempo - (duelo.CARGA - carga.stream.get_length())
		carga.pitch_scale = Engine.time_scale
		if ultimo_passo < 0 and pos >= 0:
			carga.play(pos)
			ultimo_passo = 0
	elif ultimo_passo != 5:
		ultimo_passo = 5
		carga.stop()
		var atraso: float = duelo.tempo - duelo.CARGA
		if atraso < acorde.stream.get_length():
			acorde.volume_db = -5
			acorde.play(atraso)
		var camera := get_viewport().get_camera_2d()
		if atraso < 0.25 and is_instance_valid(camera) and camera.has_method("shake"):
			camera.call("shake", 9.0, true)


func _draw() -> void:
	if not is_instance_valid(duelo):
		return
	match duelo.golpe:
		duelo.Golpe.ACORDE:
			_desenhar_acorde()
		duelo.Golpe.FEIXE:
			_desenhar_feixe()


func _desenhar_acorde() -> void:
	var centro: Vector2 = duelo.PONTA
	if duelo.tempo < duelo.CARGA:
		_desenhar_carga(centro)
	else:
		_desenhar_onda(centro)


func _desenhar_carga(centro: Vector2) -> void:
	var progresso := clampf(duelo.tempo / duelo.CARGA, 0, 1)
	var travado: bool = duelo.tempo >= duelo.instante_trava()
	var tinta := MARFIM if travado else ROSA
	var angulo: float = duelo.MEIO_LEQUE
	var frente := Vector2.UP
	for sinal: float in [-1.0, 1.0]:
		var limite := frente.rotated(sinal * angulo)
		draw_dashed_line(centro, centro + limite * duelo.alcance_onda, Color(tinta, 0.32), 1.6, 14)
	for i in 26:
		var p := fposmod(duelo.tempo * 0.7 + progresso * progresso + i * 0.618, 1.0)
		var eixo := Vector2.from_angle(i * 2.4 + p * 0.42)
		var ponto := centro + eixo * lerpf(89, 4, p)
		draw_line(ponto, ponto + eixo * (2 + p * 7), Color(tinta, sin(PI * p)), 1.8, true)
	draw_circle(centro, 2.0 + 4.0 * progresso, tinta)


func _desenhar_onda(centro: Vector2) -> void:
	var frente: float = duelo.raio_onda(duelo.tempo)
	var angulo: float = duelo.MEIO_LEQUE
	for i in duelo.ONDAS:
		var raio: float = frente - i * duelo.INTERVALO_ONDA * duelo.VELOCIDADE_ONDA
		if raio <= 1.0:
			continue
		var tinta := MARFIM if i == 0 else ROSA.lerp(MARFIM, 0.12 * i)
		draw_arc(centro, raio, -PI / 2 - angulo, -PI / 2 + angulo, 72, tinta, 4.2 - i * 0.38, true)


func _desenhar_aviso_feixe() -> void:
	var t: float = duelo.tempo - duelo.APROXIMACAO
	if t < 0 or t >= duelo.CORES_POR_FRASE * duelo.PULSO_AVISO:
		return
	var etapa := floori(t / duelo.PULSO_AVISO)
	var idade := fmod(t, duelo.PULSO_AVISO) / float(duelo.PULSO_AVISO)
	var tinta: Color = CORES[duelo.regra_da_etapa(etapa)]
	var centro: Vector2 = duelo.PONTA
	var alpha := 1.0 - smoothstep(0.60, 1.0, idade)
	for i in 18:
		var eixo := Vector2.from_angle(TAU * i / 18.0 + etapa * 0.37)
		var pos := centro + eixo * (9.0 + idade * (62.0 + i % 3 * 12.0))
		draw_circle(pos, 8.0 - idade * 3.0, Color(tinta, alpha * 0.30))
		draw_circle(pos, 4.5 - idade, Color(tinta, alpha))
	draw_arc(centro, 7.0 + idade * 30.0, 0, TAU, 40, Color(tinta, alpha), 3.0, true)


func _desenhar_feixe() -> void:
	if duelo.tempo < duelo.PRELUDIO:
		_desenhar_aviso_feixe()
		return
	var regra: int = duelo.regra_da_etapa(duelo.etapa_cor())
	var ponta: Vector2 = duelo.PONTA
	var tinta: Color = CORES[regra]
	draw_circle(ponta, 8.0, Color(tinta, 0.4))
	draw_circle(ponta, 3.0, MARFIM)
	draw_set_transform(Vector2.ZERO, -global_rotation, Vector2.ONE)
	if regra == duelo.Regra.VERDE:
		var area := Global.obter_retangulo_area_visivel()
		var esquerda := Vector2(area.position.x - global_position.x, 0)
		var direita := Vector2(area.end.x - global_position.x, 0)
		draw_dashed_line(esquerda, direita, Color(tinta, 0.52), 1.2, 12)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

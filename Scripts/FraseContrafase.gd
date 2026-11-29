extends RefCounted

## Batida, grau na pauta (zero = mi da primeira linha), duração e articulação.
enum Articulacao { RETA, BEND, VIBRATO }
var batida: float
var entrada: float
var travessia: float
var duracao: float
var janela: Vector2
var notas: Array[Vector4] = []
var graves: Array[float] = []
const PASSAGEM := Vector2(5.8, 7.1)
const RAIO_NAVE := 13.5
const BATIDA := 60.0 / 160.0
const SOLOS := [48.0, 96.0, 144.0]
# Ataques da guitarra em semicolcheias de cada compasso, seguidos dos
# intervalos em semitons acima de ré. O terceiro compasso varia a cada solo.
const ATAQUES := [[0, 3, 4, 9, 11, 14], [0, 6, 8, 12], [], [0, 4, 8, 10]]
const TONS := [[7, 7, 12, 10, 7, 6], [7, 3, 5, 0], [], [10, 7, 6, 7]]
const CORRIDA := [0, 3, 5, 6, 7, 10, 12, 15, 14, 12, 10, 7, 6, 5, 3, 0]
var tons: Array[int] = []


func _init(fase: int) -> void:
	janela = [Vector2(1, 2), Vector2(0.75, 1.5), Vector2(0.5, 1)][fase - 1]
	batida = BATIDA
	entrada = ceilf(janela.y / batida) * batida
	duracao = 32 * batida
	travessia = [1.35, 1.10, 0.86][fase - 1]
	for compasso in 8:
		if compasso == 4:
			continue
		var linha := compasso % 4
		var passos: Array = ATAQUES[linha]
		var alturas: Array = TONS[linha]
		if linha == 2:
			passos = range(0, 16, [4, 2, 1][fase - 1])
			alturas = CORRIDA
		for i in passos.size():
			var passo: int = passos[i]
			var pulso := compasso * 4.0 + passo * 0.25
			var t := inicio(pulso)
			var tom: int = alturas[passo if linha == 2 else i]
			var grau := clampi(roundi(tom / 3.75) * 2, 0, 8)
			var tipo := Articulacao.RETA
			if fase == 3 and linha == 1 and passo == 0:
				tipo = Articulacao.BEND
			elif fase >= 2 and linha != 2 and i == 1:
				tipo = Articulacao.VIBRATO
			var nota := Vector4(pulso, grau, 1.0 if tipo == Articulacao.BEND else 0.25, tipo)
			var fim := t + travessia + cauda(nota)
			if t < entrada or fim > duracao - 0.45 or (t < PASSAGEM.y and fim > PASSAGEM.x):
				continue
			notas.append(nota)
			tons.append(tom)
			if passo == 0 and linha != 2 and tipo == Articulacao.RETA:
				var direcao := -2 if grau >= 4 else 2
				for voz in range(1, 3 if fase >= 2 else 2):
					notas.append(Vector4(pulso, grau + direcao * voz, 0.25, tipo))
					tons.append(tom - 12)
	if fase >= 2:
		graves = [8.0, 24.0]
	if fase == 3:
		graves.append_array([26.0, 28.0])


static func escala_nota(area: Rect2) -> float:
	var distancia := y_do_grau(area, 0) - y_do_grau(area, 2)
	return clampf(distancia / 33.0, 1.35, 4.0)


func aviso(nota: Vector4) -> float:
	return lerpf(janela.x, janela.y, fmod(nota.x * 4.0, 5.0) / 4.0)


func inicio(pulso: float) -> float:
	return pulso * batida


static func grau_base(nota: Vector4, volta: int) -> float:
	return nota.y if volta % 2 == 1 else 8.0 - nota.y


static func altura(nota: Vector4, idade: float, volta: int) -> float:
	var grau := grau_base(nota, volta)
	match int(nota.w):
		Articulacao.BEND:
			return grau + (2.0 if grau <= 7.0 else -2.0) * smoothstep(0.07, 0.45, idade)
		Articulacao.VIBRATO:
			return grau + sin(idade * TAU / 0.54) * smoothstep(0.0, 0.10, idade) * 0.95
	return grau


static func fundo_caixa(area: Rect2) -> float:
	return clampf(area.size.y * 0.095, 32.0, 72.0)


static func y_do_grau(area: Rect2, grau: float) -> float:
	var margem := fundo_caixa(area) + RAIO_NAVE + 8.0
	return area.get_center().y + (4.0 - grau) * (area.size.y - 2.0 * margem) / 10.0


func ponto(area: Rect2, nota: Vector4, idade: float, volta: int) -> Vector2:
	var margem := 18.0 * escala_nota(area)
	var x := lerpf(area.end.x + margem, area.position.x - margem, idade / travessia)
	return Vector2(x, y_do_grau(area, altura(nota, idade, volta)))


func cauda(nota: Vector4) -> float:
	return nota.z * batida if nota.z >= 1.0 else 0.0


## A cauda percorre o mesmo caminho que a cabeça. Para colisão incluímos o
## deslocamento do último tick, inclusive quando o projétil é uma nota curta.
func trecho(area: Rect2, nota: Vector4, idade: float, volta: int, passo := 0.0) -> PackedVector2Array:
	var pontos := PackedVector2Array()
	var de := maxf(0.0, idade - cauda(nota) - passo)
	var ate := minf(idade, travessia)
	if ate < de:
		return pontos
	var n := maxi(1, ceili((ate - de) / 0.035))
	for i in n + 1:
		pontos.append(ponto(area, nota, lerpf(de, ate, float(i) / n), volta))
	return pontos

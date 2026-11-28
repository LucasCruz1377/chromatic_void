extends Node
var falhas:Array[String]=[]
func checar(ok:bool,msg:String)->void:
	if not ok:falhas.append(msg);push_error("REWORK: "+msg)
func _ready()->void:
	var batalha:Node=(load("res://Rooms/Battle_area.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(batalha);await get_tree().process_frame;get_tree().current_scene=batalha;await get_tree().process_frame
	batalha.tutorial_ativo=false
	var pet:Array=load("res://Scripts/SectorData.gd").obter(&"vazio_inicial").get("inimigos",[])
	var antigos:=[&"seguidor",&"melee",&"investida",&"tanque",&"atirador"]
	for entrada in pet:checar(StringName(entrada[0]) in antigos,"PET-0 misturou inimigo novo")
	for caminho in ["res://Entities/BossConstelacaoAmparo.tscn","res://Entities/BossContrafase.tscn"]:
		var boss=(load(caminho) as PackedScene).instantiate();batalha.add_child(boss);boss.global_position=Vector2(480,180);boss.player=batalha.player
		checar(boss.get_script().resource_path!="res://Scripts/BossMensal.gd","boss ainda usa modelo genérico")
		if boss is BossContrafase:
			boss.tomarDano(boss.obter_vida_maxima_atual())
			checar(boss.partitura.ativa and not boss.visible, "o solo não ocultou a guitarra")
		else:
			for ataque in 4:
				boss.executar_ataque(ataque)
		boss.queue_free()
	await get_tree().process_frame
	for audio in batalha.find_children("*","AudioStreamPlayer",true,false):(audio as AudioStreamPlayer).stop()
	for audio in batalha.find_children("*","AudioStreamPlayer2D",true,false):(audio as AudioStreamPlayer2D).stop()
	batalha.queue_free();await get_tree().process_frame;await get_tree().create_timer(0.25).timeout
	if falhas.is_empty():print("TESTE OK: PET-0 clássico e solo de Contrafase e ataques da Constelação");get_tree().quit(0)
	else:get_tree().quit(1)

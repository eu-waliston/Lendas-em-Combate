extends RefCounted
## Dados de um golpe. Sem lógica: tudo que o balanceamento precisa mexer fica aqui.
##
## Convenção de frames (estilo Tekken):
##   - o golpe dura frames 1..total_frames()
##   - `startup` é o frame do PRIMEIRO acerto (o "i10" do frame data)
##   - `active` frames de hitbox ativa, depois `recovery` frames de recuperação
##   - vantagem no bloqueio = blockstun - (frames que ainda faltam do golpe)

enum Level { HIGH, MID, LOW, THROW }

var id: String = ""
var notation: String = ""      # exibição: "1,2", "d/f+2"...
var level: int = Level.MID
var startup: int = 10
var active: int = 2
var recovery: int = 14
var damage: int = 8
var hitstun: int = 14
var blockstun: int = 9
var pushback: float = 50.0     # distância aproximada (px) empurrada no defensor
var reach: float = 90.0        # alcance a partir do centro do lutador (px)
var hitstop: int = 7           # frames de congelamento no acerto
var launcher: bool = false     # lança o oponente (abre juggle)
var knockdown: bool = false    # derruba sem abrir juggle longo
var advance: float = 0.0       # px/frame de avanço durante o startup
var chain_at: int = 0          # frame em que o golpe passa para o follow-up
var followups: Dictionary = {} # botão ("lp","rp","lk","rk") -> id do próximo golpe
var from_crouch: bool = false  # golpe feito agachado (hurtbox baixa)
var limb: String = "arm"       # só visual: "arm" ou "leg"


func total_frames() -> int:
	return startup + active + recovery

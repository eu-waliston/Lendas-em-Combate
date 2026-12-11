# Lendas em Combate — Protótipo de combate

Primeiro protótipo jogável (fase 2 do plano): luta 2D com a **filosofia do Tekken** (4 botões por membro, strings, altos/médios/baixos, launcher e juggle, agarrão com quebra). Dois lutadores placeholder: **Saci** (rápido, leve) e **Curupira** (lento, alcance e dano maiores).

## Como rodar

1. Instale o **Godot 4.3+** (gratuito, godotengine.org).
2. Abra o Godot → *Import* → selecione `project.godot` → **F5**.

Teste automatizado (sem janela): `godot --headless --path . -s tests/smoke_test.gd`

## Controles

| | J1 | J2 |
|---|---|---|
| Mover / pular / agachar | W A S D | Setas |
| 1 soco esq. · 2 soco dir. · 3 chute esq. · 4 chute dir. | F G V B (ou U I J K) | Numpad 4 5 1 2 (ou O P L ;) |
| Controle | D-pad/analógico + □ △ ✕ ○ (J1 = pad 0, J2 = pad 1) | |

Teclas de treino: **F1** hitboxes · **F2** reset · **F3** modo do J2 (humano / parado / guarda em pé / guarda agachada) · **F4** HP infinito · **Enter** reinicia após fim de partida.

## Regras de combate

- **Guarda = segurar trás.** Altos e médios: guarda em pé. Baixos: guarda agachada (baixo+trás).
- **Altos passam por cima de quem está agachado** (a hitbox simplesmente não encosta na hurtbox).
- **Dash:** frente,frente. **Recuo:** trás,trás. **Pulo:** cima.
- **Strings:** os botões seguintes entram durante o golpe anterior (ex.: 1 → 2 → 3).
- **Agarrão (1+3):** quebra apertando **1** em até 18 frames. Não pega quem está agachado.
- **Counter hit:** acertar durante o golpe do oponente dá +20% de dano e +4 frames de stun.
- **Juggle:** após o launcher, cada golpe extra no ar causa menos dano e eleva menos.

## Golpes (valores do Saci; o Curupira difere via multiplicadores)

| Golpe | Nível | Startup | Bloqueio | Acerto | Notas |
|---|---|---|---|---|---|
| 1 | Alto | i9 | ~+1 | ~+8 | string → 2 |
| 1,2 | Alto | i9 | -7 | +3 | string → 3 (médio, derruba) ou 4 (baixo) |
| 2 | Alto | i11 | -7 | +2 | string → 3 |
| 3 | Alto | i13 | -12 | -3 | |
| 4 | Médio | i14 | -16 | -8 | longo alcance, punível |
| f+2 | Médio | i13 | -6 | +6 | avança |
| d/f+2 | Médio | i14 | -21 | launcher | abre juggle |
| d+1 | Médio | i9 | -2 | +4 | |
| d+3 | Baixo | i12 | -6 | +3 | |
| d+4 | Baixo | i16 | -19 | derruba | |
| 1+3 | Agarrão | i12 | — | 28 dano | quebra com 1 |

O painel **ÚLTIMO GOLPE** mostra a vantagem real medida a cada acerto/bloqueio, e marca **PUNÍVEL** quando é ≤ -10.

## Estrutura (segue a arquitetura do plano)

```
scenes/main.tscn                  cena única
scripts/core/match_controller.gd  rounds, acertos, agarrão, hitstop, HUD, treino
scripts/core/input_setup.gd       mapeamento de teclado e controle
scripts/combat/fighter.gd         máquina de estados + leitura de input
scripts/combat/move_data.gd       dados de um golpe
scripts/characters/character_db.gd  tabela de golpes e personagens (BALANCEIE AQUI)
tests/smoke_test.gd               teste headless
```

**Dados separados da lógica:** para ajustar um golpe, edite só `character_db.gd`. Para criar um personagem, adicione uma entrada em `_definitions()`.

## Limitações conhecidas (próximos passos)

1. Arte é placeholder (retângulos); sem sprites nem animação.
2. Sem golpes aéreos, sem sidestep e sem sistema de parede/rage.
3. Sem gravação/replay do dummy (histórico de inputs já existe).
4. Sem áudio. Sem menu de seleção de personagens.
5. Online fora do escopo: a lógica já roda em passo fixo de 60 ticks e sem `delta`, o que facilita um futuro rollback.

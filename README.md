# Lendas em Combate

**Lendas em Combate** é um protótipo de jogo de luta 2D inspirado em jogos clássicos de combate técnico, com foco em movimentação, leitura de golpes, strings, defesa, punições e combos. O projeto usa personagens do folclore brasileiro como base para sua identidade: atualmente, os lutadores disponíveis são **Saci** e **Curupira**.

> **Status:** protótipo jogável em desenvolvimento. A prioridade atual é consolidar os sistemas de combate e preparar uma arquitetura que permita adicionar personagens, animações e recursos sem comprometer a lógica existente.

## Visão geral

- Combate 1 contra 1 com dois jogadores locais.
- Simulação de combate em passo fixo de **60 ticks por segundo**.
- Máquina de estados própria para os lutadores.
- Golpes configurados por dados, com níveis alto, médio e baixo.
- Strings, counter hit, launcher, juggle e agarrão com possibilidade de quebra.
- Sistema de rounds, hitstop, efeitos de impacto e HUD.
- Modo de treinamento com dummy configurável, HP infinito e visualização de colisões.
- Personagens e golpes definidos separadamente da lógica principal do combate.
- Renderização dos lutadores isolada da máquina de estados e das regras de colisão.

## Requisitos

- **Godot 4.8** ou versão compatível com o projeto.
- Teclado para jogar com dois jogadores locais. Controles também são mapeados para gamepads.

## Como executar

1. Clone o repositório:
   ```bash
   git clone https://github.com/eu-waliston/Lendas-em-Combate-Prot-tipo-de-combate.git
   cd Lendas-em-Combate-Prot-tipo-de-combate
   ```
2. Abra o projeto pelo Godot, selecione `project.godot` e execute com **F5**.
3. Para executar o teste automatizado sem abrir uma janela:
   ```bash
   godot --headless --path . -s tests/smoke_test.gd
   ```

## Controles

| Ação | Jogador 1 | Jogador 2 |
|---|---|---|
| Movimentar, pular e agachar | W, A, S, D | Setas |
| 1 — Soco esquerdo | F ou U | Numpad 4 ou O |
| 2 — Soco direito | G ou I | Numpad 5 ou P |
| 3 — Chute esquerdo | V ou J | Numpad 1 ou L |
| 4 — Chute direito | B ou K | Numpad 2 ou ; |
| Gamepad | D-pad/analógico + □ △ ✕ ○ | Segundo controle |

### Atalhos de treinamento

| Tecla | Função |
|---|---|
| F1 | Ativar/desativar visualização de hitboxes e hurtboxes |
| F2 | Reiniciar o round |
| F3 | Alternar comportamento do dummy do J2 |
| F4 | Ativar/desativar HP infinito |
| Enter | Reiniciar a partida após o encerramento |

O dummy pode alternar entre humano, parado, guarda em pé e guarda agachada.

## Sistemas de combate

### Movimentação e defesa

- Segurar a direção oposta ao adversário realiza a guarda.
- Golpes altos e médios podem ser defendidos em pé.
- Golpes baixos exigem guarda agachada.
- Golpes altos passam sobre personagens agachados quando as áreas de colisão não se encontram.
- Frente + frente executa dash; trás + trás executa recuo.
- Cima executa pulo.

### Golpes e combos

- Os quatro botões de ataque representam socos e chutes.
- Strings permitem encadear golpes durante a janela de cancelamento do ataque anterior.
- Counter hit aplica bônus de dano e stun quando o adversário é atingido durante um ataque.
- Launchers colocam o oponente no ar e permitem combos de juggle, com redução progressiva de dano e elevação.
- Agarrões podem ser quebrados dentro da janela configurada.

### Personagens atuais

| Personagem | Perfil de gameplay |
|---|---|
| **Saci** | Mais rápido, com menor dano e alcance. |
| **Curupira** | Mais lento, com maior dano e alcance. |

Os atributos e ajustes individuais são definidos em `scripts/characters/character_db.gd`. Os personagens ainda utilizam arte temporária compartilhada; a identidade visual definitiva de cada figura do folclore faz parte da evolução planejada.

## Arte e animações

O protótipo utiliza atualmente sprites do pacote **Vesna Fighter Lite** como representação visual temporária dos lutadores. Os arquivos estão em:

```text
assets/
└── characters/
    └── vesna/
        ├── LICENSE.txt
        ├── vesna-fighter-lite-atlas.json
        └── sprites/
            ├── vesna_idle_*
            ├── vesna_punch_*
            ├── vesna_kick_*
            └── vesna_hit_*
```

A licença permite uso comercial e não comercial, inclusive com modificações. A redistribuição dos arquivos de arte isoladamente ou em outro pacote de assets não é permitida. Consulte `assets/characters/vesna/LICENSE.txt` antes de reutilizar os arquivos.

As animações disponíveis cobrem idle, soco, chute e reação a golpes. Outros estados de movimentação e ações ainda precisam de animações próprias. As hitboxes e hurtboxes são elementos de debug do combate, não parte da arte dos personagens.

## Estrutura do projeto

```text
.
├── assets/
│   └── characters/              # Sprites e recursos visuais
├── scenes/
│   ├── main.tscn                # Cena principal
│   └── stages/                  # Cenas de cenários
├── scripts/
│   ├── core/
│   │   ├── match_controller.gd # Partida, rounds, HUD, treino e colisões
│   │   └── input_setup.gd      # Mapeamento de teclado e gamepad
│   ├── combat/
│   │   ├── fighter.gd          # Estado, movimentação e lógica do lutador
│   │   └── move_data.gd        # Estrutura de dados dos golpes
│   └── characters/
│       ├── character_db.gd     # Personagens, atributos e tabela de golpes
│       └── character_renderer.gd # Renderização e animações dos lutadores
├── tests/
│   └── smoke_test.gd            # Teste automatizado headless
└── project.godot
```

### Onde alterar

- **Balanceamento:** edite os atributos e golpes em `scripts/characters/character_db.gd`.
- **Regras, estados e colisões do lutador:** consulte `scripts/combat/fighter.gd`.
- **Sprites, escala e apresentação visual:** consulte `scripts/characters/character_renderer.gd`.
- **Dados de um golpe:** consulte `scripts/combat/move_data.gd`.
- **Fluxo da partida, rounds e treinamento:** consulte `scripts/core/match_controller.gd`.
- **Controles:** consulte `scripts/core/input_setup.gd`.

A intenção é manter os dados de personagens e golpes configuráveis, evitando espalhar valores de balanceamento pelo controlador da partida.

## Roadmap

Próximas evoluções planejadas:

- [x] Separar a renderização dos personagens da lógica de combate.
- [ ] Criar perfis visuais independentes para Saci e Curupira.
- [ ] Sincronizar animações com startup, frames ativos e recovery dos golpes.
- [ ] Adicionar animações de caminhada, corrida, agachamento, pulo, dash, agarrão e nocaute.
- [ ] Permitir configuração mais precisa de hurtboxes e hitboxes por estado e golpe.
- [ ] Expandir o modo treinamento com gravação e reprodução de ações do dummy.
- [ ] Criar seleção de personagens e adicionar novas figuras do folclore brasileiro.
- [ ] Desenvolver cenários, áudio, menus e efeitos visuais próprios.
- [ ] Avaliar arquitetura de rede/rollback depois de estabilizar a simulação local.

## Escopo atual e limitações

Este repositório é um protótipo de combate local. Ainda não representa uma versão final do jogo.

- Não há modo online implementado.
- Não há seleção de personagens.
- A arte atual é temporária e compartilhada entre os lutadores.
- Nem todos os estados de gameplay possuem animações específicas.
- O modo treinamento ainda não oferece gravação e reprodução completa do dummy.
- Não há pacote final de áudio nem apresentação completa de menus e cenários.

A simulação em passo fixo de 60 ticks por segundo é uma base útil para investigar sincronização e rollback no futuro, mas não significa que o jogo já tenha suporte de rede ou rollback implementado.

## Licença

Consulte as licenças dos recursos incluídos no repositório. Em especial, os sprites da Vesna Fighter Lite seguem os termos descritos em `assets/characters/vesna/LICENSE.txt`.

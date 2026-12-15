# Análise Completa do Projeto: Wavemaker

**Motor:** Godot 4.3 (`gl_compatibility` — Web, Mobile, Desktop)  
**Dimensão da Base de Código:** ~1.960 linhas distribuídas por 8 scripts GDScript (`scripts/main.gd`, `scripts/game.gd`, `scripts/surfer.gd`, `scripts/human.gd`, `scripts/creatures.gd`, `scripts/hud.gd`, `scripts/foam.gd`, `scripts/wave.gd`) e 1 shader espacial GLSL (`shaders/water.gdshader`).

---

## 1. Resumo Executivo e Veredicto Geral

**Wavemaker** é um jogo 3D de surf arcade-competitivo ambientado num campeonato em Pipeline (Ronda 1 → Ronda 2 → Meias-finais → Final), onde um "realizador" de IA (*the wavemaker*) analisa a tensão do jogador a cada 4 segundos para moldar situações na onda e dirigir dinamicamente a câmara.

> **Veredicto Direto:** O projeto tem uma **base técnica e criativa invulgarmente forte** para a sua dimensão minimalista — o shader da onda, a linguagem corporal procedural com IK e a mistura de regras reais de surf profissional com teatralidade arcade (*pontapés em tubarões em slow-motion*) dão-lhe uma identidade própria imediata. Contudo, **ainda parece um protótipo avançado ("vertical slice") e não um produto fechado**: a **ausência total de áudio**, **fricções nos controlos (sobretudo em PC/Web e nos aéreos acidentais em mobile)** e **um bloqueio matemático na entrada voluntária no tubo nas primeiras rondas** limitam a retenção e a clareza para novos jogadores.

### Scorecard de Avaliação

| Dimensão | Nota (0–10) | Síntese |
| :--- | :---: | :--- |
| **Arquitetura e Código** | **8,5 / 10** | Separação limpa Modelo-Vista, sistema de *snapshots* elegante para repetições e zero dependências pesadas. |
| **Onda 3D e Animação Procedural** | **8,5 / 10** | Onda GPU expressiva com *subsurface scattering* no lábio; IK humano com excelente leitura de compressão e equilíbrio. |
| **Game Design e Estrutura Competitiva** | **7,5 / 10** | Sistema de 5 juízes, anti-*spam* de manobras, missões adaptativas e reputação com "locais" muito bem pensados. |
| **Capacidade de Captar a Atenção (Hook)** | **7,0 / 10** | Visual da onda, câmara dinâmica e humor arcade captam o olhar nos primeiros 15 s, mas o silêncio total retira metade do impacto. |
| **Jogabilidade e Controlos (Playability)** | **6,5 / 10** | *Pumping* fluido e ciclo completo jogável, mas penalizado por impossibilidade de *stall* para tubos, RNG em aéreos 360 e UX em PC. |
| **UI/UX, Direção Artística e Polimento** | **6,0 / 10** | HUD legível e limpo, mas tipografia genérica, mundo exterior vazio, upgrades com efeitos trocados e botões sem *hover/press*. |
| **Áudio e Feedback Sensorial** | **0,0 / 10** | Inexistente — não há qualquer som ambiente, efeito sonoro ou música no projeto. |

---

## 2. Arquitetura Técnica e Engenharia

Toda a cena é construída por código a partir de um único nó vazio em `main.tscn`. Esta abordagem programática torna o projeto extremamente transparente, fácil de versionar em Git e determinístico.

```mermaid
flowchart LR
    Input["Input (Toque / Rato / Teclado)"] --> Main["main.gd (Ciclo, Câmara e Render)"]
    Main -->|"update(dt) e ações"| Game["game.gd (Regras, Física 2D, Juízes, Diretor)"]
    Game -->|"events + estado lógico"| Snap["Snapshot V (Frame atual ou Replay)"]
    Snap --> Water["water.gdshader + wave.gd (Malha GPU da Onda)"]
    Snap --> Foam["foam.gd (MultiMesh 2600 Billboards)"]
    Snap --> Surfer["surfer.gd + human.gd (IK de 2 Ossos)"]
    Snap --> Creatures["creatures.gd (Tubarões, Orcas, Golfinhos)"]
    Game --> HUD["hud.gd (Canvas 2D Procedural)"]
```

### Destaques Técnicos da Implementação
1. **Desacoplamento Modelo-Vista Exemplar:** `scripts/game.gd` herda de `RefCounted` (não depende da árvore 3D nem de nós Godot) e corre toda a simulação num espaço lógico 2D (`x` transversal à face, `y` ao longo da linha). `scripts/main.gd` extrai um dicionário imutável `V = _snap()` a cada frame e desenha tudo exclusivamente a partir de `V`. Graças a isto, o sistema de **repetição em câmara lenta da melhor manobra** resume-se a guardar `V` num *ring buffer* de 1.800 frames e reproduzir a janela `[t - 2.4s, t + 1.4s]` com órbita de câmara independente!
2. **Sincronização GPU–CPU da Onda:** `shaders/water.gdshader` deforma no *vertex shader* uma grelha estática com densidade adaptativa em `Z` (`dz = 0.3` perto do surfista em `main.gd`), gerando a parede côncava (`pow(..., 4.5)`) e o lábio curvo com espessura real através de curvas de Bézier cúbicas. `scripts/wave.gd` replica analiticamente `h(x, z)`, `slope` e `normal`, garantindo que pranchas, surfistas e criaturas assentam exatamente na superfície sem *raycasts* nem física pesada.
3. **Arnês de Testes Visuais Automatizados:** `scripts/main.gd` inclui flags CLI (`--auto=`, `--when=`, `--shot=`, `--closeup=`) que permitem simular jogadas completas e gravar PNGs de momentos exatos (drop, tubo, aéreo, golpe, juízes) em execução *headless* com Xvfb — uma prática rara e valiosíssima em jogos indie.

---

## 3. Avaliação como Jogo: Consegue Captar a Atenção?

### O Que Capta a Atenção Imediatamente (O "Hook")
* **A Onda Viva como Protagonista:** Assim que o jogo abre, a onda 3D já está a correr por trás do painel inicial. O shader em `shaders/water.gdshader` combina gradiente de profundidade, reflexo Fresnel do céu, linhas de espuma na face e, sobretudo, **translucidez turquesa retroiluminada no lábio da onda** (`vec3(0.22, 0.88, 0.80) * thin * back`). Visualmente, transmite de imediato a energia de Pipeline.
* **Realização Cinematográfica Automática:** Em vez de uma câmara fixa monótona, o jogo alterna suavemente entre **8 planos** (`scripts/main.gd`): aproxima-se na remada/drop (`close`), entra **dentro do barril** a olhar para a saída do tubo (`tubo`), baixa junto à água nos `aéreos`, sobe num plano de `drone` quando o jogador está em *flow*, e faz um corte dramático com *slow-motion* (`Engine.time_scale = 0.22`) nos golpes (`golpe`).
* **Contraste de Tom (Surf Autêntico + Caos Arcade):** A seriedade de um campeonato com 5 juízes (descartando a nota mais alta e a mais baixa como na WSL) choca de forma deliciosa com a possibilidade de dar um pontapé rotativo num tubarão ou numa orca — lançando uma orca de 5 metros pelos ares a rodar antes de um *splash* gigante — ou empurrar surfistas rivais, ganhando má reputação (`rep`) que faz os "locais" atirarem-se para a frente do jogador nas ondas seguintes. Este contraste é memorável e altamente partilhável ("clipworthy").

### O Que Prejudica o Impacto Inicial
1. **Silêncio Absoluto (Maior Lacuna Atual):** Sem o rugido grave da espuma a perseguir o surfista, o som cortante das quilhas a rasgar a parede, o efeito abafado/reverberante ao entrar no tubo e o impacto cómico nos pontapés a tubarões, o jogo perde metade da sua adrenalina e capacidade de retenção nos primeiros 30 segundos.
2. **Ecrã Inicial Demasiado Textual:** O menu inicial (`main.gd`, `_show_start()`) tapa ~80% do ecrã vertical (`anchor 0.1..0.9`) com um bloco denso de texto explicativo (8 linhas de regras e controlos) antes de o jogador sequer experimentar tocar na água. Os jogadores modernos raramente leem manuais antes da primeira onda.
3. **Vazio do Horizonte:** Fora da faixa da onda, existe apenas um plano azul uniforme de `3000×3000 m`. Não há praia de areia, coqueiros/montanhas no horizonte, disco solar no céu, nem fotógrafos/boias no canal — elementos simples *low-poly* que dariam escala, velocidade percebida e contexto geográfico ("Pipeline").

---

## 4. É Jogável? Análise Profunda de Gameplay, Controlos e Equilíbrio

Sim, **o jogo é plenamente jogável do início ao fim**: o ciclo completo de 4 rondas × 3 ondas, remada, *take-off*, manobras, missões, escolhas de equipamento entre baterias, repetições, eliminação e coroação de campeão funciona de forma coesa e sem *crashes*.

Contudo, a análise matemática e de código revelou **quatro problemas concretos de jogabilidade** que afetam diretamente a experiência:

### 4.1. Bloqueio Matemático da Entrada Voluntária no Tubo (Crítico)
Para validar a mecânica central de Pipeline (fazer tubos), foram simuladas a `60 FPS` as equações exatas de movimento e da espuma perseguidora (`scripts/game.gd`, linhas 472–517):

* A velocidade de cruzeiro base do surfista é `s.cruise = 140.0` (e sai do *drop* a `225–245`).
* A velocidade da espuma na Ronda 1 (`d.int = 0.6`) é `curl_spd = 100 + 30 * 0.6 = 118.0`. Só a partir de `d.int > 1.33` é que a espuma iguala a velocidade de cruzeiro!
* **Não existe qualquer comando ou zona de *stall* (travar na parede).**

> **Consequência em Jogo:** Como `tot.tube_t` começa a `0`, o Diretor escolhe frequentemente logo na Ronda 1 ou 2 a missão *"Fica 4 s dentro do tubo nesta bateria"* com a dica *"Fica junto à parede quando a espuma se aproxima"*. Se o jogador obedecer literalmente à dica, `s.spd` estabiliza em `140 > 118`, a distância à espuma (`gap`) cola no máximo (`260.0`) e o jogador obtém **0,00 s de tubo durante toda a onda de 22 s**. Pior: por não haver quedas nem *near-misses*, o Diretor classifica-o como `"aborrecido"` (`game.gd`, linhas 362–374), o que desativa o evento `perfect_tube()` (exclusivo do estado `"flow"`). Na prática, entrar no tubo nas primeiras rondas depende de RNG do Diretor ou de perder velocidade artificialmente a falhar golpes/aéreos.

### 4.2. Fricção de Controlos: Mobile vs. Browser Desktop
* **Aéreos Acidentais ao Largar o Dedo/Rato:** Em `scripts/main.gd` (linhas 239–245), sempre que o jogador levanta o dedo (ou solta o botão esquerdo do rato em PC, via `emulate_touch_from_mouse=true`) após um arrasto enquanto está na faixa superior `s.x <= C + 70` (~30% da parede da onda), o jogo chama incondicionalmente `g.try_air()`. Se o jogador tinha apenas subido para fazer uma *Batida* ou reposicionar o polegar com pouca velocidade (`spd < 175`), sofre uma queda involuntária com penalização de `-0,8 pts`.
* **Experiência Desktop/Web Negligenciada:** Apesar de o jogo estar publicado na Web, o ecrã inicial fala apenas em *"Toca depressa"* e *"Arrasta o dedo"*. No teclado (`main.gd`, linhas 251–261):
  * Não há suporte a `WASD` (apenas Setas + `Espaço`/`E`/`R`).
  * `KEY_LEFT` desce a onda (`kx += 1.0`, que na câmara lateral move o surfista para **baixo-direita** no ecrã) e `KEY_RIGHT` sobe (`kx -= 1.0`, **cima-esquerda**), resultando num mapeamento horizontal contraintuitivo.
  * Durante a repetição (`replay`), carregar em `Espaço` ou `Enter` não salta a animação — apenas eventos de toque/clique são aceites (`main.gd`, linhas 226–228).

### 4.3. Deteção de Manobras Atrasada pelo Limiar de Velocidade e RNG nos Aéreos 360
* **Perda de curvas legítimas:** Em `scripts/game.gd` (linhas 491–502), uma `Batida` exige `s.x <= C + 44.0` (uma faixa estreita de apenas `34 px` abaixo da crista) no preciso instante em que `s.vx` ultrapassa `+70.0`. Se o jogador inverter a direção no topo (`C + 20`) com uma curva progressiva, quando `vx` atinge `+70` a prancha já desceu para `C + 55` e a batida não é registada. Guardar o extremo `turn_min_x` / `turn_max_x` atingido antes da inversão resolveria esta falha de resposta.
* **20% de Queda Aleatória Inevitável no Aéreo 360:** Em `scripts/game.gd` (linha 242), `s.airOk = randf() < (0.25 + 0.75 * q) * (0.8 if spin else 1.0)`. Mesmo à velocidade máxima possível (`spd = 340`, `q = 1.0`), um Aéreo 360 tem **sempre 20% de probabilidade pura de queda** (`-0,8 pts`), independentemente da perícia do jogador.

### 4.4. Simulação Monte Carlo da Curva de Dificuldade (50.000 Baterias)
Para avaliar se o campeonato é justo e apelativo, simulámos 50.000 baterias contra os dois rivais (`mu = 3.8 + rnd * 0.95 ± 0.4`, `sigma = 1.4`, soma das 2 melhores ondas em 3) face à fórmula de pontuação do jogador:

| Ronda (Critério) | Média Exigida (Total 2 Ondas) | Média por Onda | P75 (Bateria Difícil) | Perfil de Jogo Necessário |
| :--- | :---: | :---: | :---: | :--- |
| **Ronda 1** (Top 2) | **7,75 pts** | 3,88 pts | 8,75 pts | 2 Bottom turns + 2 Batidas soltas dão **9,36 pts** (passa confortavelmente; *spam* de 6 Bottom turns dá só **6,17 pts** e perde!). |
| **Ronda 2** (Top 2) | **9,67 pts** | 4,83 pts | 10,68 pts | Exige combinar 2–3 tipos de manobras ou cumprir a missão da bateria (`+1,0 pt`). |
| **Meias-finais** (Top 2) | **11,55 pts** | 5,78 pts | 12,57 pts | Exige encadear combos (`chain < 2,8 s`) e introduzir Cutbacks, Tubos ou Aéreos. |
| **Final** (1.º Lugar!) | **15,47 pts** | 7,74 pts | 16,47 pts | Salto dramático (+3,92 pts): exige ondas completas (~5 manobras variadas em combo sem quedas = **18,68 pts**). |

**Conclusão de Equilíbrio:** A matemática dos juízes (`10 * (1 - exp(-raw/9)) + 0.3*(kinds-1)` com decaimento `0.55^n` por repetição em `game.gd`) é **um dos melhores sistemas do jogo**: pune eficazmente o *button-mashing*/repetição e cria um verdadeiro clímax na Final. Apenas a transição inicial para um principiante absoluto (que obtém `0,88 pts` se fizer curvas suaves sem ativar os limiares de `vx`) precisa de melhor *onboarding* visual.

---

## 5. Síntese dos Pontos Fortes

1. **Onda Procedural e Espuma de Alta Expressividade em WebGL:** Conseguir uma onda com face côncava, tubo oco com espessura de lábio, iluminação translúcida e 2.600 partículas *billboard* determinísticas (`scripts/foam.gd`) no *renderer* `gl_compatibility` (correndo fluido em browsers e iPad) é um feito técnico notável.
2. **Linguagem Corporal Procedural e IK (`surfer.gd` + `human.gd`):** A transição contínua entre remada em *crawl* alternado, *push-up* com mãos apoiadas na prancha, compressão de joelhos/anca nas cavadas (`comp_s`, `carve_s`), braço da frente a apontar a linha e mão de trás a roçar na parede dentro do tubo dá imensa vida ao surfista sem um único *keyframe* pré-gravado.
3. **Física de *Pumping* Assimétrico Simples e Satisfatória:** Uma única linha (`game.gd`, linha 479) dá `+0.9 * dx` ao descer e retira apenas `0.45 * dx` ao subir, capturando intuitivamente a sensação física de bombear velocidade numa parede de água.
4. **Diretor Adaptativo Situacional ("The Wavemaker"):** Em vez de apenas multiplicar velocidades, o Diretor altera situações narrativas na água — séries maiores, patrulhas de tubarões, orcas com sombra de aviso subaquática (`warn = 1.4 s`), tubos perfeitos quando há *flow*, ou escolta de golfinhos quando o jogador está `"aflito"`.
5. **Missões Personalizadas às Lacunas do Jogador:** `scripts/game.gd` escolhe objetivos para cada bateria com base nas manobras que o jogador menos executa, funcionando como um treinador orgânico que incentiva a explorar todo o vocabulário mecânico.

---

## 6. Bugs, Inconsistências e Pontos a Melhorar (Técnicos e de Design)

### 6.1. Bugs Funcionais e Dívida de Código Detetados
1. **Equipamentos (`UPG`) com Efeitos Trocados ou Inexistentes (`game.gd`, linhas 393–397 vs 431–439):**
   * **"Prancha curta"** promete `"+ Mais ágil e aéreos mais fáceis"`, mas `choose()` apenas aplica `s.agi *= 1.3; s.fr *= 1.4` — não toca nos aéreos (a variável `s.airM` na linha 87 nunca é lida em lado nenhum!) e, ao aumentar o atrito `s.fr` em 40%, na prática **dificulta** atingir `AIR_SPD = 175`!
   * **"Quilhas grandes"** avisa `"− Aéreos mais difíceis"`, mas `choose()` apenas faz `s.pump *= 1.4` sem qualquer penalização nos aéreos (pelo contrário, ganhar 40% mais velocidade torna os aéreos muito mais fáceis!).
   * **"Cera nova"** faz `s.tubeM *= 1.5`, multiplicando diretamente `tube_time += dt * s.tubeM` (`game.gd`, linha 517). Como `hud.gd` (linha 94) mostra `"no tubo %.1f s" % g.tube_time`, o cronómetro no ecrã passa a contar "segundos falsos" 50% mais rápidos do que a missão (`mission_add("tubo_s", dt)`), confundindo o jogador.
2. **Manobra `Floater` Órfã e ~60 Linhas de Código Morto (`seccao` e `rocha`):**
   * O commit recente desativou a geração de secções a partir do Diretor, mas `Floater` só pode ser acionado sobre uma `"seccao"` (`game.gd`, linhas 548–549). Resultado: `Floater` continua listado em `Game.MAN` e explicado no `README.md`, mas é **100% impossível de realizar**, enquanto toda a renderização/colisão de `"seccao"` e `"rocha"` permanece inativa em `main.gd`, `hud.gd` e `game.gd`.
3. **Cores de Surfistas Rivais Ignoradas e Cálculo Redundante de 22 Malhas Invisíveis:**
   * `main.gd` (linhas 471–473) gera paletas de camisola/calções diferentes para os surfistas rivais, mas `surfer.gd` (linhas 47–49) esconde as primitivas ao carregar `Human`, pelo que todos vestem exatamente o mesmo fato escuro texturado (`T_Superhero_*_Dark`). Além disso, `surfer.gd` (linhas 177–189) continua a calcular e aplicar 22 `Transform3D` nas primitivas invisíveis **todos os frames** antes do `if human: ... return`.
4. **Texturas Sem Mipmaps/Compressão e Falta de Pooling de `Skeleton3D`:**
   * Os `.import` das texturas `1024×1024` têm `compress/mode=0` e `mipmaps/generate=false`, somando ~7,6 MB de PNGs para personagens vistos a 60–90 px de altura (causando *shimmering* de píxeis e aumentando o tempo de carregamento Web).
   * Sempre que um `"surfista"` entra ou sai de cena (`main.gd`, linhas 470–483), o jogo instancia e destrói (`queue_free()`) uma cena GLTF completa com `Skeleton3D` a meio do frame em vez de reutilizar uma *pool* de 3 instâncias.

### 6.2. Design Visual, UI e Experiência do Utilizador (UX)
* **Layout Exclusivamente Vertical (`720×1280`) na Web:** Num monitor horizontal (PC/portátil), a janela ou deixa grandes barras vazias ou estica painéis de menu demasiado largos (`anchor 0.05..0.95`), sem limite de largura máxima nos cartões de UI.
* **Tipografia e Botões Sem Feedback Interativo:** Todo o HUD e menus usam `ThemeDB.fallback_font`. Uma fonte *display* energética para títulos, combos e notas dos juízes elevaria radicalmente a perceção de qualidade. Nos menus (`main.gd`, linhas 148–150), `normal`, `hover` e `pressed` recebem exatamente o mesmo `StyleBoxFlat`, pelo que os botões não reagem visualmente ao passar o rato nem ao clicar.
* **Falta de Pistas Visuais na Face da Onda:** Um novo jogador não vê onde termina a zona de `Batida` (`C + 44`), a zona de `Aéreo` (`C + 70`) ou a zona de `Bottom Turn` (`C + 150`). Pequenas pistas diegéticas (espuma na crista mais brilhante quando há velocidade para aéreo, rasto de água colorido em combo, sombra do lábio mais marcada na zona do tubo) tornariam a leitura imediata sem poluir o HUD.
* **Recuperação Abrupta Pós-Wipeout:** Após o surfista e a prancha voarem separados num *wipeout*, o surfista reaparece instantaneamente de pé a meio da onda a piscar (`main.gd`, linha 363). Uma curta animação de `0.4 s` de *pop-up* (reaproveitando `push`/`pad` já existentes!) manteria a coerência visual.

---

## 7. Plano de Ação Recomendado (Roadmap Priorizado)

### Prioridade P0 — Impacto Máximo na Jogabilidade e Retenção Imediata (Implementado ✓)
1. **[x] Introduzir Mecânica de *Stall* para Entrar no Tubo a Comando:** Implementado em `scripts/game.gd`, `scripts/surfer.gd`, `scripts/main.gd` e `scripts/hud.gd` (travagem natural na parte alta da parede com mão na água + spray, ou travagem explícita com `←`/`A`/puxar para trás, exigindo saída limpa antes do fecho).
2. **[x] Desenho de Paisagem Sonora Procedural:** Implementado em `scripts/sound.gd` (síntese PCM 16-bit de ondulação, espuma espacializada por `gap`, corte das quilhas, filtro passa-baixo acústico dentro do tubo e debaixo de água, notas pentatónicas de combo e impactos).
3. **[x] Corrigir os 4 Upgrades (`choose()`) e o Cronómetro do Tubo:** `s.airM` ligado a `air_spd()` / `air_360_spd()` e refletido nas marcas dinâmicas da barra de velocidade; `tube_time` mantido em segundos reais e `s.tubeM` aplicado apenas à nota em `_tube_exit()`.
4. **[x] Separar Intenção de Aéreo e Remover RNG Puro a Alta Velocidade:** Largar o dedo em baixa velocidade/tubo/*stall* já não provoca saltos acidentais, e atingir a velocidade de `air_spd()` / `air_360_spd()` garante 100% de aterragem determinística.

### Prioridade P1 — Clareza, Controlos Desktop e Coerência (Implementado ✓)
5. **[x] Controlos e Onboarding Adaptativos (PC vs. Touch):** Implementado em `scripts/main.gd`, `scripts/hud.gd` e `scripts/game.gd` — deteção automática de modo Teclado vs. Toque/Rato (`kb_mode`), suporte completo a `WASD`/Setas (`←/A` trava para o tubo, `→/D` projeta na linha, foco de teclado e atalhos `[1]`/`[2]` nos menus, estados visuais `hover`/`focus`/`pressed`), arranque rápido centrado (`max_width = 640 px`) com botão opcional *"Como jogar"* e *coach* contextual progressivo na 1.ª ronda.
6. **[x] Deteção de Manobras pelo Ápice Real (`turn_min_x` / `turn_max_x`) e `Floater` na Crista:** Registados os extremos reais de cada curva com proteção anti-tremideira (`>= 40 px`), reativado o `Floater` ao planar sobre a crista com elevação da prancha/spray e missão própria, e removidas ~70 linhas de código morto (`seccao` e `rocha`).

### Prioridade P2 — Polimento Visual, Identidade e Performance Web (Implementado ✓)
7. **[x] Contextualizar o Cenário de Pipeline e Identidade Visual:** Implementado em `scripts/scenery.gd`, `scripts/human.gd`, `scripts/hud.gd` e `scripts/main.gd` — costa vulcânica *low-poly* da baía de Ehukai/Oahu com praia, 20 palmeiras agrupadas numa única malha, promontório exterior com neblina atmosférica, disco solar alinhado com o *backlighting* do lábio, boias de campeonato em paralaxe, hierarquia tipográfica `FontVariation` estilo transmissão WSL, cartões arredondados, lycras de competição coloridas + cabelos distintos para cada surfista e animação suave de *pop-up* (`pop_t`) após *wipeouts*.
8. **[x] Otimização WebGL:** Ativados *mipmaps*, compressão WebP (`compress/mode=1`, `0.82`), flag de *normal map* e limite `512 px` (`256 px` nos olhos) nos 14 `.png.import`; eliminada a criação e cálculo por frame das 22 primitivas invisíveis quando `Human` está ativo; prancha partilhada de 2 superfícies re-colorável em `O(1)`; e *object pooling* pré-aquecido de surfistas rivais sem instanciação/`queue_free()` de `Skeleton3D` durante a onda.

### Retoques Finais de Auditoria (Implementado ✓)
9. **[x] HUD Responsivo em Ecrãs Horizontais (`16:9` / `21:9`) e Controlo de Som Tátil:** Coluna central limitada a `680 px` em `scripts/hud.gd` (idêntica em mobile vertical e centrada em monitores largos) e botão tocável `"SOM: ON / SEM SOM"` na barra superior e no menu *"Como jogar"*.
10. **[x] Pistas Diegéticas no *Spray* da Prancha, Rigor de Combos e Persistência de Recordes:** *Rail spray* com brilho turquesa (velocidade de Aéreo) e dourado (Aéreo 360 / combo alto) em `scripts/foam.gd` e `scripts/main.gd`; `"Por pouco"` mantém o tempo de combo ativo sem inflacionar a missão de encadeamento; e recordes históricos (`user://wavemaker.cfg` / `IndexedDB` na Web) persistidos entre sessões.

### Expansões V2 Adicionadas (Implementado ✓)
11. **[x] Menu e Botão de Pausa Durante a Onda:** Botão tátil `"II PAUSA"` na barra superior do HUD e atalhos `P` / `Esc`, congelando a física/animação e permitindo retomar, alternar som, recomeçar a etapa ou voltar ao menu inicial.
12. **[x] Estúdio de Personalização 3D do Surfista:** Escolha persistente de nome (exibido nas tabelas de classificação), modelo masculino/feminino, estilo e cor de cabelo, cor da lycra WSL e acabamento da prancha com pré-visualização 3D em tempo real sobre a onda.
13. **[x] Nova Etapa — Nazaré (Praia do Norte, Portugal):** Muralhas gigantes de `17,5 m` do Canhão da Nazaré (`26 s` por onda, paleta atlântica cinza-esmeralda, som oceânico mais grave, rivais locais e títulos próprios) emolduradas pelo Promontório do Sítio, Forte de São Miguel Arcanjo e o Farol Vermelho com luz pulsante em `scripts/scenery.gd`.
14. **[x] Versão Android Nativa (`.apk`) + Sensor Landscape (`1280×720`) + Controlos Multi-Toque de Duas Mãos:** Orientação nativa horizontal `1280×720` em modo imersivo (com adaptação automática para vertical na Web), menus e estúdio 3D lado-a-lado, controlos multi-toque independentes (`steer_idx` na mão esquerda + botões dedicados **AÉREO / 360** com *jump buffer* e **GOLPE** na mão direita), vibração háptica (`Input.vibrate_handheld`), ícone vetorial + adaptativo Android com surfista agachado de perfil dentro do tubo (`icon.svg`, `icon_fg.svg`, `icon_bg.svg`), e geração/assinatura automática de `wavemaker.apk` via GitHub Actions (`.github/workflows/android.yml`).
15. **[x] Câmara Híbrida GoPro POV (Realizador + Modo 1.ª Pessoa):** Lente grande-angular (`FOV 78°`) estabilizada no horizonte com o bico da prancha personalizada visível na base do ecrã, corte automático para **GoPro POV** dentro de tubos profundos e repetições de tubo no modo Realizador (`AUTO`), botão **`CÂM`** no topo do HUD (e tecla `C`/`V` + opção na Pausa) para surfar ondas inteiras em 1.ª pessoa, e vinheta periférica de aproximação da espuma/fecho do tubo.
16. **[x] Cabelos 3D Esculpidos e Realistas (`scripts/human.gd`):** Substituição das esferas/caixas primitivas por malhas orgânicas esculpidas com couro cabeludo anatómico, madeixas Bezier 3D curvas e afiladas em camadas, degradê raiz-pontas queimadas pelo sol e brilho de água salgada (corte curto ondulado, comprido em duas camadas `S-curve` e rabo-de-cavalo volumoso).
17. **[x] Radar da Onda + Pistas 3D de Espuma no POV (`scripts/hud.gd`, `scripts/foam.gd`, `scripts/main.gd`):** Mini-radar horizontal em POV mostrando o avanço real da espuma atrás do surfista, zona do tubo e alerta de aproximação, acompanhado de *spray* periférico 3D a ultrapassar a lente e vibração progressiva de câmara (*hydro-turbulence*).
18. **[x] Nazaré Surfada para a Direita + Física de "Grande Descida" (`scripts/wave.gd`, `shaders/water.gdshader`, `scripts/game.gd`, `scripts/scenery.gd`):** Espelhamento completo do sentido da onda na Nazaré (`Wave.dir = -1.0`, correndo para a direita do ecrã em direção ao Promontório e Farol), muralha em rampa gigante (`22 m × 24 m`, `exp_p = 2.65`, `face = 430 px`), *take-off* no pico com tração gravitacional de longa descida a alta velocidade (`até 395`) e nova manobra pontuada **`Drop gigante`**.
19. **[x] Perfil Longitudinal Realista da Onda + Avalanche de Espuma e Dorso Oceânico (`scripts/wave.gd`, `shaders/water.gdshader`, `scripts/foam.gd`, `scripts/main.gd`):** Eliminação do degrau artificial de `-42%` atrás da rebentação — mantendo a parede de espuma turbulenta logo atrás do *curl* a `~94%` da altura do pico com ondulação dinâmica na crista (`billow`), preenchimento convexo da espuma (`eff_exp -> 1.48`), decaimento gradual do ombro à frente (`C1`-contínuo) e dorso oceânico largo (`3.5 × XW`) contínuo com o mar aberto.
20. **[x] Nova Etapa — Supertubos (Peniche, Portugal) + Geografia Real da Nazaré (`scripts/game.gd`, `scripts/scenery.gd`, `scripts/main.gd`, `scripts/sound.gd`):** Adicionada a 3.ª etapa oficial do circuito — **Supertubos (Praia do Medão Grande, Peniche)** — com tubos de banco de areia ultra-ocos (`exp = 5.15`, `hw = 11.8 m, xw = 11.4 m`, bónus de `+15%` nos tubos, ressonância acústica mais cavernosa no tubo), cenário 3D com Dunas do Medão Grande e passadiços de madeira, Molhe Leste com farolim verde pulsante, Península de Peniche, eólicas e Ilha das Berlengas (com o Farol Duque de Bragança) no horizonte; e reposicionado o Promontório do Sítio, rochedos e Farol da Nazaré a Sul (esquerda do ecrã) com as dunas da Praia do Norte a Norte (direita/frente), de modo a que o surfista se afaste das rochas e do Promontório tal como na realidade.
21. **[x] Calções de Surfista e Biquíni Personalizáveis sem Banda de Licra (`scripts/human.gd`, `scripts/game.gd`, `scripts/main.gd`):** Removida a banda rígida de licra no tronco (`_add_jersey`) — o surfista masculino surge agora de tronco livre com **calções de surfista** até acima do joelho (com volume 3D na malha *skinned*, cintura, risca lateral e barra contrastante), e a surfista feminina usa um **biquíni de surf** completo com alças *halter* e elástico do cabelo a condizer (sem qualquer *clipping* geométrico), ambos com 8 cores selecionáveis em tempo real no estúdio 3D (**`Calções`** / **`Biquíni`**).
22. **[x] Remada e *Take-Off* Visíveis em 1.ª Pessoa no Modo GoPro POV (`scripts/human.gd`, `scripts/surfer.gd`, `scripts/main.gd`):** Em vez de ocultar o corpo inteiro em POV, apenas a cabeça/pescoço acima das clavículas é descartada no *shader* (`fp_hide`), mantendo os **braços e mãos 3D reais** visíveis a remar alternadamente ao lado do bico da prancha com cadência reativa aos toques do jogador (`pad_ph`), salpicos de espuma na entrada na água, apoio das mãos nas bordas no *take-off* e oscilação física da câmara em cada braçada.
23. **[x] Separação entre Modo Circuito Puro e Modo Arcade (`scripts/game.gd`, `scripts/hud.gd`, `scripts/main.gd`):** Adicionado seletor persistente **`Modo: Circuito Puro ⇄ Arcade`** no menu inicial — o **Modo Circuito Puro** (predefinido) oferece surf 100% realista sem tubarões nem orcas, oculta o botão de combate *Golpe* reposicionando ergonomicamente o botão *Aéreo/360*, gere prioridade/interferência limpa no pico e foca o Realizador IA em variações reais do mar (séries maiores, secções rápidas e bancos ocos de tubo), mantendo toda a ação com tubarões, orcas e golpes disponível a 1 toque no **Modo Arcade**.
24. **[x] Elevação Visual Máxima em Godot 4.3 (`shaders/water.gdshader`, `scripts/foam.gd`, `scripts/surfer.gd`, `scripts/human.gd`, `scripts/hud.gd`, `scripts/main.gd`):** Ondulação dupla animada a subir a face com cintilação solar (*sun-glitter diamonds*), **espuma marítima rendilhada celular** (*lace web*), cáusticas solares no fundo raso, *Subsurface Scattering* dourado-turquesa no lábio e iluminação esmeralda interna no tubo; *spray* recortado em gotículas e nuvens volumétricas + **bafo do tubo** (*barrel spit*); *tonemapping* cinematográfico **ACES** com luz de ressalto oceânica turquesa, pele molhada com sombra dinâmica sob o lábio do tubo, prancha em resina brilhante com **3 quilhas 3D** (*thruster fins*) e **gotas de água refrativas a escorrer na lente GoPro POV**.

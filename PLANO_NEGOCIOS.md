# Plano de Negócios & Análise da Concorrência — Wavemaker

> **Tese Central do Negócio:** O surf tem mais de **35 milhões de praticantes** e mais de **120 milhões de fãs globais** (modalidade Olímpica em expansão acelerada), mas o mercado de videojogos de surf está polarizado entre **simuladores punitivos com paywalls frustrantes** (*True Surf*, *Barton Lynch*) e **jogos hypercasual descartáveis** sem física real de onda. O **Wavemaker** ocupa o espaço vazio e mais lucrativo do meio: um **"Simcade" cinematográfico e acessível**, com ondas sempre épicas moldadas por IA (*o Realizador*), câmara **GoPro POV em 1.ª pessoa** altamente viralizável, e tecnologia ultra-leve (Godot 4.3 MIT, **0% royalties**) capaz de correr em simultâneo na **Web instantânea**, **Android** e **iOS**.

---

## 1. Oportunidade de Mercado

- **Universo Global do Surf e Desportos de Ação Mobile:**
  - Mais de **35–50 milhões de surfistas ativos** no mundo e uma audiência digital superior a **120 milhões de seguidores** (WSL, canais GoPro, clips de ondas gigantes da Nazaré com dezenas de milhões de visualizações anuais).
  - Jogos mobile de desportos de prancha adjacentes provaram escala massiva: *True Skate* (>50M downloads), *Alto's Adventure / Odyssey* (>60M downloads), *True Surf* (>5M downloads só no Google Play apesar de forte fricção de pagamento).
- **A Vantagem Estratégica de Nascer em Portugal (com Escala Lusófona e Global):**
  - A Europa representa **~27%–28% do mercado mundial de surf**, tendo **Portugal** como capital europeia indiscutível (só o mercado português de equipamento ronda **$130M–$195M USD/ano**, somado a centenas de milhões em turismo de surf entre **Nazaré, Peniche/Supertubos, Ericeira e Costa Vicentina**).
  - O **Brasil** (*"Brazilian Storm"*) é hoje a maior potência mediática e de audiência digital do surf mundial, partilhando a língua portuguesa com o jogo desde o primeiro dia.

---

## 2. Análise Profunda da Concorrência

### 2.1 Radiografia dos Principais Concorrentes

| Jogo / Estúdio | Plataformas | Modelo de Receita | Pontos Fortes | Fraquezas Críticas (Onde o *Wavemaker* Ganha) |
| :--- | :--- | :--- | :--- | :--- |
| **True Surf** *(True Axis / WSL / Surfline)* | Android, iOS (`5M+` downloads Play Store, `~3,9★`) | *Free-to-Play* + IAP pesados + Subscrição (`~2,99 €–4,99 €/mês`) | Física realista de prancha; licença oficial WSL; ondas ligadas à previsão real Surfline (34+ picos). | **1.** Se o mar real estiver *flat*, o jogador tem de pagar *Storm Tickets*/subscrição para ter ondas boas. **2.** Curva inicial frustrante e controlos hipersensíveis. **3.** Sem câmara GoPro POV nem realizador cinematográfico. |
| **YouRiding / The Journey** *(YouRiding)* | Android, iOS, Steam | *Premium* à cabeça (`~5,99 €` nas lojas mobile) | Mais de 300 picos reais (surf e bodyboard); torneios online; sem anúncios intrusivos; comunidade *core* fiel. | **Barreira paga de entrada** bloqueia downloads casuais e viralidade; interface e curva técnica orientadas para praticantes *hardcore*, pouco imediato para público geral. |
| **World Surf Tour** | iOS | *Free-to-Play* + IAP + Anúncios (reparar pranchas) | Estrutura de circuito competitivo e ataque à pontuação. | Presença limitada (foco iOS), mecânica punitiva de pranchas partidas com anúncios obrigatórios, menor identidade visual e física de tubo. |
| **Barton Lynch Pro Surfing** *(Bungarra Software)* | PC (Steam), PS5, Xbox | *Premium* (`~20 €–30 €`) | Simulação 3D moderna (`~80%+` avaliações positivas entre fãs); mecânica de *pumping*; surfistas reais licenciados. | **Inexistente em Mobile e Web**; download pesado; curva de aprendizagem muito íngreme que afasta jogadores casuais; volume comercial limitado a nicho PC/Consola. |
| **Virtual Surfing** *(Waveor)* | PC (Steam) | *Premium* (`~20 €+`) | Controlo técnico profundo de *rails* e manobras para entusiastas de simulação pura. | **Exclusivo PC**; complexidade de simulador puro (exige comando e horas de treino básico); zero presença mobile. |
| **Runners Hypercasual** *(Flip Surfing, Surfingers, Party Surfer)* | Android, iOS, Portais Web | *Ad-ware* (intersticiais constantes) | Controlo imediato em 3 segundos; leves de descarregar. | **Não são jogos de surf reais**: não têm parede de onda 3D, *bottom turn*, tubo, remada nem juízes. Retenção ao fim de 7 dias residual. |

### 2.2 Matriz de Diferenciação Direta

| Capacidade / Experiência | *Wavemaker* | *True Surf* | *YouRiding* | *Barton Lynch* | *Hypercasuals* |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Ondas sempre perfeitas adaptadas ao jogador (IA Flow Director)** | **Sim (Único)** | Não (depende de Surfline/pagar) | Manual | Manual | Não |
| **Câmara GoPro POV 1.ª Pessoa (remada, tubo e radar de espuma)** | **Sim (Híbrida)** | Não | Não | Parcial | Não |
| **Jogar instantaneamente na Web sem instalar (0 segundos)** | **Sim (WebGL)** | Não | Não | Não | Alguns |
| **App Nativa Mobile Horizontal Multi-Toque (`60 FPS`, <50 MB)** | **Sim (Android/iOS)** | Sim (Vertical) | Sim | Não | Sim |
| **Física 3D real da parede + Tubo + 5 Juízes estilo WSL** | **Sim** | Sim | Sim | Sim | Não |
| **Picos Icónicos Portugueses em 3D (Nazaré + Supertubos)** | **Sim** | Sim (pagos/viagem) | Sim (pago) | Não tem Nazaré | Não |
| **Custo de Motor / Royalties de Tecnologia** | **0% (Godot MIT)** | Proprietário | Unity | Unreal (5% após $1M) | Unity |

---

## 3. Posicionamento Estratégico e Proposta de Valor Única (USP)

1. **O Realizador (*The Wavemaker*):** resolve a frustração inicial dos simuladores. Quem nunca surfou sente a emoção da onda em 20 segundos; quem domina o jogo recebe paredes mais rápidas, tubos mais fundos e exigência de variedade pelos juízes.
2. **GoPro POV "Pronto para TikTok / Reels / Shorts":** a vista em 1.ª pessoa — com braços 3D a remar, *take-off* de `22 m` na Nazaré a fugir ao Promontório e vista dos passadiços de Supertubos à saída do tubo — replica o formato mais viral de vídeos de surf nas redes sociais.
3. **Dois Modos na Mesma Base Técnica (Recomendação de Produto):**
   - **Modo Circuito Puro (*Pro Tour*):** foco 100% realista em surf, prioridade, tubos, aéreos e juízes (atrai jogadores *core* cansados dos *paywalls* do *True Surf*).
   - **Modo Arcade (*Wild Ocean*):** com tubarões, orcas, golfinhos e encontrões em *slow-motion* (atrai jogadores casuais/jovens e portais Web).
4. **Arquitetura Procedimental Ultra-Leve:** criar novas etapas mundiais (*Ericeira — Coxos*, *Fernando de Noronha*, *Teahupo'o*, *J-Bay*) tem custo marginal quase nulo e mantém a app abaixo de `50 MB`.

---

## 4. Modelo de Monetização (Ético e Sem Pay-to-Win)

1. **Portais Web HTML5 (CrazyGames / Poki / YouTube Playables):** partilha de receita publicitária (**50%–60% para o criador**) apenas nos intervalos entre baterias, com **CAC = 0 €** e funil direto para a app mobile.
2. **Mobile Freemium Ético (Google Play + App Store):**
   - Jogo base gratuito com 3 etapas completas (*Pipeline*, *Supertubos*, *Nazaré*).
   - *Rewarded Ads* 100% opcionais (ex.: repetir 1 onda após *wipeout* ou testar prancha especial numa bateria).
   - **Passe Único "Wavemaker Pro" (`4,99 €`, sem subscrição):** remove anúncios, desbloqueia todas as futuras etapas do Circuito Mundial e abre o modo **Free Surf / Wave Editor** (escolher altura da onda, tubo infinito e gravação limpa de *replays*).
3. **Surf Shop Cosmética (`0,99 €–2,99 €`):** pranchas clássicas/carbono, calções/biquínis e fatos de neoprene (*wetsuits* de inverno).
4. **Parcerias B2B & Turismo de Surf:** patrocínio nativo nas boias do canal e pranchas para marcas de surf, escolas/*surf camps* e eventos em Peniche, Nazaré e Ericeira (com QR Codes físicos de acesso instantâneo).

---

## 5. Decisões Estratégicas Aprovadas & Checklist Pré-Lançamento (Road to 1.0)

- **1. Dois Modos de Jogo (Implementado ✓):** **Modo Circuito Puro** (100% surf realista, séries, secções de tubo e prioridade sem tubarões/orcas nem botão Golpe) e **Modo Arcade** (tubarões, orcas e golpes).
- **2. Lançamento Paralelo após Afinação 1.0:** afinar o jogo até estar 100% pronto e lançar em paralelo nos **Portais Web (CrazyGames / Poki)** e na **Google Play Store**.
- **3. Monetização Ética Aprovada:** 3 praias gratuitas (*Pipeline, Supertubos, Nazaré*) + **Passe Único "Wavemaker Pro" (`4,99 €`)** com *Free Surf* e novas etapas + patrocínio nativo opcional em boias/pranchas.

### Checklist de Afinação Final sugerida antes das Lojas:
- [x] Modo Circuito Puro vs. Modo Arcade.
- [ ] Modo *Free Surf / Treino Livre* (ondas infinitas sem pressão de bateria + escolha do tamanho da onda).
- [ ] Fato de Neoprene (*Wetsuit*) opcional no Estúdio 3D (para águas frias de Peniche e Nazaré).
- [ ] Cartão/Captura de Partilha da Melhor Onda para WhatsApp / Reels / TikTok.
- [ ] Nova etapa extra (ex.: *Ericeira — Coxos* ou *Teahupo'o* / *Fernando de Noronha*).
- [ ] Empacotamento `.aab` Google Play + SDK `JavaScriptBridge` CrazyGames/Poki.

---

## 6. Estrutura de Custos e Projeções Anuais (3 Cenários)

- **Custos Fixos de Arranque:** `< 150 €` para Android + Web (Google Play Console `$25` único; Godot MIT `0 €`; GitHub Actions/Pages `0 €`; comissão das lojas reduzida a **15%** até `$1M/ano`) ou `< 250 €` incluindo Apple App Store (`99 €/ano`).
- **Receita Líquida Anual Estimada:**
  - **Cenário Conservador (Orgânico Indie — 15k downloads mobile / 80k sessões web):** `~6.800 €/ano`
  - **Cenário Base (Portal Web + Google Play/iOS — 75k downloads / 450k sessões web):** `~34.500 €/ano`
  - **Cenário de Tração (Viral POV TikTok/Reels + Parcerias B2B — 250k+ downloads / 2M+ sessões web):** `~128.000 €/ano`

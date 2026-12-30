# RS Monitor — plano de arquitetura

> Fonte: canvas de design "RS Monitor" (7 telas: Painel, Telemetria, Diagnóstico, Performance, Modo direção, Central Android, Android Auto).
> Versão 2 do plano — 03/11/2026. Mudança em relação à v1: **desenvolvimento em Flutter**, com Kotlin só onde o Android exige.

---

## 1. O que o produto é

Um painel de instrumentos e diagnóstico para o **Renault Sandero RS (motor F4R 2.0)**, que lê a ECU pela porta OBD-II através de um adaptador **ELM327 v1.5** e mostra os dados em três superfícies:

| Superfície | Tela do design | Como roda |
|---|---|---|
| Celular (retrato) | Painel, Telemetria, Diagnóstico, Performance | App Flutter |
| Celular no suporte (paisagem) | Modo direção | Mesmo app, layout paisagem, tela sempre ligada |
| Central multimídia Android | Central (1280×720) | **O mesmo APK** instalado na central, layout "expandido" |
| Android Auto | Template (limitado) | Car App Library (Kotlin) dentro do mesmo APK, alimentada pelo núcleo em Dart |

O que o design já decidiu e o plano respeita:

- **Somente leitura** na ECU: lê códigos de falha (confirmados e pendentes), **não apaga** (sem modo 04) na v1.
- Cada sensor tem **taxa-alvo** própria e o app mostra **taxa real e idade da última leitura** (tabela "Taxa de leitura", aviso "há 4 s" no card de Admissão). Isso exige um agendador de leituras explícito — é o coração do sistema.
- PID não suportado pela ECU aparece como tal ("Tensão ECU · 0142 — Não suportado").
- Performance assume a limitação: "precisão aprox. ±0,5 s — velocidade lida a 2 Hz".
- Gravação de sessão (botão REC / "GRAVANDO 12:34") e histórico de leituras de falha.

---

## 2. Decisões principais

### D1 — Flutter é o app; Kotlin é só o encanamento

**Toda a regra fica em Dart**: protocolo do ELM327, catálogo de PIDs, decodificação, agendador, gravação, detector de performance e todas as telas. Kotlin entra apenas nas quatro coisas que o Android não deixa fazer de outro jeito:

| Peça nativa (Kotlin) | Por que não dá em Dart |
|---|---|
| **Ponte Bluetooth Classic (SPP/RFCOMM)** | É o que a maioria dos ELM327 v1.5 usa, e não há pacote Flutter mantido para isso (o `flutter_bluetooth_serial` está abandonado). São ~200 linhas de Kotlin. |
| **Foreground service que mantém o motor Flutter vivo** | Para a conexão e a gravação continuarem com a tela apagada, com o app em segundo plano ou com só o Android Auto aberto. |
| **Tela do Android Auto** | Só existe pela Car App Library (Kotlin). Ela só desenha; os dados vêm do Dart. |
| **Notificação do serviço** | Faz parte do foreground service. |

Todo o resto é Dart puro ou pacote Flutter:

| Peça | Como |
|---|---|
| Bluetooth BLE (adaptadores Vgate, OBDLink CX…) | `flutter_blue_plus` |
| Wi-Fi e simulador | `dart:io` `Socket` |
| Tela sempre ligada no Modo direção | `wakelock_plus` |
| Permissões | `permission_handler` |
| Banco local | `drift` |

A comunicação Dart ↔ Kotlin é feita com **Pigeon** (canais tipados, gerados dos dois lados), nunca com `MethodChannel` montado à mão com strings.

### D2 — Um motor Flutter só, mantido vivo pelo serviço

O ponto mais delicado da arquitetura. A conexão com o ELM327 roda em Dart, então **o motor Flutter (FlutterEngine) precisa existir mesmo quando nenhuma tela está aberta** — tela apagada, app minimizado, ou o usuário usando só o Android Auto.

Solução:

1. Um `EngineHolder` (Kotlin, singleton) cria **um** `FlutterEngine`, executa o `main()` do Dart e o guarda no `FlutterEngineCache`.
2. O `MainActivity` não cria motor próprio: usa o motor do cache (`provideFlutterEngine`) e não o destrói ao fechar (`shouldDestroyEngineWithHost = false`).
3. O `ObdForegroundService` segura uma referência ao mesmo motor enquanto houver conexão, gravação ou Android Auto ativo.
4. O `CarAppService` (Android Auto), ao abrir, garante que o motor e o serviço existem e conversa com o Dart pela ponte.

Assim **existe um único núcleo em Dart**, e celular, Android Auto, gravação e performance são clientes dele. Sem motor rodando escondido em paralelo, sem duas conexões com o adaptador.

```mermaid
sequenceDiagram
  participant U as Usuário
  participant A as MainActivity
  participant H as EngineHolder
  participant S as ObdForegroundService
  participant D as Núcleo Dart
  participant C as CarAppService

  U->>A: abre o app
  A->>H: get()
  H->>D: cria o motor e executa main()
  A->>S: inicia o serviço (tipo connectedDevice)
  D->>D: conecta no ELM327 e começa a ler
  U->>A: apaga a tela / minimiza
  Note over S,D: o motor continua vivo pelo serviço
  U->>C: abre o RS Monitor no Android Auto
  C->>H: get() (mesmo motor)
  D-->>C: snapshot a cada 1 s (Pigeon)
  C-->>D: ação "Gravar sessão"
```

### D3 — Agendador de leituras por prazo, com perfis

O ELM327 responde **um pedido por vez**. Com um clone v1.5 por Bluetooth, o total fica em torno de **4–10 respostas/s** (o design mostra 4,8 Hz). Esse orçamento é dividido entre os sensores por um agendador "prazo mais próximo primeiro" (detalhes na seção 5). O **perfil** muda conforme a tela: Painel, Telemetria, Performance armada, Diagnóstico.

### D4 — Mesmo APK em três layouts

Celular retrato, celular paisagem (Modo direção) e central 1280×720 são **layouts diferentes do mesmo app Flutter**, escolhidos por `MediaQuery` (largura e orientação) com pontos de quebra definidos num só lugar. A central não é um produto separado: o APK é instalado nela e ela mesma se conecta ao ELM327.

### D5 — Android Auto com templates, para uso pessoal

A Car App Library **não tem categoria para app de diagnóstico/painel de veículo**. Consequência prática:

- **Não dá para publicar na Play Store para Android Auto.** Para uso próprio, roda com o Android Auto em modo desenvolvedor + "Fontes desconhecidas".
- **O Flutter não desenha no Android Auto** — ninguém desenha, fora apps de navegação. A tela é um `PaneTemplate` (até 4 linhas + até 2 ações) montado em Kotlin — exatamente o que o design desenhou: Rotação, Temperatura, MAP, Falhas + "Gravar sessão" e "Ver falhas".
- Atualização com **no máximo ~1 Hz** (o host limita refresh de template); o botão "Atualizar" cobre o caso de o host segurar a atualização. Validar no DHU (Desktop Head Unit) logo no início da fase 6.
- Opção futura, só para build pessoal: declarar a categoria de navegação para ganhar uma `Surface` e desenhar o conta-giros. Fica fora da v1.

### D6 — Um adaptador, um dono

ELM327 Bluetooth Classic aceita **uma conexão por vez**. Ou o celular é o dono (e projeta no Android Auto), ou a central é a dona (rodando o APK sozinha). Os dois ao mesmo tempo não. Cada aparelho guarda o "seu" adaptador; se a conexão falhar porque outro aparelho já está conectado, a mensagem diz isso.

---

## 3. Visão geral

```mermaid
flowchart LR
  subgraph Carro
    ECU[ECU F4R] --- OBD[Porta OBD-II]
    OBD --- ELM[ELM327 v1.5]
  end

  subgraph APK["APK RS Monitor (celular ou central)"]
    direction TB

    subgraph KT["Kotlin (android/)"]
      BTC[BtClassicBridge<br/>RFCOMM]
      FGS[ObdForegroundService<br/>+ EngineHolder]
      CAR[CarAppService<br/>PaneTemplate]
    end

    subgraph DART["Dart — um FlutterEngine"]
      T[Transport<br/>BT Classic via Pigeon · BLE · Wi-Fi · Simulado · Replay]
      E[ElmSession<br/>fila AT/OBD, parser]
      S[Scheduler<br/>prazos por PID, perfis]
      D[Decoders<br/>PIDs SAE J1979, DTC]
      ST[(VehicleStore<br/>Streams)]
      UI[Telas Flutter<br/>retrato · paisagem · central]
      REC[Recorder<br/>drift]
      PERF[PerfDetector]
      CB[CarBridge]
      T --> E --> S --> D --> ST
      ST --> UI
      ST --> REC
      ST --> PERF
      ST --> CB
      UI -->|perfil| S
      PERF -->|perfil| S
      CB -->|perfil| S
    end

    BTC <-->|Pigeon| T
    CB <-->|Pigeon| CAR
    FGS -. mantém vivo .-> DART
  end

  ELM <-->|SPP| BTC
  ELM <-->|GATT / TCP| T
  CAR -. projeção .-> AA[Android Auto no carro]
```

---

## 4. Estrutura do repositório

Pub workspace (ou Melos) com o app e pacotes Dart separados, para que o núcleo seja testado com `dart test`, sem Flutter e sem aparelho.

```
rs-monitor/
├─ app/                                  App Flutter
│  ├─ lib/
│  │  ├─ main.dart                       Inicializa o núcleo e a UI no mesmo motor
│  │  ├─ bootstrap/                      DI, permissões, inicialização do serviço
│  │  ├─ ui/                             Tema (Barlow, Barlow Semi Condensed, Chakra Petch), layouts, widgets de mostrador
│  │  ├─ features/
│  │  │  ├─ dashboard/                   Painel + Modo direção + layout central
│  │  │  ├─ telemetry/                   Gráficos, janela 30 s / 2 min / sessão, tabela de taxas
│  │  │  ├─ diagnostics/                 Leitura de falhas, histórico, descrições
│  │  │  └─ performance/                 Armar medição, histórico de corridas
│  │  └─ platform/                       Implementações Dart das APIs Pigeon (BT Classic, serviço, Android Auto)
│  ├─ pigeons/                           Definições Pigeon (fonte única da ponte Dart ↔ Kotlin)
│  └─ android/app/src/main/kotlin/…/
│     ├─ MainActivity.kt                 Usa o motor do cache
│     ├─ engine/EngineHolder.kt          Cria e guarda o FlutterEngine único
│     ├─ service/ObdForegroundService.kt Foreground service + notificação
│     ├─ bt/BtClassicBridge.kt           RFCOMM: listar pareados, conectar, ler, escrever
│     └─ car/                            CarAppService, Session, DashboardScreen, DtcListScreen
├─ packages/
│  ├─ obd_core/                          Dart puro: ElmSession, catálogo de PIDs, decoders, DTC, Scheduler, modelos
│  ├─ obd_transport/                     Interface Transport + Wi-Fi, Simulado, Replay (Dart) e BLE (flutter_blue_plus)
│  └─ rs_data/                           drift: sessões, amostras, scans de falha, corridas
└─ tools/
   └─ elm_sim/                           Simulador de ELM327 (servidor TCP em Dart) para desenvolver sem o carro
```

Regras de dependência:

- `obd_core` **não importa Flutter** — só `dart:async`/`dart:typed_data`. Testável com `dart test` e relógio virtual (`fake_async`).
- `features/*` dependem do `VehicleStore` e de uma interface `ObdClient` — nunca de transporte, ELM ou Pigeon diretamente.
- Kotlin não tem regra de negócio: recebe bytes e repassa, recebe snapshot e desenha.
- Gerenciamento de estado: **Riverpod** (o núcleo expõe `Stream`s, que viram `StreamProvider`s). Se preferir o padrão que você usa no trabalho, a fronteira é a mesma: o núcleo só expõe streams.

---

## 5. A ponte Dart ↔ Kotlin (Pigeon)

Três APIs, definidas em `app/pigeons/` e geradas para os dois lados:

```dart
// Bluetooth Classic — Dart chama, Kotlin executa
@HostApi()
abstract class BtClassicHostApi {
  List<BondedDevice> bondedDevices();
  @async void connect(String address);   // RFCOMM, UUID SPP 00001101-…
  void write(Uint8List bytes);
  void disconnect();
}

// Bluetooth Classic — Kotlin avisa, Dart recebe
@FlutterApi()
abstract class BtClassicFlutterApi {
  void onBytes(Uint8List bytes);          // cada leitura do socket, sem interpretar
  void onDisconnected(String? reason);
}

// Serviço em primeiro plano
@HostApi()
abstract class ServiceHostApi {
  void start(ServiceNotice notice);       // título, texto, estado (ex.: "ELM327 · 4,8 Hz")
  void update(ServiceNotice notice);
  void stop();
}

// Android Auto — Dart empurra o estado, Kotlin desenha
@HostApi()
abstract class CarHostApi {
  void publishSnapshot(CarSnapshot snapshot);   // rpm, temp, MAP, nº de falhas, gravando?
  void publishDtcs(List<DtcItem> dtcs);
}

@FlutterApi()
abstract class CarFlutterApi {
  void onCarScreenVisible(bool visible);  // liga/desliga o perfil "Painel" para o carro
  void onAction(CarAction action);        // gravar, parar, ver falhas, atualizar
}
```

Cuidados:

- O `BtClassicBridge` lê o socket numa thread própria e entrega os bytes na thread principal (exigência dos canais). Com ~10 respostas/s de poucos bytes, o custo da ponte é irrelevante.
- O Kotlin **não faz framing** (não procura o `>`): entrega bytes crus. Toda a interpretação fica no `ElmSession`, em Dart, e é testada lá.
- `CarSnapshot` é um objeto pronto para exibir (textos já formatados em PT-BR), para o Kotlin não duplicar formatação.

---

## 6. O núcleo em Dart, peça por peça

### 6.1 Transport

```dart
abstract interface class Transport {
  Future<void> connect();
  Future<void> write(Uint8List bytes);
  Stream<Uint8List> get incoming;
  Future<void> close();
}
```

| Implementação | Onde | Quando |
|---|---|---|
| `BtClassicTransport` | `app/lib/platform` (via Pigeon) | Caso principal (ELM327 v1.5). Pareamento com PIN 1234/0000 feito nas configurações do Android. |
| `BleTransport` | `obd_transport` (`flutter_blue_plus`) | Adaptadores BLE. Serviço/característica serial varia (FFE0/FFE1, FFF0…); descobrir por varredura. |
| `WifiTransport` | `obd_transport` (`dart:io`) | Adaptadores Wi-Fi (normalmente `192.168.0.10:35000`) e **o simulador**. |
| `SimulatedTransport` | `obd_transport` | ELM falso em memória com perfil de condução sintético — testes e modo demonstração. |
| `ReplayTransport` | `obd_transport` | Reproduz um log bruto gravado no carro — base dos testes de regressão do parser. |

Permissões Android: `BLUETOOTH_CONNECT` / `BLUETOOTH_SCAN` (12+), `FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_CONNECTED_DEVICE` (14+), `POST_NOTIFICATIONS` (13+).

### 6.2 ElmSession

Conversa com o adaptador como um terminal serial:

- **Um comando em voo por vez**; resposta termina no prompt `>`.
- Inicialização: `ATZ` → `ATE0` (sem eco) → `ATL0` → `ATS0` (sem espaços) → `ATH0` → `ATSP0` (protocolo automático) → `0100` (força a negociação) → `ATDP` (protocolo detectado, mostrado no Diagnóstico) → `ATAT1` (timing adaptativo).
- Lê as máscaras `0100`, `0120`, `0140` para saber **quais PIDs a ECU suporta** — daí saem o "8 de 9" e o "Não suportado pela ECU".
- Trata respostas de erro como resultado, não como exceção: `NO DATA`, `?`, `STOPPED`, `SEARCHING...`, `BUS INIT: ...ERROR`, `UNABLE TO CONNECT`, `CAN ERROR`, `BUFFER FULL`.
- **Timeout por comando** e reconexão com backoff (1 s, 2 s, 5 s, 10 s) quando o carro é desligado ou o adaptador some.
- Clones "v1.5" muitas vezes têm firmware mais antigo: o app **não confia na versão anunciada** e descobre na prática o que funciona.
- Modo "log bruto": grava todo o tráfego (com o `>`), para virar fixture de teste.

**Otimização para CAN:** em ISO 15765-4 dá para pedir até 6 PIDs do modo 01 num pedido só (`010C0D0B110405`). Se o adaptador aceitar (teste na inicialização), o throughput efetivo sobe bastante; se não, volta para um PID por pedido.

**Tensão:** o PID `0142` não é suportado nessa ECU (o design já mostra). O comando `ATRV` lê a tensão no pino 16 do próprio adaptador — dá a tensão da bateria mesmo assim. Sugestão: trocar o card "Não suportado" por "Bateria · ATRV".

### 6.3 Catálogo de PIDs e decoders (SAE J1979)

| Sensor no design | PID | Fórmula | Taxa-alvo (Painel) |
|---|---|---|---|
| Rotação | `010C` | (256A + B) / 4 rpm | 5 Hz |
| Velocidade | `010D` | A km/h | 2 Hz |
| MAP | `010B` | A kPa | 3 Hz |
| Borboleta | `0111` | 100A / 255 % | 3 Hz |
| Temp. motor | `0105` | A − 40 °C | 1 Hz |
| Admissão | `010F` | A − 40 °C | 1 Hz |
| Avanço | `010E` | A/2 − 64 ° | 2 Hz |
| Carga | `0104` | 100A / 255 % | 2 Hz |
| Tensão ECU | `0142` | (256A + B) / 1000 V | não suportado → `ATRV` 0,2 Hz |

Cada PID é uma entrada declarativa (`id`, `bytes`, `decode`, `unidade`, `faixa`) — sensor novo é uma linha no catálogo e um card na tela.

### 6.4 Scheduler (agendador de leituras)

Divide ~5 leituras/s entre sensores que "querem" de 1 a 5 leituras/s cada, sem abandonar nenhum.

1. Cada PID ativo tem `período = 1 / taxaAlvo` e `próximoPrazo`.
2. A cada slot livre do adaptador, pega o PID com **prazo mais antigo** (EDF). Empate → maior prioridade (RPM > velocidade > resto).
3. Se o orçamento não fecha (soma das taxas > capacidade medida), as taxas são **escaladas proporcionalmente** com um mínimo por PID — degrada de forma previsível.
4. PID que responde `NO DATA` três vezes seguidas sai da rotação e é marcado como não suportado.

Métricas publicadas (a tela de Telemetria mostra):

- **taxa real** por PID (média móvel de 5 s),
- **idade** da última leitura,
- **estado**: `fresco` (< 2× período), `atrasado` (≥ 2× → âmbar, "há 4 s"), `sem dado` (≥ 10 s ou não suportado).

Perfis:

| Perfil | Quem ativa | O que muda |
|---|---|---|
| Painel | Painel, Modo direção, Central, Android Auto | Tabela da seção 6.3 |
| Telemetria | Aba Telemetria | Igual ao Painel |
| Performance armada | "ARMAR MEDIÇÃO" | **Só velocidade e RPM**, o mais rápido possível |
| Diagnóstico | "LER CÓDIGOS" | Pausa o polling, roda `0101`, `03`, `07`, `0A`, retoma |
| Inativo | Sem tela, sem gravação, sem Android Auto | Polling para; desconecta após X min |

Vários consumidores ao mesmo tempo → vale o de maior prioridade: Diagnóstico > Performance > Painel/Telemetria > Inativo.

### 6.5 VehicleStore

- `Stream<VehicleSnapshot>` (último valor de cada PID com `valor`, `instante`, `estado`) — a UI redesenha a partir dele.
- `Stream<Reading>` com cada leitura individual — gráficos, gravador e performance.
- O `CarBridge` amostra o snapshot a cada 1 s e chama `CarHostApi.publishSnapshot`.

**Desempenho da UI:** os mostradores são `CustomPainter` dentro de `RepaintBoundary`, e só o pintor do mostrador escuta o stream — a árvore de widgets da tela não é reconstruída a cada leitura.

### 6.6 Luzes de troca (shift lights)

Calculadas da RPM com `início = redline − 2500` e 10 segmentos (4 na cor de destaque, 3 âmbar, 3 vermelhos), como no design. Redline e início configuráveis no perfil do veículo.

A RPM chega a ~5 Hz (até 200 ms de atraso). Para as luzes não "chegarem tarde", o valor exibido é **extrapolado linearmente** com as duas últimas amostras, limitado a +150 ms, animado com um `Ticker`. Desligável nas configurações.

---

## 7. Funcionalidades

### 7.1 Painel / Modo direção / Central

Mesma tela lógica, três layouts:

- **Retrato:** conta-giros grande + 6 cards + faixa de tensão.
- **Paisagem (suporte):** conta-giros + velocidade gigante + 4 cards, `wakelock_plus` ligado, sem navegação inferior, botão de sair grande. Entra sozinho ao girar o celular, se a opção estiver ligada.
- **Central 1280×720:** barra lateral, conta-giros de 540 px, grade 2×3, alvos de toque ≥ 88 px.

### 7.2 Telemetria e gravação

- Janela de **30 s / 2 min / Sessão** sobre um buffer circular em memória (últimos 2 min) + drift para a sessão inteira.
- Gráficos em `CustomPainter` com downsampling (no máximo 1 ponto por pixel).
- **REC** grava todas as leituras individuais. A ~5 leituras/s, 1 hora = ~18 mil linhas.
- Inserção em lote a cada 1 s (`batch` do drift).
- Exportação **CSV** (uma coluna por PID, linhas alinhadas no tempo) com `share_plus`.

### 7.3 Diagnóstico

- "LER CÓDIGOS" → perfil Diagnóstico: `0101` (luz de injeção e contagem), `03` (confirmados), `07` (pendentes), `0A` (permanentes, se suportado).
- Decodificação dos 2 bytes de cada código (P/C/B/U + 4 dígitos) e descrição pela **tabela genérica SAE J2012** embutida como asset JSON (PT-BR). Códigos de fabricante (P1xxx) aparecem como "Código específico do fabricante".
- Cada leitura vira um registro no **Histórico**.
- Informações do veículo: perfil, versão do adaptador (`ATI`), protocolo (`ATDP`), PIDs suportados.
- **Sem apagar códigos na v1.** Se entrar depois: confirmação dupla, carro parado, e aviso de que apaga também os monitores de prontidão.

### 7.4 Performance

Ao armar, o scheduler entra no perfil Performance (só velocidade + RPM). O detector:

- **Início:** velocidade sai de 0; o instante é estimado por interpolação entre a última leitura 0 e a primeira > 0.
- **Fim:** cruzamento do alvo (100 km/h, ou 60 → 120) por **interpolação linear** entre as leituras em volta do alvo.
- **0–400 m:** integração da velocidade no tempo (trapézio).
- Corrida inválida com buraco > 1 s sem leitura ou queda de velocidade no meio.

Com o orçamento todo para velocidade (~8–10 Hz) e interpolação, o erro cai de ±0,5 s para perto de **±0,1–0,2 s**. Depois: fundir com o GPS do celular (`geolocator`) e o acelerômetro (`sensors_plus`). A tela mostra a precisão calculada da corrida, não um número fixo. O aviso "Use só em local fechado" permanece.

### 7.5 Android Auto

- `CarAppService` + `Session` em Kotlin (`android/.../car/`).
- `DashboardScreen`: `PaneTemplate` com 4 linhas (Rotação, Temperatura do motor, Pressão MAP, Falhas) e 2 ações (Gravar/Parar, Ver falhas). Os valores chegam por `CarHostApi.publishSnapshot`; a tela chama `invalidate()` no máximo a cada 1 s.
- `DtcListScreen`: `ListTemplate` com os códigos de `publishDtcs`.
- Ações voltam ao Dart por `CarFlutterApi.onAction`.
- Testes no **DHU** antes de ir para o carro.

---

## 8. Dados (drift)

```mermaid
erDiagram
  VEHICLE ||--o{ DRIVE_SESSION : tem
  VEHICLE ||--o{ DTC_SCAN : tem
  DRIVE_SESSION ||--o{ SAMPLE : grava
  DRIVE_SESSION ||--o{ PERF_RUN : contém
  DTC_SCAN ||--o{ DTC : lista

  VEHICLE {
    int id PK
    string name "Sandero RS · F4R"
    int redline_rpm "6500"
    int shift_start_rpm "4000"
    string adapter_address
    string transport "BT_CLASSIC|BLE|WIFI"
    string protocol "resultado do ATDP"
    string supported_pids "bitmask 0100/0120/0140"
  }
  DRIVE_SESSION {
    int id PK
    int vehicle_id FK
    datetime started_at
    datetime ended_at
    string kind "DRIVE|PERF"
  }
  SAMPLE {
    int session_id FK
    int pid
    int t_ms "relativo ao início"
    real value
  }
  PERF_RUN {
    int id PK
    int session_id FK
    string kind "0_100|60_120|0_400M"
    datetime started_at
    int duration_ms
    real distance_m
    int precision_ms
    string source "OBD|OBD_GPS"
    bool valid
  }
  DTC_SCAN {
    int id PK
    int vehicle_id FK
    datetime at
    bool mil_on
    int count
  }
  DTC {
    int scan_id FK
    string code "P0340"
    string status "CONFIRMED|PENDING|PERMANENT"
  }
```

- Índice em `sample(session_id, pid, t_ms)`.
- Em SQL cru no drift, os nomes de coluna são snake_case (`t_ms`, não `tMs`).
- Preferências (veículo ativo, cor de destaque, Modo direção ao girar, extrapolação das luzes, desconectar após X min, unidades) em `shared_preferences`.

---

## 9. Ciclo de vida da conexão

```mermaid
stateDiagram-v2
  [*] --> Desconectado
  Desconectado --> Conectando: abrir app / Android Auto / central ligada
  Conectando --> Inicializando: socket aberto
  Conectando --> Desconectado: falha (backoff)
  Inicializando --> Pronto: ATZ…ATDP ok, PIDs suportados lidos
  Inicializando --> SemECU: UNABLE TO CONNECT (ignição desligada)
  SemECU --> Inicializando: nova tentativa a cada 5 s
  Pronto --> Lendo: algum consumidor ativo
  Lendo --> Pronto: nenhum consumidor
  Lendo --> Diagnostico: LER CÓDIGOS
  Diagnostico --> Lendo
  Lendo --> Conectando: socket caiu / timeouts seguidos
  Pronto --> Desconectado: inativo por X min
```

O estado aparece no chip do cabeçalho ("ELM327 · 4,8 Hz" em verde; âmbar em "SemECU"/"Conectando"; vermelho desconectado) e na notificação do serviço (`ServiceHostApi.update`).

**Central multimídia:**

- Muitas centrais chinesas matam apps em segundo plano e "dormem" em vez de desligar. O app reconecta ao voltar para primeiro plano e não depende de o serviço sobreviver.
- GPUs fracas dessas centrais podem dar **tela cinza com o Impeller**. Deixar pronto no `AndroidManifest` o `io.flutter.embedding.android.EnableImpeller = false` e testar a central com e sem ele na fase 5.

**Bateria do carro:** ELM327 barato consome com o carro desligado. Avisar uma vez no app.

---

## 10. Como desenvolver sem estar no carro

1. **Simulador de ELM327** (`tools/elm_sim`, Dart): servidor TCP que responde AT e PIDs com um perfil de condução (marcha lenta → aceleração → cruzeiro), latência configurável (para simular 4,8 Hz) e injeção de falhas (`NO DATA`, timeout, P0340/P0171). O app conecta pelo `WifiTransport` — `dart run tools/elm_sim` no PC e `adb reverse tcp:35000 tcp:35000` no celular.
2. **`SimulatedTransport`** dentro do app: modo demonstração sem PC nenhum.
3. **Log bruto do carro real** → fixtures do `ReplayTransport` e dos testes do parser.
4. **DHU** para o Android Auto.
5. **Emulador 1280×720** para o layout da central; aparelho real depois.

---

## 11. Testes

| Camada | Tipo | O que cobre |
|---|---|---|
| `obd_core` decoders | `dart test` | Cada fórmula da seção 6.3 com bytes reais, bitmask de suportados, DTC |
| `obd_core` ElmSession | `dart test` + `ReplayTransport` | Framing por `>`, eco, espaços e quebras, todos os erros da 6.2, multi-PID |
| `obd_core` Scheduler | `dart test` + `fake_async` | Taxas reais perto das alvo com orçamento, degradação proporcional sem, troca de perfil, PID removido após `NO DATA` |
| Performance | `dart test` | Interpolação de início/fim, 400 m, corrida inválida |
| UI | widget tests + golden tests | Os três layouts com snapshot fixo; estados "atrasado" e "não suportado" |
| Ponte Kotlin | teste instrumentado | `BtClassicBridge` conectando no simulador por RFCOMM não dá — testar com adaptador real no roteiro manual; `CarAppService` no DHU |
| Integração | `integration_test` + `SimulatedTransport` | Conectar, ler, gravar, exportar CSV |
| Carro | Roteiro manual | Ver fase 0 |

---

## 12. Fases

| Fase | Entrega | Critério de pronto |
|---|---|---|
| **0 — Prova no carro** | Projeto Flutter mínimo + `BtClassicBridge` (Pigeon) + `ElmSession` básica: conecta, inicializa, lista PIDs suportados, mede a taxa real de 1 PID e de multi-PID, grava log bruto. | Saber, no Sandero real: protocolo, PIDs suportados, Hz máximo com 1 PID, se multi-PID funciona. **Define os números do resto do plano.** |
| 1 — Núcleo + Painel | `obd_core`, `obd_transport`, `EngineHolder` + `ObdForegroundService`, tela Painel retrato, simulador | Painel atualizando no carro e no simulador; chip com Hz real; reconecta sozinho; continua lendo com a tela apagada |
| 2 — Telemetria + gravação | Gráficos, tabela de taxas, REC, sessões, CSV | Gravar 30 min de rodagem e exportar |
| 3 — Diagnóstico | Modos 0101/03/07/0A, descrições, histórico | Ler os códigos reais do carro e bater com um scanner de referência |
| 4 — Performance | Perfil Performance, detector, histórico | Medições repetíveis (desvio < 0,3 s entre corridas iguais) |
| 5 — Modo direção + Central | Layout paisagem e 1280×720, instalação na central, teste do Impeller | App estável na central por uma semana de uso |
| 6 — Android Auto | `CarAppService`, `CarHostApi`/`CarFlutterApi`, PaneTemplate, ListTemplate | Funciona no DHU e no carro, inclusive abrindo direto pelo Android Auto com o app fechado no celular |
| Depois | GPS + acelerômetro na Performance, `ATRV` no lugar do 0142, apagar códigos, PIDs específicos Renault (modo 22), superfície desenhada no Android Auto (build pessoal) | — |

---

## 13. Riscos

| Risco | Impacto | Mitigação |
|---|---|---|
| Clone ELM327 lento ou instável | Taxas muito abaixo do desenhado | Fase 0 mede antes; agendador degrada de forma previsível; adaptador melhor (OBDLink, Vgate iCar Pro) se < 3 Hz |
| Multi-PID não funciona no clone | Throughput limitado | Detectar na inicialização e cair para um PID por pedido |
| ECU não suporta algum PID do design | Card sem dado | Bitmask de suportados → "Não suportado" (já desenhado) |
| **Motor Flutter morto quando o Android Auto abre** | Tela do carro sem dados | `EngineHolder` cria o motor sob demanda a partir do `CarAppService`; critério de pronto da fase 6 cobre esse caso |
| **Android 14+ restringe iniciar foreground service a partir do segundo plano** | Serviço não sobe quando só o Android Auto abre | Validar no começo da fase 6; plano B: iniciar o serviço só a partir da Activity e, no Android Auto, ler enquanto a sessão do carro estiver ativa |
| Android Auto sem categoria | Não publicável na Play | Uso pessoal via modo desenvolvedor (D5) |
| Host do Android Auto limita refresh | Valores "congelados" | 1 Hz + botão Atualizar; validar no DHU cedo |
| Central mata o serviço / Impeller com tela cinza | Conexão cai / app não aparece | Reconexão ao voltar para frente; flag do Impeller pronta |
| Celular e central disputando o adaptador | Um dos dois não conecta | D6: um dono por vez; mensagem clara |
| Distração ao volante | Segurança | Modo direção sem interação necessária; Performance só com aviso |
| Bateria do carro drenada pelo adaptador | Carro não liga | Aviso único no app |

---

## 14. Stack resumida

| Item | Escolha |
|---|---|
| App | Flutter estável (via FVM), Dart 3 |
| Nativo | Kotlin, só em `android/` (BT Classic, foreground service, motor em cache, Android Auto) |
| Ponte | Pigeon |
| Android Auto | `androidx.car.app` (Car App Library) |
| Estado | Riverpod (núcleo expõe `Stream`s) |
| BLE | `flutter_blue_plus` |
| Banco | `drift` |
| Preferências | `shared_preferences` |
| Outros pacotes | `wakelock_plus`, `permission_handler`, `share_plus`, `geolocator`/`sensors_plus` (depois) |
| Mostradores e gráficos | `CustomPainter` próprio (sem biblioteca de gráficos) |
| Testes | `dart test`, `fake_async`, widget/golden tests, `integration_test` |
| minSdk / target | 26 / mais recente (centrais costumam ter Android 10–12) |
| Organização | Pub workspace (ou Melos) com `app/` + `packages/` |

---

## 15. Decisões em aberto

1. **Adaptador definitivo:** continuar com o ELM327 v1.5 atual ou comprar um melhor — decidir com os números da fase 0.
2. **Redline do perfil:** o design usa 6.500 rpm; confirmar o valor para o F4R.
3. **Quem é o dono do adaptador no dia a dia:** celular (com Android Auto) ou central — muda qual layout recebe atenção primeiro.
4. **Apagar códigos (modo 04):** fora da v1; confirmar se entra depois.
5. **Gerenciador de estado:** Riverpod proposto; trocar se você quiser o mesmo padrão dos apps do trabalho.

# RS Monitor — Navegação offline: relatório de implementação

Plano: [docs/NAVEGACAO.md](docs/NAVEGACAO.md). Uma seção por etapa, da mais recente para a mais antiga.

---

## Validação da fluidez e correções — 06/11/2026, APKs 0.11.1 a 0.11.4 (23–26)

Teste no SM-S942B com "Simular GPS andando pela rota" ligado (destino: Unesp, 7,5 km), no celular e no Android Auto
(DHU 720p). A 0.11.0 andava, mas a visão de navegação não ficava como planejado. Quatro defeitos, corrigidos:

1. **Carro: "centralizar" depois da rota inteira ficava longe e sem inclinar.** O MapLibre ignora `zoomWhileTracking`
   e `tiltWhileTracking` enquanto a câmera está na transição para o modo seguir (no log:
   `... method call is ignored because the camera mode is transitioning`). Além disso, o código guardava o zoom como
   aplicado e nunca tentava de novo.
   - Correção: zoom e inclinação vão junto com a troca de modo (`setCameraMode(TRACKING_GPS, 750, zoom, null, 45, …)`).
   - Correção: o zoom automático espera a transição terminar.
2. **Carro: ao abrir o mapa antes da primeira posição, ficava plano e no zoom 15.** Sem posição, o MapLibre liga o
   modo mas pula a transição, e com ela o zoom e a inclinação. Pedir o mesmo modo depois não faz nada.
   - Correção: enquadra quando chega a primeira pose.
   - Correção: se já está seguindo, reajusta só zoom e inclinação.
3. **Celular: nem inclinava nem descia o carro para o terço de baixo.**
   - Ao carregar o estilo, dois enquadramentos rodavam ao mesmo tempo, e o `trackingGps` de um cortava a animação do
     outro. Agora é um por vez.
   - Com o rastreio ligado, o plugin não tem zoom próprio: qualquer `animateCamera` desliga o rastreio. Por isso, no
     celular, zoom pela velocidade e inclinação entram antes de ligar o rastreio (que os mantém). O zoom acompanha a
     velocidade a cada "centralizar", não continuamente.
   - No carro o zoom pela velocidade continua contínuo.
4. **Celular e carro: a seta virou um disco.** O `fillColor`/`foregroundTintColor` pinta a imagem inteira do modo GPS,
   e a seta de direção sumia. Agora o puck é o padrão do MapLibre (disco branco com seta azul).

Também no celular: a **rota nova** ficava inclinada e com o recuo da visão de navegação, saindo pelas bordas. Agora
volta para cima, norte para cima e sem recuo antes de enquadrar a rota inteira.

Outro ajuste: no carro, o + / − enquanto segue usa o zoom da câmera de rastreio, e o automático espera 15 s para não
desfazê-lo.

### Resultado (0.11.4)
- **Carro (DHU)**:
  - mapa inclinado 45°, rumo para cima, carro no terço de baixo sobre a linha da rota, zoom de 50 km/h;
  - a rota nova aparece inteira, de cima.
- **Celular**:
  - o mesmo, com a seta de direção;
  - a rota nova aparece inteira, plana e com o norte para cima.
- **Fluidez medida no DHU**: 20 quadros a cada ~110 ms, diferença média por pixel na área do mapa entre quadros
  seguidos.
  - Seguindo a 50 km/h: **19 de 19 pares mudam** (0,4–4,9).
  - Com o mapa parado: 0,00–0,01, então não é ruído do vídeo.
  - O mapa anda em todo quadro capturado, não em saltos de 1 s.
- `nav_core` 57 e `app` 25 testes passando; `flutter analyze` sem avisos.
- O GPS simulado ficou **desligado** no fim do teste.

### Pendências
- Testar com GPS real, dirigindo.
- No carro, o puck padrão é pequeno na tela de 720p (~16 px).
- Fora da navegação, corrigido na 0.11.5 (27): no Painel do celular, com 8 sensores e a faixa "Conectando…",
  sobravam ~50 dp de altura e o conta-giros ficava minúsculo, sobreposto ao "km/h" e ao "RPM".
  - Agora o mostrador tem área mínima de 240 dp (~230 dp de diâmetro). Quando não cabe tudo, o Painel rola em vez de
    encolhê-lo; quando cabe, fica como antes, sem rolar.
  - "Não suportado" no cartão de sensor ficou em uma linha: em cartão estreito ou com fonte grande do sistema,
    quebrava e estourava a altura.
  - Teste novo: 8 sensores em 360×640 dp. `app`: 26 testes.
  - Não conferido no aparelho: o SM-S942B desconectou do USB antes da instalação.

---

## Navegação mais fluida — 06/11/2026, APK 0.11.0 (22)

Pedido do Luiz: deixar a navegação com o GPS e o mapa o mais fluida possível (celular e Android Auto).

### O que travava
1. O GPS chega a 1 leitura por segundo, e a seta pulava de uma posição para a outra.
2. A seta mudava na hora e a câmera deslizava por 0,45–0,9 s: as duas andavam desencontradas, e no carro o
   movimento era anda-para-anda.
3. No celular, cada atualização atravessava a ponte Flutter → MapLibre (GeoJSON + câmera), o que não aguenta 60 fps.
4. O rumo do GPS chegava cru: em baixa velocidade o mapa girava aos trancos.

### O que mudou
- **"Puck" nativo do MapLibre** nos dois mapas, no lugar da seta desenhada pelo estilo:
  - celular: `ManualLocationSource` + `updateManualLocation`, modo `trackingGps`, `setTrackingCameraOptions(tilt)` e
    `updateContentInsets`;
  - carro: `LocationComponent` com `forceLocationUpdate`, `CameraMode.TRACKING_GPS`, `tiltWhileTracking` e
    `zoomWhileTracking`.
  - O próprio motor do mapa anima posição, rumo e câmera **a 30 fps** entre as poses.
- **Poses a 5 Hz** (`PoseFeed`):
  - entre as leituras do GPS a posição **avança pela velocidade**, ao longo da rota quando a leitura cai nela, senão
    pelo rumo;
  - passados 2,5 s sem leitura, para de avançar.
  - O puck anima entre poses a 200 ms, então fica fluido e com menos atraso.
- **Velocidade da ECU** para prever: com OBD real conectado e leitura recente (não no simulador nem com GPS
  simulado), a previsão usa a velocidade da ECU, que responde antes da do GPS em arrancada e frenagem.
- **Rumo suavizado** (`HeadingSmoother`): média exponencial no círculo (350° → 10° gira 20°), ignorado abaixo de
  5,4 km/h.
- **Colado na rota** (`RouteMatcher`): durante a navegação a posição cai sobre a via (até ~25–40 m conforme a
  precisão), procurando perto do último trecho, sem pular para a pista paralela.
- **Visão de navegação**: mapa inclinado 45°, carro no terço de baixo da tela (mais estrada à frente) e **zoom pela
  velocidade**: 17 parado, 16,2 a 50 km/h, 14,9 a 110 km/h. O zoom muda no máximo a cada 2 s, sem o mapa
  "respirar".
- **Rota nova** mostra o trajeto inteiro, de cima e com o norte para cima. **Centralizar** volta para a visão de
  navegação.
- **GPS simulado** (Conexão → Ferramentas → "Simular GPS andando pela rota"):
  - anda pela rota ativa até 50 km/h, 1 leitura por segundo com ruído de GPS, para ver a fluidez sem dirigir;
  - o indicador mostra "GPS SIMULADO";
  - a troca real ↔ simulado não desmonta quem escuta (`SwitchableLocationService`).

### Arquivos
- Novos:
  - `packages/nav_core/lib/src/smooth_pose.dart` e `test/smooth_pose_test.dart` (10 testes);
  - `app/lib/features/navigation/pose_feed.dart` e `simulated_location.dart`;
  - `app/test/pose_feed_test.dart` (3 testes).
- Alterados:
  - `map_page.dart` (puck, seguir/inclinar/zoom) e `map_style.dart` (`includeVehicle`);
  - `car_controller.dart` (poses a 5 Hz) e `CarMapPresenter.kt` (LocationComponent);
  - `services.dart` (GPS trocável, `PoseFeed`, velocidade da ECU) e `settings.dart` (`simulateGps`);
  - `connection_page.dart` (chave do GPS simulado) e `nav_format.dart`.
- Removido: `vehicle_icon.dart`.

### Testes
- `nav_core`: 57.
- `app`: 25.
- `flutter analyze` sem avisos.
- APK release 0.11.0 (22) compilado.
- Validado depois, com correções: ver a seção "Validação da fluidez e correções" (0.11.1–0.11.4).

### Para validar
1. Instalar a 0.11.0.
2. Ligar "Simular GPS andando pela rota", escolher um destino e abrir o mapa no celular e no DHU: a seta deve andar
   contínua, colada na via, com o mapa inclinado e o zoom acompanhando a velocidade.
3. No carro, com GPS real: ver a fluidez e a precisão de verdade.

---

## Android Auto: mapa, rota, busca e motor — 06/11/2026, APK 0.10.3 (21)

Pedido do Luiz: levar o mapa, a rota offline e a busca para o Android Auto, com os parâmetros do motor junto do mapa
(como no protótipo do início). Feito também no mapa do celular.

### Funcionalidades
- **Página MAPA no Android Auto** (Menu → MAPA):
  - mapa offline com o mesmo estilo escuro e a mesma região do celular;
  - seta do veículo pelo GPS do celular, câmera seguindo com rumo para cima;
  - botões centralizar, aproximar e afastar; arrastar e pinçar na central;
  - **coluna do motor** com o estado do OBD (Hz), rotação, os sensores escolhidos para o Painel (quantos couberem) e
    **velocidade da ECU**, separada da velocidade do GPS no canto.
- **Busca na central** (botão Buscar, `SearchTemplate`):
  - abre com os **destinos recentes** (offline);
  - o teclado da central (só com o carro parado, regra do Android Auto) busca no Nominatim ao confirmar;
  - resultados com distância; escolher traça a **rota offline**;
  - painel com distância, tempo e destino; botão **Encerrar**.
- **Rota única entre celular e carro**: escolhida no carro aparece no celular, e vice-versa (`ActiveRouteController`).
  O GPS é um só (`VehicleTracker`, ligado enquanto o mapa do celular ou do carro estiver aberto).
- **Faixa do motor no mapa do celular**: rotação, os 3 primeiros sensores do Painel e velocidade da ECU; sem OBD,
  mostra o estado da conexão.
- Menu do carro: MAPA com o resumo da rota ("Universidade Estadual Paulista – Unesp · 10,6 km · 15 min").

### Como funciona
- **Mapa na superfície do Android Auto**: VirtualDisplay criado da superfície do host → `Presentation` → `MapView`
  do MapLibre nativo (`org.maplibre.gl:android-sdk-opengl:13.7.1`, a mesma versão do plugin do celular). Esse é o
  padrão do Android for Cars para views que não desenham direto numa Surface. Na página MAPA o laço de Canvas para;
  nas outras, a superfície é soltada da VirtualDisplay e volta para o Canvas.
- **Ponte nova (Pigeon)**:
  - do Dart para o carro: `publishMapStyle` (estilo gerado pelo mesmo `buildMapStyle`), `publishNav` a 2 Hz
    (posição, rumo, rota em polyline6 só quando muda, textos já formatados) e `publishPlaces`;
  - do carro para o Dart: `onMapVisible`, `onSearch`, `onPlaceChosen` e `onClearRoute`.
- **Refatoração**:
  - GPS (`VehicleTracker`, com contagem de uso) e rota (`ActiveRouteController`) saíram da tela do mapa para o
    `AppServices`, onde o `CarController` também vive;
  - os providers só expõem;
  - textos de navegação em `features/navigation/nav_format.dart`.

### Validado no DHU (SM-S942B)
- Tela cheia (aberto pela grade de apps) e tela dividida (com o widget de mídia ao lado).
- Busca "unesp bauru" pelo teclado da central → 6 resultados com distância → rota de 10,6 km / 15 min desenhada e
  enquadrada; o recente reaparece na busca seguinte.
- Coluna do motor ao vivo com o simulador (3420 → 866 → 5509 rpm; 93 °C; 34 °C; borboleta; ECU 87–112 km/h).
- A mesma rota no mapa do celular, com a faixa do motor.
- Ao fim, o adaptador do Luiz ("OBDII") voltou, desconectado.

### Problemas encontrados
- **Ícones errados nos botões do mapa** depois de reinstalar com o Android Auto conectado: o host guarda a tabela
  de recursos da versão anterior, e os IDs novos apontavam para os ícones antigos. Reiniciar a sessão do DHU
  resolve. Não é defeito do app (no carro a atualização acontece desconectada).
- O enquadramento da rota ignorava a área livre (`newLatLngBounds` não usa o padding do mapa). Agora vai com
  margens explícitas: coluna do motor, chips, botões e painel.
- "TEMP. MOTOR" e "ADMISSÃO" encostavam na faixa do celular: espaçamento entre colunas (0.10.3).

### Pendências
- **Escolher "Usar o simulador" enquanto o app ainda tenta o OBDII** perde o primeiro toque: a conexão em
  andamento não é cancelada. Corrigir no `ConnectionController` (parar a tentativa antes de iniciar outra).
- A 0.10.3 (espaçamento da faixa do celular) está em `dist/` e não foi instalada no aparelho.
- Radares no mapa (etapa 5) e recálculo automático (etapa 4) continuam pendentes.

---

## Teste no Android Auto (DHU) — 06/11/2026, APKs 0.9.1 e 0.9.2

No emulador de central (Desktop Head Unit) com o SM-S942B, a pedido do Luiz. As telas do carro continuam sendo
Painel, Telemetria, Diagnóstico, Performance e Conexão: o mapa, a rota e a busca ainda são só do celular.

### Defeitos achados e corrigidos
1. **Conectar pelo Android Auto não funcionava com o app fechado no celular** (0.9.0 e anteriores). O
   `requestAdapterPermissions` sempre pedia a permissão de notificação, e pedir permissão exige uma Activity. Só
   com o Android Auto aberto não há nenhuma, então o `permission_handler` lançava "Unable to detect current Android
   Activity". A exceção escapava sem tratamento e a conexão era abandonada; a central ficava em "Desconectado".
   - **Correção** (`platform/permissions.dart`): pede se der e, sem Activity, só confere o estado. Se faltar uma
     permissão de Bluetooth, a mensagem manda abrir o app no celular uma vez.
   - `ConnectionController.connect` não falha mais se o Android recusar o serviço em primeiro plano.
   - `CarController._connect` não deixa exceção escapar.
2. **Crash nativo em loop na central depois de reinstalar o app com o Android Auto ligado** (0.9.1). O motivo era
   `Abort message: 'getFrame() called on a context with no surface!'` no `RenderThread`: o `lockHardwareCanvas` na
   superfície recriada do Android Auto. Esse abort não passa por `try/catch`, e o host reabria o app no mesmo
   estado. **Correção** (`car/DashboardScreen.kt`): canvas por software (`lockCanvas`), suficiente para 1280×720 a
   30 Hz. Depois de instalar a 0.9.2 no mesmo cenário: 0 crashes.

### Conferido no DHU (0.9.2)
- Abre pela grade de apps do Android Auto. Na tela dividida (app + Spotify) o layout se ajusta à área estreita.
- **Simulador conectado pela central sem o app aberto no celular**: "ELM327 · 17,0 Hz", velocidade, rpm e os cards
  escolhidos no celular.
- Menu com as 5 seções e o resumo de cada uma.
- **Telemetria**: gráficos de 30 s e taxa de leitura (alvo × real).
- **Diagnóstico**: P0340 (confirmado) e P0171 (pendente) do simulador.
- **Performance**: "Sem medição", com Armar e Tipo.
- Conexão: alternar entre simulador e adaptador do carro e desconectar. Ao fim, o adaptador do Luiz ("OBDII")
  ficou de volta, desconectado, como estava antes do teste.
- Prints em `docs/prints/aa-*-0.9.2*.png`.

### Observação de uso do DHU no Android 17
"Iniciar servidor da unidade principal" (Android Auto → ⋮) às vezes não sobe, ou o Android congela o processo do
Android Auto logo em seguida, e o DHU fica em "Waiting for phone…" (`adb logcat`: `failed to connect to socket
'tcp:5277': Connection refused`). Com o Android Auto aberto na tela ao iniciar o servidor, sobe: aparece o ícone
do servidor na barra de status.

---

## Extra — Busca de endereços (04/11/2026, pedido do Luiz)

Fora das 5 etapas da especificação. O plano previa a busca por texto como opcional, online (decisão 5).

### Funcionalidades implementadas
- **Campo "Para onde?"** no alto do mapa. Abre a tela de busca, e o destino escolhido vira a rota (mesmo
  caminho do toque longo). O nome aparece no campo e no painel da rota.
- **Busca de endereços e lugares** no Nominatim (OpenStreetMap), com `countrycodes=br`, `accept-language=pt-BR`
  e preferência pela região de ~110 km em volta da posição (`viewbox`, `bounded=0`). O resultado traz título
  (rua e número ou nome do lugar), subtítulo (bairro · cidade · UF) e distância até a posição atual.
- **Política de uso do Nominatim**:
  - busca **só ao confirmar** (tecla de busca ou lupa), porque o autocompletar é proibido;
  - **1 requisição por segundo** (fila no cliente);
  - **cache** por texto e região;
  - **User-Agent próprio** em ASCII;
  - atribuição "© colaboradores do OpenStreetMap" na tela.
- **Trechos repetidos da mesma via** (o Nominatim devolve um por trecho) viram um resultado só.
- **Sem internet** a busca de endereço não funciona, e a tela diz isso e oferece três caminhos offline:
  - **destinos recentes**, os 10 últimos, guardados no aparelho e com X para tirar;
  - **coordenadas digitadas** (`-22.3246, -49.0731`, também com vírgula decimal ou ponto e vírgula);
  - toque longo no mapa.

  Calcular a rota continua offline em todos os casos.

### Arquivos criados
- `packages/nav_core/lib/src/geocoding.dart`: `GeocodingResult`, `GeocodingService`, `parseCoordinates`,
  `nominatimResult` e `dedupeResults`.
- `packages/nav_core/lib/src/nominatim_geocoder.dart`, exportado em `io.dart`.
- `packages/nav_core/test/geocoding_test.dart` e `test/fixtures/nominatim_paulista.json` e `nominatim_unesp.json`
  (respostas reais, uma requisição cada).
- `app/lib/features/map/search_page.dart` e `recent_destinations.dart`.
- `app/test/search_page_test.dart`.

### Arquivos modificados
- `app/lib/features/map/map_page.dart`: campo "Para onde?", nome do destino e câmera indo até o destino escolhido.
- `app/lib/app/providers.dart`: `geocodingServiceProvider` e `recentDestinationsProvider`.
- `app/lib/app/services.dart`: expõe o `SharedPreferences`.
- `app/pubspec.yaml`: `version: 0.9.0+15`.

### Testes executados
- `nav_core`: 47 testes (+8):
  - coordenadas válidas e inválidas;
  - parse das respostas reais (rua com número e UF; lugar com nome; trechos repetidos);
  - cliente contra servidor local: User-Agent, `countrycodes`, `accept-language`, `viewbox`;
  - cache;
  - intervalo mínimo entre requisições;
  - 429 → limite de uso;
  - servidor fora → sem conexão.
- `app`: 19 testes (+4):
  - não busca enquanto digita, busca ao confirmar, mostra distância e devolve o escolhido;
  - sem internet explica as alternativas;
  - coordenada sem chamar a busca;
  - recentes sem duplicar e o X remove.
- APK 0.9.0 (15): 72,6 MB. **Não testado no aparelho** (desconectado).

### Problemas encontrados
- O cabeçalho HTTP só aceita ASCII: "navegação" no User-Agent derrubava a requisição ("Invalid HTTP header field
  value").

### Pendências
- **Busca offline**: um índice de ruas e lugares por região (SQLite FTS gerado do PBF junto com o pacote) faria a
  busca funcionar sem internet. Fica proposto para depois da etapa 5.
- Número de casa no Brasil depende do OSM: muitas ruas não têm numeração. Nesse caso o Nominatim devolve a rua.

---

## Etapa 3 — Mapas offline (04/11/2026)

### Funcionalidades implementadas
- **Catálogo de regiões** (`catalog.json`): nome, retângulo, tamanho, data dos dados, versão do motor e caminho do
  manifesto relativo ao catálogo. O endereço do catálogo é configurável na tela. O padrão é
  `http://127.0.0.1:8766/catalog.json`, o PC pelo cabo via `adb reverse`.
- **`RegionInstaller`** (`nav_core/io.dart`):
  - download por arquivo com **retomada por `Range`**; se o servidor ignora o `Range`, recomeça do zero;
  - progresso a até 4 Hz;
  - **cancelar**, guardando a parte para continuar depois;
  - **sha256** num isolate, para 1 GB não travar a interface;
  - **troca atômica** da pasta da região, com o manifesto como último arquivo;
  - **atualização incremental**: arquivo com o mesmo sha256 do instalado não é baixado, só muda de pasta;
  - **verificar integridade**, **excluir**, espaço ocupado e limpeza de trocas interrompidas;
  - pacote de outra versão do Valhalla é recusado **antes** de baixar.
- **Tabela `OfflineRegions`** (seção 8.2), no schema v2 do `rs_data` com migração do v1: id, nome, retângulo,
  versões do mapa e da rota, mapa/rota instalados, tamanho, data do download, data e resultado da última
  verificação. O disco manda: a cada atualização a tabela é reconciliada com as pastas, e uma região copiada pelo
  adb entra sozinha.
- **`RegionsController`** (app) e a tela **Regiões offline**:
  - estados: não instalada, baixando (barra, MB de MB e %), instalada, atualização disponível, incompatível,
    corrompida, falhou;
  - ações: baixar, continuar, cancelar, atualizar, verificar, excluir (com confirmação);
  - mostra o espaço ocupado e o erro do catálogo.
- **Entradas da tela**: indicador "OFFLINE · região" no mapa, botão "REGIÕES OFFLINE" na tela sem mapa e
  Conexão → Regiões offline.
- **Escolha da região**:
  - o mapa mostra a **menor região que contém o GPS**: Bauru (z15) dentro de SP (z14);
  - a rota usa a região já aberta se ela cobrir os dois pontos, senão a menor que cobre;
  - antes de trocar ou apagar um tar, o motor é fechado (`ValhallaRoutingService.release`).
- **Segurança de rede**: `network_security_config` libera HTTP **só** para `127.0.0.1`/`localhost`, e o resto
  exige HTTPS. O sha256 protege os pacotes, mas o catálogo e o manifesto precisam de origem confiável.
- **Região `sp`** (Estado de São Paulo) gerada: mapa de **442,8 MB** (z0–14) e rota de **719,4 MB**, ou
  **1,16 GB** no total.
- **`tools/offline_maps/serve_regions.py`**: servidor local de `dist/regions` com `Range`, ouvindo só em
  127.0.0.1. O `http.server` do Python não faz `Range`.

### Arquivos criados
- `packages/nav_core/lib/io.dart`, `lib/src/region_installer.dart` e `test/region_installer_test.dart`.
- `packages/rs_data/test/migration_test.dart`.
- `app/lib/features/offline_maps/regions_controller.dart` e `regions_page.dart`.
- `app/lib/platform/host_activity.dart`.
- `app/android/.../routing/FileHashBridge.kt`.
- `app/test/regions_controller_test.dart`.
- `app/android/app/src/main/res/xml/network_security_config.xml`.
- `tools/offline_maps/serve_regions.py`.
- `dist/regions/catalog.json` e `dist/regions/sp/`.

### Arquivos modificados
- `packages/nav_core/pubspec.yaml`: `crypto`.
- `packages/rs_data/lib/src/database.dart`: tabela, schema v2 e consultas; `pubspec.yaml`: `flutter_test` (dev).
- `app/lib/app/settings.dart`: `regionCatalogUrl`.
- `app/lib/app/providers.dart`: `valhallaServiceProvider`, `regionsControllerProvider` e `regionsViewProvider`.
- `app/lib/platform/valhalla_routing_service.dart`: `release()` e escolha da região.
- `app/lib/features/offline_maps/local_regions.dart`: `area` e `regionForMap`.
- `app/lib/features/map/map_page.dart`: região pela posição e entradas para a tela.
- `app/lib/features/connection/connection_page.dart`: item "Regiões offline".
- `app/android/app/src/main/AndroidManifest.xml`: `networkSecurityConfig`.
- `app/pubspec.yaml`:
  - `drift` passa a dependência direta;
  - `crypto` (dev);
  - `version: 0.8.3+14`.
- `app/pigeons/bridge.dart`: `HostActivityFlutterApi` e `FileHashHostApi`.
- `app/android/.../MainActivity.kt`: `configureFlutterEngine` avisa o Dart.
- `app/android/.../engine/EngineHolder.kt`: instala o `FileHashBridge`.
- `app/lib/main.dart`: `HostActivity.install()`.
- `app/integration_test/routing_test.dart`: caso SP com medição de memória.
- `tools/offline_maps/build_region.py`:
  - `catalog.json` e `--catalog-only`;
  - User-Agent na consulta ao Protomaps.

### Dependências adicionadas
| Pacote | Versão | Onde |
|---|---|---|
| `crypto` | ^3.0.6 (3.0.8 no lock) | `nav_core` (sha256); dev no app |
| `drift` | já usado | passa de dev para dependência do app |
| `flutter_test` | SDK | dev no `rs_data` |

### Decisões técnicas
- **O disco manda, a tabela espelha.** O motor e o mapa leem a pasta com o manifesto. A tabela guarda histórico
  (download, verificação) e é reconciliada a cada atualização, então nunca fica "instalada" uma região que sumiu.
- **Troca da pasta inteira** em vez de arquivo por arquivo. Assim não existe estado com mapa novo e rota velha.
- **Verificação completa só sob demanda.** Ler 1,16 GB leva segundos no celular. Na instalação ela é obrigatória.
- **HTTP só no 127.0.0.1.** Para baixar pela rede local ou pela internet, a hospedagem precisa ser HTTPS (ex.:
  Release do GitHub). A pendência 1 do plano continua aberta.

### Testes executados
- `nav_core`: 38 testes (+9), contra um servidor HTTP de verdade em 127.0.0.1:
  - catálogo com URL relativa;
  - instalação com progresso crescente e pasta trocada;
  - **queda no meio e retomada com `Range`**;
  - sha256 errado não instala;
  - motor 3.8 recusado sem baixar;
  - **cancelar guarda a parte**;
  - **atualização baixa só o arquivo que mudou** e fecha o motor antes;
  - verificação acha corrupção e remoção libera o espaço;
  - servidor fora do ar.
- `rs_data`: 1 teste. Banco v1 → v2 sem perder sessões; inserir, atualizar sem duplicar, marcar verificação e
  apagar.
- `app`: 15 testes (+4, controlador com servidor local, banco em memória e arquivos reais):
  - catálogo → baixar → tabela → verificar → excluir, fechando o motor;
  - atualização disponível;
  - corrompida;
  - região do adb entra na tabela;
  - catálogo fora do ar vira mensagem.
- `obd_core`: 30, sem regressão.
- `dart analyze`/`flutter analyze` sem avisos. APK release 0.8.3 (14): 72,4 MB.
- **Aparelho (SM-S942B, Android 17), versões 0.8.0 a 0.8.2:**
  - Atualização 0.7.0 → 0.8.0 migrou o banco v1 → v2 sem perder dados. A região Bauru, copiada antes pelo adb,
    apareceu como **instalada** pela reconciliação.
  - Catálogo pelo `adb reverse` (`serve_regions.py`): Bauru instalada e SP não instalada (1,08 GB binários = 1,16 GB).
  - **Baixar SP**: cerca de 35 MB/s pelo cabo (173 MB em 5 s).
  - **Cancelar**: parou e guardou o baixado; o botão virou **CONTINUAR**.
  - **Continuar**: a rota, que estava pela metade, retomou com **206 Partial Content**. Mas o mapa, que já tinha
    terminado, foi baixado de novo (bug 1 abaixo).
  - Instalada: "Ocupado no aparelho: 1,10 GB", sem sobra no `.staging`.
  - **Verificar SP**: passou ("Íntegra em 04/11/2026"), mas levou **minutos** com o sha256 em Dart puro (bug 2).
  - **Voltar e reabrir o app** deixava o mapa em branco e o GPS parado (bug 3). Corrigido e conferido na 0.8.1.
  - Com Bauru e SP instaladas, o mapa abria com SP (bug 4). Na 0.8.2 abre com Bauru, a seta aparece e o estilo
    carrega.
- **Ainda não medido no aparelho** (o celular desconectou de novo; só um Zebra TC20 ficou ligado, e não mexi nele):
  - tempo da verificação com o sha256 nativo (0.8.3);
  - teste de integração SP (Bauru → São Paulo) com tempo e memória;
  - EXCLUIR uma região pelo app.

### Problemas encontrados
1. **Arquivo já baixado e conferido era baixado de novo ao continuar.** Depois do sha256, o arquivo fica no
   staging com o nome final, e a retomada só procurava `.part`. **Correção**: arquivo do staging com o tamanho do
   manifesto é reaproveitado, já que o manifesto é o mesmo (senão o staging é zerado). O teste novo "cancelar no
   segundo arquivo" reproduz o caso.
2. **sha256 em Dart puro era lento demais** (minutos para 1,16 GB no aparelho). **Correção**: `FileHashHostApi`
   (Pigeon) → `FileHashBridge.kt` com `MessageDigest`, que usa as instruções SHA do ARMv8, numa thread própria. O
   `RegionInstaller` recebe o `hasher`. O Dart puro fica para os testes no PC.
3. **Mapa em branco e GPS parado depois de reabrir o app.** O motor Flutter é único e sobrevive à Activity. Ao
   voltar e reabrir, a view nativa do MapLibre continuava presa à Activity antiga, e o geolocator parava as
   leituras no `onDetachedFromActivity` sem avisar a assinatura do Dart. **Correção**: `HostActivityFlutterApi`.
   O `MainActivity.configureFlutterEngine` avisa o Dart, e a tela do mapa recria o `MapLibreMap` (chave nova) e
   religa o GPS.
4. **Região do mapa escolhida antes do primeiro fix**: sem posição vale a maior (SP), e ela ficava. **Correção**:
   com o primeiro fix escolhe de novo, e o controlador e o estilo são zerados quando a região muda.
5. **Corrida na contagem de espaço**: `usedBytes()` percorria a pasta enquanto o download renomeava `.part`, e o
  `length()` de um arquivo recém-movido lançava `PathNotFoundException`. Isso derrubava a instalação pelo
  listener de progresso. Agora a contagem tolera, e publicar o estado nunca lança.
- `urllib` sem User-Agent leva 403 do `build-metadata.protomaps.dev`.
- O `http.server` do Python não faz `Range`: daí o `serve_regions.py`.

### Pendências
- Medições que faltam no aparelho (acima).
- Download com o app em segundo plano: hoje roda enquanto o processo vive. Se o Android matar o processo, o
  download continua de onde parou na próxima vez, mas não sozinho.
- Espaço livre não é consultado antes de baixar (o Dart puro não tem essa API). Falta de espaço vira erro
  "Sem espaço" no meio do download.

### Próxima etapa recomendada
Etapa 4: `SavedRoutes` e `NavigationSessions` (schema v3), `RouteProgress`, `RouteDeviationService`,
`NavigationController` com recálculo único, restauração da rota ativa e o tracejado até o destino fora da via.

---

## Etapa 2 — Valhalla Mobile (04/11/2026)

### Funcionalidades implementadas
- **Roteamento offline no aparelho** com o Valhalla Mobile 0.6.4 (Valhalla 3.9.1 nativo), lendo o `routing.tar` da
  região. Não usa rede.
- **Ponte Pigeon `RoutingHostApi`** (`open`, `route`, `close`) e `ValhallaBridge.kt`:
  - uma thread dedicada para o motor;
  - devolve o JSON cru do Valhalla;
  - qualquer falha vira `RoutingReply{ok: false, code}`, com os códigos `ENGINE_INIT`, `CORRUPT_DATA`, `VALHALLA`
    e `INTERNAL`;
  - a mensagem do `ValhallaException.Internal` (`ErrorResponse(code=…, message=…)`) volta no formato
    `{"error_code", "error"}` do Valhalla.
- **`ValhallaRoutingService`** (implementa o `OfflineRoutingService` do `nav_core`):
  - escolhe a região que cobre a origem e o destino;
  - abre o motor só quando a região muda;
  - serializa as chamadas;
  - classifica os erros: fora da região, versão de pacote incompatível, sem caminho, motor que não abre, falha da
    ponte.
- **`nav_core`**:
  - `decodePolyline`/`encodePolyline` (precisão 6);
  - `RouteResult`;
  - contrato `OfflineRoutingService` e `RoutingException` com `RoutingErrorCode`;
  - `ValhallaJson`: requisição com `directions_type: none`, ou seja, sem manobras e sem turn-by-turn, e com rumo
    na origem; conversão da resposta e dos erros; configuração do motor a partir do modelo;
  - `RegionManifest`, com a compatibilidade pelo `maior.menor` do Valhalla.
- **Mapa**:
  - toque longo escolhe o destino, e a origem é a última posição exibível do GPS;
  - rota desenhada (contorno + linha na cor de destaque) e marcador do destino;
  - câmera enquadrando a rota;
  - painel com distância, tempo, "ROTA OFFLINE · VALHALLA 3.9.1 · BAURU" e **ENCERRAR**;
  - mensagens por código. Fora da região o app diz que "rota e recálculo offline estão indisponíveis aqui", como
    pede a seção 12.
- **Pacote de região** = `map.pmtiles` + `routing.tar` + `manifest.json` (tamanhos, sha256, versão do motor,
  fonte OSM).
- **`tools/offline_maps/build_region.py`**:
  - admins + grafo do Sudeste (em cache) → `valhalla_build_extract --bbox` → recorte do Protomaps → manifesto;
  - regiões em `regions.json`: `bauru` e `sp`;
  - `route_fixture.py` calcula a mesma rota no PC.
- **`LocalRegionStore`** (no lugar do `LocalMapStore`): importa `<id>.pmtiles`, `<id>.routing.tar` e
  `<id>.manifest.json`. O manifesto vai por último.

### Arquivos criados
- `packages/nav_core/lib/src/polyline.dart`, `routing.dart` e `regions.dart`.
- `packages/nav_core/test/routing_test.dart` e `test/fixtures/valhalla_route_bauru.json`, a resposta real do
  Valhalla 3.9.1.
- `app/lib/platform/valhalla_routing_service.dart`.
- `app/lib/features/offline_maps/local_regions.dart`, que substitui o `local_map_package.dart`, removido.
- `app/android/app/src/main/kotlin/dev/rsmonitor/rs_monitor/routing/ValhallaBridge.kt`.
- `app/assets/valhalla/config.json`: modelo da configuração, gerado pelo `valhalla_build_config` 3.9.1, com
  admins, fuso, tráfego e elevação desligados e as ações limitadas às suportadas.
- `app/test/routing_service_test.dart`: 5 testes da ponte com Kotlin falso.
- `app/integration_test/routing_test.dart`: teste no aparelho.
- `tools/offline_maps/build_region.py`, `route_fixture.py` e `regions.json`.
- `dist/regions/bauru/routing.tar` (18,0 MB) e `manifest.json`.

### Arquivos modificados
- `app/pigeons/bridge.dart` (+ `RoutingReply` e `RoutingHostApi`) e os gerados `bridge.g.dart` e `Bridge.g.kt`.
- `app/android/.../engine/EngineHolder.kt`: instala o `ValhallaBridge`.
- `app/android/app/build.gradle.kts`:
  - dependência `io.github.rallista:valhalla-mobile:0.6.4`;
  - `packaging.jniLibs.excludes` de x86/x86_64.
- `app/lib/app/providers.dart`: `localRegionStoreProvider`, `localRegionsProvider` e `routingServiceProvider`.
- `app/lib/features/map/map_page.dart` e `map_style.dart`: rota, destino e painel.
- `app/pubspec.yaml`:
  - `version: 0.7.0+10`;
  - asset `assets/valhalla/`;
  - `integration_test`.
- `tools/offline_maps/push-region.ps1`: envia mapa, rota e manifesto.

### Dependências adicionadas
| Pacote | Versão | Observação |
|---|---|---|
| `io.github.rallista:valhalla-mobile` | 0.6.4 | MIT. Traz Moshi 1.15 e `valhalla-models` 0.6.0. `.so` de 7,5 MB (arm64) e 6,0 MB (armv7). |
| `integration_test` (dev) | SDK | Teste no aparelho |
| `pyvalhalla` (só no PC, `.venv`) | 3.9.1 | Gera o grafo no Windows |

### Decisões técnicas
- **O Kotlin não interpreta a rota.** Ele repassa JSON (`routeRaw`), e a conversão fica em Dart, testada com uma
  resposta real gerada no PC pelo mesmo Valhalla 3.9.1.
- **`directions_type: none`**: sem texto de manobra. A especificação proíbe turn-by-turn e a resposta fica menor.
- **Grafo do Sudeste em cache, recorte por região** com `valhalla_build_extract --bbox`. O grafo (1,2 GB em
  `C:\DEV\cache\valhalla\sudeste`) leva cerca de 13 min e serve a qualquer região do Sudeste. Recortar `sp` agora
  é só mais um `build_region.py sp`.
- **Compatibilidade pelo `maior.menor`** do Valhalla. O formato do grafo muda entre versões menores, e o app
  recusa o pacote com mensagem em vez de deixar o motor falhar.
- **Versão fixa no `pubspec.yaml`** (`0.7.0+10`). Ver o problema 3 abaixo.

### Testes executados
- `packages/nav_core`: 29 testes, sem avisos no `dart analyze`. Os novos: polyline (exemplo do Google, ida e
  volta, truncada), requisição, conversão de resposta com 1 e 2 trechos, erros 171/442/lixo, configuração do motor,
  manifesto e compatibilidade, e a **resposta real do Valhalla** (Bauru).
- `app`: 11 testes, sem avisos no `flutter analyze`. Os 5 novos de `routing_service_test`: abre o tar certo e não
  reabre na mesma região; fora da região não chama o motor; pacote 3.8 recusado; erro 442 classificado; motor que
  não abre tenta de novo.
- **PC**: `route_fixture.py bauru` com o tar → centro → Unesp, 7,71 km, 7,9 min.
- **Aparelho (SM-S942B, Android 17)**: `flutter test integration_test/routing_test.dart` passou. Mediu: abrir o
  motor em 238 ms, rota em 35 ms (7,71 km e 174 pontos, igual ao PC), recálculo em 15 ms; destino em Campinas →
  `noRegion`.
- **Aparelho, APK 0.7.0 (10)**: toque longo → rota de 440 m pelas ruas, painel e câmera enquadrando; ENCERRAR limpa
  a rota. Sem erro do Valhalla no logcat.
- APK release: 71,8 MB (só ARM).

### Problemas encontrados
1. **`valhalla_build_tiles` abortava** (0xC0000409, sem mensagem) na fase "Enhancing local graph" sem o banco de
   admins: o `graphenhancer` desreferencia o admin sem checar. **Solução**: `valhalla_build_admins` do mesmo PBF
   antes do grafo, como no pipeline oficial.
2. **Atalhos do pyvalhalla no Windows** (`Scripts\valhalla_build_tiles.exe`) procuram o programa no PATH e falham
   ("Can't find executable"). O script chama `valhalla\bin\*.exe` com `pyvalhalla.libs` no PATH.
3. **O `flutter test integration_test` desinstalou o app.** O APK de debug tinha `versionCode` 1, menor que o 9
   instalado, e o Flutter desinstala para conseguir instalar. Isso **apagou os dados do RS Monitor no celular**:
   sensores escolhidos, sessões gravadas, medições de performance e regiões. A permissão de localização foi
   restaurada pelo Android. **Correção**: versão fixa no `pubspec.yaml` e `--no-uninstall` no teste de integração.
4. **O filtro de ABI não funcionava.** O plugin do Flutter limpa o `ndk.abiFilters` e põe o x86_64 de volta, e o
   x86 do MapLibre e do Valhalla somava cerca de 19 MB. **Correção**: `packaging.jniLibs.excludes`.
5. Saída do Python redirecionada no Windows (cp1252) quebrava nas setas e acentos: `sys.stdout.reconfigure`.

### Pendências
- Teste com o carro andando (etapa 4 traz acompanhamento e recálculo automático).
- O marcador do destino fica onde a pessoa tocou, que pode estar fora da via; a linha termina na via mais próxima.
  Para a etapa 4: um tracejado ligando os dois.
- Rotas que cruzam a borda de duas regiões não são suportadas (decisão 3 do plano).
- Sha256 do manifesto ainda não é conferido no aparelho (etapa 3).

### Próxima etapa recomendada
Etapa 3: gerenciador de regiões, com tabela `OfflineRegions` (schema v2), download com progresso, cancelamento,
retomada e sha256, a tela **Regiões offline**, e a geração da região `sp` para medir tamanho e memória do Valhalla.

---

## Etapa 1 — MapLibre e GPS (04/11/2026)

### Funcionalidades implementadas
- Aba **Mapa** no celular (barra inferior) e na central (trilho lateral). Ela só é montada quando está
  selecionada, então o mapa e o GPS desligam ao sair.
- Mapa vetorial **offline** lido de um PMTiles local (`pmtiles://file://…`) com estilo escuro próprio nas cores
  do app. O estilo segue o esquema de camadas do Protomaps v4: terra, água, uso do solo, prédios, limites, vias
  por categoria com contorno, nomes de ruas e de bairros/cidades. As fontes (glifos Noto Sans) vão nos assets do
  APK, sem rede.
- GPS do celular a 1 Hz (FusedLocationProvider, `bestForNavigation`):
  - estados buscando / ativo / fraco / localização desligada / sem permissão / sem sinal, este depois de 5 s sem
    leitura;
  - volta sozinho quando a localização é religada.
- Filtro de leituras (`LocationFilter`): descarta coordenada inválida, (0,0), leitura atrasada (> 3 s), repetida
  ou fora de ordem, e salto impossível (> 80 m/s, descontando a incerteza das duas leituras). Precisão pior que
  25 m ainda move o marcador, mas fica marcada como fraca (halo apagado) e não poderá decidir desvio de rota.
- Marcador do veículo: seta na cor de destaque girada pelo rumo do GPS, com halo. Parado, mantém o último rumo.
- Câmera seguindo com rumo para cima em movimento e animação de 900 ms entre leituras. Arrastar ou pinçar o mapa
  (mais de 12 px) solta o acompanhamento e mostra o botão **centralizar**.
- Barra superior: indicador de GPS (cor + precisão), indicador de mapa offline (região ou "SEM MAPA OFFLINE") e
  velocidade **do GPS**, rotulada "KM/H GPS" para não confundir com a da ECU.
- Sem região instalada, a tela explica como instalar e tem o botão **Procurar de novo**.
- Instalação de região para desenvolvimento: `push-region.ps1` copia `<id>.pmtiles` para a pasta externa do app
  (`Android/data/<pacote>/files/`). Na abertura do mapa, o arquivo vai para o armazenamento privado
  (`<files>/regions/<id>/map.pmtiles`), passando por um `.part` para que um mapa pela metade nunca fique com o nome
  final. Uma falha na importação não impede de listar as regiões já instaladas.

### Arquivos criados
- `packages/nav_core/`: `pubspec.yaml`, `lib/nav_core.dart`, `lib/src/geo.dart`, `lib/src/location.dart` e
  `test/geo_location_test.dart`.
- `app/lib/features/map/`: `map_page.dart`, `map_style.dart` e `vehicle_icon.dart`.
- `app/lib/features/offline_maps/local_map_package.dart`.
- `app/lib/platform/geolocator_location_service.dart`.
- `app/assets/map/fonts/NotoSans-{Regular,Medium,Italic}/*.pbf`: 15 faixas, 1,5 MB.
- `tools/offline_maps/push-region.ps1`.
- `dist/regions/bauru/map.pmtiles`: 3,6 MB, z0–15, build Protomaps de 04/11/2026.
- `docs/NAVEGACAO.md` (plano) e este relatório.

### Arquivos modificados
- `pubspec.yaml` (raiz): `packages/nav_core` no workspace.
- `app/pubspec.yaml`: dependências novas e assets do mapa.
- `app/lib/app/providers.dart`: `locationServiceProvider`, `localMapStoreProvider` e `localMapsProvider`.
- `app/lib/features/shell/home_shell.dart`: aba Mapa.
- `app/android/app/src/main/AndroidManifest.xml`: `ACCESS_FINE_LOCATION` sem `maxSdkVersion="30"` e
  `ACCESS_COARSE_LOCATION`.
- `app/android/gradle.properties`: `org.gradle.java.home` no JDK 21.
- `app/android/app/build.gradle.kts`: release só com ABIs ARM.
- `app/test/app_test.dart`: teste da aba Mapa e parâmetro `overrides` no `boot`.
- `tools/run-android.ps1`: `JAVA_HOME` no JDK 21.
- `README.md`: seção Mapa.

### Dependências adicionadas
| Pacote | Versão | Por quê |
|---|---|---|
| `maplibre_gl` | ^0.28.0 | Mapa (MapLibre Android 13.7.1) |
| `geolocator_android` + `geolocator_platform_interface` | ^5.2.1 / ^4.4.1 | GPS. Não é o `geolocator` "guarda-chuva": ele puxa o `geolocator_linux`, que exige `dbus` 0.7 e conflita com o `wakelock_plus` (dbus 0.8). O app é só Android. |
| `path` | ^1.9.0 | Caminhos das regiões |
| `nav_core` | workspace | Domínio da navegação |

Ferramentas, fora do projeto: JDK 21.0.13 (Temurin) em `C:\DEV\tools\utilitarios\jdk-21` e `go-pmtiles` 1.31.2
em `C:\DEV\tools\utilitarios\pmtiles`.

### Decisões técnicas
- **JDK 21 só neste projeto.** O `flutter config --jdk-dir` global aponta para o JDK 17 e os outros projetos
  dependem dele. O `org.gradle.java.home` no `gradle.properties` faz o daemon do Gradle deste app rodar no 21 sem
  mudar nada fora daqui.
- **Marcador próprio, não o "my location" do MapLibre.** O do MapLibre liga um segundo cliente de localização. O
  nosso vem do `LocationService`, que o desvio de rota e os radares vão consumir. Uma fonte de GPS só.
- **Fonte GeoJSON + camadas no próprio estilo** para o veículo. A cada leitura vai só um `setGeoJsonSource`, sem
  recriar anotações.
- **O domínio não conhece o mapa.** `nav_core` não depende de Flutter, MapLibre nem geolocator. O app converte
  `Position` → `VehicleLocation` em `toVehicleLocation`.
- **Rumo só com movimento** (≥ 1 m/s). O Android devolve 0 ou ruído parado.

### Testes executados
- `packages/nav_core`: `dart analyze` sem avisos; `dart test` com 16 testes (distância, rumo, diferença de rumo,
  projeção no segmento, retângulo, filtro do GPS em 7 casos, km/h).
- `packages/obd_core`: `dart test` com 30 testes, sem regressão.
- `app`: `flutter analyze` sem avisos. `flutter test` com 6 testes: os 5 anteriores e o novo da aba Mapa (sem
  região, indicador de GPS, velocidade do GPS e GPS desligando ao sair da aba).
- Build Android: `flutter build apk --release --build-name 0.6.0 --build-number 9 --target-platform
  android-arm,android-arm64` gerou `dist/rs-monitor-0.6.0.apk` com 69,2 MB. O 0.5.1 tinha 60,9 MB; o universal com
  x86_64 tinha 90,2 MB.
- **No aparelho (SM-S942B, Android 17), APK 0.6.0 (9)**:
  - pedido de permissão de localização ao abrir a aba;
  - mapa offline de Bauru desenhando direto do `pmtiles://file://`, com nomes de ruas e bairros pelos glifos do
    `asset://` (sem erro no logcat);
  - GPS real com ±6–8 m e a seta centralizada;
  - arrastar solta o acompanhamento e o botão centralizar volta;
  - com o simulador OBD conectado, o Painel seguiu lendo.
- Dentro de casa o FusedLocationProvider entregou uma leitura a cada 5–8 s (sem GNSS, cai para a rede), e o
  indicador alterna entre "GPS ±8 m" e "GPS sem sinal". É o comportamento esperado: o limite de 5 s fica para
  medir no carro.

### Problemas encontrados
- Conflito `geolocator` × `wakelock_plus` (dbus), resolvido como descrito acima.
- `maplibre_gl` 0.26–0.28 exigem Java 21. Não havia JDK 21 na máquina.
- O MapLibre traz `.so` para x86_64 (33 MB). O release agora filtra `armeabi-v7a` e `arm64-v8a`
  (`app/android/app/build.gradle.kts`).
- Riverpod 3: `Override` não sai mais em `flutter_riverpod.dart`, vem de `flutter_riverpod/misc.dart`.
- **Pasta criada pelo `adb` fica invisível para o app**: `files/inbox/` criada pelo `adb shell mkdir` é do usuário
  `shell`, e o app recebe "Permission denied" (FUSE do Android 11+). Por isso a região vai direto para `files/`, que
  é do app.
- **`onCameraMoveStarted` não marca gesto** com a composição Flutter do Android: o arraste chegava como
  `programmatic`, o acompanhamento não soltava e a câmera voltava para a seta. O gesto agora é detectado por um
  `Listener` em volta do mapa, e a câmera não anima enquanto há dedo na tela.
- Indicadores de GPS e mapa cortados ("GPS …"): o `Spacer` com `Flexible` dava um terço da largura para cada um.
  Agora ficam num `Wrap`.

### Pendências
- **Teste em movimento** (carro): câmera com rumo para cima, suavidade da animação a 1 Hz e estabilidade do rumo.
- Medir no carro a precisão e a estabilidade do rumo a 1 Hz (os limites de 25 m e 3 s são da especificação).
- O mapa da central do Android Auto não faz parte da etapa.

### Próxima etapa recomendada
Etapa 2: Valhalla Mobile 0.6.4, ponte Pigeon `RoutingHostApi`, `routing.tar` de Bauru gerado com o `pyvalhalla`
3.9.1 e a primeira rota offline desenhada no mapa.

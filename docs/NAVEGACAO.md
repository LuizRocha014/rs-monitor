# Navegação offline — plano de implementação

Plano para implementar a especificação "RS Monitor — Navegação Offline" (04/11/2026). Ele foi escrito depois de
analisar o repositório e verificar a compatibilidade das bibliotecas (seção 16 da especificação). Nenhum arquivo
do app foi alterado até agora.

---

## 1. O que a especificação supõe × o que existe no repositório

| Especificação | Repositório real | Decisão |
|---|---|---|
| Gerenciamento de estado **GetX** | **Riverpod 3** (`app/lib/app/providers.dart`) | Usar Riverpod. A própria especificação manda não trocar tecnologias existentes. |
| `lib/modules/<x>_module/{data,domain,presentation}` | Workspace com pacotes Dart puros (`packages/obd_core`, `packages/rs_data`) e o app com `features/`, `platform/` e `app/` | Seguir o padrão do repositório (detalhes na seção 3). |
| `radar_module` com **API REST existente** | **Não existe.** Só o protótipo web `prototypes/mapa-radares`, que lê o GeoJSON do Pardal direto do GitHub | Criar o repositório de radares na etapa 5, com a mesma fonte do protótipo e cache local. |
| "Cliente HTTP já utilizado pelo projeto" | Não há: o OBD usa socket e Bluetooth | Usar o `HttpClient` do `dart:io`, sem pacote novo. Ele basta para download com progresso e retomada. |
| `obd_module` / `dashboard_module` | `packages/obd_core` + `features/dashboard`, `telemetry` | Ficam intocados. A navegação só lê `snapshotProvider`. |
| Drift + SQLite | `packages/rs_data`, schema v1 | Adicionar tabelas e subir para o schema v2 com migração. |
| MethodChannel ou Pigeon | Pigeon 27 (`app/pigeons/bridge.dart`) | Pigeon, no mesmo arquivo e com o mesmo `BridgeError`. |
| Permissão de localização | `ACCESS_FINE_LOCATION` com `maxSdkVersion="30"` (só para o scan Bluetooth antigo) | Tirar o limite: o GPS precisa da permissão em qualquer versão. |

## 2. Compatibilidade verificada

Ambiente: Flutter 3.44.2 / Dart 3.12, AGP 9.0.1, Gradle 9.1, Kotlin 2.3.20, compileSdk 36, NDK 28.2,
minSdk 26, JDK 17 (`C:\DEV\tools\utilitarios\jdk-17`).

| Componente | Versão | Resultado |
|---|---|---|
| `maplibre_gl` | 0.28.0 (pub.dev, publicado em 03/11/2026) | Exige Flutter ≥ 3.44 e Dart ≥ 3.12 (ok), minSdk 24 (ok). Usa MapLibre Android 13.7.1. **Compila com Java 21**: o 0.26 e o 0.27 também exigem. **Bloqueio: precisa instalar o JDK 21.** O AGP 9 e o Gradle 9.1 rodam com ele. |
| PMTiles local | MapLibre Android ≥ 11.7 | Suportado com `pmtiles://file://<caminho absoluto>`. Arquivo dentro de `assets/` **não** funciona (falta leitura por faixa): o pacote precisa estar em `filesDir`. |
| Valhalla Mobile | `io.github.rallista:valhalla-mobile:0.6.4` (Maven Central, 06/10/2026) | AAR de 10 MB com `.so` para arm64-v8a, armeabi-v7a, x86 e x86_64. minSdk 24, MIT. Usa Valhalla **3.9.1**. Vem pré-compilado, então o NDK do app não importa. Dependências: Kotlin stdlib 2.2.10, core-ktx 1.13.1 (o mesmo do app) e Moshi 1.15. |
| API Kotlin do Valhalla | `Valhalla(configPath: String)`, `routeRaw(json): String`, `close()` | Recebe e devolve o JSON do Valhalla: o Kotlin fica fino e a conversão vai para Dart, onde pode ser testada. Não há integração Dart pronta, como a especificação previu. Sem suporte: `locate`, `isochrone`, `optimized_route`. |
| Gerar os tiles de rota no Windows | `pyvalhalla` 3.9.1 (PyPI, wheel `win_amd64`) | O wheel traz `valhalla_build_tiles.exe`, `valhalla_build_admins.exe`, `valhalla_build_config` e `valhalla_build_extract`. **Mesma versão do motor do celular (3.9.1)**, então o formato do grafo bate. Dispensa Docker e WSL, que não estão instalados. |
| Recortar o mapa visual | `go-pmtiles` 1.31.2 (binário Windows de 18 MB) | `pmtiles extract --bbox` lê só a região a partir do build diário do Protomaps (planeta de 139 GB, ODbL), por requisições de faixa. Não usa `tile.openstreetmap.org`. |
| GPS | `geolocator` 14.1.2 / `geolocator_android` 5.2.1 | Dart ≥ 3.5, ok. Usa `play-services-location`, a mesma dependência do MapLibre. |
| Dados OSM | Geofabrik `brazil/sudeste-latest.osm.pbf` | 863 MB. Não há recorte por estado. Máquina: 12 núcleos, 40 GB de RAM e 215 GB livres, o suficiente para gerar o Sudeste inteiro. |

Tamanho no APK: cerca de 7,5 MB do Valhalla mais cerca de 10 MB do MapLibre por ABI. O APK da central segue
universal (armv7 e arm64, porque as centrais costumam ser armv7). O x86 sai do release.

## 3. Onde cada parte fica

```text
packages/
  nav_core/                 NOVO — Dart puro, testável com `dart test`
    lib/src/geo.dart              GeoPoint, distância (haversine), projeção no segmento, rumo
    lib/src/polyline.dart         decodificação polyline6 (formato do Valhalla)
    lib/src/route.dart            RouteResult, RouteProgress (distância e tempo restantes)
    lib/src/location.dart         VehicleLocation + LocationFilter (precisão, idade, salto impossível)
    lib/src/deviation.dart        RouteDeviationService (40 m × 3 leituras, precisão ≤ 25 m)
    lib/src/routing.dart          OfflineRoutingService (contrato) + ValhallaJson (requisição/resposta)
    lib/src/regions.dart          OfflineRegion, manifesto, validação (bbox, versão, sha256)
    lib/src/radars.dart           Radar, casamento com a rota (algoritmo do protótipo) e próximo radar
    lib/src/navigation.dart       NavigationController: rota ativa, recálculo único, estados
  rs_data/                  + SavedRoutes, OfflineRegions, NavigationSessions, Radars (schema v2)
  obd_core/                 sem mudança

app/lib/
  features/navigation/      NOVO — tela de navegação, planejamento e lista de rotas salvas
  features/offline_maps/    NOVO — regiões: lista, download, progresso, remoção, integridade
  features/map/             NOVO — widget do MapLibre: estilo, câmera, rota, radares e posição
  platform/geolocator_location_service.dart   NOVO — implementa LocationService com o geolocator
  platform/valhalla_routing_service.dart      NOVO — implementa OfflineRoutingService pela ponte Pigeon
  app/providers.dart        + providers de navegação, regiões e radares

app/android/.../routing/ValhallaBridge.kt    NOVO — RoutingHostApi, uma thread só para o motor
app/pigeons/bridge.dart                      + RoutingHostApi, RoutingReply

tools/offline_maps/         NOVO — gera os pacotes no PC (seção 5)
```

Por que um pacote `nav_core` em vez de `navigation_module/domain`: é o padrão que o `obd_core` já usa. O domínio
fica em Dart puro, sem Flutter, sem MapLibre e sem geolocator, e os testes unitários exigidos (seção 13.1)
rodam sem celular. "Não acoplar o domínio ao MapLibre" vira uma regra que o compilador garante: o pacote nem
depende dele.

## 4. Decisões técnicas

1. **A ponte devolve o JSON cru e o Dart converte.** O Kotlin chama `routeRaw` numa thread dedicada e devolve
   `RoutingReply{ok, code, message, json}`. A conversão (polyline6 → `List<GeoPoint>`, `summary.length` → metros,
   `summary.time` → segundos) fica em `nav_core`, com teste sobre uma resposta real. Erros nativos viram códigos:
   `NO_REGION`, `ENGINE_INIT`, `CORRUPT_DATA`, `NO_ROUTE` e `INTERNAL`. Nenhuma exceção atravessa a ponte sem
   tratamento.
2. **Um pacote de região = mapa (`.pmtiles`) + rota (`.tar` do Valhalla) + `manifest.json`.** O manifesto traz
   nome, bbox, versões, tamanhos e sha256 de cada arquivo. A região só fica "instalada" quando os dois arquivos
   passam no sha256 e o motor carrega o tar (atende a seção 7.2).
3. **Uma região por vez no motor (v1).** Rotas que cruzam a borda entre duas regiões instaladas não são
   suportadas e o app avisa. Para Bauru, Campinas e São Paulo, a região "Estado de SP" resolve tudo.
4. **De onde o app baixa as regiões.** Não há backend. O manifesto mora numa URL configurável. Para começar, o PC
   serve a pasta `dist/regions` na rede local (`python -m http.server`), ou o arquivo vai pelo `adb push` durante o
   desenvolvimento. Depois, um Release do GitHub ou qualquer hospedagem de arquivos estáticos (pendência 1).
5. **Origem e destino.** A origem é o GPS (ou um toque longo no mapa). O destino vem de um toque longo no mapa ou
   de uma rota salva, e tudo isso funciona offline. Busca de endereço por texto precisa de internet (Nominatim,
   1 req/s) e entra como opcional, desligada sem rede.
6. **Estilo do mapa.** É o estilo escuro do Protomaps (`@protomaps/basemaps`, gerado uma vez com o Node que já
   está instalado), com as cores do RS Monitor. Fontes e sprites (OFL/CC0) vão nos assets do app. A atribuição
   "© OpenStreetMap · Protomaps" fica sempre visível (ODbL).
7. **GPS só com a tela da navegação aberta (v1).** O app já segura a tela acesa (wakelock). Seguir com a tela
   desligada exigiria o tipo `location` no serviço em primeiro plano e a permissão de localização em segundo
   plano. Fica fora da v1, como a especificação permite (pendência 3).
8. **Velocidade do GPS e da ECU separadas.** `VehicleLocation.speedMps` e `VehicleSnapshot` não se misturam. A
   tela mostra as duas com rótulo.
9. **Rota ativa recuperável.** A `NavigationSession` com status `ACTIVE` e a rota (`SavedRoute`) ficam no drift.
   Ao abrir, o app oferece retomar. Não usamos o `active_route.json`, porque o banco já cobre isso de forma
   atômica.
10. **Sem duplicar o protótipo.** O casamento de radares com a rota sai de `prototypes/mapa-radares/index.html`:
    40 m da linha, sentido ±60° quando a fonte informa e duplicados a menos de 30 m. Ele vai para
    `nav_core/radars.dart` com testes.

### Detecção de desvio (seção 6)

- Distância perpendicular ao trecho da rota mais próximo **à frente do último ponto casado**. Uma janela evita
  "pular" para uma rua paralela ou para a volta da mesma estrada.
- Uma leitura só conta se: precisão ≤ 25 m, idade ≤ 3 s, velocidade ≥ 2 m/s (parado, o GPS "anda" sozinho) e nada
  de salto impossível em relação à leitura anterior.
- O desvio é confirmado com 3 leituras seguidas a mais de 40 m. Voltar para menos de 40 m zera a contagem.
- Recálculo: um por vez, com espera mínima de 10 s entre tentativas e o destino original. A polyline só muda
  quando o motor confirma (seção 12).
- Todos os limites ficam em `DeviationConfig`, com valores padrão iguais aos da especificação.

## 5. Geração dos pacotes offline (no PC, sem Docker)

Os scripts ficam em `tools/offline_maps/` e rodam num ambiente Python isolado (`.venv`, com `pip install pyvalhalla==3.9.1`):

1. Baixar `sudeste-latest.osm.pbf` (Geofabrik, 863 MB; reutilizado entre as regiões).
2. `valhalla_build_config` → `valhalla_build_admins` → `valhalla_build_tiles`: grafo do Sudeste. Estimativa de
   30 a 60 min e 8 a 12 GB de RAM.
3. Recorte por região: o grafo do Valhalla é uma grade fixa (níveis de 4°, 1° e 0,25°). O script copia os tiles
   que tocam o bbox da região e roda `valhalla_build_extract` → `routing.tar`.
4. `pmtiles extract <build Protomaps do dia> map.pmtiles --bbox=... --maxzoom=14` (o z14 amplia bem até o z18).
5. Gerar `manifest.json` com sha256 e versões.

| Região | bbox | Uso |
|---|---|---|
| `bauru` | cerca de 50 × 50 km em volta de Bauru | Etapas 1–4: pequena e rápida de copiar |
| `sp` | Estado de São Paulo | Uso real (tamanho a medir na etapa 3; estimativa de 1 a 2 GB somando os dois) |

## 6. Etapas

Cada etapa termina com: compilação Android (`flutter build apk`), `dart test` e `flutter test`, o APK no celular
e a seção da etapa no `RS_MONITOR_NAVIGATION_IMPLEMENTATION.md` (o relatório da seção 16).

### Etapa 1 — MapLibre e GPS
- JDK 21 no `tools/run-android.ps1`; `maplibre_gl` e `geolocator`; permissão de localização sem `maxSdkVersion`.
- `nav_core`: `GeoPoint`, `VehicleLocation`, `LocationFilter`, distância e rumo, com testes.
- `GeolocatorLocationService` a 1 Hz. Tela **Mapa** (nova aba ou entrada no Painel) com o pacote `bauru` copiado
  por `adb push`, o marcador do veículo, a câmera seguindo com rumo, o botão centralizar e o indicador de GPS.
- Validação: compila, abre no celular e o marcador anda com o GPS real.

### Etapa 2 — Valhalla Mobile
- Dependência `valhalla-mobile:0.6.4`, `ValhallaBridge.kt`, `RoutingHostApi` (Pigeon) e `ValhallaRoutingService`.
- Gerar o `routing.tar` de `bauru`, calcular a primeira rota no aparelho e desenhar a polyline.
- Testes: conversão do JSON (unitário) e `integration_test` no celular (Flutter → Kotlin → Valhalla com o tar real,
  sem rede).

### Etapa 3 — Mapas offline
- Tabelas `OfflineRegions` (schema v2), gerenciador de regiões (lista, tamanho, download com progresso,
  cancelamento, retomada, sha256, remoção, versão incompatível) e tela **Regiões offline**.
- Scripts de `tools/offline_maps/` gerando `bauru` e `sp`.

### Etapa 4 — Acompanhamento e recálculo
- `SavedRoutes`, `NavigationSessions`, `RouteProgress`, `RouteDeviationService` e `NavigationController`, com
  estados: ativo, recalculando, recalculada, falha e região indisponível.
- Restaurar a rota ativa depois de fechar o app à força.
- Testes: desvio (pontos sintéticos sobre uma rota real), recálculo único e persistência em memória.

### Etapa 5 — Integração RS Monitor
- Radares: Pardal por UF no cache drift (atualiza ao iniciar a navegação, ao trocar de região ou com cache de
  mais de 7 dias, e só com rede), casamento com a rota, próximo radar e alerta visual.
- Cards do motor sobre o mapa (RPM, água, ar, MAP, da lista do Painel), velocidade GPS × ECU, distância e tempo
  restantes.
- Teste com o ELM327 e o GPS ao mesmo tempo: a taxa de leitura do OBD (tela Telemetria) não pode cair.
- O roteiro de campo da seção 13.3 fica no relatório para você executar no carro.

## 7. O que preciso de você antes de começar

Downloads e instalações (nada é instalado no sistema: tudo vai para `C:\DEV\tools` ou para a pasta do projeto):

| Item | Origem | Tamanho |
|---|---|---|
| JDK 21 (Temurin, zip) → `C:\DEV\tools\utilitarios\jdk-21` | adoptium.net | cerca de 190 MB |
| `pyvalhalla==3.9.1` num `.venv` em `tools/offline_maps` | PyPI | 22 MB |
| `go-pmtiles` 1.31.2 Windows x86_64 | GitHub protomaps/go-pmtiles | 18 MB |
| `sudeste-latest.osm.pbf` | download.geofabrik.de | 863 MB |
| Recorte do mapa (Bauru, depois SP) | build.protomaps.com (só as faixas da região) | dezenas de MB a cerca de 1 GB |
| Fontes e sprites do estilo | GitHub protomaps/basemaps-assets | cerca de 20 MB |

Decisões em aberto:
1. **Hospedagem das regiões**: rede local do PC por enquanto (recomendado) ou um Release do GitHub agora?
2. **Região de uso real**: o Estado de SP basta, ou o Sudeste inteiro?
3. **GPS com a tela desligada**: fica fora da v1?

## 8. Riscos

- **PMTiles + `file://` no Android** é suportado na documentação, mas é a primeira coisa validada na etapa 1.
  Alternativa: MBTiles (`mbtiles://`), também suportado.
- **Memória do Valhalla no celular** com o tar do Estado de SP: o motor mapeia o tar sem carregar tudo, mas a
  etapa 3 mede isso. Se pesar, divido em sub-regiões.
- **Android Auto**: o mapa no carro (superfície do `DashboardRenderer`) não faz parte desta especificação. Fica
  como evolução depois da etapa 5.
- **Pardal não é oficial**: os limites e a posição dos radares podem estar desatualizados. A tela mostra a data
  do build do catálogo.

# RS Monitor

Painel de instrumentos e diagnóstico OBD-II para o Sandero RS (F4R), lendo a ECU por um ELM327.
Flutter para o app inteiro; Kotlin só no que o Android exige (Bluetooth Classic, serviço em primeiro plano,
motor Flutter único e Android Auto). Plano completo em [docs/ARQUITETURA.md](docs/ARQUITETURA.md).

Versão atual: **0.11.5+27** (Android). Projeto pessoal, sem vínculo com a Renault.

![Painel no Android Auto](docs/prints/aa-painel.png)

## O que já faz

- **Painel, Telemetria, Diagnóstico e Performance** (0–100, 60–120 e 0–400 m) com dados da ECU. Só lê os códigos de
  falha, não apaga.
- Conexão por Bluetooth Classic, BLE, Wi-Fi ou simulador interno.
- **Mapa e rota offline** (MapLibre + Valhalla), com regiões baixáveis e busca de endereço.
- **Android Auto** com as mesmas seções, validado no simulador de central (DHU).

## Requisitos

- Flutter com Dart 3.12 ou mais novo e o Android SDK.
- **JDK 21**: ajuste o `org.gradle.java.home` em `app/android/gradle.properties` para o caminho da sua máquina.
- Windows com PowerShell para os scripts de `tools/`. Eles têm caminhos em `C:\DEV`: ajuste se o seu for outro.

```bash
git clone https://github.com/LuizRocha014/rs-monitor.git
cd rs-monitor
flutter pub get
```

APKs e regiões de mapa (`dist/`) não ficam no repositório: são gerados localmente.

## Estrutura

```
app/                    App Flutter (telas, serviços, ponte Pigeon) + android/ (Kotlin)
  pigeons/bridge.dart   Fonte da ponte Dart ↔ Kotlin
packages/obd_core/      Dart puro: ELM327, PIDs, falhas, agendador, performance, simulador, transportes Wi-Fi/replay
packages/nav_core/      Dart puro: rotas, regiões offline, busca de endereço, suavização da posição
packages/rs_data/       Banco local (drift)
tools/elm_sim/          Simulador de ELM327 por TCP
tools/offline_maps/     Gera, serve e envia as regiões de mapa offline
tools/run-android.ps1   Roda no celular com o ambiente certo
tools/run-dhu.ps1       Abre o simulador de central do Android Auto
prototypes/             Protótipo web do mapa com radares
docs/                   Arquitetura, navegação e prints
```

Diferença em relação ao plano: os transportes em Dart puro (Wi-Fi, simulado, replay) ficaram no `obd_core`
(o simulador por TCP usa o mesmo emulador); BLE e Bluetooth Classic ficaram em `app/lib/platform`.

## Rodar no celular

```bash
powershell -ExecutionPolicy Bypass -File tools\run-android.ps1
```

Com mais de um aparelho: `-Device <serial>` (veja `adb devices`). O script ajusta o `JAVA_HOME` e o `TEMP`
(o Gradle falha com "Unable to establish loopback connection" usando o caminho curto `LUIZ~1.LIM`).

Na primeira abertura o app conecta sozinho no **Simulador interno**: dados de um ciclo de 60 s
(marcha lenta, arrancada 0–100 em ~8,6 s, cruzeiro, desaceleração) e os códigos P0340 e P0171.

## Conectar no carro

1. Ligue a ignição com o ELM327 na porta OBD.
2. Pareie o adaptador nas configurações de Bluetooth do Android (PIN 1234 ou 0000).
3. No app, toque no chip de conexão (ou em **CONECTAR**) → **Bluetooth** → escolha o adaptador. Ele conecta na hora.
4. Adaptador BLE: aba **BLE** → procurar. Adaptador Wi-Fi: aba **Wi-Fi**, `192.168.0.10:35000`.

Em **Conexão → Log bruto do adaptador** dá para exportar todo o tráfego AT/OBD. Esse arquivo
reproduz o carro nos testes (`ReplayTransport`).

## Simulador por TCP (sem o carro, a partir do PC)

```bash
cd tools/elm_sim && dart run elm_sim --latency 200
```

```bash
adb reverse tcp:35000 tcp:35000
```

No app: **Wi-Fi**, endereço `127.0.0.1`, porta `35000`. `--sem-ignicao` simula o carro desligado.

## Testes

```bash
cd packages/obd_core && dart test
```

```bash
cd packages/nav_core && dart test
```

```bash
cd packages/rs_data && flutter test
```

```bash
cd app && flutter test
```

## Depois de mudar

- Ponte Dart ↔ Kotlin: `cd app && dart run pigeon --input pigeons/bridge.dart`
- Tabelas do banco: `cd packages/rs_data && dart run build_runner build`

## Mapa (navegação offline, em construção)

Plano em [docs/NAVEGACAO.md](docs/NAVEGACAO.md); andamento em
[RS_MONITOR_NAVIGATION_IMPLEMENTATION.md](RS_MONITOR_NAVIGATION_IMPLEMENTATION.md). A aba **Mapa** desenha um
mapa vetorial offline (PMTiles do Protomaps) com a posição do GPS do celular. O GPS só fica ligado com a aba aberta.

Para instalar a região de teste (Bauru, 3,6 MB) no celular, gere a região antes (abaixo) e abra o app uma vez:

```bash
powershell -ExecutionPolicy Bypass -File tools\offline_maps\push-region.ps1 -Region bauru
```

Para gerar (ou atualizar) uma região — mapa, rota do Valhalla e manifesto — em `dist/regions/<id>`:

```bash
tools\offline_maps\.venv\Scripts\python -I tools\offline_maps\build_region.py bauru
```

Precisa do `sudeste-latest.osm.pbf` (Geofabrik) em `C:\DEV\cache\osm` e do `pyvalhalla==3.9.1` no `.venv`. O grafo
do Sudeste fica em cache (`C:\DEV\cache\valhalla\sudeste`, ~13 min na primeira vez). Regiões em
`tools/offline_maps/regions.json`. No mapa, use **Para onde?** (busca de endereço no Nominatim: precisa de internet; recentes e coordenadas
funcionam offline) ou **toque e segure** para traçar a rota offline.

Teste de integração no aparelho (Flutter → Kotlin → Valhalla). O `--no-uninstall` evita apagar os dados do app:

```bash
cd app && flutter test integration_test/routing_test.dart -d <serial> --no-uninstall
```

O `maplibre_gl` compila com **Java 21**: `app/android/gradle.properties` fixa o `org.gradle.java.home` no JDK 21
só para este projeto (o `flutter config --jdk-dir` global continua no 17).

## Android Auto

O Android Auto 17.x **não lista no carro** apps de template (Car App Library) instalados fora da
Play Store, nem com "Fontes desconhecidas". Para ver o app funcionando, use o simulador de central
do Google (Desktop Head Unit, `extras;google;auto` do SDK), que é o modo desenvolvedor:

1. No celular: Android Auto → ⋮ → **Iniciar servidor da unidade principal**. Desconecte do carro antes.
2. No PC, com o celular no USB:

```bash
powershell -ExecutionPolicy Bypass -File tools\run-dhu.ps1
```

3. Autorize no celular ("Este é seu Android Auto" → Continuar), abra a grade de apps no DHU e toque em **RS Monitor**.

No carro o app tem as mesmas seções do celular, desenhadas na superfície do Android Auto (o app se declara
de navegação para ganhar essa superfície): **Painel**, **Telemetria**, **Diagnóstico**, **Performance** e
**Conexão** (simulador, adaptador salvo, desconectar). Toque na tela para mostrar os botões (Menu + a ação da
página); eles somem sozinhos depois de alguns segundos. Os cards seguem os sensores escolhidos no celular
(ícone de ajuste no Painel). Prints em `docs/prints/aa-*.png`.

Para aparecer no carro de verdade, o caminho é a Play Console (teste interno). A versão "app de mídia"
(`RsMediaService`, capa com conta-giros) continua no código, desligada no manifesto.

## Ícone

`app/assets/icon/rs_monitor_icon.svg` é a referência; o ícone do Android é adaptativo em vetor
(`android/app/src/main/res/drawable/ic_launcher_*.xml`), com camada monocromática para o ícone temático.

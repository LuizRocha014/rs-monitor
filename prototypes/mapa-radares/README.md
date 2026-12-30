# Protótipo: mapa com rota, radares e motor

Página única (HTML + Leaflet) para validar a ideia antes de levar para o app.

```bash
cd prototypes/mapa-radares && python -m http.server 8765 --bind 127.0.0.1
```

Abra http://127.0.0.1:8765/ — origem/destino, **Traçar rota**, **Simular viagem** (pausar e ×5/×20/×60).

## De onde vem cada coisa (tudo gratuito, sem chave)

| Dado | Fonte | Observação |
|---|---|---|
| Radares | [Pardal](https://github.com/Murkiriel/pardal) — `estados/<UF>/radares.geojson` (raw do GitHub, CORS liberado) | Junta DNIT/PNCV, ANTT, DER-SP, CET, Inmetro e OSM. ODbL: citar a fonte. Regerado periodicamente (`catalogo.json` → `built_at`). Não é oficial. |
| Rota | OSRM (`router.project-osrm.org`) | Servidor de demonstração: para o app, usar instância própria ou OpenRouteService/GraphHopper. |
| Busca de endereço | Nominatim (OSM) | Máx. 1 requisição/s e identificação do app; para o app, Photon ou instância própria. |
| Mapa | Tiles padrão do OpenStreetMap, escurecidos por filtro CSS | Política de uso do OSM não permite uso pesado: no app, usar MapTiler/Stadia (camada grátis) ou tiles offline. |
| Motor | Simulado (mesmo modelo de marchas do simulador do app) | No app vem do ELM327. |

## Como os radares "da rota" são escolhidos

1. Carrega os estados cujo retângulo (bbox do `catalogo.json`) cruza a rota.
2. Fica com os radares a até 40 m da linha da rota.
3. Se a fonte informa o sentido fiscalizado (`direction_deg`), descarta o que fiscaliza o sentido contrário (±60°).
4. Ordena pela distância desde a saída e junta duplicados da mesma câmera (fontes diferentes a < 30 m).

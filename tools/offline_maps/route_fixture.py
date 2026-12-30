"""Calcula uma rota no PC com o routing.tar de uma região (mesmo Valhalla 3.9.1 do celular).

Serve para validar o pacote antes de mandar para o aparelho e para gerar o exemplo real usado no teste do nav_core:

    tools\\offline_maps\\.venv\\Scripts\\python -I tools\\offline_maps\\route_fixture.py bauru
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

from valhalla import Actor, get_config

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent.parent

# Centro de Bauru (Praça Rui Barbosa) → Unesp. Os mesmos pontos do teste em packages/nav_core/test/routing_test.dart.
ORIGIN = (-22.3246, -49.0731)
DESTINATION = (-22.3497, -49.0303)


def main() -> None:
    # Saída redirecionada no Windows usa cp1252 e quebra nos acentos e setas.
    sys.stdout.reconfigure(encoding="utf-8")
    region = sys.argv[1] if len(sys.argv) > 1 else "bauru"
    tar = PROJECT / "dist" / "regions" / region / "routing.tar"
    if not tar.exists():
        raise SystemExit(f"Falta {tar}: rode build_region.py {region}")
    config = get_config(tile_extract=str(tar), tile_dir="", verbose=False)
    actor = Actor(config)
    request = {
        "locations": [
            {"lat": ORIGIN[0], "lon": ORIGIN[1], "type": "break"},
            {"lat": DESTINATION[0], "lon": DESTINATION[1], "type": "break"},
        ],
        "costing": "auto",
        "directions_type": "none",
        "units": "kilometers",
    }
    response = actor.route(json.dumps(request))
    data = json.loads(response) if isinstance(response, str) else response
    summary = data["trip"]["summary"]
    print(f"rota: {summary['length']:.2f} km, {summary['time'] / 60:.1f} min")
    out = PROJECT / "packages" / "nav_core" / "test" / "fixtures" / f"valhalla_route_{region}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
    print(f"exemplo salvo em {out}")


if __name__ == "__main__":
    main()

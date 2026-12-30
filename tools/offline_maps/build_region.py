"""Gera os pacotes offline do RS Monitor (mapa + rota + manifesto) para as regiões de regions.json.

Uso (do diretório do projeto, com o ambiente de tools/offline_maps/.venv):

    tools\\offline_maps\\.venv\\Scripts\\python -I tools\\offline_maps\\build_region.py bauru [--rebuild-graph]

Passos:
  1. Grafo do Valhalla da fonte OSM da região (ex.: Sudeste, Geofabrik), em C:\\DEV\\cache\\valhalla\\<fonte>.
     Fica em cache e é reaproveitado pelas regiões da mesma fonte; --rebuild-graph refaz.
  2. routing.tar: só os tiles do grafo que tocam o retângulo da região (valhalla_build_extract --bbox).
  3. map.pmtiles: recorte do build diário do Protomaps (pmtiles extract), se ainda não existir.
  4. manifest.json com tamanhos, sha256 e versões.

Saída: dist/regions/<id>/{map.pmtiles, routing.tar, manifest.json}.
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
import subprocess
import sys
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent.parent
VENV_SCRIPTS = HERE / ".venv" / "Scripts"
# Os .exe do pyvalhalla chamados direto: o atalho em Scripts/ procura o programa no PATH e falha no Windows
# ("Can't find executable"). As DLLs vêm em pyvalhalla.libs.
VALHALLA_SITE = HERE / ".venv" / "Lib" / "site-packages"
VALHALLA_BIN = VALHALLA_SITE / "valhalla" / "bin"
VALHALLA_ENV = dict(os.environ, PATH=str(VALHALLA_SITE / "pyvalhalla.libs") + os.pathsep + os.environ.get("PATH", ""))
CACHE = Path(r"C:\DEV\cache")
PMTILES = Path(r"C:\DEV\tools\utilitarios\pmtiles\pmtiles.exe")

# Versão do motor no celular (valhalla-mobile 0.6.4 usa Valhalla 3.9.1). O pacote guarda isso no manifesto.
VALHALLA_VERSION = "3.9.1"
MANIFEST_FORMAT = 1


def run(cmd: list[str], **kw) -> None:
    print("  $", " ".join(str(c) for c in cmd), flush=True)
    subprocess.run([str(c) for c in cmd], check=True, **kw)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def build_graph(source: dict, rebuild: bool) -> Path:
    """Gera (ou reaproveita) o diretório de tiles do Valhalla para a fonte OSM."""
    work = CACHE / "valhalla" / source["id"]
    tiles = work / "tiles"
    done = work / "tiles.done"
    pbf = CACHE / "osm" / Path(source["url"]).name
    if not pbf.exists():
        raise SystemExit(f"Falta {pbf}: baixe de {source['url']}")
    if done.exists() and not rebuild:
        print(f"[grafo] reaproveitando {tiles}")
        return work / "build.json"

    work.mkdir(parents=True, exist_ok=True)
    config = work / "build.json"
    # Admins (países/estados) geradas do próprio PBF: sem elas o "enhance" do valhalla_build_tiles 3.9.1 aborta no
    # Windows (0xC0000409). Fuso horário fica de fora: o roteamento não usa horário.
    out = subprocess.run(
        [
            str(VENV_SCRIPTS / "valhalla_build_config.exe"),
            "--mjolnir-tile-dir", str(tiles),
            "--mjolnir-tile-extract", str(work / "unused.tar"),
            "--mjolnir-admin", str(work / "admins.sqlite"),
            "--mjolnir-timezone", "",
            "--mjolnir-concurrency", str(max(1, (os.cpu_count() or 4) - 2)),
        ],
        check=True, capture_output=True, text=True,
    ).stdout
    config.write_text(out, encoding="utf-8")
    admins = work / "admins.sqlite"
    if not admins.exists() or rebuild:
        print(f"[admins] {pbf.name} → {admins}")
        run([VALHALLA_BIN / "valhalla_build_admins.exe", "-c", config, pbf], env=VALHALLA_ENV)
    print(f"[grafo] {pbf.name} → {tiles} (demora: dezenas de minutos para o Sudeste)")
    run([VALHALLA_BIN / "valhalla_build_tiles.exe", "-c", config, pbf], env=VALHALLA_ENV)
    done.write_text(dt.datetime.now(dt.timezone.utc).isoformat(), encoding="utf-8")
    return config


def build_routing(region: dict, config: Path, out_dir: Path) -> Path:
    w, s, e, n = region["bbox"]
    tar = out_dir / "routing.tar"
    cfg = json.loads(config.read_text(encoding="utf-8"))
    cfg["mjolnir"]["tile_extract"] = str(tar)
    run([
        VENV_SCRIPTS / "valhalla_build_extract.exe",
        "-i", json.dumps(cfg),
        "--bbox", f"{w},{s},{e},{n}",
        "--overwrite",
    ])
    return tar


def build_map(region: dict, out_dir: Path, protomaps_build: str | None) -> Path:
    target = out_dir / "map.pmtiles"
    if target.exists():
        print(f"[mapa] reaproveitando {target}")
        return target
    build = protomaps_build or latest_protomaps_build()
    w, s, e, n = region["bbox"]
    run([
        PMTILES, "extract", f"https://build.protomaps.com/{build}", target,
        f"--bbox={w},{s},{e},{n}", f"--maxzoom={region.get('maxzoom', 15)}",
    ])
    return target


def latest_protomaps_build() -> str:
    # Sem User-Agent próprio o servidor responde 403 ao urllib.
    req = urllib.request.Request("https://build-metadata.protomaps.dev/builds.json", headers={"User-Agent": "rs-monitor-offline-maps/1.0"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)[-1]["key"]


def main() -> None:
    # Saída redirecionada no Windows usa cp1252 e quebra nos acentos e setas.
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("region")
    parser.add_argument("--rebuild-graph", action="store_true")
    parser.add_argument("--protomaps-build", help="ex.: 20261104.pmtiles (padrão: o mais recente)")
    parser.add_argument("--catalog-only", action="store_true", help="só regera o catalog.json")
    args = parser.parse_args()
    if args.catalog_only:
        write_catalog(PROJECT / "dist" / "regions")
        return

    catalog = json.loads((HERE / "regions.json").read_text(encoding="utf-8"))
    region = next((r for r in catalog["regions"] if r["id"] == args.region), None)
    if region is None:
        raise SystemExit(f"Região desconhecida: {args.region}. Veja tools/offline_maps/regions.json")
    source = catalog["sources"][region["source"]]
    source["id"] = region["source"]

    out_dir = PROJECT / "dist" / "regions" / region["id"]
    out_dir.mkdir(parents=True, exist_ok=True)

    config = build_graph(source, args.rebuild_graph)
    tar = build_routing(region, config, out_dir)
    pmtiles = build_map(region, out_dir, args.protomaps_build)

    w, s, e, n = region["bbox"]
    manifest = {
        "format": MANIFEST_FORMAT,
        "id": region["id"],
        "name": region["name"],
        "bounds": {"west": w, "south": s, "east": e, "north": n},
        "builtAt": dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat(),
        "map": {"file": pmtiles.name, "bytes": pmtiles.stat().st_size, "sha256": sha256(pmtiles), "schema": "protomaps-v4"},
        "routing": {
            "file": tar.name,
            "bytes": tar.stat().st_size,
            "sha256": sha256(tar),
            "engine": "valhalla",
            "engineVersion": VALHALLA_VERSION,
            "osmSource": source["url"],
        },
        "attribution": "© OpenStreetMap contributors (ODbL) · Protomaps",
    }
    (out_dir / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    mb = lambda p: p.stat().st_size / 1e6  # noqa: E731
    print(f"[ok] {out_dir}: mapa {mb(pmtiles):.1f} MB, rota {mb(tar):.1f} MB")
    write_catalog(out_dir.parent)


def write_catalog(regions_dir: Path) -> None:
    """catalog.json: o que o app lista em "Regiões offline". Caminhos relativos ao próprio catálogo."""
    entries = []
    for manifest_path in sorted(regions_dir.glob("*/manifest.json")):
        m = json.loads(manifest_path.read_text(encoding="utf-8"))
        entries.append({
            "id": m["id"],
            "name": m["name"],
            "bounds": m["bounds"],
            "builtAt": m["builtAt"],
            "bytes": m["map"]["bytes"] + m["routing"]["bytes"],
            "engineVersion": m["routing"]["engineVersion"],
            "manifest": f"{m['id']}/manifest.json",
        })
    catalog = {"format": MANIFEST_FORMAT, "generatedAt": dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat(),
               "regions": entries}
    (regions_dir / "catalog.json").write_text(json.dumps(catalog, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[catálogo] {len(entries)} região(ões) em {regions_dir / 'catalog.json'}")


if __name__ == "__main__":
    sys.exit(main())

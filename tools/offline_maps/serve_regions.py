"""Serve dist/regions para o app baixar as regiões (com Range, para o download continuar de onde parou).

    tools\\offline_maps\\.venv\\Scripts\\python -I tools\\offline_maps\\serve_regions.py [--port 8766]
    adb reverse tcp:8766 tcp:8766

No app: Regiões offline → catálogo http://127.0.0.1:8766/catalog.json (o padrão). Só escuta em 127.0.0.1.
"""

from __future__ import annotations

import argparse
import http.server
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent / "dist" / "regions"


class RangeHandler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def send_head(self):  # noqa: D401 - API do http.server
        path = Path(self.translate_path(self.path))
        if not path.is_file():
            return super().send_head()
        size = path.stat().st_size
        match = re.fullmatch(r"bytes=(\d+)-(\d*)", self.headers.get("Range", ""))
        if not match:
            self.send_response(200)
            self.send_header("Content-Length", str(size))
            self.send_header("Accept-Ranges", "bytes")
            self.send_header("Content-Type", self.guess_type(str(path)))
            self.end_headers()
            self._range = (0, size - 1)
            return path.open("rb")
        start = int(match.group(1))
        end = int(match.group(2)) if match.group(2) else size - 1
        if start >= size:
            self.send_response(416)
            self.send_header("Content-Range", f"bytes */{size}")
            self.end_headers()
            return None
        self.send_response(206)
        self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
        self.send_header("Content-Length", str(end - start + 1))
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("Content-Type", self.guess_type(str(path)))
        self.end_headers()
        f = path.open("rb")
        f.seek(start)
        self._range = (start, end)
        return f

    def copyfile(self, source, outputfile):
        start, end = getattr(self, "_range", (0, None))
        remaining = None if end is None else end - start + 1
        while remaining is None or remaining > 0:
            chunk = source.read(1 << 20 if remaining is None else min(1 << 20, remaining))
            if not chunk:
                break
            try:
                outputfile.write(chunk)
            except (ConnectionResetError, BrokenPipeError):
                return  # app cancelou ou perdeu a conexão
            if remaining is not None:
                remaining -= len(chunk)


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=8766)
    args = parser.parse_args()
    if not (ROOT / "catalog.json").exists():
        raise SystemExit(f"Falta {ROOT / 'catalog.json'}: rode build_region.py antes")
    os.chdir(ROOT)
    server = http.server.ThreadingHTTPServer(("127.0.0.1", args.port), RangeHandler)
    print(f"Servindo {ROOT} em http://127.0.0.1:{args.port}/catalog.json", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()

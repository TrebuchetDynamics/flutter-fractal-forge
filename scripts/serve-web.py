#!/usr/bin/env python3
"""Serve a local Flutter web bundle with its checked-in response policy."""
import argparse
from fnmatch import fnmatchcase
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit


def serve(root, port):
    rules = []
    for line in (root / '_headers').read_text().splitlines():
        if not line.strip() or line.startswith('#'):
            continue
        if line.startswith('/'):
            rules.append((line, []))
        else:
            name, value = line.strip().split(':', 1)
            rules[-1][1].append((name, value.strip()))

    class Handler(SimpleHTTPRequestHandler):
        def end_headers(self):
            for pattern, headers in rules:
                if fnmatchcase(urlsplit(self.path).path, pattern):
                    for name, value in headers:
                        self.send_header(name, value)
            super().end_headers()

    with ThreadingHTTPServer(('127.0.0.1', port), partial(Handler, directory=root)) as server:
        server.serve_forever()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', type=Path, default=Path('build/web'))
    parser.add_argument('--port', type=int, default=4173)
    args = parser.parse_args()
    serve(args.directory, args.port)

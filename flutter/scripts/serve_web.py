#!/usr/bin/env python3
"""Serve the current Flutter web build locally without cached app bundles."""
import argparse
import functools
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


class CurrentBuildHandler(SimpleHTTPRequestHandler):
    def send_head(self):
        # Return the current file even after a browser sends conditional headers.
        for header in ('If-Modified-Since', 'If-None-Match'):
            if header in self.headers:
                del self.headers[header]
        return super().send_head()

    def end_headers(self):
        self.send_header('Cache-Control', 'no-store, max-age=0')
        self.send_header('Pragma', 'no-cache')
        super().end_headers()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port', type=int, default=5183)
    args = parser.parse_args()
    build = Path(__file__).resolve().parents[1] / 'build' / 'web'
    if not (build / 'index.html').is_file():
        parser.error('Build the Dart website before starting the local server.')
    handler = functools.partial(CurrentBuildHandler, directory=str(build))
    server = ThreadingHTTPServer(('127.0.0.1', args.port), handler)
    print(f'Dietograms: http://localhost:{args.port}/', flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == '__main__':
    main()

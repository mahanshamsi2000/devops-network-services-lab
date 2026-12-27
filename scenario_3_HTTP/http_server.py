#!/usr/bin/env python3
"""
http_server.py - Simple HTTP server on port 8080 serving a static HTML page.

Design notes:
  * Files are served ONLY from the ./site directory (not the current directory),
    so nothing else (keys, .git, scripts) can be downloaded.
  * Path traversal ("/../") is blocked by resolving the path and checking that it
    stays inside site/.
  * /health returns 200, /crash raises an error on purpose so the 500 handling can
    be tested (Q3.2); unknown paths return 404.
  * Supports GET and HEAD.

Usage:  python3 http_server.py [--port 8080] [--host 127.0.0.1]
"""
import argparse
import http.server
import mimetypes
import socketserver
import sys
from pathlib import Path

SITE_DIR = (Path(__file__).resolve().parent / "site").resolve()


class Handler(http.server.BaseHTTPRequestHandler):
    server_version = "LabHTTP/1.0"

    def do_GET(self):
        self._handle(send_body=True)

    def do_HEAD(self):
        self._handle(send_body=False)

    def _send(self, status, body, ctype="text/html; charset=utf-8", send_body=True):
        self.send_response(status)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        if send_body:
            self.wfile.write(body)

    def _handle(self, send_body):
        path = self.path.split("?", 1)[0]
        try:
            if path == "/health":
                return self._send(200, b"ok\n", "text/plain", send_body)
            if path == "/crash":
                raise RuntimeError("deliberate failure for testing")
            rel = "index.html" if path == "/" else path.lstrip("/")
            target = (SITE_DIR / rel).resolve()
            if SITE_DIR not in target.parents and target != SITE_DIR:
                return self._send(403, b"<h1>403 Forbidden</h1>\n", send_body=send_body)
            if not target.is_file():
                return self._send(404, b"<h1>404 Not Found</h1>\n", send_body=send_body)
            ctype = mimetypes.guess_type(str(target))[0] or "application/octet-stream"
            if ctype.startswith("text/"):
                ctype += "; charset=utf-8"
            return self._send(200, target.read_bytes(), ctype, send_body)
        except Exception as exc:  # noqa: BLE001 - any failure is a server error
            self.log_error("internal error: %s", exc)
            return self._send(500, b"<h1>500 Internal Server Error</h1>\n", send_body=send_body)


def main():
    p = argparse.ArgumentParser(description="Simple static HTTP server")
    p.add_argument("--host", default="127.0.0.1")
    p.add_argument("--port", type=int, default=8080)
    args = p.parse_args()
    if not (SITE_DIR / "index.html").is_file():
        sys.exit(f"ERROR: {SITE_DIR}/index.html not found")
    socketserver.TCPServer.allow_reuse_address = True
    with socketserver.TCPServer((args.host, args.port), Handler) as httpd:
        print(f"Server at http://{args.host}:{args.port} (serving {SITE_DIR}, Ctrl+C to stop)")
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            print("\nShutting down.")


if __name__ == "__main__":
    main()

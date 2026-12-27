#!/usr/bin/env python3
"""
https_server.py - Minimal HTTPS server using the standard library only.

Uses the self-signed certificate from Q1.1 and listens on localhost:8443.

Design notes:
  * ssl.SSLContext is used instead of the deprecated ssl.wrap_socket()
    (removed in Python 3.12).
  * TLS 1.2 is the minimum accepted version.
  * A custom handler is used instead of SimpleHTTPRequestHandler on purpose:
    SimpleHTTPRequestHandler publishes the current directory, which would
    expose certs/myapp.key to every client.

Usage:
  python3 https_server.py [--host HOST] [--port PORT] [--cert FILE] [--key FILE]
"""
import argparse
import http.server
import ssl
import sys
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent


class Handler(http.server.BaseHTTPRequestHandler):
    server_version = "LabHTTPS/1.0"

    def do_GET(self):
        self._respond(send_body=True)

    def do_HEAD(self):
        # Same status and headers as GET, but no body (RFC 9110).
        self._respond(send_body=False)

    def _respond(self, send_body):
        # self.connection is the SSLSocket, so we can report TLS details.
        tls_version = self.connection.version()
        cipher = self.connection.cipher()[0]
        if self.path == "/":
            body = (
                "<html><body><h1>HTTPS is working</h1>"
                f"<p>TLS version: {tls_version}</p>"
                f"<p>Cipher: {cipher}</p></body></html>\n"
            )
            ctype, status = "text/html; charset=utf-8", 200
        elif self.path == "/health":
            body, ctype, status = "ok\n", "text/plain", 200
        else:
            body, ctype, status = "404 not found\n", "text/plain", 404
        data = body.encode()
        self.send_response(status)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Strict-Transport-Security", "max-age=31536000")
        self.end_headers()
        if send_body:
            self.wfile.write(data)


def parse_args():
    p = argparse.ArgumentParser(description="Minimal HTTPS server (TLS >= 1.2)")
    p.add_argument("--host", default="localhost")
    p.add_argument("--port", type=int, default=8443)
    p.add_argument("--cert", default=str(BASE_DIR / "certs" / "myapp.crt"))
    p.add_argument("--key", default=str(BASE_DIR / "certs" / "myapp.key"))
    return p.parse_args()


def main():
    args = parse_args()
    for f in (args.cert, args.key):
        if not Path(f).is_file():
            sys.exit(f"ERROR: file not found: {f} (run Q1.1 first)")

    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.minimum_version = ssl.TLSVersion.TLSv1_2
    context.load_cert_chain(certfile=args.cert, keyfile=args.key)

    httpd = http.server.HTTPServer((args.host, args.port), Handler)
    httpd.socket = context.wrap_socket(httpd.socket, server_side=True)

    print(f"Server running on https://{args.host}:{args.port} (Ctrl+C to stop)")
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        print("\nShutting down.")
    finally:
        httpd.server_close()


if __name__ == "__main__":
    main()

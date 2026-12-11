# -*- coding: utf-8 -*-
"""
Local zero-dependency static server for 3D Digital Twin.
Always sends explicit UTF-8 Content-Type headers to prevent garbled Chinese on any browser.
"""
import functools
import http.server
import os
import socket
import socketserver
import sys
import threading
import webbrowser

ROOT = os.path.dirname(os.path.abspath(__file__))


class ReusableTCPServer(socketserver.ThreadingTCPServer):
    allow_reuse_address = True


class UTF8NoCacheHandler(http.server.SimpleHTTPRequestHandler):
    def guess_type(self, path):
        ext = os.path.splitext(path)[1].lower()
        explicit = {
            ".html": "text/html; charset=utf-8",
            ".htm":  "text/html; charset=utf-8",
            ".js":   "application/javascript; charset=utf-8",
            ".mjs":  "application/javascript; charset=utf-8",
            ".css":  "text/css; charset=utf-8",
            ".json": "application/json; charset=utf-8",
            ".glb":  "model/gltf-binary",
            ".gltf": "model/gltf+json",
            ".svg":  "image/svg+xml",
            ".png":  "image/png",
            ".jpg":  "image/jpeg",
            ".ico":  "image/x-icon",
            ".wasm": "application/wasm",
        }
        if ext in explicit:
            return explicit[ext]
        return super().guess_type(path)

    def end_headers(self):
        clean = self.path.split("?", 1)[0].lower()
        if clean.endswith(".html") or clean == "/" or clean.endswith(".json"):
            self.send_header("Cache-Control", "no-store, no-cache, must-revalidate, max-age=0")
        super().end_headers()


def find_free_port(preferred=8765):
    for p in [preferred, 8766, 8767, 8780, 0]:
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
            try:
                s.bind(("127.0.0.1", p))
                return s.getsockname()[1]
            except OSError:
                continue
    return 0


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else find_free_port(8765)
    no_open = "--no-open" in sys.argv
    handler = functools.partial(UTF8NoCacheHandler, directory=ROOT)

    url = f"http://127.0.0.1:{port}/index.html"
    print("=======================================================")
    print(f"  3D Digital Twin Server Ready: {url}")
    print("  Keep this window open during demo; close to stop.")
    print("=======================================================")

    if not no_open:
        threading.Timer(0.6, lambda: webbrowser.open(url)).start()

    with ReusableTCPServer(("127.0.0.1", port), handler) as httpd:
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()

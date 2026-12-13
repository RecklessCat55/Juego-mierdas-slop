#!/usr/bin/env python3
"""Sirve The Loopler en http://localhost:PORT (8080 por defecto) y abre el navegador.

Uso:  python3 servir.py            -> http://localhost:8080
      PORT=9000 python3 servir.py  -> http://localhost:9000
      HOST=0.0.0.0 python3 servir.py  (accesible desde la red local)
      NO_OPEN=1 python3 servir.py     (sin abrir navegador: servidores/preview)
"""
import http.server, socketserver, webbrowser, threading, os, sys

PORT = int(os.environ.get("PORT", 8080))
HOST = os.environ.get("HOST", "127.0.0.1")
os.chdir(os.path.dirname(os.path.abspath(__file__)))

class Handler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def end_headers(self):
        # sin caché: al recompilar el HTML, basta con recargar la pestaña
        self.send_header("Cache-Control", "no-store, max-age=0")
        self.send_header("Access-Control-Allow-Origin", "*")
        super().end_headers()

class Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = True   # reinicios limpios, sin "Address already in use"
    daemon_threads = True

def open_browser():
    try:
        webbrowser.open("http://localhost:%d/" % PORT)
    except Exception:
        pass

if __name__ == "__main__":
    try:
        httpd = Server((HOST, PORT), Handler)
    except OSError:
        print("El puerto %d esta ocupado. Prueba:  PORT=8090 python3 servir.py" % PORT)
        sys.exit(1)
    print("The Loopler en http://%s:%d/   (Ctrl+C para parar)" % (HOST, PORT))
    if os.environ.get("NO_OPEN") != "1":       # NO_OPEN=1 para servidores/preview
        threading.Timer(0.8, open_browser).start()
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        print("\nCerrado.")

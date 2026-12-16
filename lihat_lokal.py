"""Server lokal untuk melihat WebGIS dari folder ini (dipakai lihat_lokal.bat).
Sama seperti "python -m http.server", tetapi browser selalu diminta memuat file terbaru
(tanpa cache), sehingga perubahan js/css/data langsung terlihat."""
import http.server, functools, os, sys
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8000
class TanpaCache(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Cache-Control', 'no-store, must-revalidate')
        self.send_header('Expires', '0')
        super().end_headers()
    def log_message(self, *a):
        pass
os.chdir(os.path.dirname(os.path.abspath(__file__)))
srv = http.server.ThreadingHTTPServer(('127.0.0.1', PORT), TanpaCache)
print('WebGIS lokal: http://localhost:%d  (tutup jendela ini untuk berhenti)' % PORT)
srv.serve_forever()

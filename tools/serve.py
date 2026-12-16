# Throttled static server for the web build: .wasm and .pck at RATE bytes/s.
import http.server, os, sys, time, functools
RATE = float(sys.argv[3]) if len(sys.argv) > 3 else 4e6
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
    def copyfile(self, src, dst):
        slow = self.path.split('?')[0].endswith(('.wasm', '.pck'))
        while True:
            b = src.read(65536)
            if not b: break
            dst.write(b)
            if slow: time.sleep(len(b) / RATE)
H.extensions_map['.wasm'] = 'application/wasm'
http.server.ThreadingHTTPServer(('127.0.0.1', int(sys.argv[2])), functools.partial(H, directory=sys.argv[1])).serve_forever()

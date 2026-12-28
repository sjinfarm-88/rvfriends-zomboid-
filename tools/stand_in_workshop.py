import http.server
import json
import sys
import time
import urllib.parse
from pathlib import Path

ITEMS, PORT_FILE, LOG = map(Path, sys.argv[1:4])


class Question(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        asked = urllib.parse.parse_qs(self.rfile.read(int(self.headers['Content-Length'])).decode())
        known = json.loads(ITEMS.read_text(encoding='utf-8-sig'))
        ids = [asked[f'publishedfileids[{i}]'][0] for i in range(int(asked['itemcount'][0]))]
        details = [{'publishedfileid': i, 'result': 1, **known[i]} if i in known else {'publishedfileid': i, 'result': 9} for i in ids]
        body = json.dumps({'response': {'result': 1, 'resultcount': len(details), 'publishedfiledetails': details}}).encode()
        self.send_response(200)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)
        with LOG.open('a') as log:
            log.write(f'{time.time():.1f} {len(ids)}\n')


server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Question)
PORT_FILE.write_text(str(server.server_address[1]))
server.serve_forever()

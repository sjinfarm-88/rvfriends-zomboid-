"""A proxy with a bad connection to one host: python tools/bad_line.py PORT_FILE HOST FAILURES

It refuses the first FAILURES connections to HOST, then passes everything on. The port it took goes into PORT_FILE.
"""
import socket
import socketserver
import sys
import threading
from pathlib import Path

port_file, host, failures = Path(sys.argv[1]), sys.argv[2], int(sys.argv[3])
counting = threading.Lock()


def refuses(asked_host):
    global failures
    with counting:
        if asked_host != host or failures == 0:
            return False
        failures -= 1
        return True


def pass_on(source, target):
    try:
        while data := source.recv(65536):
            target.sendall(data)
        target.shutdown(socket.SHUT_WR)
    except OSError:
        pass


class Connection(socketserver.StreamRequestHandler):
    def handle(self):
        method, address, _ = self.rfile.readline().decode('latin-1').split(' ', 2)
        while self.rfile.readline().strip():
            pass
        asked_host, _, port = address.partition(':')
        if method != 'CONNECT' or refuses(asked_host):
            self.wfile.write(b'HTTP/1.1 503 Bad line\r\nContent-Length: 0\r\nConnection: close\r\n\r\n')
            return
        with socket.create_connection((asked_host, int(port)), timeout=30) as far:
            far.settimeout(None)
            self.wfile.write(b'HTTP/1.1 200 Connected\r\n\r\n')
            back = threading.Thread(target=pass_on, args=(far, self.connection))
            back.start()
            pass_on(self.connection, far)
            back.join()


class Proxy(socketserver.ThreadingTCPServer):
    daemon_threads = True


with Proxy(('127.0.0.1', 0), Connection) as proxy:
    port_file.write_text(str(proxy.server_address[1]))
    proxy.serve_forever()

"""A proxy that refuses the first FAILURES connections to HOST, or cuts them after CUT_AFTER bytes, and writes its port into PORT_FILE.
python tools/bad_line.py PORT_FILE HOST FAILURES [CUT_AFTER]"""
import socket
import socketserver
import sys
import threading
from pathlib import Path

port_file, host, failures = Path(sys.argv[1]), sys.argv[2], int(sys.argv[3])
cut_after = int(sys.argv[4]) if len(sys.argv) > 4 else 0
counting = threading.Lock()


def fails(asked_host):
    global failures
    with counting:
        if asked_host != host or failures == 0:
            return False
        failures -= 1
        return True


def pass_on(source, target, most=0):
    passed = 0
    try:
        while data := source.recv(65536):
            target.sendall(data)
            passed += len(data)
            if most and passed >= most:
                source.shutdown(socket.SHUT_RDWR)
                target.shutdown(socket.SHUT_RDWR)
                return
        target.shutdown(socket.SHUT_WR)
    except OSError:
        pass


class Connection(socketserver.StreamRequestHandler):
    def handle(self):
        method, address, _ = self.rfile.readline().decode('latin-1').split(' ', 2)
        while self.rfile.readline().strip():
            pass
        asked_host, _, port = address.partition(':')
        failing = fails(asked_host)
        if method != 'CONNECT' or failing and not cut_after:
            self.wfile.write(b'HTTP/1.1 503 Bad line\r\nContent-Length: 0\r\nConnection: close\r\n\r\n')
            return
        with socket.create_connection((asked_host, int(port)), timeout=30) as far:
            far.settimeout(None)
            self.wfile.write(b'HTTP/1.1 200 Connected\r\n\r\n')
            back = threading.Thread(target=pass_on, args=(far, self.connection, cut_after if failing else 0))
            back.start()
            pass_on(self.connection, far)
            back.join()


class Proxy(socketserver.ThreadingTCPServer):
    daemon_threads = True


with Proxy(('127.0.0.1', 0), Connection) as proxy:
    port_file.write_text(str(proxy.server_address[1]))
    proxy.serve_forever()

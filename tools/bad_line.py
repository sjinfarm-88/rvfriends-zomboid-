import argparse
import socket
import socketserver
import threading
from pathlib import Path

options = argparse.ArgumentParser(description='A proxy that refuses the first connections to one host, or lets them down halfway.')
options.add_argument('port_file', type=Path, help='the proxy writes its port into this file')
options.add_argument('host')
options.add_argument('failures', type=int, help='how many connections to that host fail')
options.add_argument('cut_after', type=int, nargs='?', default=0, help='end a failing connection after this many bytes instead of refusing it')
options.add_argument('hold', choices=['hold'], nargs='?', help='keep it open but silent instead of ending it')
given = options.parse_args()
failures = given.failures
counting = threading.Lock()


def fails(asked_host):
    global failures
    with counting:
        if asked_host != given.host or failures == 0:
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
                if given.hold:
                    return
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
        if method != 'CONNECT' or failing and not given.cut_after:
            self.wfile.write(b'HTTP/1.1 503 Bad line\r\nContent-Length: 0\r\nConnection: close\r\n\r\n')
            return
        with socket.create_connection((asked_host, int(port)), timeout=30) as far:
            far.settimeout(None)
            self.wfile.write(b'HTTP/1.1 200 Connected\r\n\r\n')
            back = threading.Thread(target=pass_on, args=(far, self.connection, given.cut_after if failing else 0))
            back.start()
            pass_on(self.connection, far)
            back.join()


class Proxy(socketserver.ThreadingTCPServer):
    daemon_threads = True


with Proxy(('127.0.0.1', 0), Connection) as proxy:
    given.port_file.write_text(str(proxy.server_address[1]))
    proxy.serve_forever()

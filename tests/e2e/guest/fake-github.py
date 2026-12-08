#!/usr/bin/env python3
"""Stand-in for api.github.com, used only by criterion I2.

An HTTPS proxy that accepts CONNECT api.github.com:443, ends TLS itself
with the test's own certificate, and answers 200 only to requests that
carry the dummy token. The real gh is pointed at it with HTTPS_PROXY and
SSL_CERT_FILE; nothing else in the machine is changed.

Usage: fake-github.py <token-file> <cert.pem> <key.pem> <port> <log>
"""
import json, socket, ssl, sys, threading

token = open(sys.argv[1]).read().strip()
ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
ctx.load_cert_chain(sys.argv[2], sys.argv[3])
log = open(sys.argv[5], "a", buffering=1)


def read_head(f):
    line = f.readline().decode("latin1").strip()
    headers = {}
    while True:
        h = f.readline().decode("latin1").strip()
        if not h:
            return line, headers
        k, _, v = h.partition(":")
        headers[k.lower()] = v.strip()


def serve(conn):
    try:
        line, _ = read_head(conn.makefile("rb"))
        if not line.startswith("CONNECT api.github.com:443"):
            log.write(f"refused: {line}\n")
            conn.sendall(b"HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\n\r\n")
            return
        conn.sendall(b"HTTP/1.1 200 Connection established\r\n\r\n")
        tls = ctx.wrap_socket(conn, server_side=True)
        f = tls.makefile("rb")
        while True:
            line, headers = read_head(f)
            if not line:
                return
            n = int(headers.get("content-length", 0))
            if n:
                f.read(n)
            ok = headers.get("authorization", "").split()[-1:] == [token]
            log.write(f"{line} -> {'200' if ok else '401'}\n")
            if not ok:
                status, body = "401 Unauthorized", {"message": "Bad credentials"}
            elif line.startswith("POST /graphql"):
                status, body = "200 OK", {"data": {"viewer": {"login": "e2e-dummy"}}}
            else:
                status, body = "200 OK", {"login": "e2e-dummy"}
            data = json.dumps(body).encode()
            tls.sendall((f"HTTP/1.1 {status}\r\nContent-Type: application/json\r\n"
                         "X-Oauth-Scopes: gist, read:org, repo, workflow\r\n"
                         f"Content-Length: {len(data)}\r\n\r\n").encode() + data)
    except Exception as e:  # a closed connection ends the thread
        log.write(f"connection ended: {type(e).__name__}\n")
    finally:
        conn.close()


srv = socket.create_server(("127.0.0.1", int(sys.argv[4])))
while True:
    c, _ = srv.accept()
    threading.Thread(target=serve, args=(c,), daemon=True).start()

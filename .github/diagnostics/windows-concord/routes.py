"""Exercise the installed Concord engine with synthetic shared and dedicated exits."""

import http.client
import json
from pathlib import Path
import secrets
import socket
import socketserver
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.request


TEST_DESTINATION = "192.0.2.55"
TEST_ADAPTER = "MiliQATun"
MIXED_PORT = 17901


class FixtureProxy(socketserver.StreamRequestHandler):
    def handle(self):
        method = self.rfile.readline().split()[:1]
        while self.rfile.readline() not in {b"\r\n", b"\n", b""}:
            pass
        if method == [b"CONNECT"]:
            self.wfile.write(b"HTTP/1.1 200 Connection Established\r\n\r\n")
            while self.rfile.readline() not in {b"\r\n", b"\n", b""}:
                pass
        marker = self.server.marker
        self.wfile.write(b"HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Length: " + str(len(marker)).encode() + b"\r\n\r\n" + marker)


class ExclusiveFixtureProxy(socketserver.ThreadingTCPServer):
    def server_bind(self):
        self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        super().server_bind()


def write_profile(prefs, secret, shared_port, dedicated_port):
    profiles = prefs.parent / "profiles"
    profiles.mkdir(exist_ok=True)
    (profiles / "qa.yaml").write_text(f"""\
proxies:
  - {{name: shared-exit, type: http, server: 127.0.0.1, port: {shared_port}}}
  - {{name: dedicated-exit, type: http, server: 127.0.0.1, port: {dedicated_port}}}
proxy-groups:
  - {{name: qa-route, type: select, proxies: [shared, dedicated]}}
  - {{name: shared, type: select, proxies: [shared-exit]}}
  - {{name: dedicated, type: select, proxies: [dedicated-exit]}}
tun:
  route-address: [{TEST_DESTINATION}/32]
rules:
  - MATCH,qa-route
""", encoding="utf-8")
    config = {
        "proxiesStyle": {},
        "profiles": [{"id": "qa", "label": "Windows QA", "autoUpdate": False, "autoUpdateDuration": 900000000}],
        "currentProfileId": "qa",
        "appSetting": {"autoRun": True, "disclaimerAccepted": True},
        "networkProps": {"systemProxy": False},
        "patchClashConfig": {
            "mixed-port": MIXED_PORT,
            "bind-address": "127.0.0.1",
            "mode": "rule",
            "external-controller": "127.0.0.1:9090",
            "secret": secret,
            "tun": {"enable": True, "device": TEST_ADAPTER},
        },
    }
    prefs.write_text(json.dumps({"flutter.config": json.dumps(config)}), encoding="utf-8")


def controller(secret, group=None, path="/proxies/qa-route"):
    body = json.dumps({"name": group}).encode() if group else None
    request = urllib.request.Request(
        f"http://127.0.0.1:9090{path}",
        data=body,
        headers={"Authorization": f"Bearer {secret}", "Content-Type": "application/json"},
        method="PUT" if group else "GET",
    )
    with urllib.request.build_opener(urllib.request.ProxyHandler({})).open(request, timeout=3) as response:
        return response.status if group else json.load(response)


def wait_until(check, message):
    deadline = time.monotonic() + 45
    while time.monotonic() < deadline:
        if check():
            return
        time.sleep(0.5)
    raise RuntimeError(message)


def verify(bundle, prefs):
    with (
        socketserver.ThreadingTCPServer(("127.0.0.1", 0), FixtureProxy) as shared,
        socketserver.ThreadingTCPServer(("127.0.0.1", 0), FixtureProxy) as dedicated,
        ExclusiveFixtureProxy(("127.0.0.1", MIXED_PORT), FixtureProxy) as occupied,
    ):
        shared.marker, dedicated.marker, occupied.marker = b"shared", b"dedicated", b"occupied"
        for proxy in (shared, dedicated, occupied):
            threading.Thread(target=proxy.serve_forever, daemon=True).start()
        secret = secrets.token_urlsafe(32)
        write_profile(prefs, secret, shared.server_address[1], dedicated.server_address[1])
        app = subprocess.Popen([str(bundle / "Mili.exe")], cwd=bundle, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        def controller_ready():
            try:
                return "now" in controller(secret)
            except (OSError, urllib.error.URLError):
                return False

        def adapter_ready():
            result = subprocess.run(
                ["powershell", "-NoProfile", "-Command", f"[bool](Get-NetAdapter -Name '{TEST_ADAPTER}' -ErrorAction SilentlyContinue)"],
                capture_output=True, text=True, timeout=10,
            )
            return "True" in result.stdout

        try:
            wait_until(controller_ready, "Concord did not load the migrated proxy groups")
            wait_until(adapter_ready, "Concord did not start the Windows TUN adapter")
            if controller(secret, path="/configs")["mixed-port"] != MIXED_PORT:
                raise RuntimeError("Concord changed the configured mixed port when it was occupied")
            connection = http.client.HTTPConnection("127.0.0.1", MIXED_PORT, timeout=5)
            try:
                connection.request("GET", "/")
                response = connection.getresponse()
                if response.status != 200 or response.read() != b"occupied":
                    raise RuntimeError("The original listener lost the occupied mixed port")
            finally:
                connection.close()
            print("Concord kept the configured mixed port and the existing listener.", flush=True)
            for group in ("shared", "dedicated", "shared"):
                if controller(secret, group) != 204 or controller(secret)["now"] != group:
                    raise RuntimeError(f"Concord did not select {group}")
                connection = http.client.HTTPConnection(TEST_DESTINATION, 80, timeout=8)
                try:
                    connection.request("GET", "/")
                    response = connection.getresponse()
                    if response.status != 200 or response.read() != group.encode():
                        raise RuntimeError(f"TUN traffic did not follow the {group} selection")
                finally:
                    connection.close()
            print("Concord TUN sent traffic through shared -> dedicated -> shared.", flush=True)
        finally:
            if app.poll() is None:
                app.terminate()
                app.wait(timeout=10)
            for proxy in (shared, dedicated, occupied):
                proxy.shutdown()


if __name__ == "__main__":
    verify(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve())

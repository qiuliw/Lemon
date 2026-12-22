"""Use the installed bridge and core against two isolated local exits."""

import argparse
import ctypes
import hashlib
import http.client
import json
from pathlib import Path
import queue
import socketserver
import subprocess
import tempfile
import threading
import time
import urllib.request
import uuid


class FixtureProxy(socketserver.StreamRequestHandler):
    def handle(self):
        method = self.rfile.readline().split()[:1]
        while self.rfile.readline() not in {b"\r\n", b"\n", b""}:
            pass
        if method == [b"CONNECT"]:
            self.wfile.write(b"HTTP/1.1 200 Connection Established\r\n\r\n")
            while self.rfile.readline() not in {b"\r\n", b"\n", b""}:
                pass
        body = self.server.marker
        self.wfile.write(b"HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Length: " + str(len(body)).encode() + b"\r\n\r\n" + body)


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def eventually(check, description, timeout=25):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if check():
            return
        time.sleep(0.25)
    raise RuntimeError(description)


def http_helper(path, payload=None):
    body = None if payload is None else json.dumps(payload).encode()
    request = urllib.request.Request(
        "http://127.0.0.1:47891/" + path,
        data=body,
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.build_opener(urllib.request.ProxyHandler({})).open(request, timeout=4) as response:
        return response.read().decode()


def window_is_visible(pid):
    user32 = ctypes.windll.user32
    callback_type = ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)
    found = []

    @callback_type
    def visit(window, _):
        owner = ctypes.c_ulong()
        user32.GetWindowThreadProcessId(ctypes.c_void_p(window), ctypes.byref(owner))
        if owner.value == pid and user32.IsWindowVisible(ctypes.c_void_p(window)):
            found.append(window)
        return True

    user32.EnumWindows(visit, 0)
    return bool(found)


def start_ui(bundle, login):
    with tempfile.TemporaryDirectory() as temp:
        log = Path(temp) / "startup.log"
        with log.open("wb") as output:
            app = subprocess.Popen([str(bundle / "Mili.exe")], cwd=bundle, stdout=output, stderr=subprocess.STDOUT)
        try:
            eventually(lambda: app.poll() is None and window_is_visible(app.pid), "installed Mili never showed a window", 65)
            print("Installed Mili opened its window", flush=True)
            if login:
                def login_rendered():
                    require(app.poll() is None, "Mili exited before rendering login")
                    return b"[Startup] Login page rendered" in log.read_bytes()
                eventually(login_rendered, "upgraded Mili never rendered login", 60)
                print("Upgraded Mili rendered login with saved preferences", flush=True)
        finally:
            if app.poll() is None:
                app.terminate()
            app.wait(timeout=10)


def free_port():
    import socket

    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        return listener.getsockname()[1]


def probe_core(bundle, test_tun):
    helper = bundle / "MiliHelperService.exe"
    core = bundle / "MiliCore.exe"
    address = "\\\\.\\pipe\\MiliCore_" + uuid.uuid4().hex
    bridge = subprocess.Popen([str(helper), "--pipe-bridge", address], cwd=bundle, stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    events = queue.Queue()

    def read_bridge():
        for line in bridge.stdout:
            events.put(line.decode().rstrip())
        events.put(None)

    reader = threading.Thread(target=read_bridge, daemon=True)
    reader.start()

    def write(value):
        bridge.stdin.write((value + "\n").encode())
        bridge.stdin.flush()

    def read():
        line = events.get(timeout=15)
        require(line is not None, "bridge closed its output unexpectedly")
        return line

    def rpc(method, data=None):
        request_id = uuid.uuid4().hex
        write(json.dumps({"id": request_id, "method": method, "data": json.dumps(data) if data is not None else None}))
        while True:
            response = json.loads(read())
            if response.get("id") == request_id:
                return response.get("data")

    process = None
    try:
        require(read() == "READY", "named pipe failed to bind")
        if test_tun:
            pid = int(http_helper("start", {"path": str(core), "arg": address}))
        else:
            process = subprocess.Popen([str(core), address], cwd=bundle)
            pid = process.pid
        write(str(pid))
        require(read() == "CONNECTED", "named pipe did not admit the installed core")
        require(rpc("getIsInit") is False, "an installed core unexpectedly reused another session")
        with tempfile.TemporaryDirectory() as home:
            require(rpc("initClash", {"home-dir": home, "version": 11}) is True, "core initialization failed")
            with socketserver.ThreadingTCPServer(("127.0.0.1", 0), FixtureProxy) as shared, \
                    socketserver.ThreadingTCPServer(("127.0.0.1", 0), FixtureProxy) as dedicated:
                shared.marker = b"shared"
                dedicated.marker = b"dedicated"
                for proxy in (shared, dedicated):
                    threading.Thread(target=proxy.serve_forever, daemon=True).start()
                try:
                    mixed_port = free_port()
                    tun_name = "MiliQATun"
                    config = {
                        "mixed-port": mixed_port,
                        "mode": "rule",
                        "proxies": [
                            {"name": name, "type": "http", "server": "127.0.0.1", "port": proxy.server_address[1]}
                            for name, proxy in (("shared-exit", shared), ("dedicated-exit", dedicated))
                        ],
                        "proxy-groups": [
                            {"name": "route", "type": "select", "proxies": ["shared", "dedicated"]},
                            {"name": "shared", "type": "select", "proxies": ["shared-exit"]},
                            {"name": "dedicated", "type": "select", "proxies": ["dedicated-exit"]},
                        ],
                        # Mihomo’s internal setup RPC takes the singular JSON key.
                        "rule": ["MATCH,route"],
                        "tun": {"enable": test_tun, "device": tun_name, "stack": "system", "auto-route": False, "auto-detect-interface": False},
                    }
                    require(rpc("setupConfig", {"config": config, "selected-map": {"route": "shared"}, "test-url": "http://qa.invalid/"}) == "", "fixture configuration failed")
                    require(rpc("startListener") is True, "core listener failed")
                    tun_destination = "192.0.2.55"
                    if test_tun:
                        def tun_ready():
                            result = subprocess.run(["powershell", "-NoProfile", "-Command", f"[bool](Get-NetAdapter -Name '{tun_name}' -ErrorAction SilentlyContinue)"], capture_output=True, text=True, timeout=10)
                            return "True" in result.stdout
                        eventually(tun_ready, "privileged core did not create the test TUN adapter")
                        # Exercise packets through the adapter without replacing the runner's default route.
                        subprocess.run(
                            ["powershell", "-NoProfile", "-Command", f"New-NetRoute -PolicyStore ActiveStore -InterfaceAlias '{tun_name}' -DestinationPrefix '{tun_destination}/32' -NextHop 0.0.0.0 -ErrorAction Stop | Out-Null"],
                            check=True, timeout=20,
                        )
                        print("TUN adapter created by the helper-owned core", flush=True)
                    for group in ("shared", "dedicated", "shared"):
                        require(rpc("changeProxy", {"group-name": "route", "proxy-name": group}) == "", f"could not select {group}")
                        require(rpc("getProxies")["route"]["now"] == group, f"unexpected core selection for {group}")
                        destination, port = (tun_destination, 80) if test_tun else ("127.0.0.1", mixed_port)
                        connection = http.client.HTTPConnection(destination, port, timeout=8)
                        try:
                            connection.request("GET", "/" if test_tun else "http://qa.invalid/", headers={"Host": "qa.invalid"})
                            response = connection.getresponse()
                            require(response.status == 200 and response.read() == group.encode(), f"traffic did not use the {group} exit")
                        finally:
                            connection.close()
                    rpc("stopListener")
                    source = "TUN" if test_tun else "HTTP proxy"
                    print(f"Shared -> dedicated -> shared switched upstream traffic over {source}", flush=True)
                finally:
                    shared.shutdown()
                    dedicated.shutdown()
    finally:
        if test_tun:
            http_helper("stop", {})
        if process is not None:
            if process.poll() is None:
                process.terminate()
            process.wait(timeout=10)
        if bridge.poll() is None:
            bridge.terminate()
        bridge.wait(timeout=10)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("bundle", type=Path)
    parser.add_argument("--tun", action="store_true")
    parser.add_argument("--window", action="store_true")
    parser.add_argument("--login", action="store_true")
    args = parser.parse_args()
    bundle = args.bundle.resolve()
    if args.window:
        start_ui(bundle, args.login)
    if args.tun:
        expected = hashlib.sha256((bundle / "MiliCore.exe").read_bytes()).hexdigest()
        eventually(lambda: http_helper("ping") == expected, "installed helper did not acknowledge the new core")
    probe_core(bundle, args.tun)


if __name__ == "__main__":
    main()

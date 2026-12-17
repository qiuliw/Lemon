"""Compare downloads using two unmodified macOS release binaries on a CI runner."""

import contextlib
import json
import os
from pathlib import Path
import plistlib
import re
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request


BASE = 'https://www.wafvpn.com'
DOMAIN = 'com.wafvpn.mili'
ORIGINAL_PORT = 7890
OTHER_PORT = 17890
NETWORK = urllib.request.build_opener(urllib.request.ProxyHandler({}))


def get_subscription(account):
    login_url = BASE + '/api/v1/passport/auth/login'
    headers = {'User-Agent': 'FlClash/2.6.18', 'Content-Type': 'application/json'}
    deadline = time.monotonic() + 240
    while time.monotonic() < deadline:
        try:
            request = urllib.request.Request(login_url, json.dumps(account).encode(), headers)
            with NETWORK.open(request, timeout=12) as response:
                token = json.load(response)['data']['auth_data']
            headers['Authorization'] = token
            request = urllib.request.Request(BASE + '/api/v1/user/getSubscribe', headers=headers)
            with NETWORK.open(request, timeout=12) as response:
                subscription = json.load(response)['data']
            url = urllib.parse.urljoin(BASE, subscription['subscribe_url'])
            if urllib.parse.urlsplit(url).hostname != 'www.wafvpn.com' or not url.startswith(BASE + '/'):
                raise SystemExit('Unexpected production subscription host')
            request = urllib.request.Request(url, headers={'User-Agent': 'FlClash/2.6.18'})
            with NETWORK.open(request, timeout=15) as response:
                assert b'proxy-groups:' in response.read(2_000_000)
            print('The disposable production subscription is valid.', flush=True)
            return url
        except (OSError, KeyError, ValueError):
            time.sleep(4)
    raise RuntimeError('Could not access the disposable production subscription')


@contextlib.contextmanager
def running(binary, workspace, *args):
    workspace.mkdir(exist_ok=True)
    log = workspace / 'process.log'
    with log.open('wb') as output:
        process = subprocess.Popen([binary, *args], cwd=workspace, stdout=output,
                                   stderr=output, start_new_session=True)
        try:
            yield process, log
        finally:
            with contextlib.suppress(ProcessLookupError):
                os.killpg(process.pid, signal.SIGTERM)
            try:
                process.wait(timeout=7)
            except subprocess.TimeoutExpired:
                with contextlib.suppress(ProcessLookupError):
                    os.killpg(process.pid, signal.SIGKILL)
                process.wait()


def listening(port):
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.settimeout(1)
        return sock.connect_ex(('127.0.0.1', port)) == 0


def owns_listener(pid, port):
    output = subprocess.run(
        ['lsof', '-Pan', '-p', str(pid), '-a', f'-iTCP:{port}', '-sTCP:LISTEN'],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    return output.returncode == 0


@contextlib.contextmanager
def flclash_listener(binary, directory, rule, port=ORIGINAL_PORT):
    directory.mkdir()
    config = {
        'mixed-port': port, 'allow-lan': False,
        'bind-address': '127.0.0.1', 'mode': 'rule',
        'tun': {'enable': False}, 'dns': {'enable': False},
        'rules': [f'MATCH,{rule}'],
    }
    (directory / 'config.yaml').write_text(json.dumps(config))
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as callback:
        callback.bind(('127.0.0.1',0))
        callback.listen()
        callback.settimeout(15)
        with running(binary, directory, str(callback.getsockname()[1])) as (process, _):
            connection, _ = callback.accept()
            with connection, connection.makefile('rwb') as stream:
                connection.settimeout(25)

                def call(method, arguments=None):
                    data = json.dumps({'id':method,'method':method,'arguments':arguments}).encode()
                    stream.write(struct.pack('<I', len(data)) + data)
                    stream.flush()
                    while True:
                        size = struct.unpack('<I', stream.read(4))[0]
                        reply = json.loads(stream.read(size))
                        if reply.get('id') == method:
                            if reply.get('error'):
                                raise RuntimeError(f'FlClash core RPC failed: {method}')
                            return reply.get('result')

                call('core.init', {'home-dir':str(directory),'version':905})
                assert call('core.initialized') is True
                call('config.setup', {'selected-map':{}})
                call('listener.start')
                assert listening(port) and owns_listener(process.pid, port)
                yield process.pid


def install_probe_preferences(workspace, subscription_url, port, start_proxy, profile_id):
    profile = Path.home() / 'Library/Application Support' / DOMAIN / 'profiles' / f'{profile_id}.yaml'
    profile.parent.mkdir(parents=True, exist_ok=True)
    seed = b'# Subscription refresh fixture\nproxies: []\nproxy-groups: []\nrules: [MATCH,DIRECT]\n'
    # Quote the rule so the comma remains part of its string.
    seed = seed.replace(b'[MATCH,DIRECT]', b'["MATCH,DIRECT"]')
    profile.write_bytes(seed)
    settings = {
        'currentProfileId': profile_id,
        'profiles': [{
            'id': profile_id, 'label': 'Subscription refresh check', 'url': subscription_url,
            'lastUpdateDate': '2020-01-01T00:00:00.000Z',
            'autoUpdateDuration': 60000000, 'autoUpdate': True,
        }],
        'appSetting': {
            'disclaimerAccepted': True, 'autoRun': start_proxy, 'locale': 'zh_CN',
            'autoLaunch': False, 'silentLaunch': True,
        },
        'networkProps': {'systemProxy': True, 'autoSetSystemDns': False},
        'patchClashConfig': {'mixed-port': port, 'tun': {'enable': False}},
        'themeProps': {},
    }
    prefs = workspace / 'preferences.plist'
    prefs.write_bytes(plistlib.dumps({'flutter.config':json.dumps(settings)}))
    subprocess.run(['/usr/bin/defaults','import',DOMAIN,prefs],check=True)
    return profile, seed


def system_proxy():
    output = subprocess.check_output(['/usr/sbin/scutil', '--proxy'], text=True)
    settings = dict(re.findall(r'^  (\w+) : (.+)$', output, re.M))
    if settings.get('HTTPEnable') == '1' and settings.get('HTTPProxy') == '127.0.0.1':
        return int(settings['HTTPPort'])
    return None


@contextlib.contextmanager
def runner_system_proxy(port):
    command = ['sudo', '-n', '/usr/sbin/networksetup']
    devices = subprocess.check_output(command[2:] + ['-listallnetworkservices'], text=True)
    devices = [name for name in devices.splitlines()[1:] if name and not name.startswith('*')]
    try:
        for name in devices:
            subprocess.run(command + ['-setwebproxy', name, '127.0.0.1', str(port)], check=True)
        assert system_proxy() == port, 'The runner did not select the simulated FlClash system proxy'
        yield
    finally:
        for name in devices:
            for kind in ('webproxy', 'securewebproxy', 'socksfirewallproxy'):
                subprocess.run(command + [f'-set{kind}state', name, 'off'], check=True)


def scenario(app, workspace, name, number, subscription, *, start_proxy, port,
             flclash=None, foreign_port=ORIGINAL_PORT, fallback=False, blocked=False,
             picker=None, cancel=False):
    directory = workspace / name
    directory.mkdir()
    parsed = urllib.parse.urlsplit(subscription)
    params = parsed.query + ('&' if parsed.query else '') + 'coexistenceProbe=' + name
    url = parsed._replace(query=params).geturl()
    profile, original = install_probe_preferences(
        directory, url, port, start_proxy, str(1990000000000 + number),
    )

    launch_context = runner_system_proxy(foreign_port) if flclash else contextlib.nullcontext()
    try:
        with launch_context, running(app, directory) as (process, log):
            deadline = time.monotonic() + 60
            refreshed = False
            text = ''
            app_port = None
            rejection = False
            system_port = system_proxy()
            assigned_before_listener = False
            responded = False
            while time.monotonic() < deadline and process.poll() is None:
                text = log.read_text(errors='replace')
                notice = re.search(rf'{port} → (\d+)', text)
                candidate = int(notice[1]) if notice else port
                system_port = system_proxy()
                children = subprocess.run(['pgrep', '-P', str(process.pid)], text=True, capture_output=True)
                owns_candidate = any(owns_listener(int(pid), candidate) for pid in children.stdout.split())
                content = profile.read_bytes()
                refreshed = content != original and b'proxy-groups:' in content
                rejection = 'address already in use' in text
                if fallback and notice and not responded:
                    assert system_port == foreign_port and not owns_candidate, 'Proxy changed before the user confirmed'
                    time.sleep(.5)
                    command = [picker, str(process.pid), 'cancel' if cancel else 'confirm']
                    if name == 'same_port_flclash_rejects':
                        command.append(picker.with_name('flclash-conflict.png'))
                    selection = subprocess.run(command, timeout=12)
                    if selection.returncode == 0:
                        responded = True
                    continue
                if start_proxy and not blocked and not cancel:
                    app_port = candidate if owns_candidate else None
                    if system_port == candidate and system_port != foreign_port and not owns_candidate:
                        assigned_before_listener = True
                    if refreshed and app_port and system_port == app_port and (not fallback or notice):
                        break
                elif refreshed and (not blocked or rejection) and (not cancel or responded):
                    assert not owns_candidate
                    break
                time.sleep(.35)

            if flclash:
                assert owns_listener(flclash, foreign_port), 'FlClash lost its original port'
            intended_system_port = app_port if start_proxy and not blocked and not cancel else (foreign_port if flclash else None)
            healthy = refreshed and process.poll() is None and not assigned_before_listener
            healthy = healthy and system_port == intended_system_port
            if start_proxy and not blocked and not cancel:
                healthy = healthy and app_port is not None and (app_port != port if fallback else app_port == port)
            if fallback:
                healthy = healthy and responded
            if blocked:
                healthy = healthy and rejection and app_port is None
            return {
                'case': name,
                'subscription_refreshed': refreshed,
                'Mili_port': app_port,
                'system_proxy_port': system_port,
                'system_proxy_changed_before_listener': assigned_before_listener,
                'fixed_port_rejected': blocked and rejection,
                'dialog_answered': responded,
                'core_config_missing': 'Proxy configuration is unavailable' in text,
                'rpc_encoding_failed': 'Converting object to an encodable object failed' in text,
                'application_exited': process.poll() is not None,
                'matches_expected': bool(healthy),
            }
    finally:
        subprocess.run(['/usr/bin/defaults','delete',DOMAIN],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        profile.unlink(missing_ok=True)


def main():
    apps, account_path, report, picker = map(Path, sys.argv[1:])
    app = apps / 'Mili.app/Contents/MacOS/Mili'
    other = apps / 'FlClash.app/Contents/MacOS/FlClashCore'
    assert app.is_file() and other.is_file()
    assert not listening(ORIGINAL_PORT) and not listening(OTHER_PORT)
    results = []
    try:
        subscription = get_subscription(json.loads(account_path.read_text()))
        with tempfile.TemporaryDirectory(prefix='mili-subscription-') as directory:
            workspace = Path(directory)
            results.append(scenario(app, workspace, 'installed_only', 1, subscription,
                                    start_proxy=False, port=ORIGINAL_PORT))
            with flclash_listener(other, workspace / 'flclash-reject', 'REJECT') as other_pid:
                results.append(scenario(app, workspace, 'flclash_running_mili_stopped', 2, subscription,
                                        start_proxy=False, port=ORIGINAL_PORT, flclash=other_pid))
                results.append(scenario(app, workspace, 'same_port_flclash_rejects', 3, subscription,
                                        start_proxy=True, port=ORIGINAL_PORT, flclash=other_pid, fallback=True, picker=picker))
                results.append(scenario(app, workspace, 'same_port_declined', 6, subscription,
                                        start_proxy=True, port=ORIGINAL_PORT, flclash=other_pid,
                                        fallback=True, picker=picker, cancel=True))
                results.append(scenario(app, workspace, 'different_port_flclash_rejects', 4, subscription,
                                        start_proxy=True, port=OTHER_PORT, flclash=other_pid))
            with flclash_listener(other, workspace / 'fixed-port-in-use', 'REJECT', OTHER_PORT) as other_pid:
                results.append(scenario(app, workspace, 'explicit_port_blocked', 5, subscription,
                                        start_proxy=True, port=OTHER_PORT, flclash=other_pid,
                                        foreign_port=OTHER_PORT, blocked=True))
            for result in results:
                print(json.dumps(result), flush=True)
            assert all(row['matches_expected'] for row in results), 'One or more scenarios differed'
    finally:
        account_path.unlink(missing_ok=True)
        report.write_text(json.dumps(results, indent=2))


if __name__ == '__main__':
    main()

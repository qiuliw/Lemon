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
    headers = {'User-Agent': 'FlClash/2.6.16', 'Content-Type': 'application/json'}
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
            request = urllib.request.Request(url, headers={'User-Agent': 'FlClash/2.6.16'})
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
def flclash_listener(binary, directory, rule):
    directory.mkdir()
    config = {
        'mixed-port': ORIGINAL_PORT, 'allow-lan': False,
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
                assert listening(ORIGINAL_PORT) and owns_listener(process.pid, ORIGINAL_PORT)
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
            'disclaimerAccepted': True, 'autoRun': start_proxy,
            'autoLaunch': False, 'silentLaunch': True,
        },
        'networkProps': {'systemProxy': False, 'autoSetSystemDns': False},
        'patchClashConfig': {'mixed-port': port, 'tun': {'enable': False}},
        'themeProps': {},
    }
    prefs = workspace / 'preferences.plist'
    prefs.write_bytes(plistlib.dumps({'flutter.config':json.dumps(settings)}))
    subprocess.run(['/usr/bin/defaults','import',DOMAIN,prefs],check=True)
    return profile, seed


def scenario(app, workspace, name, number, subscription, *, start_proxy, port, expect_refresh, flclash=None):
    directory = workspace / name
    directory.mkdir()
    parsed = urllib.parse.urlsplit(subscription)
    params = parsed.query + ('&' if parsed.query else '') + 'coexistenceProbe=' + name
    url = parsed._replace(query=params).geturl()
    profile, original = install_probe_preferences(
        directory, url, port, start_proxy, str(1990000000000 + number),
    )

    try:
        with running(app, directory) as (process, log):
            deadline = time.monotonic() + 45
            route = f'find {url} proxy:{str(start_proxy).lower()}'
            saw_route = False
            observed_refresh = False
            saw_error = False
            while time.monotonic() < deadline and process.poll() is None:
                text = log.read_text(errors='replace')
                saw_route = route in text
                after_request = text.split(route, 1)[-1] if saw_route else ''
                saw_error = any(
                    marker in after_request for marker in (
                        'DioException', 'Connection closed', 'Failed to connect', 'Proxy failed',
                        'Connection reset',
                    )
                )
                content = profile.read_bytes()
                observed_refresh = content != original and b'proxy-groups:' in content
                if expect_refresh and saw_route and observed_refresh:
                    break
                if not expect_refresh and saw_route and saw_error:
                    break
                time.sleep(.3)
            if flclash:
                assert owns_listener(flclash, ORIGINAL_PORT), 'FlClash lost its original port during the check'
            errors = sorted(set(re.findall(r'DioException \[([^\]\r\n]+)\]', after_request)))
            failure_details = {
                'connection_refused': 'Connection refused' in after_request,
                'failed_dns_lookup': 'Failed host lookup' in after_request or 'no such host' in after_request,
                'handshake_error': 'HandshakeException' in after_request,
                'bind_error': 'address already in use' in text,
                'timed_out': 'timed out' in after_request.lower(),
            }
            witness = None
            if start_proxy:
                inspected = subprocess.run(
                    ['curl','--noproxy','','--proxy',f'http://127.0.0.1:{port}',
                     '--connect-timeout','4','--max-time','8','--silent','--output','/dev/null',
                     '--write-out','%{http_code}','--user-agent','FlClash/2.6.16',url],
                    capture_output=True, text=True,
                )
                witness = {'exit_code':inspected.returncode,'HTTP':inspected.stdout}
            result = {
                'case': name,
                'Mili_core_started': start_proxy,
                'Mili_port': port,
                'FlClash_listening_on_7890': flclash is not None,
                'subscription_request_observed': saw_route,
                'subscription_refreshed': observed_refresh,
                'request_error_observed': saw_error,
                'application_exit_code': process.poll(),
                'Mili_port_listening': listening(port),
                'request_error_types': errors,
                'failure_details': failure_details,
                'same_port_curl': witness,
            }
            # Report only the booleans. Logs can contain the disposable subscription URL.
            print(json.dumps(result), flush=True)
            result['matches_expected'] = saw_route and observed_refresh == expect_refresh and (expect_refresh or saw_error)
            return result
    finally:
        subprocess.run(['/usr/bin/defaults','delete',DOMAIN],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        profile.unlink(missing_ok=True)


def main():
    apps, account_path, report = map(Path, sys.argv[1:])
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
                                    start_proxy=False, port=ORIGINAL_PORT, expect_refresh=True))
            with flclash_listener(other, workspace / 'flclash-reject', 'REJECT') as other_pid:
                results.append(scenario(app, workspace, 'flclash_running_mili_stopped', 2, subscription,
                                        start_proxy=False, port=ORIGINAL_PORT, expect_refresh=True, flclash=other_pid))
                results.append(scenario(app, workspace, 'same_port_flclash_rejects', 3, subscription,
                                        start_proxy=True, port=ORIGINAL_PORT, expect_refresh=False, flclash=other_pid))
            with flclash_listener(other, workspace / 'flclash-allows', 'DIRECT') as other_pid:
                results.append(scenario(app, workspace, 'same_port_flclash_allows', 4, subscription,
                                        start_proxy=True, port=ORIGINAL_PORT, expect_refresh=True, flclash=other_pid))
            with flclash_listener(other, workspace / 'flclash-reject-recheck', 'REJECT') as other_pid:
                results.append(scenario(app, workspace, 'different_ports_flclash_rejects', 5, subscription,
                                        start_proxy=True, port=OTHER_PORT, expect_refresh=True, flclash=other_pid))
            assert all(row['matches_expected'] for row in results), 'One or more scenarios differed'
    finally:
        account_path.unlink(missing_ok=True)
        report.write_text(json.dumps(results, indent=2))


if __name__ == '__main__':
    main()

import contextlib
import json
import os
import plistlib
import signal
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import urllib.request
from pathlib import Path

BASE = 'https://www.wafvpn.com'
DOMAIN = 'com.wafvpn.mili'
TEST_URL = 'https://www.gstatic.com/generate_204'
NETWORK = urllib.request.build_opener(urllib.request.ProxyHandler({}))


def production_request(path, *, account=None, token=None):
    headers = {'User-Agent': 'FlClash/2.6.16'}
    if token:
        headers['Authorization'] = token
    if account:
        headers['Content-Type'] = 'application/json'
    data = json.dumps(account).encode() if account else None
    url = path if path.startswith(BASE + '/') else BASE + path
    with NETWORK.open(urllib.request.Request(url, data=data, headers=headers), timeout=15) as response:
        return response.read(2_000_000)


def wait_for_account(account):
    deadline = time.monotonic() + 540
    while time.monotonic() < deadline:
        try:
            return json.loads(production_request('/api/v1/passport/auth/login', account=account))['data']['auth_data']
        except (OSError, KeyError):
            time.sleep(6)
    raise RuntimeError('Could not authenticate the disposable production account')


def verify_startup(app, temp, token=None):
    preferences = temp / 'preferences.plist'
    settings = {
        'appSetting': {'disclaimerAccepted': True, 'autoLaunch': False, 'autoRun': False},
        'networkProps': {'systemProxy': False, 'autoSetSystemDns': False},
        'patchClashConfig': {'tun': {'enable': False}},
        'themeProps': {},
    }
    values = {'flutter.config': json.dumps(settings)}
    if token:
        values['flutter.xboard_token'] = token
    with preferences.open('wb') as output:
        plistlib.dump(values, output)
    subprocess.run(['/usr/bin/defaults', 'import', DOMAIN, str(preferences)], check=True)
    log = temp / 'application.log'
    try:
        with log.open('wb') as output:
            process = subprocess.Popen([app / 'Contents/MacOS/Mili'], stdout=output, stderr=output,
                                       start_new_session=True, cwd=temp)
            try:
                deadline = time.monotonic() + 95
                while time.monotonic() < deadline and process.poll() is None:
                    text = log.read_text(errors='replace')
                    if not token and '[Startup] Login page rendered' in text:
                        print('The app installed from the DMG rendered its first login screen.', flush=True)
                        return
                    if token and '快速认证成功' in text and '订阅配置导入成功' in text:
                        print('The app installed from the DMG reached its home page and imported production nodes.', flush=True)
                        return
                    time.sleep(1)
                if process.poll() is not None:
                    print(f'Application exit status: {process.returncode}', flush=True)
                markers = ['快速认证成功', '启动时自动导入订阅', '订阅配置导入失败', 'interval', '加载失败', 'Unauthorized', '[Main] 开始初始化', '[Main] 安全配置加载成功', '[Main] XBoard配置模块初始化成功', '初始化检查', '[Startup] Login page rendered']
                print('Observed milestones: ' + ', '.join(marker for marker in markers if marker in log.read_text(errors='replace')), flush=True)
                expected = 'import the subscription' if token else 'render the login screen'
                raise RuntimeError(f'The packaged macOS app did not {expected}')
            finally:
                with contextlib.suppress(ProcessLookupError):
                    os.killpg(process.pid, signal.SIGTERM)
                try:
                    process.wait(6)
                except subprocess.TimeoutExpired:
                    os.killpg(process.pid, signal.SIGKILL)
                    process.wait()
    finally:
        subprocess.run(['/usr/bin/defaults', 'delete', DOMAIN], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def test_packaged_core(app, token, temp):
    subscription = json.loads(production_request('/api/v1/user/getSubscribe', token=token))['data']
    url = subscription.get('subscribe_url') or '/s/' + subscription['token']
    if not (url.startswith(BASE + '/') or url.startswith('/s/')):
        raise RuntimeError('The production subscription points outside the expected host')
    raw = production_request(url)
    config = json.loads(subprocess.check_output(
        ['/usr/bin/ruby', '-ryaml', '-rjson', '-e', 'puts JSON.generate(YAML.safe_load(STDIN.read, aliases: true))'],
        input=raw, stderr=subprocess.DEVNULL))
    node_names = [proxy['name'] for proxy in config['proxies']]
    if not node_names:
        raise RuntimeError('No nodes in the bundled panel subscription')
    with socket.socket() as callback, socket.socket() as probe:
        callback.bind(('127.0.0.1', 0))
        callback.listen()
        callback.settimeout(15)
        probe.bind(('127.0.0.1', 0))
        port = probe.getsockname()[1]
        probe.close()
        with subprocess.Popen([app / 'Contents/MacOS/MiliCore', str(callback.getsockname()[1])],
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL) as core:
            try:
                connection, _ = callback.accept()
                with connection, connection.makefile('rwb') as pipe:
                    connection.settimeout(35)

                    def rpc(method, data=None):
                        encoded = None if data is None else json.dumps(data)
                        pipe.write(json.dumps({'id': method, 'method': method, 'data': encoded}).encode() + b'\n')
                        pipe.flush()
                        while True:
                            result = json.loads(pipe.readline())
                            if result.get('id') == method:
                                return result.get('data')

                    assert rpc('initClash', {'home-dir': str(temp), 'version': 2026121403})
                    config.update({'mixed-port': port, 'port': 0, 'socks-port': 0, 'allow-lan': False})
                    config.setdefault('tun', {})['enable'] = False
                    assert not rpc('setupConfig', {'config': config, 'selected-map': {}, 'test-url': TEST_URL})
                    assert rpc('startListener')
                    successful = 0
                    for name in node_names[:5]:
                        result = rpc('asyncTestDelay', {'proxy-name': name, 'test-url': TEST_URL, 'timeout': 7000})
                        successful += json.loads(result)['value'] > 0
                    assert successful > 0, 'The packaged core could not carry HTTPS via the subscribed nodes'
                    print(f'Packaged macOS core reached the real HTTPS test through {successful}/{min(len(node_names), 5)} production nodes.', flush=True)
            finally:
                core.terminate()


app = Path(sys.argv[1])
account_path = Path(sys.argv[2])
try:
    with tempfile.TemporaryDirectory(prefix='mili-macos-release-') as name:
        if os.environ.get('MILI_AUTHENTICATED_ONLY') != '1':
            verify_startup(app, Path(name))
            support = Path.home() / 'Library/Application Support' / DOMAIN
            if support.exists():
                shutil.move(str(support), Path(name) / 'first-launch-state')
        token = wait_for_account(json.loads(account_path.read_text()))
        verify_startup(app, Path(name), token)
        test_packaged_core(app, token, Path(name))
finally:
    account_path.unlink(missing_ok=True)

import 'dart:async';

import 'package:fl_clash/common/system.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/ui/lemon_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_yboard_sdk/flutter_yboard_sdk.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

final realNameApiProvider = Provider<RealNameApi>(
  (ref) => XBoardSDK.instance.realName,
);

/// 支付宝实名认证页
class RealNamePage extends ConsumerStatefulWidget {
  const RealNamePage({super.key});

  @override
  ConsumerState<RealNamePage> createState() => _RealNamePageState();
}

class _RealNamePageState extends ConsumerState<RealNamePage> {
  final _nameController = TextEditingController();
  final _certController = TextEditingController();
  RealNameStatus? _status;
  String? _error;
  bool _loading = true;
  bool _submitting = false;
  bool _awaitingVerification = false;
  Uri? _desktopAuthUrl;
  Timer? _poll;
  Future<void>? _statusCheck;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_awaitingVerification && !_loading) _load();
      },
    );
    _load();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _lifecycle.dispose();
    _nameController.dispose();
    _certController.dispose();
    super.dispose();
  }

  Future<void> _load() =>
      _statusCheck ??= _loadStatus().whenComplete(() => _statusCheck = null);

  Future<void> _loadStatus() async {
    if (_desktopAuthUrl == null) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final status = await ref.read(realNameApiProvider).getStatus();
      if (!mounted) return;
      final justVerified = _status?.verified == false && status.verified;
      setState(() {
        _status = status;
        _error = null;
        if (status.verified || !status.required) _stopWaiting();
        _loading = false;
      });
      if (justVerified) {
        await ref.read(xboardUserProvider.notifier).refreshSubscriptionInfo();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _stopWaiting() {
    _poll?.cancel();
    _desktopAuthUrl = null;
    _awaitingVerification = false;
  }

  void _schedulePoll(Uri url, DateTime deadline) {
    _poll = Timer(const Duration(seconds: 3), () async {
      if (!mounted || _desktopAuthUrl != url) return;
      if (!DateTime.now().isBefore(deadline)) {
        setState(() {
          _stopWaiting();
          _error = '认证等待超时，请重新发起';
        });
        return;
      }
      await _load();
      if (mounted && _desktopAuthUrl == url) _schedulePoll(url, deadline);
    });
  }

  Future<void> _submit() async {
    final realName = _nameController.text.trim();
    final certNo = _certController.text.trim().toUpperCase();
    if (realName.isEmpty || !RegExp(r'^\d{17}[\dX]$').hasMatch(certNo)) {
      setState(() => _error = '请输入真实姓名和 18 位身份证号');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await ref.read(realNameApiProvider).preconsult(
            realName: realName,
            certNo: certNo,
          );
      if (!mounted) return;
      if (result.verified) {
        _certController.clear();
        await _load();
        return;
      }
      final url = result.authUrl;
      if (url == null || url.isEmpty) {
        throw Exception('未返回认证地址');
      }
      final uri = Uri.tryParse(url);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        throw Exception('实名认证地址无效');
      }
      _awaitingVerification = true;
      _certController.clear();
      if (system.isDesktop) {
        setState(() => _desktopAuthUrl = uri);
        _schedulePoll(uri, DateTime.now().add(const Duration(minutes: 10)));
        return;
      }

      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) {
        throw Exception('无法打开支付宝认证页');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请在浏览器完成人脸认证后返回刷新状态')));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('实名认证'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                children: [
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_status case final status?)
                    Text(
                      status.verified
                          ? '已完成实名认证'
                          : status.required
                              ? '尚未完成实名认证'
                              : '当前面板未开启实名认证',
                    ),
                  if (_status?.idNumberMask != null) ...[
                    const SizedBox(height: 8),
                    Text('证件：${_status!.idNumberMask}'),
                  ],
                  if (_desktopAuthUrl case final url?) ...[
                    const SizedBox(height: 24),
                    const Center(child: Text('请用手机支付宝扫一扫')),
                    const SizedBox(height: 16),
                    Center(
                      child: QrImageView(
                        data: url.toString(),
                        size: 220,
                        backgroundColor: Colors.white,
                        semanticsLabel: '支付宝实名认证二维码',
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Center(child: Text('等待认证结果…')),
                    Center(
                      child: TextButton(
                        onPressed: () => setState(() {
                          _stopWaiting();
                          _error = null;
                        }),
                        child: const Text('重新发起认证'),
                      ),
                    ),
                  ] else if (_status?.required == true &&
                      _status?.verified != true) ...[
                    const SizedBox(height: 24),
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: '真实姓名',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _certController,
                      maxLength: 18,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: const InputDecoration(
                        labelText: '身份证号',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _submitting ? null : _submit,
                      clipBehavior: Clip.antiAlias,
                      style: const ButtonStyle(
                        backgroundBuilder: crystallineButtonBackground,
                      ),
                      child: Text(_submitting ? '提交中…' : '去支付宝认证'),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

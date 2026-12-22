import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/xboard/xboard.dart';

class LatencyService {
  LatencyService(this._ref);

  final Ref _ref;

  Future<Map<String, int>> testNodes(List<Proxy> nodes) async {
    if (nodes.isEmpty) {
      return {};
    }

    // 从配置文件获取延迟测试URL（开源友好：可在 xboard.config.json 中配置）
    final testUrl = await ConfigFileLoaderHelper.getLatencyTestUrl();
    await _ref.read(proxiesActionProvider.notifier).delayTest(nodes, testUrl);
    return {
      for (final node in nodes)
        node.name:
            _ref.read(delayProvider(proxyName: node.name, testUrl: testUrl)) ??
            -1,
    };
  }
}

final latencyServiceProvider = Provider<LatencyService>((ref) {
  return LatencyService(ref);
});

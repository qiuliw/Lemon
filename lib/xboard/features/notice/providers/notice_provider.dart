import 'package:shared_preferences/shared_preferences.dart';
import 'package:fl_clash/common/preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:fl_clash/xboard/domain/domain.dart';
import 'package:flutter_yboard_sdk/flutter_yboard_sdk.dart';
import 'package:fl_clash/xboard/adapter/state/notice_state.dart';

/// 公告状态
class NoticeState {
  final List<DomainNotice> notices;
  final bool isLoading;
  final String? error;
  final Set<String> readNoticeKeys;

  const NoticeState({
    this.notices = const [],
    this.isLoading = false,
    this.error,
    this.readNoticeKeys = const {},
  });

  List<DomainNotice> get visibleNotices =>
      notices.where((notice) => notice.isVisible).toList();

  List<DomainNotice> get unreadNotices => notices
      .where(
        (notice) =>
            notice.isVisible && !readNoticeKeys.contains(_readKey(notice)),
      )
      .toList();

  NoticeState copyWith({
    List<DomainNotice>? notices,
    bool? isLoading,
    String? error,
    Set<String>? readNoticeKeys,
  }) {
    return NoticeState(
      notices: notices ?? this.notices,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      readNoticeKeys: readNoticeKeys ?? this.readNoticeKeys,
    );
  }
}

/// 公告Provider
class NoticeNotifier extends StateNotifier<NoticeState> {
  NoticeNotifier(this._ref) : super(const NoticeState());

  final Ref _ref;

  /// 获取公告列表
  Future<void> fetchNotices() async {
    if (state.isLoading) return;

    state = state.copyWith(isLoading: true, error: null);

    try {
      final storedPreferences = SharedPreferences.getInstance();
      final noticeModels = await _ref.read(getNoticesProvider.future);
      final storage = await storedPreferences;
      if (!mounted) return;

      final notices = noticeModels.map(_mapNotice).toList();
      final readKeys = notices
          .map(_readKey)
          .where((key) => storage.get(key) == true);
      state = state.copyWith(
        notices: notices,
        isLoading: false,
        readNoticeKeys: {...state.readNoticeKeys, ...readKeys},
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> markAsRead(DomainNotice notice) async {
    final key = _readKey(notice);
    if (!mounted || state.readNoticeKeys.contains(key)) return;
    state = state.copyWith(readNoticeKeys: {...state.readNoticeKeys, key});

    try {
      final storage = await SharedPreferences.getInstance();
      await storage.setBool(key, true);
    } catch (error) {
      debugPrint('[NoticeNotifier] Could not save read state: $error');
    }
  }
}

/// 公告Provider实例
final noticeProvider = StateNotifierProvider<NoticeNotifier, NoticeState>((
  ref,
) {
  return NoticeNotifier(ref);
});

String _readKey(DomainNotice notice) {
  final revision = notice.updatedAt ?? notice.createdAt;
  return 'lemon.notice.read.${notice.id}.${revision.millisecondsSinceEpoch}';
}

DomainNotice _mapNotice(NoticeModel notice) {
  return DomainNotice(
    id: notice.id,
    title: notice.title,
    content: notice.content,
    imageUrls: notice.imgUrl != null && notice.imgUrl!.isNotEmpty
        ? [notice.imgUrl!]
        : [],
    tags: notice.tags ?? [],
    isVisible: notice.show,
    createdAt: DateTime.fromMillisecondsSinceEpoch(notice.createdAt * 1000),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(notice.updatedAt * 1000),
  );
}

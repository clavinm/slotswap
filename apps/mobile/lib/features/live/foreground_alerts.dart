import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../customer/customer_data.dart';

final foregroundBannersProvider =
    AsyncNotifierProvider<ForegroundBanners, bool>(
      ForegroundBanners.new,
      retry: (_, _) => null,
    );

class ForegroundBanners extends AsyncNotifier<bool> {
  final _prefs = SharedPreferencesAsync();
  static const _key = 'slotswap.foreground-alerts.v1';

  @override
  Future<bool> build() async => await _prefs.getBool(_key) ?? false;

  Future<void> setEnabled(bool value) async {
    await _prefs.setBool(_key, value);
    if (ref.mounted) state = AsyncData(value);
  }
}

class NoticeSnapshot {
  String? _account;
  DateTime? _newest;
  final Set<String> _idsAtNewest = {};
  bool _initialized = false;

  void reset(String? account) {
    if (account == _account) return;
    _account = account;
    _newest = null;
    _idsAtNewest.clear();
    _initialized = false;
  }

  bool hasNewUnread(String account, List<InboxItem> items) {
    reset(account);
    var recent = false;
    final newest = _newest;
    for (final item in items) {
      if (_initialized &&
          item.unread &&
          (newest == null ||
              item.created.isAfter(newest) ||
              (item.created == newest && !_idsAtNewest.contains(item.id)))) {
        recent = true;
      }
    }
    for (final item in items) {
      if (_newest == null || item.created.isAfter(_newest!)) {
        _newest = item.created;
        _idsAtNewest.clear();
      }
      if (item.created == _newest) _idsAtNewest.add(item.id);
    }
    _initialized = true;
    return recent;
  }
}

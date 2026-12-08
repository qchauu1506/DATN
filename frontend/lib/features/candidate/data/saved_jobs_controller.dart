import 'package:flutter/foundation.dart';
import 'saved_jobs_api.dart';

/// Một controller cho mỗi phiên Candidate, chia sẻ qua các màn hình.
class SavedJobsController extends ChangeNotifier {
  final SavedJobsApi api;
  SavedJobsController(String accessToken) : api = SavedJobsApi(accessToken);
  Set<String> _ids = {};
  final Set<String> _busy = {};
  bool _disposed = false;
  bool loading = false;
  bool ready = false;
  String? error;
  int revision = 0;
  int get count => _ids.length;
  bool contains(String id) => _ids.contains(id);
  bool busy(String id) => _busy.contains(id);
  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> refresh() async {
    if (_disposed || loading || _busy.isNotEmpty) return;
    loading = true;
    error = null;
    _changed();
    try {
      final ids = await api.getIds();
      if (_disposed) return;
      if (!setEquals(_ids, ids)) revision++;
      _ids = ids;
      ready = true;
    } catch (e) {
      if (!_disposed) error = e.toString();
    } finally {
      loading = false;
      _changed();
    }
  }

  Future<void> toggle(String id) async {
    if (_disposed || loading || _busy.contains(id)) return;
    if (!ready) {
      await refresh();
      if (!ready)
        throw SavedJobsException(error ?? 'Chưa tải được danh sách đã lưu.');
      if (_disposed || loading || _busy.contains(id)) return;
    }
    final next = !_ids.contains(id);
    _busy.add(id);
    _changed();
    try {
      await api.setSaved(id, next);
      if (_disposed) return;
      if (next) {
        _ids.add(id);
      } else {
        _ids.remove(id);
      }
      revision++;
    } finally {
      _busy.remove(id);
      _changed();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

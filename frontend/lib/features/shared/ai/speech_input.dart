import 'dart:async';

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/theme/app_theme.dart';

/// One recognizer for the practice flow. No audio files are stored.
class InterviewSpeechInput extends ChangeNotifier {
  static final SpeechToText _speech = SpeechToText();
  static InterviewSpeechInput? _owner;
  bool _disposed = false;
  bool _ready = false;
  bool _starting = false;
  bool _stopping = false;
  bool _active = false;
  int _generation = 0;
  String language = 'vi';
  String? error;
  List<LocaleName> _locales = [];

  bool get busy => _starting || _stopping || _active;
  bool get listening => _active;
  bool get transitioning => _starting || _stopping;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void selectLanguage(String value) {
    if (busy) return;
    language = value;
    error = null;
    _notify();
  }

  static void _status(String status) {
    final owner = _owner;
    if (owner == null || owner._disposed) return;
    if (status == 'done') {
      owner._active = false;
      owner._notify();
    }
  }

  Future<void> start({
    required String initialText,
    required ValueChanged<String> onText,
  }) async {
    if (_disposed || busy) return;
    if (_owner != null && _owner != this) {
      error = 'Microphone đang được sử dụng. Hãy thử lại.';
      _notify();
      return;
    }
    _owner = this;
    final generation = ++_generation;
    _starting = true;
    error = null;
    _notify();
    try {
      _ready = await _speech.initialize(
        onStatus: _status,
        onError: (event) {
          final owner = _owner;
          if (owner == null || owner._disposed) return;
          owner.error =
              'Không nhận dạng được giọng nói. '
              'Hãy kiểm tra microphone, quyền truy cập và kết nối mạng.';
          owner._active = false;
          owner._notify();
        },
      );
      if (_disposed || generation != _generation) return;
      if (!_ready) {
        error =
            'Thiết bị chưa hỗ trợ nhận dạng hoặc chưa cấp quyền microphone.';
        return;
      }
      _locales = await _speech.locales();
      if (_disposed || generation != _generation) return;
      final preferred = language == 'vi' ? 'vi-vn' : 'en-us';
      String? localeId;
      for (final locale in _locales) {
        final normalized = locale.localeId.replaceAll('_', '-').toLowerCase();
        if (normalized == preferred) {
          localeId = locale.localeId;
          break;
        }
        if (normalized.split('-').first == language) {
          localeId ??= locale.localeId;
        }
      }
      if (localeId == null && _locales.isNotEmpty) {
        error = 'Thiết bị không có ngôn ngữ nhận dạng đã chọn.';
        return;
      }
      // Web engines may not enumerate locales; request the chosen language.
      localeId ??= preferred;
      final prefix = initialText.trimRight();
      _active = true;
      _notify();
      await _speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 5),
          partialResults: true,
          listenMode: ListenMode.dictation,
          cancelOnError: true,
        ),
        onResult: (result) {
          if (_disposed || generation != _generation) return;
          final words = result.recognizedWords.trim();
          if (words.isEmpty) return;
          final combined = prefix.isEmpty ? words : '$prefix $words';
          final text = String.fromCharCodes(
            combined.runes.takeWhileWithBudget(4000),
          );
          onText(text);
        },
      );
      if (_disposed || generation != _generation) {
        await _speech.cancel();
      }
    } catch (_) {
      if (!_disposed && generation == _generation) {
        error = 'Không thể bật microphone. Bạn vẫn có thể nhập văn bản.';
        _active = false;
      }
    } finally {
      _starting = false;
      if ((_disposed || generation != _generation) &&
          !_stopping &&
          _owner == this) {
        _owner = null;
      }
      _notify();
    }
  }

  /// Stop immediately accepting callbacks, retaining the latest transcript.
  Future<void> stop() async {
    ++_generation;
    _active = false;
    if (_owner != this || _stopping) return;
    _stopping = true;
    _notify();
    try {
      await _speech.cancel();
    } catch (_) {
      if (!_disposed) error = 'Không thể kết thúc nhận dạng bình thường.';
    } finally {
      _stopping = false;
      if (!_starting && _owner == this) _owner = null;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(stop());
    super.dispose();
  }
}

extension on Runes {
  Iterable<int> takeWhileWithBudget(int budget) sync* {
    for (final rune in this) {
      budget -= rune > 0xffff ? 2 : 1;
      if (budget < 0) break;
      yield rune;
    }
  }
}

class SpeechInput extends StatelessWidget {
  const SpeechInput({
    super.key,
    required this.input,
    required this.enabled,
    required this.onStart,
  });
  final InterviewSpeechInput input;
  final bool enabled;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: !enabled || input.transitioning
                  ? null
                  : input.listening
                  ? () {
                      unawaited(input.stop());
                    }
                  : onStart,
              icon: Icon(
                input.listening
                    ? Icons.stop_circle_outlined
                    : Icons.mic_none_rounded,
                color: input.listening ? Colors.redAccent : null,
              ),
              label: Text(
                input.listening ? 'Dừng nhận dạng' : 'Trả lời bằng giọng nói',
              ),
            ),
            DropdownButton<String>(
              value: input.language,
              onChanged: !enabled || input.busy
                  ? null
                  : (value) {
                      if (value != null) input.selectLanguage(value);
                    },
              items: const [
                DropdownMenuItem(value: 'vi', child: Text('Tiếng Việt')),
                DropdownMenuItem(value: 'en', child: Text('English')),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          input.listening
              ? 'Đang nghe… Hãy nói rõ ràng.'
              : input.transitioning
              ? 'Đang xử lý microphone…'
              : 'Bạn có thể nói nhiều lần và chỉnh sửa văn bản sau khi dừng.',
          style: TextStyle(
            fontSize: 12,
            color: input.listening ? Colors.redAccent : AppColors.muted,
          ),
        ),
        if (input.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              input.error!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            ),
          ),
        const SizedBox(height: 6),
        const Text(
          'Dịch vụ nhận dạng của thiết bị hoặc trình duyệt có thể xử lý âm thanh qua mạng. Salio chỉ lưu văn bản.',
          style: TextStyle(color: AppColors.muted, fontSize: 12),
        ),
      ],
    );
  }
}

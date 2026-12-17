import 'ai_api.dart';

class ChatbotApi {
  ChatbotApi(String token) : _api = AiApi(token);

  final AiApi _api;

  static const int maxMessageLength = 2000;

  static const Duration _chatTimeout = Duration(seconds: 210);

  // =====================================
  // 1. SEND MESSAGE
  // =====================================

  Future<Map<String, dynamic>> sendMessage({
    required String message,
    String? chatId,
  }) {
    final content = message.trim();

    return _api.post('chat/message', {
      'message': content,

      if (chatId != null && chatId.trim().isNotEmpty) 'chatId': chatId,
    }, timeout: _chatTimeout);
  }

  // =====================================
  // 2. GET CHAT HISTORY
  // =====================================

  Future<Map<String, dynamic>> getHistory({int page = 1, int limit = 30}) {
    return _api.get(
      'chat/history',
      query: {'page': page.toString(), 'limit': limit.toString()},
    );
  }

  // =====================================
  // 3. GET CHAT DETAIL
  // =====================================

  Future<Map<String, dynamic>> getDetail(String chatId) {
    return _api.get('chat/${Uri.encodeComponent(chatId)}');
  }

  // =====================================
  // 4. DELETE CHAT
  // =====================================

  Future<Map<String, dynamic>> deleteChat(String chatId) {
    return _api.delete('chat/${Uri.encodeComponent(chatId)}');
  }
}

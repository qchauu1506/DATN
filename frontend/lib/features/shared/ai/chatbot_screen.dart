import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;

import 'chatbot_api.dart';

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({
    super.key,
    required this.token,
    required this.role,
    this.onOpenJob,
    required this.onClose,
  });

  final String token;
  final String role;

  final VoidCallback onClose;

  final Future<void> Function(String jobId)? onOpenJob;

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  static const _primary = Color(0xFF3F78EB);
  static const _navy = Color(0xFF173758);
  static const _muted = Color(0xFF74869D);
  static const _background = Color(0xFFF6F9FE);
  static const _border = Color(0xFFE3EAF4);

  static const _disclaimer =
      'AI chỉ mang tính chất tham khảo '
      'và không thể thay thế quyết định '
      'của con người.';

  late final ChatbotApi _api;

  final _inputController = TextEditingController();

  final _scrollController = ScrollController();

  final _focusNode = FocusNode();

  final List<Map<String, dynamic>> _messages = [];

  String? _chatId;
  String? _error;

  bool _showingHistory = false;

  bool _sending = false;
  bool _loading = false;

  bool get _busy => _sending || _loading;

  bool get _isRecruiter => widget.role == 'recruiter';

  List<String> get _suggestions => _isRecruiter
      ? [
          'Hỗ trợ viết mô tả công việc',
          'Thống kê hồ sơ ứng tuyển',
          'Gợi ý câu hỏi phỏng vấn',
          'Soạn email mời phỏng vấn',
        ]
      : [
          'Tìm việc làm tại Đà Nẵng',
          'Hướng dẫn tôi cải thiện CV',
          'Kiểm tra trạng thái ứng tuyển',
          'Xem lịch phỏng vấn của tôi',
        ];
  String _formatSalary(Map<String, dynamic> job) {
    if (job['salaryNegotiable'] == true) {
      return 'Thỏa thuận';
    }

    final min = num.tryParse(job['salaryMin']?.toString() ?? '');

    final max = num.tryParse(job['salaryMax']?.toString() ?? '');

    String formatMoney(num value) {
      final millions = value / 1000000;

      return millions.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    }

    if (min != null && max != null && min > 0 && max >= min) {
      if (min == max) {
        return '${formatMoney(min)} triệu VNĐ';
      }

      return '${formatMoney(min)} - '
          '${formatMoney(max)} triệu VNĐ';
    }

    if (min != null && min > 0) {
      return 'Từ ${formatMoney(min)} triệu VNĐ';
    }

    if (max != null && max > 0) {
      return 'Đến ${formatMoney(max)} triệu VNĐ';
    }

    return 'Chưa cập nhật mức lương';
  }

  @override
  void initState() {
    super.initState();

    _api = ChatbotApi(widget.token);
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();

    super.dispose();
  }

  // =====================================
  // 1. DATA HELPERS
  // =====================================

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return {};
  }

  List<Map<String, dynamic>> _asList(dynamic value) {
    if (value is! List) {
      return [];
    }

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  String _formatDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();

    if (date == null) {
      return '';
    }

    String two(int number) => number.toString().padLeft(2, '0');

    return '${two(date.day)}/'
        '${two(date.month)}/${date.year}'
        ' · ${two(date.hour)}:'
        '${two(date.minute)}';
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // =====================================
  // 2. SEND MESSAGE
  // =====================================

  Future<void> _sendMessage() async {
    if (_busy) {
      return;
    }

    final message = _inputController.text.trim();

    if (message.isEmpty) {
      return;
    }

    if (message.length > ChatbotApi.maxMessageLength) {
      _showMessage(
        'Tin nhắn không được vượt quá '
        '2000 ký tự.',
      );

      return;
    }

    final userMessage = <String, dynamic>{
      'role': 'user',
      'content': message,
      'createdAt': DateTime.now().toIso8601String(),
    };

    setState(() {
      _sending = true;
      _error = null;

      _messages.add(userMessage);
      _inputController.clear();
    });

    _scrollToBottom();

    try {
      final response = await _api.sendMessage(
        message: message,
        chatId: _chatId,
      );

      if (!mounted) {
        return;
      }

      final data = _asMap(response['data']);

      final assistantMessage = _asMap(data['message']);

      final systemData = _asMap(data['context']);

      if (systemData['type'] == 'search_jobs') {
        assistantMessage['jobs'] = _asList(systemData['jobs']);

        assistantMessage['totalJobs'] = systemData['total'];

        assistantMessage['truncated'] = systemData['truncated'] == true;
      }

      final returnedChatId = data['chatId']?.toString() ?? '';

      final reply = assistantMessage['content']?.toString().trim() ?? '';

      if (returnedChatId.isEmpty || reply.isEmpty) {
        throw Exception('Phản hồi chatbot không hợp lệ.');
      }

      setState(() {
        _chatId = returnedChatId;

        _messages.add(assistantMessage);
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _messages.remove(userMessage);

        _inputController.text = message;

        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
        });

        _scrollToBottom();
      }
    }
  }

  // =====================================
  // 3. NEW CONVERSATION
  // =====================================

  void _newChat() {
    if (_busy) {
      return;
    }

    setState(() {
      _chatId = null;
      _error = null;

      _messages.clear();
      _inputController.clear();
    });

    _focusNode.requestFocus();
  }

  // =====================================
  // 4. LOAD CHAT DETAIL
  // =====================================

  Future<void> _openChat(String chatId) async {
    if (_busy) {
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await _api.getDetail(chatId);

      if (!mounted) {
        return;
      }

      final data = _asMap(response['data']);

      final messages = _asList(data['messages']);

      setState(() {
        _chatId = chatId;

        _messages
          ..clear()
          ..addAll(messages);

        _inputController.clear();
      });
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString());
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });

        _scrollToBottom();
      }
    }
  }

  // =====================================
  // 5. CHAT HISTORY
  // =====================================

  Widget _buildInlineHistory() {
    return _ChatHistorySheet(
      api: _api,

      currentChatId: _chatId,

      onSelected: (id) async {
        setState(() {
          _showingHistory = false;
        });

        await _openChat(id);
      },

      onClose: () {
        setState(() {
          _showingHistory = false;
        });
      },

      onDeleted: (id) {
        if (!mounted) {
          return;
        }

        if (_chatId == id) {
          _newChat();
        }
      },
    );
  }

  // =====================================
  // 6. COPY MESSAGE
  // =====================================

  // Convert Markdown to readable text only when copying. The original
  // message remains unchanged in the conversation and its history.
  String _plainMessage(String content) {
    final document = md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    );
    final nodes = document.parseLines(
      content.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n'),
    );
    return nodes
        .map(_plainBlock)
        .where((part) => part.trim().isNotEmpty)
        .join('\n\n')
        .trim();
  }

  String _plainInline(md.Node node) {
    if (node is! md.Element) {
      return node.textContent;
    }
    if (node.tag == 'br') {
      return '\n';
    }
    if (node.tag == 'img') {
      return node.attributes['alt'] ?? '';
    }
    final label = (node.children ?? const <md.Node>[])
        .map(_plainInline)
        .join();
    if (node.tag == 'a') {
      final href = node.attributes['href'] ?? '';
      if (href.isNotEmpty && label != href) {
        return '$label ($href)';
      }
    }
    return label;
  }

  String _plainBlock(md.Node node, {int depth = 0}) {
    if (node is! md.Element) {
      return node.textContent;
    }
    final children = node.children ?? const <md.Node>[];
    switch (node.tag) {
      case 'ul':
      case 'ol':
        var number = int.tryParse(node.attributes['start'] ?? '') ?? 1;
        final lines = <String>[];
        for (final item in children.whereType<md.Element>()) {
          final marker = node.tag == 'ol' ? '${number++}.' : '•';
          final indent = List.filled(depth, '  ').join();
          final parts = <String>[];
          final subLists = <String>[];
          for (final child in item.children ?? const <md.Node>[]) {
            if (child is md.Element &&
                (child.tag == 'ul' || child.tag == 'ol')) {
              subLists.add(_plainBlock(child, depth: depth + 1));
            } else if (child is md.Element && child.tag == 'p') {
              parts.add(_plainInline(child));
              parts.add('\n');
            } else {
              parts.add(_plainInline(child));
            }
          }
          final body = parts.join().trim().replaceAll('\n', '\n$indent  ');
          lines.add('$indent$marker $body');
          lines.addAll(subLists);
        }
        return lines.join('\n');
      case 'table':
      case 'thead':
      case 'tbody':
        return children.map((child) => _plainBlock(child)).join('\n');
      case 'tr':
        return children.map(_plainInline).join(' | ');
      case 'blockquote':
        return children.map((child) => _plainBlock(child)).join('\n\n');
      case 'pre':
        return node.textContent.trimRight();
      case 'hr':
        return '';
      default:
        return _plainInline(node);
    }
  }

  Future<void> _copyMessage(String content) async {
    await Clipboard.setData(ClipboardData(text: _plainMessage(content)));

    if (!mounted) {
      return;
    }
    _showMessage('Đã sao chép nội dung');
  }

  // =====================================
  // 7. HEADER
  // =====================================

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      color: _primary,

      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Trợ lý Salio',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                SizedBox(height: 3),

                Text(
                  'Trợ lý tuyển dụng thông minh',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),

          IconButton(
            tooltip: 'Lịch sử trò chuyện',

            onPressed: _busy
                ? null
                : () {
                    setState(() {
                      _showingHistory = !_showingHistory;
                    });
                  },

            constraints: const BoxConstraints(minWidth: 32, minHeight: 36),

            padding: EdgeInsets.zero,

            icon: Icon(
              _showingHistory ? Icons.chat_bubble_outline : Icons.history,

              color: Colors.white,

              size: 20,
            ),
          ),

          IconButton(
            tooltip: 'Cuộc trò chuyện mới',

            onPressed: _busy
                ? null
                : () {
                    setState(() {
                      _showingHistory = false;
                    });

                    _newChat();
                  },

            constraints: const BoxConstraints(minWidth: 32, minHeight: 36),

            padding: EdgeInsets.zero,

            icon: const Icon(Icons.edit_square, color: Colors.white, size: 19),
          ),

          IconButton(
            tooltip: 'Thu gọn',

            onPressed: widget.onClose,

            constraints: const BoxConstraints(minWidth: 32, minHeight: 36),

            padding: EdgeInsets.zero,

            icon: const Icon(
              Icons.remove_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // 8. EMPTY CONVERSATION
  // =====================================

  Widget _buildWelcome() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Container(
            padding: const EdgeInsets.all(14),

            decoration: BoxDecoration(
              color: Colors.white,

              borderRadius: BorderRadius.circular(12),

              border: Border.all(color: _border),
            ),

            child: Text(
              _isRecruiter
                  ? 'Xin chào! Mình là trợ lý Salio. '
                        'Mình có thể giúp bạn quản lý '
                        'và hỗ trợ công việc tuyển dụng.'
                  : 'Xin chào! Mình là trợ lý Salio. '
                        'Mình có thể giúp bạn tìm việc, '
                        'cải thiện CV và chuẩn bị phỏng vấn.',

              style: const TextStyle(fontSize: 13, color: _navy, height: 1.6),
            ),
          ),

          const SizedBox(height: 16),

          const Text(
            'Bạn có thể hỏi mình:',
            style: TextStyle(fontSize: 12, color: _muted),
          ),

          const SizedBox(height: 10),

          ..._suggestions.map(
            (suggestion) => Padding(
              padding: const EdgeInsets.only(bottom: 8),

              child: OutlinedButton(
                onPressed: _busy
                    ? null
                    : () {
                        _inputController.text = suggestion;

                        _focusNode.requestFocus();
                      },

                style: OutlinedButton.styleFrom(
                  foregroundColor: _navy,

                  backgroundColor: Colors.white,

                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),

                  side: const BorderSide(color: _border),

                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),

                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        suggestion,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),

                    const Icon(Icons.north_east, size: 14, color: _primary),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJobCards(Map<String, dynamic> message) {
    final jobs = _asList(message['jobs']);

    if (jobs.isEmpty) {
      return const SizedBox.shrink();
    }

    final total = message['totalJobs'] ?? jobs.length;

    final truncated = message['truncated'] == true;

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Việc làm tìm thấy ($total)',
            style: const TextStyle(
              color: _navy,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          ...jobs.map((job) {
            final jobId = job['jobId']?.toString() ?? '';

            final title = job['title']?.toString() ?? 'Việc làm';

            final company =
                job['companyName']?.toString() ?? 'Chưa cập nhật công ty';

            final location =
                job['location']?.toString() ?? 'Chưa cập nhật địa điểm';

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      color: _navy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    company,
                    style: const TextStyle(fontSize: 13, color: _muted),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    _formatSalary(job),
                    style: const TextStyle(
                      fontSize: 13,
                      color: _primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    location,
                    style: const TextStyle(fontSize: 13, color: _muted),
                  ),

                  if (widget.onOpenJob != null && jobId.isNotEmpty) ...[
                    const SizedBox(height: 12),

                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _busy
                            ? null
                            : () async {
                                try {
                                  await widget.onOpenJob!.call(jobId);
                                } catch (error) {
                                  if (mounted) {
                                    _showMessage(error.toString());
                                  }
                                }
                              },
                        style: TextButton.styleFrom(foregroundColor: _primary),
                        child: const Text('Xem chi tiết'),
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),

          if (truncated)
            Text(
              'Đang hiển thị ${jobs.length}/$total '
              'việc làm. Bạn có thể tìm kiếm '
              'cụ thể hơn để thu hẹp kết quả.',
              style: const TextStyle(fontSize: 12, color: _muted, height: 1.5),
            ),
        ],
      ),
    );
  }

  // =====================================
  // 9. MESSAGE BUBBLE
  // =====================================

  Widget _buildAssistantContent(BuildContext context, String content) {
    const bodyStyle = TextStyle(fontSize: 14, height: 1.65, color: _navy);
    TextStyle heading(double size) => bodyStyle.copyWith(
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: 1.4,
    );

    return MarkdownBody(
      data: content,
      selectable: true,
      extensionSet: md.ExtensionSet.gitHubFlavored,
      softLineBreak: true,
      fitContent: true,
      // Never load remote images supplied by a generated response.
      imageBuilder: (uri, title, alt) => Text(
        alt?.isNotEmpty == true ? alt! : (title ?? 'Ảnh minh họa'),
        style: bodyStyle,
      ),
      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: bodyStyle,
        h1: heading(19),
        h2: heading(17),
        h3: heading(16),
        h4: heading(15),
        h5: heading(14),
        h6: heading(14),
        strong: bodyStyle.copyWith(fontWeight: FontWeight.w700),
        em: bodyStyle.copyWith(fontStyle: FontStyle.italic),
        listBullet: bodyStyle,
        listIndent: 20,
        blockSpacing: 8,
        a: bodyStyle.copyWith(color: _primary),
        code: bodyStyle.copyWith(
          fontFamily: 'monospace',
          fontSize: 13,
          backgroundColor: _background,
        ),
        tableHead: bodyStyle.copyWith(fontWeight: FontWeight.w700),
        tableBody: bodyStyle,
        blockquoteDecoration: const BoxDecoration(
          color: _background,
          border: Border(left: BorderSide(color: _primary, width: 3)),
        ),
        blockquotePadding: const EdgeInsets.all(10),
      ),
    );
  }

  Widget _buildMessage(Map<String, dynamic> message) {
    final isUser = message['role'] == 'user';

    final content = message['content']?.toString() ?? '';

    return LayoutBuilder(
      builder: (context, constraints) {
        return Align(
          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: constraints.maxWidth * (isUser ? 0.85 : 0.95),
            ),
            child: Column(
              crossAxisAlignment: isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isUser ? _primary : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: isUser ? null : Border.all(color: _border),
                  ),
                  child: isUser
                      ? SelectableText(
                          content,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.65,
                            color: Colors.white,
                          ),
                        )
                      : _buildAssistantContent(context, content),
                ),

                if (!isUser) _buildJobCards(message),

                const SizedBox(height: 4),

                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatDate(message['createdAt']),
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),

                    if (!isUser)
                      IconButton(
                        tooltip: 'Sao chép',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _copyMessage(content),
                        icon: const Icon(
                          Icons.copy_outlined,
                          size: 16,
                          color: _muted,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =====================================
  // 10. MESSAGE LIST
  // =====================================

  Widget _buildMessages() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _primary));
    }

    if (_messages.isEmpty && !_sending) {
      return _buildWelcome();
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      itemCount: _messages.length + (_sending ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _messages.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _primary,
                  ),
                ),
                SizedBox(width: 12),
                Text(
                  'Trợ lý đang trả lời...',
                  style: TextStyle(color: _muted, fontSize: 13),
                ),
              ],
            ),
          );
        }

        return _buildMessage(_messages[index]);
      },
    );
  }

  // =====================================
  // 11. MESSAGE INPUT
  // =====================================

  Widget _buildComposer() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _error!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 13),
              ),
            ),

          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _inputController,
                  focusNode: _focusNode,
                  enabled: !_busy,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: ChatbotApi.maxMessageLength,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: 'Nhập tin nhắn của bạn...',
                    counterText: '',
                    filled: true,
                    fillColor: _background,
                    contentPadding: const EdgeInsets.all(14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: _border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: _border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: _primary),
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 10),

              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _inputController,
                builder: (context, value, child) {
                  final canSend = !_busy && value.text.trim().isNotEmpty;

                  return SizedBox(
                    width: 40,
                    height: 40,
                    child: FilledButton(
                      onPressed: canSend ? _sendMessage : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: _primary,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Icon(Icons.send_rounded, size: 20),
                    ),
                  );
                },
              ),
            ],
          ),

          const SizedBox(height: 10),

          const Text(
            _disclaimer,
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 11, height: 1.4),
          ),
        ],
      ),
    );
  }

  // =====================================
  // 12. BUILD SCREEN
  // =====================================

  @override
  @override
  Widget build(BuildContext context) {
    return Container(
      color: _background,

      child: Column(
        children: [
          _buildHeader(),

          Expanded(
            child: _showingHistory ? _buildInlineHistory() : _buildMessages(),
          ),

          if (!_showingHistory) _buildComposer(),
        ],
      ),
    );
  }
}

// =======================================
// 13. CHAT HISTORY SHEET
// =======================================

class _ChatHistorySheet extends StatefulWidget {
  const _ChatHistorySheet({
    required this.api,
    required this.currentChatId,
    required this.onDeleted,
    required this.onSelected,
    required this.onClose,
  });

  final ChatbotApi api;

  final String? currentChatId;

  final ValueChanged<String> onDeleted;

  final ValueChanged<String> onSelected;

  final VoidCallback onClose;

  @override
  State<_ChatHistorySheet> createState() => _ChatHistorySheetState();
}

class _ChatHistorySheetState extends State<_ChatHistorySheet> {
  List<Map<String, dynamic>> _chats = [];

  bool _loading = true;
  String? _error;
  String? _deletingId;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await widget.api.getHistory();

      if (!mounted) {
        return;
      }

      final data = response['data'];

      setState(() {
        _chats = data is List
            ? data
                  .whereType<Map>()
                  .map((item) => Map<String, dynamic>.from(item))
                  .toList()
            : [];
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _deleteChat(String chatId) async {
    if (_deletingId != null) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa cuộc trò chuyện?'),
        content: const Text(
          'Nội dung trò chuyện sẽ bị xóa '
          'và không thể khôi phục.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) {
      return;
    }

    setState(() {
      _deletingId = chatId;
    });

    try {
      await widget.api.deleteChat(chatId);

      if (!mounted) {
        return;
      }

      setState(() {
        _chats.removeWhere((chat) => chat['chatId'] == chatId);
      });

      widget.onDeleted(chatId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) {
        setState(() {
          _deletingId = null;
        });
      }
    }
  }

  Widget _buildContent() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            TextButton(onPressed: _loadHistory, child: const Text('Thử lại')),
          ],
        ),
      );
    }

    if (_chats.isEmpty) {
      return const Center(
        child: Text(
          'Chưa có cuộc trò chuyện nào.',
          style: TextStyle(color: Color(0xFF74869D)),
        ),
      );
    }

    return ListView.separated(
      itemCount: _chats.length,
      separatorBuilder: (_, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final chat = _chats[index];

        final id = chat['chatId']?.toString() ?? '';

        final title = chat['title']?.toString() ?? 'Cuộc trò chuyện';

        final selected = id == widget.currentChatId;

        return ListTile(
          selected: selected,
          selectedTileColor: const Color(0xFFE8F2FF),
          title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
          onTap: _deletingId != null || id.isEmpty
              ? null
              : () => widget.onSelected(id),
          trailing: _deletingId == id
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : IconButton(
                  tooltip: 'Xóa cuộc trò chuyện',
                  onPressed: _deletingId != null || id.isEmpty
                      ? null
                      : () => _deleteChat(id),
                  icon: const Icon(Icons.delete_outline, size: 20),
                ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),

      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Lịch sử trò chuyện',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),

              IconButton(
                tooltip: 'Quay lại trò chuyện',

                onPressed: _deletingId != null ? null : widget.onClose,

                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),

          const Divider(height: 1),

          Expanded(child: _buildContent()),
        ],
      ),
    );
  }
}

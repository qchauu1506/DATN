import 'package:flutter/material.dart';

import 'chatbot_screen.dart';

class ChatbotWidget extends StatefulWidget {
  const ChatbotWidget({
    super.key,
    required this.token,
    required this.role,
    this.onOpenJob,
  });

  final String token;
  final String role;

  final Future<void> Function(String jobId)? onOpenJob;

  @override
  State<ChatbotWidget> createState() => _ChatbotWidgetState();
}

class _ChatbotWidgetState extends State<ChatbotWidget> {
  static const _primary = Color(0xFF3F78EB);

  OverlayEntry? _overlayEntry;

  bool _isOpen = false;

  // =====================================
  // 1. CREATE CHAT OVERLAY
  // =====================================

  void _createOverlay() {
    if (_overlayEntry != null) {
      return;
    }

    _overlayEntry = OverlayEntry(
      builder: (context) {
        final media = MediaQuery.of(context);

        final screenWidth = media.size.width;

        final screenHeight = media.size.height;

        final isMobile = screenWidth < 600;

        final bottomOffset = isMobile ? 88.0 : 84.0;

        final availableHeight =
            screenHeight -
            media.padding.top -
            media.viewInsets.bottom -
            bottomOffset -
            16;

        final panelHeight = availableHeight.clamp(0.0, 540.0).toDouble();

        final panelWidth = (screenWidth - 24).clamp(0.0, 380.0).toDouble();

        return Positioned(
          right: isMobile ? 12 : 24,

          bottom: bottomOffset + media.viewInsets.bottom,

          width: panelWidth,

          height: panelHeight,

          child: Offstage(
            offstage: !_isOpen,
            child: TickerMode(
              enabled: _isOpen,
              child: Material(
                color: Colors.white,

                elevation: 12,

                shadowColor: Colors.black26,

                borderRadius: BorderRadius.circular(16),

                clipBehavior: Clip.antiAlias,

                child: ChatbotScreen(
                  token: widget.token,

                  role: widget.role,

                  onClose: _closeChatbot,

                  onOpenJob: widget.onOpenJob == null
                      ? null
                      : (jobId) async {
                          _closeChatbot();

                          await widget.onOpenJob!.call(jobId);
                        },
                ),
              ),
            ),
          ),
        );
      },
    );

    Overlay.of(context, rootOverlay: true).insert(_overlayEntry!);
  }

  // =====================================
  // 2. OPEN CHATBOT
  // =====================================

  void _openChatbot() {
    if (!mounted) {
      return;
    }

    setState(() {
      _isOpen = true;
    });

    _createOverlay();

    _overlayEntry?.markNeedsBuild();
  }

  // =====================================
  // 3. MINIMIZE CHATBOT
  // =====================================

  void _closeChatbot() {
    if (!mounted) {
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      _isOpen = false;
    });

    _overlayEntry?.markNeedsBuild();
  }

  // =====================================
  // 4. TOGGLE CHATBOT
  // =====================================

  void _toggleChatbot() {
    if (_isOpen) {
      _closeChatbot();
    } else {
      _openChatbot();
    }
  }

  // =====================================
  // 5. CLEANUP
  // =====================================

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry?.dispose();

    _overlayEntry = null;
  }

  @override
  void didUpdateWidget(covariant ChatbotWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.token != widget.token || oldWidget.role != widget.role) {
      _removeOverlay();
      _isOpen = false;
    }
  }

  @override
  void dispose() {
    _removeOverlay();

    super.dispose();
  }

  // =====================================
  // 6. FLOATING BUTTON
  // =====================================

  @override
  Widget build(BuildContext context) {
    if (widget.role != 'candidate' && widget.role != 'recruiter') {
      return const SizedBox.shrink();
    }

    return FloatingActionButton(
      heroTag: 'salio_chatbot_${widget.role}',

      backgroundColor: _primary,

      foregroundColor: Colors.white,

      elevation: 4,

      shape: const CircleBorder(),

      tooltip: _isOpen ? 'Thu gọn trợ lý' : 'Trợ lý Salio',

      onPressed: _toggleChatbot,

      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),

        child: Icon(
          _isOpen ? Icons.close_rounded : Icons.chat_bubble_outline_rounded,

          key: ValueKey(_isOpen),

          size: 24,
        ),
      ),
    );
  }
}

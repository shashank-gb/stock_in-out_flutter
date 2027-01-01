import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/ai_chat_response.dart';
import '../providers/settings_provider.dart';
import '../providers/store_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/ai_analytics_chart_card.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  final AiChatResponse? analytics;
  final bool isLoading;
  final bool isError;

  ChatMessage({
    required this.text,
    required this.isUser,
    this.analytics,
    this.isLoading = false,
    this.isError = false,
  });
}

class AiChatScreen extends ConsumerStatefulWidget {
  final String? initialPrompt;

  const AiChatScreen({
    super.key,
    this.initialPrompt,
  });

  @override
  ConsumerState<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends ConsumerState<AiChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _isWaitingResponse = false;

  final List<String> _quickPrompts = [
    "sales and purchases summary",
    "low stock items",
    "stock valuation by metal",
    "total catalog valuation",
  ];

  @override
  void initState() {
    super.initState();
    _resetWelcomeMessage();

    if (widget.initialPrompt != null && widget.initialPrompt!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _sendMessage(widget.initialPrompt!);
      });
    }
  }

  void _resetWelcomeMessage() {
    _messages.clear();
    _messages.add(ChatMessage(
      text: '👋 Hello! I am your Stock In&Out AI Analytics Assistant.\nAsk me anything about sales summaries, low stock items, or stock valuation by metal.',
      isUser: false,
    ));
  }

  void _clearChat() {
    setState(() {
      _resetWelcomeMessage();
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage(String text) async {
    final query = text.trim();
    if (query.isEmpty || _isWaitingResponse) return;

    setState(() {
      _messages.add(ChatMessage(text: query, isUser: true));
      _messages.add(ChatMessage(text: 'Analyzing your inventory...', isUser: false, isLoading: true));
      _isWaitingResponse = true;
    });

    _messageController.clear();
    _scrollToBottom();

    final repo = ref.read(repositoryProvider);
    final settings = ref.read(settingsProvider);

    try {
      final response = await repo.askAi(query, language: settings.aiLanguage);

      if (mounted) {
        setState(() {
          _messages.removeLast(); // Remove loading bubble
          _messages.add(ChatMessage(
            text: response.message,
            isUser: false,
            analytics: response,
          ));
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        final cleanMsg = e.toString().replaceAll('ApiException: ', '').replaceAll('Exception: ', '');
        setState(() {
          _messages.removeLast(); // Remove loading bubble
          _messages.add(ChatMessage(
            text: '⚠️ $cleanMsg',
            isUser: false,
            isError: true,
          ));
        });
        _scrollToBottom();
      }
    } finally {
      if (mounted) {
        setState(() => _isWaitingResponse = false);
      }
    }
  }

  String _cleanMarkdownText(String raw) {
    return raw.replaceAll('**', '').replaceAll('*', '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('AI Metric Assistant', style: AppTextStyles.pageTitle),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            tooltip: 'Clear Chat',
            onPressed: _clearChat,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Quick Starter Prompt Chips Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: SizedBox(
                height: 34,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _quickPrompts.length,
                  itemBuilder: (context, idx) {
                    final prompt = _quickPrompts[idx];
                    return GestureDetector(
                      onTap: () => _sendMessage(prompt),
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          prompt,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.brandTeal,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.border),

            // Chat Messages List
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                itemCount: _messages.length,
                itemBuilder: (context, idx) {
                  final msg = _messages[idx];

                  if (msg.isLoading) {
                    return Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(color: AppColors.brandTeal, strokeWidth: 2),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              msg.text,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.brandTeal),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  if (msg.isUser) {
                    return Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              constraints: BoxConstraints(
                                maxWidth: MediaQuery.of(context).size.width * 0.92,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.brandTeal,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                _cleanMarkdownText(msg.text),
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.4,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            InkWell(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: msg.text));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Copied question to clipboard'),
                                    duration: Duration(milliseconds: 1500),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.copy_rounded,
                                      size: 13,
                                      color: Colors.grey.shade600,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.92, // 92% width for charts/tables
                      ),
                      decoration: BoxDecoration(
                        color: msg.isError ? AppColors.dangerRoseSoft : AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: msg.isError ? AppColors.dangerRoseBorder : AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _cleanMarkdownText(msg.text),
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: msg.isError ? AppColors.dangerRose : AppColors.inkPrimary,
                            ),
                          ),

                          // Render Chart / Data Table Card if Analytics Present
                          if (msg.analytics != null && msg.analytics!.data.isNotEmpty)
                            AiAnalyticsChartCard(analytics: msg.analytics!),

                          // Collapsible "View SQL" Toggle Box
                          if (msg.analytics?.executedSql != null && msg.analytics!.executedSql!.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            _SqlExpansionTile(sql: msg.analytics!.executedSql!.trim()),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Bottom Input Bar
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      onSubmitted: _sendMessage,
                      decoration: const InputDecoration(
                        hintText: 'Ask AI about sales, stock or margins...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    icon: _isWaitingResponse
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                    style: IconButton.styleFrom(backgroundColor: AppColors.brandTeal),
                    onPressed: () => _sendMessage(_messageController.text),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SqlExpansionTile extends StatefulWidget {
  final String sql;

  const _SqlExpansionTile({required this.sql});

  @override
  State<_SqlExpansionTile> createState() => _SqlExpansionTileState();
}

class _SqlExpansionTileState extends State<_SqlExpansionTile> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _isExpanded = !_isExpanded),
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _isExpanded ? Icons.code_off : Icons.code,
                  size: 14,
                  color: AppColors.brandNavy,
                ),
                const SizedBox(width: 4),
                Text(
                  _isExpanded ? 'Hide Executed SQL' : 'View Executed SQL',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.brandNavy,
                  ),
                ),
                Icon(
                  _isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                  size: 16,
                  color: AppColors.brandNavy,
                ),
              ],
            ),
          ),
        ),
        if (_isExpanded) ...[
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.brandNavy,
              borderRadius: BorderRadius.circular(8),
            ),
            child: SelectableText(
              widget.sql,
              style: const TextStyle(
                fontSize: 11,
                fontFamily: 'monospace',
                color: Color(0xFFE2E8F0),
                height: 1.3,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

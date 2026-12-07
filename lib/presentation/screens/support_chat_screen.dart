import 'dart:async';

import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends State<SupportChatScreen> {
  late final ApiService _api = widget.apiService ?? ApiService();
  final TextEditingController _message = TextEditingController();
  List<dynamic> _conversations = const [];
  Map<String, dynamic>? _selected;
  List<dynamic> _messages = const [];
  bool _loading = true;
  bool _loadingMessages = false;
  bool _pollingMessages = false;
  bool _sending = false;
  String? _error;
  Timer? _poller;

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  @override
  void dispose() {
    _poller?.cancel();
    _message.dispose();
    super.dispose();
  }

  Future<void> _loadConversations() async {
    try {
      final rows = await _api.getSupportConversations();
      if (!mounted) return;
      setState(() {
        _conversations = rows;
        _loading = false;
        _error = null;
      });
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = failure.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load support history.';
        });
      }
    }
  }

  Future<void> _openConversation(Map<String, dynamic> conversation) async {
    _poller?.cancel();
    setState(() {
      _selected = conversation;
      _messages = const [];
      _loadingMessages = true;
      _error = null;
    });
    await _pollMessages();
    try {
      await _api.updateSupportConversation(
        conversationId: conversation['id'].toString(),
        action: 'read',
      );
      await _loadConversations();
    } on AppFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not update the conversation.');
      }
    }
    if (mounted && _selected?['id'] == conversation['id']) {
      _poller =
          Timer.periodic(const Duration(seconds: 5), (_) => _pollMessages());
    }
  }

  Future<void> _pollMessages() async {
    final selected = _selected;
    if (selected == null || _pollingMessages) return;
    _pollingMessages = true;
    try {
      final rows = await _api.getSupportMessages(selected['id'].toString());
      if (mounted && _selected?['id'] == selected['id']) {
        setState(() {
          _messages = rows;
          _loadingMessages = false;
          _error = null;
        });
      }
    } on AppFailure catch (failure) {
      if (mounted && _selected?['id'] == selected['id']) {
        setState(() {
          _loadingMessages = false;
          _error = failure.message;
        });
      }
    } catch (_) {
      if (mounted && _selected?['id'] == selected['id']) {
        setState(() {
          _loadingMessages = false;
          _error = 'Could not load messages. Please try again.';
        });
      }
    } finally {
      _pollingMessages = false;
    }
  }

  Future<void> _send() async {
    final selected = _selected;
    final text = _message.text.trim();
    if (selected == null || text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _api.sendSupportMessage(
        conversationId: selected['id'].toString(),
        body: text,
      );
      _message.clear();
      await _pollMessages();
      await _loadConversations();
    } on AppFailure catch (failure) {
      _showMessage(failure.message);
    } catch (_) {
      _showMessage('Could not send your message. Please try again.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _reopenConversation() async {
    final selected = _selected;
    if (selected == null) return;
    try {
      await _api.updateSupportConversation(
        conversationId: selected['id'].toString(),
        action: 'reopen',
      );
      await _loadConversations();
      if (mounted) {
        final updated = _conversations
            .where((row) => row is Map && row['id'] == selected['id']);
        if (updated.isNotEmpty) {
          setState(() =>
              _selected = Map<String, dynamic>.from(updated.first as Map));
        }
      }
      await _pollMessages();
    } on AppFailure catch (failure) {
      _showMessage(failure.message);
    } catch (_) {
      _showMessage('Could not reopen this conversation. Please try again.');
    }
  }

  Future<void> _createConversation() async {
    final formKey = GlobalKey<FormState>();
    final subjectController = TextEditingController();
    final descriptionController = TextEditingController();
    final transactionController = TextEditingController();
    var category = 'Other';

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(sheetContext).viewInsets.bottom + 20,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'How can we help?',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Tell us what happened and our team will reply here.',
                    style: TextStyle(color: kTextMuted),
                  ),
                  const SizedBox(height: 18),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Topic'),
                    items: const [
                      'Airtime',
                      'Data',
                      'Payment',
                      'Account',
                      'Other'
                    ]
                        .map((value) =>
                            DropdownMenuItem(value: value, child: Text(value)))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setSheetState(() => category = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: subjectController,
                    maxLength: 160,
                    decoration: const InputDecoration(
                      labelText: 'Subject',
                      hintText: 'A short summary (optional)',
                    ),
                  ),
                  TextFormField(
                    controller: transactionController,
                    decoration: const InputDecoration(
                      labelText: 'Transaction reference',
                      hintText: 'Optional',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: descriptionController,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 4000,
                    decoration: const InputDecoration(
                      labelText: 'Describe the issue',
                      hintText:
                          'Include any details that can help us resolve this.',
                      alignLabelWithHint: true,
                    ),
                    validator: (value) {
                      if ((value ?? '').trim().length < 5) {
                        return 'Please enter at least 5 characters.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        if (formKey.currentState!.validate()) {
                          Navigator.of(sheetContext).pop(true);
                        }
                      },
                      icon: const Icon(Icons.send_outlined),
                      label: const Text('Send to support'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final subject = subjectController.text.trim();
    final description = descriptionController.text.trim();
    final transactionRef = transactionController.text.trim();
    subjectController.dispose();
    descriptionController.dispose();
    transactionController.dispose();
    if (created != true) return;

    try {
      final result = await _api.createSupportConversation(
        category: category,
        subject: subject,
        description: description,
        transactionRef: transactionRef.isEmpty ? null : transactionRef,
      );
      final conversation = result['conversation'];
      await _loadConversations();
      if (conversation is Map && mounted) {
        await _openConversation(Map<String, dynamic>.from(conversation));
      }
      if (mounted) _showMessage('Your message has been sent to support.');
    } on AppFailure catch (failure) {
      _showMessage(failure.message);
    } catch (_) {
      _showMessage('Could not start a conversation. Please try again.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null
        ? ''
        : DateFormat('MMM d, h:mm a').format(date.toLocal());
  }

  Color _statusColor(String status) {
    if (status == 'Resolved') return const Color(0xFF16845B);
    if (status == 'Pending') return const Color(0xFF9A6700);
    return kAccent;
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return Scaffold(
      backgroundColor: kBackground,
      appBar: AppBar(
        leading: selected == null
            ? null
            : IconButton(
                onPressed: () {
                  _poller?.cancel();
                  setState(() {
                    _selected = null;
                    _error = null;
                  });
                },
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back to conversations',
              ),
        title: Text(selected == null ? 'Help & Support' : 'Conversation'),
        actions: [
          IconButton(
            onPressed: _createConversation,
            icon: const Icon(Icons.add_comment_outlined),
            tooltip: 'Start a conversation',
          ),
        ],
      ),
      body: Column(
        children: [
          if (_error != null)
            MaterialBanner(
              content: Text(_error!),
              actions: [
                TextButton(
                  onPressed:
                      selected == null ? _loadConversations : _pollMessages,
                  child: const Text('Retry'),
                ),
              ],
            ),
          Expanded(
            child: selected == null
                ? _buildConversationList()
                : _buildChat(selected),
          ),
        ],
      ),
    );
  }

  Widget _buildConversationList() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null && _conversations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, color: kTextMuted, size: 38),
              const SizedBox(height: 12),
              const Text(
                'Could not load your conversations',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _loadConversations,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }
    if (_conversations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 34,
                backgroundColor: Color(0xFFE7F3ED),
                child: Icon(Icons.support_agent, color: kAccent, size: 34),
              ),
              const SizedBox(height: 16),
              const Text(
                'We’re here to help',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text(
                'Start a conversation and our support team will get back to you.',
                textAlign: TextAlign.center,
                style: TextStyle(color: kTextMuted),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: _createConversation,
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Start a conversation'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadConversations,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 8, 4, 12),
            child: Text(
              'Your conversations',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
          for (final item in _conversations)
            if (item is Map)
              _buildConversationCard(Map<String, dynamic>.from(item)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _createConversation,
            icon: const Icon(Icons.add),
            label: const Text('Start a new conversation'),
          ),
        ],
      ),
    );
  }

  Widget _buildConversationCard(Map<String, dynamic> conversation) {
    final status = conversation['status']?.toString() ?? 'Open';
    final messages = conversation['messages'];
    final latest =
        messages is List && messages.isNotEmpty && messages.first is Map
            ? Map<String, dynamic>.from(messages.first as Map)
            : null;
    final unread = conversation['customerUnread'] is num
        ? (conversation['customerUnread'] as num).toInt()
        : 0;
    final subject = conversation['subject']?.toString().trim();

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openConversation(conversation),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      subject == null || subject.isEmpty
                          ? 'Support conversation'
                          : subject,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                  ),
                  if (unread > 0) ...[
                    const SizedBox(width: 8),
                    CircleAvatar(
                      radius: 11,
                      backgroundColor: kAccent,
                      child: Text('$unread',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 11)),
                    ),
                  ],
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right, color: kTextMuted),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                latest?['body']?.toString() ?? 'No messages yet',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kTextMuted, fontSize: 13),
              ),
              const SizedBox(height: 11),
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: _statusColor(status).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        color: _statusColor(status),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    conversation['category']?.toString() ?? 'Support',
                    style: const TextStyle(color: kTextMuted, fontSize: 12),
                  ),
                  const Spacer(),
                  Text(
                    _formatDate(conversation['lastMessageAt']),
                    style: const TextStyle(color: kTextMuted, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChat(Map<String, dynamic> conversation) {
    final status = conversation['status']?.toString() ?? 'Open';
    final resolved = status == 'Resolved';
    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.support_agent, color: kAccent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      conversation['subject']?.toString().trim().isNotEmpty ==
                              true
                          ? conversation['subject'].toString()
                          : 'Support conversation',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      resolved
                          ? 'This conversation is resolved'
                          : 'Our team will reply as soon as possible',
                      style: const TextStyle(color: kTextMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (resolved)
                TextButton(
                  onPressed: _reopenConversation,
                  child: const Text('Reopen'),
                ),
            ],
          ),
        ),
        Expanded(
          child: _loadingMessages && _messages.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : _error != null && _messages.isEmpty
                  ? const Center(child: Text('Messages are not available right now.'))
              : _messages.isEmpty
                  ? const Center(child: Text('Send a message to get started.'))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      itemCount: _messages.length,
                      itemBuilder: (_, index) {
                        final item = _messages[index];
                        if (item is! Map) return const SizedBox.shrink();
                        final message = Map<String, dynamic>.from(item);
                        final mine = message['senderType'] == 'customer';
                        return Align(
                          alignment: mine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                            ),
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 13, vertical: 10),
                            decoration: BoxDecoration(
                              color: mine ? kAccent : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  mine ? 'You' : 'Support',
                                  style: TextStyle(
                                    color: mine ? Colors.white70 : kTextMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  message['body']?.toString() ?? '',
                                  style: TextStyle(
                                      color:
                                          mine ? Colors.white : kTextPrimary),
                                ),
                                if (_formatDate(message['createdAt'])
                                    .isNotEmpty) ...[
                                  const SizedBox(height: 5),
                                  Text(
                                    _formatDate(message['createdAt']),
                                    style: TextStyle(
                                      color: mine ? Colors.white70 : kTextMuted,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
        if (!resolved)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _message,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 4000,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Write a message',
                        counterText: '',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    tooltip: 'Send message',
                    icon: _sending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                    style: IconButton.styleFrom(backgroundColor: kAccent),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

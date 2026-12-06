import 'dart:async';

import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:flutter/material.dart';

class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends State<SupportChatScreen> {
  late final ApiService _api = widget.apiService ?? ApiService();
  List<dynamic> _conversations = const [];
  Map<String, dynamic>? _selected;
  List<dynamic> _messages = const [];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  final TextEditingController _message = TextEditingController();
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

  Future<void> _loadConversations({bool openLatest = false}) async {
    try {
      final rows = await _api.getSupportConversations();
      if (!mounted) return;
      setState(() {
        _conversations = rows;
        _loading = false;
        _error = null;
      });
      if (openLatest && rows.isNotEmpty) {
        await _openConversation(Map<String, dynamic>.from(rows.first as Map));
      }
    } on AppFailure catch (failure) {
      if (mounted) setState(() { _loading = false; _error = failure.message; });
    } catch (_) {
      if (mounted) setState(() { _loading = false; _error = 'Could not load support history.'; });
    }
  }

  Future<void> _openConversation(Map<String, dynamic> conversation) async {
    _poller?.cancel();
    setState(() { _selected = conversation; _messages = const []; });
    await _pollMessages();
    await _api.updateSupportConversation(conversationId: conversation['id'].toString(), action: 'read');
    _poller = Timer.periodic(const Duration(seconds: 5), (_) => _pollMessages());
  }

  Future<void> _pollMessages() async {
    final selected = _selected;
    if (selected == null) return;
    try {
      final rows = await _api.getSupportMessages(selected['id'].toString());
      if (mounted) setState(() => _messages = rows);
    } catch (_) {}
  }

  Future<void> _send() async {
    final selected = _selected;
    final text = _message.text.trim();
    if (selected == null || text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _api.sendSupportMessage(conversationId: selected['id'].toString(), body: text);
      _message.clear();
      await _pollMessages();
      await _loadConversations();
    } on AppFailure catch (failure) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failure.message)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _createConversation() async {
    final categoryController = TextEditingController(text: 'Other');
    final subjectController = TextEditingController();
    final descriptionController = TextEditingController();
    final transactionController = TextEditingController();
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Start a support complaint', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              TextField(controller: categoryController, decoration: const InputDecoration(labelText: 'Category')),
              const SizedBox(height: 10),
              TextField(controller: subjectController, decoration: const InputDecoration(labelText: 'Subject')),
              const SizedBox(height: 10),
              TextField(controller: transactionController, decoration: const InputDecoration(labelText: 'Transaction reference (optional)')),
              const SizedBox(height: 10),
              TextField(controller: descriptionController, minLines: 3, maxLines: 5, decoration: const InputDecoration(labelText: 'Describe the issue')),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final description = descriptionController.text.trim();
                    if (description.length < 5) return;
                    Navigator.of(sheetContext).pop(true);
                  },
                  child: const Text('Submit complaint'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (created != true) return;
    try {
      final result = await _api.createSupportConversation(
        category: categoryController.text.trim(),
        subject: subjectController.text.trim(),
        description: descriptionController.text.trim(),
        transactionRef: transactionController.text.trim().isEmpty ? null : transactionController.text.trim(),
      );
      final conversation = result['conversation'];
      await _loadConversations(openLatest: false);
      if (conversation is Map) await _openConversation(Map<String, dynamic>.from(conversation));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your complaint has been received.')));
    } on AppFailure catch (failure) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      appBar: AppBar(
        title: const Text('Support'),
        actions: [
          IconButton(onPressed: _createConversation, icon: const Icon(Icons.add_comment_outlined)),
        ],
      ),
      body: Column(
        children: [
          if (_error != null) MaterialBanner(content: Text(_error!), actions: [TextButton(onPressed: _loadConversations, child: const Text('Retry'))]),
          SizedBox(
            height: 106,
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _conversations.isEmpty
                    ? Center(child: ElevatedButton(onPressed: _createConversation, child: const Text('Start support chat')))
                    : ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.all(10),
                        itemCount: _conversations.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, index) {
                          final row = Map<String, dynamic>.from(_conversations[index] as Map);
                          final selected = _selected?['id'] == row['id'];
                          final unread = row['customerUnread'] is num ? (row['customerUnread'] as num).toInt() : 0;
                          return InkWell(
                            onTap: () => _openConversation(row),
                            child: Container(
                              width: 220,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: selected ? kAccent.withValues(alpha: 0.12) : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: selected ? kAccent : kBorderLight),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [Expanded(child: Text(row['subject']?.toString().isNotEmpty == true ? row['subject'].toString() : 'Support conversation', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800))), if (unread > 0) CircleAvatar(radius: 10, backgroundColor: kAccent, child: Text('$unread', style: const TextStyle(color: Colors.white, fontSize: 10)))]),
                                  const SizedBox(height: 6),
                                  Text(row['status']?.toString() ?? 'Open', style: const TextStyle(color: kTextMuted, fontSize: 12)),
                                  Text(row['priority']?.toString() ?? 'Normal', style: const TextStyle(color: kTextMuted, fontSize: 12)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _selected == null
                ? const Center(child: Text('Choose a conversation or start a new one'))
                : ListView.builder(
                    reverse: false,
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (_, index) {
                      final message = Map<String, dynamic>.from(_messages[index] as Map);
                      final mine = message['senderType'] == 'customer';
                      return Align(
                        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 300),
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          decoration: BoxDecoration(
                            color: mine ? kAccent : const Color(0xFFEAF0ED),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            message['body']?.toString() ?? '',
                            style: TextStyle(color: mine ? Colors.white : kTextPrimary),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (_selected != null)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _message,
                        maxLines: 3,
                        minLines: 1,
                        decoration: const InputDecoration(hintText: 'Write a message'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: _sending ? null : _send,
                      icon: _sending ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send),
                      color: kAccent,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

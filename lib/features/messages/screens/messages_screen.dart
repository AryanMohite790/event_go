import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final _supabase = Supabase.instance.client;

  bool _loading = true;
  bool _loadingConversations = false;
  bool _reloadPending = false;

  String? _error;

  List<Map<String, dynamic>> _conversations = [];

  RealtimeChannel? _conversationChannel;
  RealtimeChannel? _messageChannel;

  String get _currentUserId {
    final uid = _supabase.auth.currentUser?.id;

    if (uid == null) return '';

    return 'EVG-${uid.toUpperCase()}';
  }

  @override
  void initState() {
    super.initState();

    _loadConversations();
    _subscribeToUpdates();
  }

  void _subscribeToUpdates() {
    if (_currentUserId.isEmpty) return;

    _conversationChannel = _supabase
        .channel('conversation_updates_$_currentUserId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'conversations',
          callback: (_) {
            _loadConversations();
          },
        )
        .subscribe();

    // Also listen for new messages so inbox previews
    // and conversation ordering stay up to date.
    _messageChannel = _supabase
        .channel('inbox_message_updates_$_currentUserId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          callback: (_) {
            _loadConversations();
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    if (_conversationChannel != null) {
      _supabase.removeChannel(_conversationChannel!);
    }

    if (_messageChannel != null) {
      _supabase.removeChannel(_messageChannel!);
    }

    super.dispose();
  }

  Future<void> _loadConversations() async {
    if (_currentUserId.isEmpty) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Please log in to view messages.';
        });
      }
      return;
    }

    if (_loadingConversations) {
      _reloadPending = true;
      return;
    }

    _loadingConversations = true;
    try {
      final rows = await _supabase
          .from('conversations')
          .select()
          .or(
            'user_one_id.eq.$_currentUserId,'
            'user_two_id.eq.$_currentUserId',
          );

      final conversations = List<Map<String, dynamic>>.from(rows);
      if (conversations.isEmpty) {
        if (mounted) {
          setState(() {
            _conversations = [];
            _loading = false;
            _error = null;
          });
        }
        return;
      }

      final otherIds = conversations.map((conversation) {
        final first = conversation['user_one_id'].toString();
        final second = conversation['user_two_id'].toString();
        return first == _currentUserId ? second : first;
      }).toSet().toList();

      final conversationIds = conversations
          .map((conversation) => conversation['conversation_id'])
          .whereType<Object>()
          .toList();

      // Fetch related inbox data in batches instead of issuing two queries
      // for every conversation.
      final responses = await Future.wait([
        _supabase.from('profiles')
            .select('user_id, name, username, image_path')
            .inFilter('user_id', otherIds),
        _supabase.from('messages')
            .select('conversation_id, content, created_at')
            .inFilter('conversation_id', conversationIds)
            .order('created_at', ascending: false)
            .limit(1000),
      ]);

      final profiles = <String, Map<String, dynamic>>{
        for (final profile in responses[0])
          profile['user_id'].toString(): Map<String, dynamic>.from(profile),
      };
      final latestMessages = <String, Map<String, dynamic>>{};
      for (final message in responses[1]) {
        final id = message['conversation_id'].toString();
        latestMessages.putIfAbsent(
          id,
          () => Map<String, dynamic>.from(message),
        );
      }

      for (final conversation in conversations) {
        final first = conversation['user_one_id'].toString();
        final second = conversation['user_two_id'].toString();
        final otherId = first == _currentUserId ? second : first;
        final conversationId = conversation['conversation_id'].toString();
        conversation['other_user'] = profiles[otherId];
        conversation['latest_message'] = latestMessages[conversationId];
      }

      conversations.sort((a, b) {
        final aTime = a['latest_message']?['created_at'] ?? a['created_at'];
        final bTime = b['latest_message']?['created_at'] ?? b['created_at'];
        final aDate = DateTime.tryParse(aTime.toString()) ?? DateTime(1970);
        final bDate = DateTime.tryParse(bTime.toString()) ?? DateTime(1970);
        return bDate.compareTo(aDate);
      });

      if (!mounted) return;
      setState(() {
        _conversations = conversations;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      debugPrint('INBOX LOAD ERROR: $error');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load messages. Pull down to try again.';
      });
    } finally {
      _loadingConversations = false;
      if (_reloadPending && mounted) {
        _reloadPending = false;
        _loadConversations();
      }
    }
  }

  String _newId(String prefix) {
    final random = Random.secure().nextInt(999999);

    return '$prefix-${DateTime.now().microsecondsSinceEpoch}-$random';
  }

  Future<void> _searchUser() async {
    final controller = TextEditingController();

    final evgId = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start a conversation'),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Enter EVG ID',
            hintText: 'EVG-XXXXXXXX',
            prefixIcon: Icon(Icons.person_search),
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context, controller.text.trim().toUpperCase());
            },
            child: const Text('Search'),
          ),
        ],
      ),
    );

    controller.dispose();

    if (evgId == null || evgId.isEmpty || !mounted) return;

    if (evgId == _currentUserId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You cannot message yourself.')),
      );
      return;
    }

    try {
      final profile = await _supabase
          .from('profiles')
          .select('user_id, name, username, image_path')
          .eq('user_id', evgId)
          .maybeSingle();

      if (!mounted) return;

      if (profile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User not found. Check the EVG ID.')),
        );
        return;
      }

      await _openOrCreateConversation(evgId, profile);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not search user: $e')));
    }
  }

  Future<void> _openOrCreateConversation(
    String otherUserId,
    Map<String, dynamic> profile,
  ) async {
    try {
      final existing = await _supabase
          .from('conversations')
          .select()
          .or(
            'and(user_one_id.eq.$_currentUserId,user_two_id.eq.$otherUserId),'
            'and(user_one_id.eq.$otherUserId,user_two_id.eq.$_currentUserId)',
          )
          .limit(1)
          .maybeSingle();

      String conversationId;

      if (existing != null) {
        conversationId = existing['conversation_id'].toString();
      } else {
        conversationId = _newId('CONV');

        // The database constraint requires user_one_id to be
        // alphabetically smaller than user_two_id. Always normalize
        // the pair so either participant can start the conversation.
        final participants = [_currentUserId, otherUserId]..sort();

        await _supabase.from('conversations').insert({
          'conversation_id': conversationId,
          'user_one_id': participants[0],
          'user_two_id': participants[1],
        });
      }

      if (!mounted) return;

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _ChatScreen(
            conversationId: conversationId,
            otherUserId: otherUserId,
            otherUserName: profile['name']?.toString() ?? 'User',
          ),
        ),
      );

      if (mounted) {
        await _loadConversations();
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open conversation: $e')),
      );
    }
  }

  Future<void> _openExistingConversation(
    Map<String, dynamic> conversation,
  ) async {
    final profile = conversation['other_user'] as Map<String, dynamic>?;

    final otherUserId = conversation['user_one_id'] == _currentUserId
        ? conversation['user_two_id'].toString()
        : conversation['user_one_id'].toString();

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ChatScreen(
          conversationId: conversation['conversation_id'].toString(),
          otherUserId: otherUserId,
          otherUserName: profile?['name']?.toString() ?? 'User',
        ),
      ),
    );

    if (mounted) {
      await _loadConversations();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Messages',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: _searchUser,
            tooltip: 'New conversation',
            icon: const Icon(Icons.edit_square),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 45),
                    const SizedBox(height: 12),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _loadConversations,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : _conversations.isEmpty
          ? _EmptyMessages(onStart: _searchUser)
          : RefreshIndicator(
              onRefresh: _loadConversations,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: _conversations.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, indent: 76),
                itemBuilder: (context, index) {
                  final conversation = _conversations[index];

                  final profile =
                      conversation['other_user'] as Map<String, dynamic>?;

                  final name = profile?['name']?.toString() ?? 'User';

                  final username = profile?['username']?.toString();

                  final message =
                      conversation['latest_message']?['content']?.toString() ??
                      'Start a conversation';

                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 7,
                    ),
                    leading: CircleAvatar(
                      radius: 25,
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'U',
                      ),
                    ),
                    title: Text(
                      name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      username == null || username.isEmpty
                          ? message
                          : '@$username · $message',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 20),
                    onTap: () => _openExistingConversation(conversation),
                  );
                },
              ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _searchUser,
        tooltip: 'New message',
        child: const Icon(Icons.add_comment_outlined),
      ),
    );
  }
}

class _EmptyMessages extends StatelessWidget {
  final VoidCallback onStart;

  const _EmptyMessages({required this.onStart});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chat_bubble_outline_rounded,
              size: 75,
              color: color.primary,
            ),
            const SizedBox(height: 20),
            const Text(
              'Your conversations start here',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              'Connect with event hosts, community members and friends.',
              textAlign: TextAlign.center,
              style: TextStyle(color: color.onSurfaceVariant),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.person_search),
              label: const Text('Find people'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatScreen extends StatefulWidget {
  final String conversationId;
  final String otherUserId;
  final String otherUserName;

  const _ChatScreen({
    required this.conversationId,
    required this.otherUserId,
    required this.otherUserName,
  });

  @override
  State<_ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<_ChatScreen> {
  final _supabase = Supabase.instance.client;

  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  bool _sending = false;

  late final String _currentUserId;

  String _newMessageId() {
    return 'MSG-${DateTime.now().microsecondsSinceEpoch}-'
        '${Random.secure().nextInt(999999)}';
  }

  @override
  void initState() {
    super.initState();

    final uid = _supabase.auth.currentUser?.id;

    _currentUserId = uid == null ? '' : 'EVG-${uid.toUpperCase()}';
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();

    if (content.isEmpty || _sending) return;

    if (_currentUserId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to send messages.')),
      );
      return;
    }

    setState(() {
      _sending = true;
    });

    try {
      await _supabase.from('messages').insert({
        'message_id': _newMessageId(),
        'conversation_id': widget.conversationId,
        'sender_id': _currentUserId,
        'content': content,
      });

      _messageController.clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Message could not be sent: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.otherUserName,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              widget.otherUserId,
              style: TextStyle(fontSize: 11, color: color.onSurfaceVariant),
            ),
          ],
        ),
      ),
      backgroundColor: const Color(0xFFFFF8FA),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _supabase
                  .from('messages')
                  .stream(primaryKey: ['message_id'])
                  .eq('conversation_id', widget.conversationId)
                  .order('created_at'),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Could not load messages: ${snapshot.error}'),
                  );
                }

                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final messages = List<Map<String, dynamic>>.from(snapshot.data!);
                messages.sort((a, b) {
                  final aTime = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(1970);
                  final bTime = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(1970);
                  final byTime = aTime.compareTo(bTime);
                  if (byTime != 0) return byTime;
                  return (a['message_id']?.toString() ?? '').compareTo(
                    b['message_id']?.toString() ?? '',
                  );
                });

                if (messages.isEmpty) {
                  return Center(
                    child: Text(
                      'Say hello to ${widget.otherUserName}!',
                      style: TextStyle(color: color.onSurfaceVariant),
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollController,
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[messages.length - 1 - index];

                    final isMine = message['sender_id'] == _currentUserId;

                    return Align(
                      alignment: isMine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.78,
                        ),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: isMine
                              ? const Color(0xFFF04465)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          message['content']?.toString() ?? '',
                          style: TextStyle(
                            color: isMine ? Colors.white : const Color(0xFF29232A),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Write a message...',
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: const BorderSide(color: Color(0xFFEADDE2)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: const BorderSide(color: Color(0xFFEADDE2)),
                        ),
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _sendMessage,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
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

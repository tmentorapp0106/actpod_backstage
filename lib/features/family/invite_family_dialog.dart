import 'package:actpod_studio/api/family_api.dart';
import 'package:actpod_studio/api/user_system_api.dart';
import 'package:actpod_studio/features/create_story/models/user_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

class InviteFamilyDialog extends StatefulWidget {
  const InviteFamilyDialog({
    super.key,
    required this.familyId,
    required this.isOwner,
  });
  final String familyId;
  final bool isOwner;

  @override
  State<InviteFamilyDialog> createState() => _InviteFamilyDialogState();
}

class _InviteFamilyDialogState extends State<InviteFamilyDialog> {
  final _query = TextEditingController();
  final _api = FamilyApi();
  List<UserInfo>? _results;
  UserInfo? _selected;
  bool _busy = false;
  String? _error;
  String _role = 'member';
  String? _agentId;
  bool _loadingAgents = false;
  String? _agentError;
  final List<Map<String, dynamic>> _agents = [];

  @override
  void initState() {
    super.initState();
    if (widget.isOwner) _loadAgents();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  String _message(Object error) {
    if (error is DioError) {
      final body = error.response?.data;
      if (body is Map &&
          body['message'] is String &&
          (body['message'] as String).isNotEmpty) {
        return body['message'] as String;
      }
      return '連線失敗，請稍後再試';
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  Future<void> _loadAgents() async {
    if (_loadingAgents) return;
    setState(() {
      _loadingAgents = true;
      _agentError = null;
      _agents.clear();
      _agentId = null;
    });
    try {
      String? cursor;
      final seen = <String>{};
      final userIds = <String>{};
      do {
        final response = await _api.getFamilyMembers(
          familyId: widget.familyId,
          status: 'active',
          limit: 100,
          cursor: cursor,
        );
        final body = response.data;
        if (body is! Map || body['code'] != '0000') {
          throw Exception(
            body is Map ? body['message'] ?? '載入經紀名單失敗' : '載入經紀名單失敗',
          );
        }
        final data = body['data'];
        if (data is! Map ||
            data['items'] is! List ||
            data['hasMore'] is! bool) {
          throw Exception('經紀名單格式錯誤');
        }
        for (final item in data['items'] as List) {
          if (item is Map &&
              item['status'] == 'active' &&
              (item['role'] == 'owner' || item['role'] == 'agent') &&
              item['userId'] is String &&
              (item['userId'] as String).isNotEmpty &&
              userIds.add(item['userId'] as String)) {
            _agents.add(Map<String, dynamic>.from(item));
          }
        }
        if (data['hasMore'] != true) break;
        final next = data['nextCursor'];
        if (next is! String || next.isEmpty || !seen.add(next)) {
          throw Exception('經紀名單分頁資料錯誤');
        }
        cursor = next;
      } while (true);
      if (mounted) setState(() => _loadingAgents = false);
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadingAgents = false;
          _agents.clear();
          _agentError = _message(error);
        });
      }
    }
  }

  Future<void> _search() async {
    if (_busy) return;
    final query = _query.text.trim();
    if (query.isEmpty) {
      setState(() => _error = '請輸入使用者暱稱');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _results = null;
    });
    try {
      final result = await UserApi().searchUser(query);
      if (result.code != '0000') {
        throw Exception(result.message.isNotEmpty ? result.message : '搜尋失敗');
      }
      if (mounted) {
        setState(() {
          _results = result.users
              .where((user) => user.userId.isNotEmpty)
              .toList();
          _busy = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _message(error);
        });
      }
    }
  }

  Future<void> _send() async {
    if (_busy || _selected == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final response = await _api.inviteMember(
        familyId: widget.familyId,
        userId: _selected!.userId,
        role: widget.isOwner ? _role : null,
        assignedAgentUserId: widget.isOwner && _role == 'member'
            ? _agentId
            : null,
      );
      final body = response.data;
      if (body is! Map || body['code'] != '0000') {
        throw Exception(body is Map ? body['message'] ?? '邀請失敗' : '邀請失敗');
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _message(error);
        });
      }
    }
  }

  String _agentLabel(Map<String, dynamic> member) {
    final info = member['userInfo'];
    final name = info is Map ? (info['nickname'] ?? info['name']) : null;
    final id = member['userId'].toString();
    final role = member['role'] == 'owner' ? '家族長' : '經紀';
    return name is String && name.isNotEmpty
        ? '$name（$role · $id）'
        : '$id（$role）';
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: const Text('邀請加入家族'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_selected == null) ...[
                TextField(
                  controller: _query,
                  enabled: !_busy,
                  decoration: const InputDecoration(labelText: '使用者暱稱'),
                  onChanged: (_) => setState(() {
                    _results = null;
                    _error = null;
                  }),
                  onSubmitted: (_) => _search(),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _search,
                  icon: const Icon(Icons.search),
                  label: Text(_busy ? '搜尋中…' : '搜尋'),
                ),
                if (_results != null) ...[
                  const SizedBox(height: 16),
                  Text('搜尋結果', style: Theme.of(context).textTheme.titleMedium),
                  if (_results!.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('找不到使用者，請嘗試其他暱稱。'),
                    ),
                  for (final user in _results!)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundImage: user.avatarUrl.isEmpty
                            ? null
                            : NetworkImage(user.avatarUrl),
                        child: user.avatarUrl.isEmpty
                            ? const Icon(Icons.person)
                            : null,
                      ),
                      title: Text(user.name.isEmpty ? '未設定暱稱' : user.name),
                      subtitle: SelectableText('使用者 ID：${user.userId}'),
                      trailing: TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _selected = user;
                                _error = null;
                              }),
                        child: const Text('選擇'),
                      ),
                    ),
                ],
              ] else ...[
                const Text('邀請對象'),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundImage: _selected!.avatarUrl.isEmpty
                        ? null
                        : NetworkImage(_selected!.avatarUrl),
                    child: _selected!.avatarUrl.isEmpty
                        ? const Icon(Icons.person)
                        : null,
                  ),
                  title: Text(
                    _selected!.name.isEmpty ? '未設定暱稱' : _selected!.name,
                  ),
                  subtitle: SelectableText('使用者 ID：${_selected!.userId}'),
                ),
                if (widget.isOwner) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _role,
                    decoration: const InputDecoration(labelText: '邀請身分'),
                    items: const [
                      DropdownMenuItem(value: 'member', child: Text('成員')),
                      DropdownMenuItem(value: 'agent', child: Text('經紀')),
                    ],
                    onChanged: _busy
                        ? null
                        : (value) => setState(() {
                            _role = value!;
                            _agentId = null;
                          }),
                  ),
                  if (_role == 'member') ...[
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _agentId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: '負責經紀（選填）'),
                      hint: Text(_loadingAgents ? '載入經紀名單中…' : '暫不指派'),
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('暫不指派'),
                        ),
                        for (final agent in _agents)
                          DropdownMenuItem(
                            value: agent['userId'].toString(),
                            child: Text(
                              _agentLabel(agent),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _busy || _loadingAgents
                          ? null
                          : (value) => setState(() => _agentId = value),
                    ),
                    if (_agentError != null)
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('無法載入經紀名單：$_agentError'),
                          TextButton(
                            onPressed: _busy ? null : _loadAgents,
                            child: const Text('重新載入'),
                          ),
                        ],
                      ),
                  ],
                ] else
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('對方接受邀請後，將成為家族成員，並由你擔任負責經紀。'),
                  ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy
              ? null
              : () {
                  if (_selected == null) {
                    Navigator.pop(context);
                  } else {
                    setState(() {
                      _selected = null;
                      _error = null;
                    });
                  }
                },
          child: Text(_selected == null ? '取消' : '上一步'),
        ),
        if (_selected != null)
          FilledButton(
            onPressed: _busy ? null : _send,
            child: Text(_busy ? '送出中…' : '送出邀請'),
          ),
      ],
    ),
  );
}

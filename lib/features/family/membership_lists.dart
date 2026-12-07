import 'package:actpod_studio/api/family_api.dart';
import 'package:actpod_studio/features/family/assigned_agent_row.dart';
import 'package:actpod_studio/features/family/manage_member_dialog.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

class MyMemberships extends StatelessWidget {
  const MyMemberships({super.key, required this.onChanged});
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) =>
      _MembershipList(my: true, onChanged: onChanged);
}

class FamilyMembers extends StatelessWidget {
  const FamilyMembers({
    super.key,
    required this.familyId,
    this.isOwner = false,
    this.onChanged,
  });
  final String familyId;
  final bool isOwner;
  final VoidCallback? onChanged;
  @override
  Widget build(BuildContext context) => _MembershipList(
    my: false,
    familyId: familyId,
    isOwner: isOwner,
    onChanged: onChanged,
  );
}

class _MembershipList extends StatefulWidget {
  const _MembershipList({
    required this.my,
    this.familyId,
    this.onChanged,
    this.isOwner = false,
  });
  final bool my;
  final String? familyId;
  final VoidCallback? onChanged;
  final bool isOwner;
  @override
  State<_MembershipList> createState() => _MembershipListState();
}

class _MembershipListState extends State<_MembershipList> {
  final _api = FamilyApi();
  final _items = <Map<String, dynamic>>[];
  final _seen = <String>{};
  String? _cursor;
  String? _error;
  String? _role;
  String _status = 'invited';
  bool _loading = false;
  bool _hasMore = true;
  String? _responding;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _MembershipList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.familyId != widget.familyId) _load(reset: true);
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

  Future<void> _load({bool reset = false}) async {
    if (_loading || _responding != null) return;
    if (reset) {
      _items.clear();
      _seen.clear();
      _cursor = null;
      _hasMore = true;
    }
    if (!_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = widget.my
          ? await _api.getMyFamilyMemberships(
              status: _status,
              limit: 20,
              cursor: _cursor,
            )
          : await _api.getFamilyMembers(
              familyId: widget.familyId!,
              status: 'active',
              role: _role,
              limit: 20,
              cursor: _cursor,
            );
      final body = response.data;
      if (body is! Map || body['code'] != '0000') {
        throw Exception(body is Map ? body['message'] ?? '載入失敗' : '載入失敗');
      }
      final data = body['data'];
      if (data is! Map || data['items'] is! List || data['hasMore'] is! bool) {
        throw Exception('列表資料格式錯誤');
      }
      final more = data['hasMore'] as bool;
      final next = data['nextCursor'];
      if (more && (next is! String || next.isEmpty || _seen.contains(next))) {
        throw Exception('列表分頁資料錯誤');
      }
      final items = (data['items'] as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (!mounted) return;
      setState(() {
        _items.addAll(items);
        _hasMore = more;
        _cursor = more ? next as String : null;
        if (_cursor != null) _seen.add(_cursor!);
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _message(error);
        });
      }
    }
  }

  Future<void> _respond(Map<String, dynamic> item, String decision) async {
    final id = item['id'];
    if (id is! String || id.isEmpty || _responding != null || _loading) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(decision == 'accept' ? '接受家族邀請' : '拒絕家族邀請'),
        content: Text(decision == 'accept' ? '確定接受這個家族的邀請？' : '確定拒絕這個家族的邀請？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('確認'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    setState(() {
      _responding = id;
      _error = null;
    });
    try {
      final response = await _api.respondToMembership(
        memberId: id,
        decision: decision,
      );
      final body = response.data;
      if (body is! Map || body['code'] != '0000') {
        throw Exception(body is Map ? body['message'] ?? '回覆失敗' : '回覆失敗');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(decision == 'accept' ? '已接受家族邀請' : '已拒絕家族邀請')),
      );
      widget.onChanged?.call();
    } catch (error) {
      if (mounted) {
        setState(() {
          _responding = null;
          _error = _message(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.my ? '我的邀請與申請' : '家族成員',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: '重新整理列表',
                onPressed: _loading || _responding != null
                    ? null
                    : () => _load(reset: true),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (widget.my)
            Wrap(
              spacing: 8,
              children: [
                for (final filter in const [
                  ('invited', '待回覆邀請'),
                  ('pending', '審核中申請'),
                ])
                  ChoiceChip(
                    label: Text(filter.$2),
                    selected: _status == filter.$1,
                    onSelected: _loading || _responding != null
                        ? null
                        : (_) {
                            if (_status != filter.$1) {
                              _status = filter.$1;
                              _load(reset: true);
                            }
                          },
                  ),
              ],
            )
          else
            DropdownButtonFormField<String>(
              initialValue: _role,
              decoration: const InputDecoration(labelText: '角色篩選'),
              items: const [
                DropdownMenuItem<String>(value: null, child: Text('全部角色')),
                DropdownMenuItem(value: 'owner', child: Text('家族長')),
                DropdownMenuItem(value: 'agent', child: Text('經紀')),
                DropdownMenuItem(value: 'member', child: Text('成員')),
              ],
              onChanged: _loading
                  ? null
                  : (value) {
                      _role = value;
                      _load(reset: true);
                    },
            ),
          const SizedBox(height: 12),
          for (final item in _items) _tile(item),
          if (_items.isEmpty && !_loading && _error == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                widget.my
                    ? (_status == 'invited' ? '目前沒有待回覆的邀請' : '目前沒有審核中的申請')
                    : '目前沒有符合條件的成員',
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                '操作失敗：$_error',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null && _responding == null)
            TextButton(
              onPressed: () => _load(reset: true),
              child: const Text('重新載入'),
            )
          else if (_hasMore)
            TextButton(
              onPressed: _responding == null ? _load : null,
              child: const Text('載入更多'),
            ),
        ],
      ),
    ),
  );

  Widget _tile(Map<String, dynamic> item) {
    final info = item[widget.my ? 'familyInfo' : 'userInfo'];
    final infoMap = info is Map ? info : const {};
    final name = widget.my
        ? infoMap['name']
        : (infoMap['nickname'] ?? infoMap['name']);
    final id = item[widget.my ? 'familyId' : 'userId']?.toString() ?? '';
    final avatar = infoMap[widget.my ? 'imageUrl' : 'avatarUrl'];
    final role = switch (item['role']) {
      'owner' => '家族長',
      'agent' => '經紀',
      'member' => '成員',
      _ => '未知身分',
    };
    final agentInfo = item['assignedAgentInfo'];
    final agentName = agentInfo is Map
        ? (agentInfo['nickname'] ?? agentInfo['name'])
        : null;
    final agentId = item['assignedAgentUserId']?.toString() ?? '';
    final agentLabel = agentName is String && agentName.isNotEmpty
        ? agentName
        : agentId;
    final title = name is String && name.isNotEmpty
        ? name
        : id.isNotEmpty
        ? id
        : '資料未提供';
    final status = switch (item['status']) {
      'invited' => '待回覆',
      'pending' => '審核中',
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundImage: avatar is String && avatar.isNotEmpty
                  ? NetworkImage(avatar)
                  : null,
              child: avatar is String && avatar.isNotEmpty
                  ? null
                  : Icon(widget.my ? Icons.groups : Icons.person),
            ),
            title: Text(title),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (name is String && name.isNotEmpty && id.isNotEmpty)
                  SelectableText('${widget.my ? '家族' : '使用者'} ID：$id'),
                Text('$role${status != null ? ' · $status' : ''}'),
                if (agentLabel.isNotEmpty)
                  AssignedAgentRow(
                    label: agentLabel,
                    avatarUrl:
                        agentInfo is Map && agentInfo['avatarUrl'] is String
                        ? agentInfo['avatarUrl'] as String
                        : null,
                  ),
              ],
            ),
          ),
          if (widget.my && item['status'] == 'invited')
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed:
                      _responding == null &&
                          !_loading &&
                          item['id'] is String &&
                          (item['id'] as String).isNotEmpty
                      ? () => _respond(item, 'reject')
                      : null,
                  child: const Text('拒絕'),
                ),
                FilledButton(
                  onPressed:
                      _responding == null &&
                          !_loading &&
                          item['id'] is String &&
                          (item['id'] as String).isNotEmpty
                      ? () => _respond(item, 'accept')
                      : null,
                  child: Text(_responding == item['id'] ? '處理中…' : '接受邀請'),
                ),
              ],
            ),
          if (!widget.my &&
              widget.isOwner &&
              item['role'] == 'member' &&
              item['status'] == 'active' &&
              item['id'] is String &&
              (item['id'] as String).isNotEmpty)
            TextButton(
              onPressed: () async {
                final changed = await manageFamilyMember(
                  context,
                  familyId: widget.familyId!,
                  member: item,
                  review: false,
                );
                if (!mounted) return;
                if (changed == true) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('已更新負責經紀')));
                  widget.onChanged?.call();
                }
              },
              child: const Text('指派經紀'),
            ),
          const Divider(),
        ],
      ),
    );
  }
}

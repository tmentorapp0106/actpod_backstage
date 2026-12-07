import 'package:actpod_studio/api/family_api.dart';
import 'package:actpod_studio/features/family/assigned_agent_row.dart';
import 'package:actpod_studio/features/family/manage_member_dialog.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

class InvitedMembers extends StatefulWidget {
  const InvitedMembers({
    super.key,
    required this.familyId,
    this.pending = false,
    this.onChanged,
  });
  final String familyId;
  final bool pending;
  final VoidCallback? onChanged;

  @override
  State<InvitedMembers> createState() => _InvitedMembersState();
}

class _InvitedMembersState extends State<InvitedMembers> {
  final _api = FamilyApi();
  final _items = <Map<String, dynamic>>[];
  final _cursors = <String>{};
  String? _nextCursor;
  String? _error;
  bool _loading = false;
  bool _hasMore = true;
  String? _working;

  Future<void> _manage(Map<String, dynamic> item, {bool review = false}) async {
    final result = await manageFamilyMember(
      context,
      familyId: widget.familyId,
      member: item,
      review: review,
    );
    if (result == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(review ? '已通過加入申請' : '已更新負責經紀')));
      widget.onChanged?.call();
    }
  }

  Future<void> _reject(Map<String, dynamic> item) async {
    final id = item['id'];
    if (id is! String || id.isEmpty || _working != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('拒絕加入申請'),
        content: const Text('確定要拒絕這筆申請嗎？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('確認拒絕'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _working = id;
      _error = null;
    });
    try {
      final response = await _api.respondToMembership(
        memberId: id,
        decision: 'reject',
      );
      final body = response.data;
      if (body is! Map || body['code'] != '0000') {
        throw Exception(body is Map ? body['message'] ?? '拒絕申請失敗' : '拒絕申請失敗');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已拒絕加入申請')));
      widget.onChanged?.call();
    } catch (error) {
      if (!mounted) return;
      final body = error is DioError ? error.response?.data : null;
      setState(() {
        _working = null;
        _error = body is Map && body['message'] is String
            ? body['message'] as String
            : error is DioError
            ? '連線失敗，請稍後再試'
            : error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading) return;
    if (refresh) {
      _items.clear();
      _cursors.clear();
      _nextCursor = null;
      _hasMore = true;
    }
    if (!_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _api.getFamilyMembers(
        familyId: widget.familyId,
        status: widget.pending ? 'pending' : 'invited',
        limit: 20,
        cursor: _nextCursor,
      );
      final body = response.data;
      if (body is! Map || body['code'] != '0000') {
        throw Exception(
          body is Map ? body['message'] ?? '無法載入邀請名單' : '無法載入邀請名單',
        );
      }
      final data = body['data'];
      if (data is! Map || data['items'] is! List || data['hasMore'] is! bool) {
        throw Exception('邀請名單格式錯誤');
      }
      final hasMore = data['hasMore'] as bool;
      final next = data['nextCursor'];
      if (hasMore &&
          (next is! String || next.isEmpty || _cursors.contains(next))) {
        throw Exception('邀請名單分頁資料錯誤');
      }
      final items = (data['items'] as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (!mounted) return;
      setState(() {
        _items.addAll(items);
        _hasMore = hasMore;
        _nextCursor = hasMore ? next as String : null;
        if (_nextCursor != null) _cursors.add(_nextCursor!);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      var message = error.toString().replaceFirst('Exception: ', '');
      if (error is DioError) {
        final body = error.response?.data;
        message = body is Map && body['message'] is String
            ? body['message'] as String
            : '連線失敗，請稍後再試';
      }
      setState(() {
        _loading = false;
        _error = message;
      });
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
                  widget.pending ? '待審申請' : '邀請中的成員',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                onPressed: _loading ? null : () => _load(refresh: true),
                tooltip: '重新整理邀請名單',
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          Text(
            widget.pending ? '審核使用者的加入申請。' : '等待對方接受或拒絕邀請。',
            style: const TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 12),
          for (final item in _items) ...[
            _InvitationTile(item: item, pending: widget.pending),
            if (item['id'] is String &&
                (item['id'] as String).isNotEmpty &&
                item['role'] == 'member')
              Wrap(
                spacing: 8,
                children: [
                  if (widget.pending)
                    OutlinedButton(
                      onPressed: _working == null
                          ? () => _manage(item, review: true)
                          : null,
                      child: const Text('通過申請'),
                    )
                  else
                    TextButton(
                      onPressed: _working == null ? () => _manage(item) : null,
                      child: const Text('指派經紀'),
                    ),
                  if (widget.pending)
                    TextButton(
                      onPressed: _working == null ? () => _reject(item) : null,
                      child: const Text('拒絕'),
                    ),
                ],
              ),
          ],
          if (_items.isEmpty && !_loading && _error == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(widget.pending ? '目前沒有待審申請' : '目前沒有邀請中的成員'),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                '載入失敗：$_error',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            TextButton(onPressed: _load, child: const Text('重新嘗試'))
          else if (_hasMore)
            TextButton(onPressed: _load, child: const Text('載入更多')),
        ],
      ),
    ),
  );
}

class _InvitationTile extends StatelessWidget {
  const _InvitationTile({required this.item, required this.pending});
  final Map<String, dynamic> item;
  final bool pending;
  @override
  Widget build(BuildContext context) {
    final info = item['userInfo'];
    final name = info is Map ? (info['nickname'] ?? info['name']) : null;
    final avatar = info is Map ? info['avatarUrl'] : null;
    final id = item['userId']?.toString() ?? '';
    final role = switch (item['role']) {
      'owner' => '家族長',
      'agent' => '經紀',
      'member' => '成員',
      _ => '未知身分',
    };
    final agent = item['assignedAgentInfo'];
    final agentName = agent is Map
        ? (agent['nickname'] ?? agent['name'])
        : null;
    final agentId = item['assignedAgentUserId']?.toString() ?? '';
    final agentLabel = agentName is String && agentName.isNotEmpty
        ? agentName
        : agentId;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundImage: avatar is String && avatar.isNotEmpty
            ? NetworkImage(avatar)
            : null,
        child: avatar is String && avatar.isNotEmpty
            ? null
            : const Icon(Icons.person),
      ),
      title: Text(
        name is String && name.isNotEmpty
            ? name
            : id.isNotEmpty
            ? id
            : '未知使用者',
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (name is String && name.isNotEmpty && id.isNotEmpty)
            SelectableText('使用者 ID：$id'),
          Text('$role · ${pending ? '審核中' : '邀請中'}'),
          if (agentLabel.isNotEmpty)
            AssignedAgentRow(
              label: agentLabel,
              avatarUrl: agent is Map && agent['avatarUrl'] is String
                  ? agent['avatarUrl'] as String
                  : null,
            ),
        ],
      ),
    );
  }
}

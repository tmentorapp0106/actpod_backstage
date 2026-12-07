import 'package:actpod_studio/api/family_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

Future<bool?> manageFamilyMember(
  BuildContext context, {
  required String familyId,
  required Map<String, dynamic> member,
  required bool review,
}) => showDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (_) =>
      _ManageDialog(familyId: familyId, member: member, review: review),
);

class _ManageDialog extends StatefulWidget {
  const _ManageDialog({
    required this.familyId,
    required this.member,
    required this.review,
  });
  final String familyId;
  final Map<String, dynamic> member;
  final bool review;
  @override
  State<_ManageDialog> createState() => _ManageDialogState();
}

class _ManageDialogState extends State<_ManageDialog> {
  final _api = FamilyApi();
  final _agents = <Map<String, dynamic>>[];
  String? _selected;
  bool _loading = true;
  bool _busy = false;
  String? _loadError;
  String? _error;
  bool _needsChoice = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.review
        ? null
        : widget.member['assignedAgentUserId'] as String?;
    if (_selected == '') _selected = null;
    _loadAgents();
  }

  String _message(Object error) {
    if (error is DioError) {
      final body = error.response?.data;
      return body is Map &&
              body['message'] is String &&
              (body['message'] as String).isNotEmpty
          ? body['message'] as String
          : '連線失敗，請稍後再試';
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  Future<void> _loadAgents() async {
    setState(() {
      _loading = true;
      _loadError = null;
      _agents.clear();
    });
    try {
      String? cursor;
      final seen = <String>{};
      final ids = <String>{};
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
        for (final member in data['items'] as List) {
          if (member is Map &&
              member['status'] == 'active' &&
              (member['role'] == 'owner' || member['role'] == 'agent') &&
              member['userId'] is String &&
              (member['userId'] as String).isNotEmpty &&
              ids.add(member['userId'] as String)) {
            _agents.add(Map<String, dynamic>.from(member));
          }
        }
        if (data['hasMore'] != true) break;
        final next = data['nextCursor'];
        if (next is! String || next.isEmpty || !seen.add(next)) {
          throw Exception('經紀名單分頁資料錯誤');
        }
        cursor = next;
      } while (true);
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_selected != null &&
            !_agents.any((a) => a['userId'] == _selected)) {
          _selected = null;
          _needsChoice = true;
        }
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _agents.clear();
          _loadError = _message(error);
        });
      }
    }
  }

  Future<void> _save() async {
    if (_busy || _loading || _loadError != null || _needsChoice) return;
    final id = widget.member['id'];
    if (id is! String || id.isEmpty) {
      setState(() => _error = '找不到成員關係 ID');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final response = widget.review
          ? await _api.respondToMembership(
              memberId: id,
              decision: 'accept',
              assignedAgentUserId: _selected,
            )
          : await _api.assignAgent(
              memberId: id,
              assignedAgentUserId: _selected ?? '',
            );
      final body = response.data;
      if (body is! Map || body['code'] != '0000') {
        throw Exception(body is Map ? body['message'] ?? '操作失敗' : '操作失敗');
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _message(error);
        });
      }
    }
  }

  String _label(Map<String, dynamic> item) {
    final info = item['userInfo'];
    final name = info is Map ? (info['nickname'] ?? info['name']) : null;
    final id = item['userId'];
    final role = item['role'] == 'owner' ? '家族長' : '經紀';
    return name is String && name.isNotEmpty
        ? '$name（$role · $id）'
        : '$id（$role）';
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Text(widget.review ? '通過加入申請' : '指派負責經紀'),
      content: SizedBox(
        width: 430,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.review ? '選擇負責經紀，也可以暫不指派。' : '選擇負責經紀，或選擇清除經紀。'),
            const SizedBox(height: 16),
            if (!_loading && _loadError == null)
              DropdownButtonFormField<String>(
                key: ValueKey('$_selected-${_agents.length}'),
                initialValue: _selected,
                isExpanded: true,
                decoration: const InputDecoration(labelText: '負責經紀'),
                items: [
                  DropdownMenuItem<String>(
                    value: null,
                    child: Text(widget.review ? '暫不指派' : '不指派／清除經紀'),
                  ),
                  for (final agent in _agents)
                    DropdownMenuItem(
                      value: agent['userId'] as String,
                      child: Text(
                        _label(agent),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _busy || _loading || _loadError != null
                    ? null
                    : (value) => setState(() {
                        _selected = value;
                        _needsChoice = false;
                      }),
              ),
            if (_needsChoice)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('原經紀已不在有效名單中，請重新選擇或清除。'),
              ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('載入經紀名單中…'),
              ),
            if (_loadError != null)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('無法載入經紀名單：$_loadError'),
                  TextButton(
                    onPressed: _busy ? null : _loadAgents,
                    child: const Text('重新載入'),
                  ),
                ],
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _busy || _loading || _loadError != null || _needsChoice
              ? null
              : _save,
          child: Text(
            _busy
                ? '處理中…'
                : widget.review
                ? '確認通過'
                : '儲存',
          ),
        ),
      ],
    ),
  );
}

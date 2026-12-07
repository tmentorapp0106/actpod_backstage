import 'package:actpod_studio/features/family/share_input.dart';
import 'package:actpod_studio/features/family/contract_display.dart';
import 'package:actpod_studio/api/family_api.dart';
import 'package:actpod_studio/api/family_contract_api.dart';
import 'package:actpod_studio/app/app_scaffold.dart';
import 'package:actpod_studio/features/family/contracts_page.dart';
import 'package:flutter/material.dart';

class ContractEditor extends StatefulWidget {
  const ContractEditor({
    super.key,
    required this.familyId,
    required this.userId,
    required this.role,
    this.draft,
  });
  final String familyId, userId, role;
  final Map<String, dynamic>? draft;
  @override
  State<ContractEditor> createState() => _ContractEditorState();
}

class _ContractEditorState extends State<ContractEditor> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController(),
      _terms = TextEditingController(),
      _share = TextEditingController(),
      _from = TextEditingController(),
      _until = TextEditingController();
  final _members = <Map<String, dynamic>>[], _agents = <Map<String, dynamic>>[];
  String? _memberId, _agentId, _loadError, _error;
  bool _loading = true, _busy = false;
  String? _originalFromText, _originalUntilText;
  bool get _editing => widget.draft != null;
  @override
  void initState() {
    super.initState();
    final draft = widget.draft;
    if (draft != null) {
      _memberId = draft['memberId'] as String?;
      _agentId = draft['agentUserId'] as String?;
      _title.text = draft['title']?.toString() ?? '';
      _terms.text = draft['terms']?.toString() ?? '';
      final bps = draft['agentShareBps'];
      if (bps is num) _share.text = (bps / 100).toStringAsFixed(2);
      if (draft['effectiveFrom'] != null) {
        _from.text = contractDate(draft['effectiveFrom']).replaceAll('/', '-');
      }
      if (draft['effectiveUntil'] != null) {
        _until.text = contractDate(
          draft['effectiveUntil'],
        ).replaceAll('/', '-');
      }
      _originalFromText = _from.text;
      _originalUntilText = _until.text;
    } else if (widget.role == 'agent') {
      _agentId = widget.userId;
    }
    _loadMembers();
  }

  @override
  void dispose() {
    _title.dispose();
    _terms.dispose();
    _share.dispose();
    _from.dispose();
    _until.dispose();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    setState(() {
      _loading = true;
      _loadError = null;
      _members.clear();
      _agents.clear();
    });
    try {
      String? cursor;
      final seen = <String>{}, memberIds = <String>{}, agentIds = <String>{};
      do {
        final data = contractMap(
          contractData(
            await FamilyApi().getFamilyMembers(
              familyId: widget.familyId,
              status: 'active',
              limit: 100,
              cursor: cursor,
            ),
          ),
        );
        if (data['items'] is! List || data['hasMore'] is! bool) {
          throw Exception('成員資料格式錯誤');
        }
        for (final raw in data['items'] as List) {
          if (raw is! Map || raw['status'] != 'active') continue;
          final m = Map<String, dynamic>.from(raw);
          if (m['role'] == 'member' &&
              m['id'] is String &&
              m['userId'] is String &&
              (m['id'] as String).isNotEmpty &&
              memberIds.add(m['id'] as String)) {
            _members.add(m);
          }
          if ((m['role'] == 'owner' || m['role'] == 'agent') &&
              m['userId'] is String &&
              (m['userId'] as String).isNotEmpty &&
              agentIds.add(m['userId'] as String)) {
            _agents.add(m);
          }
        }
        if (data['hasMore'] != true) break;
        final next = data['nextCursor'];
        if (next is! String || next.isEmpty || !seen.add(next)) {
          throw Exception('成員分頁資料錯誤');
        }
        cursor = next;
      } while (true);
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = contractException(error);
        });
      }
    }
  }

  String _label(Map<String, dynamic> member) {
    final info = member['userInfo'];
    final name = info is Map ? info['nickname'] ?? info['name'] : null;
    final id = member['userId']?.toString() ?? '';
    return name is String && name.isNotEmpty ? '$name（$id）' : id;
  }

  int? _bps(String text) {
    final match = RegExp(
      r'^(\d{1,3})(?:\.(\d{1,2}))?$',
    ).firstMatch(text.trim());
    if (match == null) return null;
    final value =
        int.parse(match.group(1)!) * 100 +
        int.parse((match.group(2) ?? '').padRight(2, '0'));
    return value <= 10000 ? value : null;
  }

  DateTime? _parse(String value) {
    final m = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2})$',
    ).firstMatch(value.trim());
    if (m == null) return null;
    final n = [for (var i = 1; i <= 5; i++) int.parse(m.group(i)!)];
    final local = DateTime.utc(n[0], n[1], n[2], n[3], n[4]);
    if (local.year != n[0] ||
        local.month != n[1] ||
        local.day != n[2] ||
        local.hour != n[3] ||
        local.minute != n[4]) {
      return null;
    }
    return local.subtract(const Duration(hours: 8));
  }

  Future<void> _pick(TextEditingController controller) async {
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));
    final initial =
        _parse(controller.text)?.add(const Duration(hours: 8)) ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
    );
    if (time == null || !mounted) return;
    String two(int n) => n.toString().padLeft(2, '0');
    setState(
      () => controller.text =
          '${date.year}-${two(date.month)}-${two(date.day)} ${two(time.hour)}:${two(time.minute)}',
    );
  }

  Future<void> _save() async {
    if (_busy ||
        _loading ||
        _loadError != null ||
        !_form.currentState!.validate()) {
      return;
    }
    final originalStart = widget.draft?['effectiveFrom'];
    final originalEnd = widget.draft?['effectiveUntil'];
    final start = _from.text == _originalFromText && originalStart is String
        ? DateTime.tryParse(originalStart)?.toUtc() ?? _parse(_from.text)!
        : _parse(_from.text)!;
    final end = _until.text.trim().isEmpty
        ? null
        : _until.text == _originalUntilText && originalEnd is String
        ? DateTime.tryParse(originalEnd)?.toUtc() ?? _parse(_until.text)
        : _parse(_until.text);
    if (!start.isAfter(DateTime.now().toUtc())) {
      setState(() => _error = '開始時間必須在未來。');
      return;
    }
    if (end != null && !end.isAfter(start)) {
      setState(() => _error = '結束時間必須晚於開始時間。');
      return;
    }
    final member = _members.where((m) => m['id'] == _memberId).firstOrNull;
    if (member == null ||
        _agentId == null ||
        !_agents.any((agent) => agent['userId'] == _agentId) ||
        member['userId'] == _agentId) {
      setState(() => _error = '請選擇不同的有效創作者與經紀。');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final api = FamilyContractApi();
      final response = _editing
          ? await api.updateContract(
              contractId: widget.draft!['id'].toString(),
              memberId: _memberId!,
              agentUserId: _agentId!,
              title: _title.text.trim(),
              terms: _terms.text,
              agentShareBps: _bps(_share.text)!,
              effectiveFrom: start.toIso8601String(),
              effectiveUntil: end?.toIso8601String(),
            )
          : await api.createContract(
              familyId: widget.familyId,
              memberId: _memberId!,
              agentUserId: _agentId!,
              title: _title.text.trim(),
              terms: _terms.text,
              agentShareBps: _bps(_share.text)!,
              effectiveFrom: start.toIso8601String(),
              effectiveUntil: end?.toIso8601String(),
            );
      contractData(response);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('草稿已儲存')));
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = contractException(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final memberExists = _members.any((m) => m['id'] == _memberId);
    final agentExists = _agents.any((m) => m['userId'] == _agentId);
    return PopScope(
      canPop: !_busy,
      child: AppScaffold(
        title: 'ActPod 後台',
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    Text(
                      _editing ? '修改合約草稿' : '建立合約草稿',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else if (_loadError != null)
                  Column(
                    children: [
                      Text('無法載入成員：$_loadError'),
                      TextButton(
                        onPressed: _loadMembers,
                        child: const Text('重新載入'),
                      ),
                    ],
                  )
                else
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Form(
                        key: _form,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_memberId != null && !memberExists)
                              const Text('原創作者已不在有效成員名單，請重新選擇。'),
                            DropdownButtonFormField<String>(
                              initialValue: memberExists ? _memberId : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: '創作者 *',
                              ),
                              items: [
                                for (final member in _members)
                                  DropdownMenuItem(
                                    value: member['id'] as String,
                                    child: Text(
                                      _label(member),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: _busy
                                  ? null
                                  : (v) => setState(() => _memberId = v),
                              validator: (v) => v == null ? '請選擇創作者' : null,
                            ),
                            const SizedBox(height: 16),
                            if (widget.role == 'agent')
                              Text('負責經紀：${widget.userId}（本人）')
                            else ...[
                              if (_agentId != null && !agentExists)
                                const Text('原經紀已不在有效名單，請重新選擇。'),
                              DropdownButtonFormField<String>(
                                initialValue: agentExists ? _agentId : null,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: '負責經紀 *',
                                ),
                                items: [
                                  for (final agent in _agents)
                                    DropdownMenuItem(
                                      value: agent['userId'] as String,
                                      child: Text(
                                        _label(agent),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: _busy
                                    ? null
                                    : (v) => setState(() => _agentId = v),
                                validator: (v) => v == null ? '請選擇經紀' : null,
                              ),
                            ],
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _title,
                              enabled: !_busy,
                              decoration: const InputDecoration(
                                labelText: '合約名稱 *',
                              ),
                              validator: (v) =>
                                  (v ?? '').trim().isEmpty ? '請輸入合約名稱' : null,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _terms,
                              enabled: !_busy,
                              minLines: 6,
                              maxLines: 15,
                              decoration: const InputDecoration(
                                labelText: '合約條款 *',
                                alignLabelWithHint: true,
                              ),
                              validator: (v) =>
                                  (v ?? '').trim().isEmpty ? '請輸入合約條款' : null,
                            ),
                            const SizedBox(height: 16),
                            ShareInput(
                              controller: _share,
                              enabled: !_busy,
                              validator: (v) => _bps(v ?? '') == null
                                  ? '請輸入 0～100 之間、最多兩位小數的比例'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _from,
                              enabled: !_busy,
                              decoration: InputDecoration(
                                labelText: '開始時間 *（台北時間）',
                                hintText: 'YYYY-MM-DD HH:mm',
                                suffixIcon: IconButton(
                                  onPressed: _busy ? null : () => _pick(_from),
                                  icon: const Icon(Icons.calendar_today),
                                ),
                              ),
                              validator: (v) => _parse(v ?? '') == null
                                  ? '請輸入正確的日期與時間'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _until,
                              enabled: !_busy,
                              decoration: InputDecoration(
                                labelText: '結束時間（選填，台北時間）',
                                hintText: 'YYYY-MM-DD HH:mm',
                                suffixIcon: IconButton(
                                  onPressed: _busy ? null : () => _pick(_until),
                                  icon: const Icon(Icons.calendar_today),
                                ),
                              ),
                              validator: (v) =>
                                  (v ?? '').trim().isNotEmpty &&
                                      _parse(v!) == null
                                  ? '請輸入正確的日期與時間'
                                  : null,
                            ),
                            if (_error != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: Text(
                                  _error!,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 24),
                            Wrap(
                              spacing: 12,
                              children: [
                                OutlinedButton(
                                  onPressed: _busy
                                      ? null
                                      : () => Navigator.pop(context),
                                  child: const Text('取消'),
                                ),
                                FilledButton(
                                  onPressed: _busy ? null : _save,
                                  child: Text(_busy ? '儲存中…' : '儲存草稿'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

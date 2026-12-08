import 'package:actpod_studio/features/family/contract_errors.dart';
import 'package:actpod_studio/features/family/contract_visibility.dart';
import 'package:actpod_studio/features/family/contract_display.dart';
import 'package:actpod_studio/features/family/contract_action_policy.dart';
import 'package:actpod_studio/api/family_api.dart';
import 'package:actpod_studio/api/family_contract_api.dart';
import 'package:actpod_studio/api/user_system_api.dart';
import 'package:actpod_studio/app/app_scaffold.dart';
import 'package:actpod_studio/features/family/contract_editor.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

Map<String, dynamic> contractMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};

Object? contractData(Response response) {
  final body = contractMap(response.data);
  if (body['code'] != '0000') {
    throw Exception(contractError(body['code'], body['message']));
  }
  return body['data'];
}

String contractException(Object error) {
  if (error is DioError) {
    final data = contractMap(error.response?.data);
    return data.isEmpty
        ? '連線失敗，請稍後再試。'
        : contractError(data['code'], data['message']);
  }
  return error.toString().replaceFirst('Exception: ', '');
}

class ContractsPage extends StatefulWidget {
  const ContractsPage({super.key});

  @override
  State<ContractsPage> createState() => _ContractsPageState();
}

class _ContractsPageState extends State<ContractsPage> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: 'ActPod 後台',
    child: NavigatorPopHandler<Object?>(
      onPopWithResult: (result) => _navigatorKey.currentState?.maybePop(result),
      child: Navigator(
        key: _navigatorKey,
        onGenerateRoute: (_) =>
            MaterialPageRoute<void>(builder: (_) => const _ContractsContent()),
      ),
    ),
  );
}

class _ContractsContent extends StatefulWidget {
  const _ContractsContent();
  @override
  State<_ContractsContent> createState() => _ContractsContentState();
}

class _ContractsContentState extends State<_ContractsContent> {
  final _api = FamilyContractApi();
  final _creatorFilter = TextEditingController();
  final _agentFilter = TextEditingController();
  Map<String, dynamic>? _membership;
  String? _familyId;
  String? _userId;
  bool _initialLoading = true, _loading = false, _hasMore = true;
  String? _initialError, _error, _cursor, _status, _scope;
  String? _creator, _agent;
  final _seen = <String>{};
  final _items = <Map<String, dynamic>>[];
  bool get _owner =>
      _membership?['status'] == 'active' && _membership?['role'] == 'owner';
  bool get _showDraft =>
      _membership?['status'] == 'active' &&
      (_membership?['role'] == 'owner' || _membership?['role'] == 'agent');
  bool get _canCreate =>
      _membership?['status'] == 'active' &&
      (_membership?['role'] == 'owner' || _membership?['role'] == 'agent') &&
      _familyId != null &&
      (_userId?.isNotEmpty ?? false);

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _creatorFilter.dispose();
    _agentFilter.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    setState(() {
      _initialLoading = true;
      _initialError = null;
    });
    try {
      final results = await Future.wait([
        FamilyApi().getMyFamily(),
        UserApi().getUserInfo(),
      ]);
      final my = contractMap(contractData(results[0] as Response));
      final user = results[1] as dynamic;
      if (user.code != '0000') {
        throw Exception(user.message.isNotEmpty ? user.message : '無法取得使用者資料');
      }
      if (!mounted) return;
      setState(() {
        _membership = contractMap(my['membership']);
        final id = contractMap(my['family'])['id'];
        _familyId = id is String && id.isNotEmpty ? id : null;
        _userId = user.userInfo.userId as String;
        _initialLoading = false;
      });
      await _load(reset: true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _initialLoading = false;
          _initialError = contractException(error);
        });
      }
    }
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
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
      final response = _owner && _familyId != null
          ? await _api.getFamilyContracts(
              familyId: _familyId!,
              status: _status,
              scope: _scope,
              creatorUserId: _creator,
              agentUserId: _agent,
              limit: 20,
              cursor: _cursor,
            )
          : await _api.getMyContracts(
              status: _status,
              scope: _scope,
              creatorUserId: _creator,
              agentUserId: _agent,
              limit: 20,
              cursor: _cursor,
            );
      final data = contractMap(contractData(response));
      if (data['items'] is! List || data['hasMore'] is! bool) {
        throw Exception('合約列表格式錯誤');
      }
      final more = data['hasMore'] as bool;
      final next = data['nextCursor'];
      if (more && (next is! String || next.isEmpty || _seen.contains(next))) {
        throw Exception('合約分頁資料錯誤');
      }
      final items = (data['items'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where(
            (item) => canViewContractInList(
              contract: item,
              userId: _userId ?? '',
              role: _membership?['role']?.toString(),
              active: _membership?['status'] == 'active',
            ),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _items.addAll(items);
        _hasMore = more;
        _cursor = more ? next as String : null;
        if (_cursor != null) _seen.add(_cursor!);
        _loading = false;
      });
      if (_items.isEmpty && _hasMore) await _load();
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = contractException(error);
        });
      }
    }
  }

  Future<void> _edit({Map<String, dynamic>? draft}) async {
    final changed = await Navigator.of(context).push<bool>(
      PageRouteBuilder<bool>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, __, ___) => ContractEditor(
          familyId: _familyId!,
          userId: _userId!,
          role: _membership!['role'].toString(),
          draft: draft,
        ),
      ),
    );
    if (changed == true && mounted) await _load(reset: true);
  }

  Future<void> _detail(Map<String, dynamic> item) async {
    final id = item['id'];
    if (id is! String || id.isEmpty) return;
    final changed = await Navigator.of(context).push<bool>(
      PageRouteBuilder<bool>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, __, ___) => ContractDetail(
          contractId: id,
          userId: _userId ?? '',
          familyId: _familyId,
          role: _membership?['role']?.toString(),
          active: _membership?['status'] == 'active',
        ),
      ),
    );
    if (changed == true && mounted) await _load(reset: true);
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1000),
      child: ListView(
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () => context.go('/family'),
                    icon: const Icon(Icons.arrow_back),
                    tooltip: '返回家族管理',
                  ),
                  Text(
                    '合約管理',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (_canCreate)
                FilledButton.icon(
                  onPressed: _loading ? null : () => _edit(),
                  icon: const Icon(Icons.add),
                  label: const Text('建立合約'),
                ),
            ],
          ),
          const SizedBox(height: 20),
          if (_initialLoading)
            const Center(child: CircularProgressIndicator())
          else if (_initialError != null)
            Column(
              children: [
                Text('載入失敗：$_initialError'),
                TextButton(onPressed: _init, child: const Text('重新嘗試')),
              ],
            )
          else ...[
            Text(
              _owner ? '家族合約' : '我的合約',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 200,
                  child: DropdownButtonFormField<String>(
                    initialValue: _status,
                    decoration: const InputDecoration(labelText: '合約狀態'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('全部狀態')),
                      if (_showDraft)
                        const DropdownMenuItem(
                          value: 'draft',
                          child: Text('草稿'),
                        ),
                      const DropdownMenuItem(
                        value: 'pending',
                        child: Text('待簽署'),
                      ),
                      const DropdownMenuItem(
                        value: 'accepted',
                        child: Text('已簽署'),
                      ),
                      const DropdownMenuItem(
                        value: 'rejected',
                        child: Text('已拒絕'),
                      ),
                      const DropdownMenuItem(
                        value: 'terminated',
                        child: Text('已終止'),
                      ),
                    ],
                    onChanged: _loading
                        ? null
                        : (v) {
                            _status = v;
                            _load(reset: true);
                          },
                  ),
                ),
                SizedBox(
                  width: 200,
                  child: DropdownButtonFormField<String>(
                    initialValue: _scope,
                    decoration: const InputDecoration(labelText: '合約期間'),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('全部期間')),
                      DropdownMenuItem(value: 'current', child: Text('目前有效')),
                      DropdownMenuItem(value: 'upcoming', child: Text('未來生效')),
                      DropdownMenuItem(value: 'history', child: Text('歷史合約')),
                    ],
                    onChanged: _loading
                        ? null
                        : (v) {
                            _scope = v;
                            _load(reset: true);
                          },
                  ),
                ),
                if (_owner) ...[
                  SizedBox(
                    width: 210,
                    child: TextField(
                      controller: _creatorFilter,
                      enabled: !_loading,
                      decoration: const InputDecoration(
                        labelText: '創作者 user ID',
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 210,
                    child: TextField(
                      controller: _agentFilter,
                      enabled: !_loading,
                      decoration: const InputDecoration(
                        labelText: '經紀 user ID',
                      ),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: _loading
                        ? null
                        : () {
                            _creator = _creatorFilter.text.trim().isEmpty
                                ? null
                                : _creatorFilter.text.trim();
                            _agent = _agentFilter.text.trim().isEmpty
                                ? null
                                : _agentFilter.text.trim();
                            _load(reset: true);
                          },
                    child: const Text('篩選'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 18),
            for (final item in _items)
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  title: Text(item['title']?.toString() ?? '未命名合約'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(contractStatus(item)),
                      Text('創作者：${item['creatorUserId'] ?? '—'}'),
                      Text('經紀：${item['agentUserId'] ?? '—'}'),
                      Text(
                        '經紀分潤：${((item['agentShareBps'] is num ? item['agentShareBps'] as num : 0) / 100).toStringAsFixed(2)}%',
                      ),
                      Text(
                        '${contractDate(item['effectiveFrom'])} ～ ${item['effectiveUntil'] == null ? '無截止時間' : contractDate(item['effectiveUntil'])}（台北時間）',
                      ),
                      if (item['status'] == 'pending')
                        Text(
                          '創作者：${item['creatorAcceptedAt'] == null ? '尚未簽署' : '已簽署'}　經紀：${item['agentAcceptedAt'] == null ? '尚未簽署' : '已簽署'}',
                        ),
                    ],
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _detail(item),
                ),
              ),
            if (_items.isEmpty && !_loading && _error == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('目前沒有符合條件的合約。'),
              ),
            if (_error != null)
              Text(
                '載入失敗：$_error',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              TextButton(
                onPressed: () => _load(reset: true),
                child: const Text('重新載入'),
              )
            else if (_hasMore)
              TextButton(onPressed: _load, child: const Text('載入更多')),
          ],
        ],
      ),
    ),
  );
}

class ContractDetail extends StatefulWidget {
  const ContractDetail({
    super.key,
    required this.contractId,
    required this.userId,
    required this.familyId,
    required this.role,
    required this.active,
  });
  final String contractId, userId;
  final String? familyId, role;
  final bool active;
  @override
  State<ContractDetail> createState() => _ContractDetailState();
}

class _ContractDetailState extends State<ContractDetail> {
  Map<String, dynamic>? _contract;
  String? _error;
  String? _actionError;
  bool _loading = true, _changed = false, _busy = false, _needsRefresh = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = contractMap(
        contractData(await FamilyContractApi().getContract(widget.contractId)),
      );
      if (data['id'] is! String) throw Exception('合約資料格式錯誤');
      if (mounted) {
        setState(() {
          _contract = data;
          _loading = false;
          _actionError = null;
          _needsRefresh = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = contractException(error);
        });
      }
    }
  }

  Future<void> _act(String action) async {
    if (_busy || _loading || _needsRefresh) return;
    final title = switch (action) {
      'submit' => '送出合約',
      'withdraw' => '撤回合約',
      'accept' => '簽署合約',
      _ => '拒絕合約',
    };
    final description = switch (action) {
      'submit' => '送出後將等待創作者與經紀雙方簽署；送出不代表你已簽署。',
      'withdraw' => '撤回後合約會回到草稿，雙方已簽署的紀錄將清除，重新送出後須再次簽署。',
      'accept' => '請確認已閱讀並同意完整合約條款，確定以自己的身分簽署？',
      _ => '確定拒絕這份合約？拒絕後合約將結束簽署流程。',
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(description),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('確認'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _busy) return;
    setState(() {
      _busy = true;
      _actionError = null;
    });
    try {
      final api = FamilyContractApi();
      final response = switch (action) {
        'submit' => await api.submitContract(widget.contractId),
        'withdraw' => await api.withdrawContract(widget.contractId),
        'accept' || 'reject' => await api.respondToContract(
          contractId: widget.contractId,
          decision: action,
        ),
        _ => throw StateError('未知的合約操作'),
      };
      final updated = contractMap(contractData(response));
      if (updated['id'] != widget.contractId || updated['status'] is! String) {
        throw Exception('無法確認操作結果，請重新載入合約。');
      }
      if (!mounted) return;
      setState(() {
        _contract = updated;
        _busy = false;
        _changed = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(switch (action) {
            'submit' => '合約已送出，等待雙方簽署',
            'withdraw' => '合約已撤回草稿，原簽署紀錄已清除',
            'accept' =>
              updated['status'] == 'accepted' ? '雙方已完成簽署' : '已簽署，等待另一方簽署',
            _ => '已拒絕合約',
          }),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _needsRefresh = true;
        _changed = true;
        _actionError = contractException(error);
      });
    }
  }

  Future<void> _edit() async {
    final changed = await Navigator.of(context).push<bool>(
      PageRouteBuilder<bool>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, __, ___) => ContractEditor(
          familyId: widget.familyId!,
          userId: widget.userId,
          role: widget.role!,
          draft: _contract,
        ),
      ),
    );
    if (changed == true && mounted) {
      _changed = true;
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _contract;
    final policy = c == null
        ? null
        : ContractActionPolicy.forUser(c, widget.userId);
    final editable =
        c != null &&
        c['status'] == 'draft' &&
        c['createdByUserId'] == widget.userId &&
        widget.userId.isNotEmpty &&
        widget.active &&
        widget.familyId == c['familyId'] &&
        (widget.role == 'owner' || widget.role == 'agent');
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) Navigator.pop(context, _changed);
      },
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: ListView(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.pop(context, _changed),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  Expanded(
                    child: Text(
                      '合約詳情',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  if (editable)
                    OutlinedButton(
                      onPressed: _loading || _busy || _needsRefresh
                          ? null
                          : _edit,
                      child: const Text('修改草稿'),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_error != null)
                Column(
                  children: [
                    Text('載入失敗：$_error'),
                    TextButton(onPressed: _load, child: const Text('重新載入')),
                  ],
                )
              else if (c != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c['title']?.toString() ?? '',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(contractStatus(c)),
                        const Divider(height: 30),
                        SelectableText('創作者 ID：${c['creatorUserId'] ?? '—'}'),
                        SelectableText('經紀 ID：${c['agentUserId'] ?? '—'}'),
                        SelectableText('建立者 ID：${c['createdByUserId'] ?? '—'}'),
                        const SizedBox(height: 16),
                        Text(
                          '經紀分潤：${((c['agentShareBps'] is num ? c['agentShareBps'] as num : 0) / 100).toStringAsFixed(2)}%',
                        ),
                        Text(
                          '生效期間：${contractDate(c['effectiveFrom'])} ～ ${c['effectiveUntil'] == null ? '無截止時間' : contractDate(c['effectiveUntil'])}（台北時間）',
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '創作者簽署：${c['creatorAcceptedAt'] == null ? '尚未簽署' : contractDate(c['creatorAcceptedAt'])}',
                        ),
                        Text(
                          '經紀簽署：${c['agentAcceptedAt'] == null ? '尚未簽署' : contractDate(c['agentAcceptedAt'])}',
                        ),
                        const Divider(height: 30),
                        Text(
                          '合約條款',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        SelectableText(c['terms']?.toString() ?? ''),
                        if (_actionError != null) ...[
                          const SizedBox(height: 20),
                          Text(
                            '操作未確認：$_actionError',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                          const Text('請重新載入合約，確認最新狀態後再操作。'),
                          TextButton(
                            onPressed: _busy ? null : _load,
                            child: const Text('重新載入合約'),
                          ),
                        ],
                        if (policy != null &&
                            (policy.canSubmit ||
                                policy.canWithdraw ||
                                policy.canRespond)) ...[
                          const SizedBox(height: 24),
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              if (policy.canSubmit)
                                FilledButton(
                                  onPressed: _busy || _needsRefresh
                                      ? null
                                      : () => _act('submit'),
                                  child: Text(_busy ? '處理中…' : '送出簽署'),
                                ),
                              if (policy.canWithdraw)
                                OutlinedButton(
                                  onPressed: _busy || _needsRefresh
                                      ? null
                                      : () => _act('withdraw'),
                                  child: Text(_busy ? '處理中…' : '撤回草稿'),
                                ),
                              if (policy.canRespond) ...[
                                FilledButton(
                                  onPressed: _busy || _needsRefresh
                                      ? null
                                      : () => _act('accept'),
                                  child: Text(_busy ? '處理中…' : '簽署合約'),
                                ),
                                OutlinedButton(
                                  onPressed: _busy || _needsRefresh
                                      ? null
                                      : () => _act('reject'),
                                  child: const Text('拒絕合約'),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

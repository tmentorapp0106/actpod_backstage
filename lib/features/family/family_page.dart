import 'package:actpod_studio/api/family_api.dart';
import 'package:actpod_studio/api/upload_system_api.dart';
import 'package:actpod_studio/app/app_scaffold.dart';
import 'package:actpod_studio/features/family/invite_family_dialog.dart';
import 'package:actpod_studio/features/family/invited_members.dart';
import 'package:actpod_studio/features/family/membership_lists.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

dynamic _data(Response response) {
  final body = _map(response.data);
  if (body['code'] != '0000') {
    throw Exception(body['message']?.toString() ?? '操作失敗，請稍後再試');
  }
  return body['data'];
}

String _error(Object error) {
  if (error is DioError) {
    final message = _map(error.response?.data)['message'];
    if (message is String && message.isNotEmpty) return message;
    return '連線失敗，請稍後再試';
  }
  return error.toString().replaceFirst('Exception: ', '');
}

class FamilyPage extends StatefulWidget {
  const FamilyPage({super.key});

  @override
  State<FamilyPage> createState() => _FamilyPageState();
}

class _FamilyPageState extends State<FamilyPage> {
  final _api = FamilyApi();
  bool _loading = true;
  String? _loadError;
  Map<String, dynamic>? _family;
  Map<String, dynamic>? _membership;
  int _invitationRevision = 0;
  int _membershipRevision = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final data = _data(await _api.getMyFamily());
      if (!mounted) return;
      final result = _map(data);
      setState(() {
        _family = data == null ? null : _map(result['family']);
        _membership = data == null ? null : _map(result['membership']);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = _error(error);
      });
    }
  }

  Future<void> _create() async {
    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CreateFamilyDialog(api: _api),
    );
    if (created == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('家族建立成功')));
      await _load();
    }
  }

  Future<void> _join() async {
    await showDialog<void>(
      context: context,
      builder: (_) => _JoinFamilyDialog(api: _api),
    );
    if (mounted) setState(() => _membershipRevision++);
  }

  Future<void> _invite() async {
    final sent = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => InviteFamilyDialog(
        familyId: _family!['id'].toString(),
        isOwner: _membership?['role'] == 'owner',
      ),
    );
    if (sent == true && mounted) {
      setState(() => _invitationRevision++);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('邀請已送出，等待對方回覆')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'ActPod 後台',
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '家族管理',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    onPressed: _loading ? null : _load,
                    tooltip: '重新整理',
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '建立或加入家族，與創作者一起合作。',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: Colors.black54),
              ),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: () => context.go('/family/contracts'),
                  icon: const Icon(Icons.description_outlined),
                  label: const Text('合約管理'),
                ),
              ),
              const SizedBox(height: 16),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(48),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_loadError != null)
                _Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('無法載入家族資料：$_loadError'),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _load,
                        child: const Text('重新嘗試'),
                      ),
                    ],
                  ),
                )
              else if (_family == null)
                _Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.groups_outlined,
                        size: 42,
                        color: Color(0xFFFFBC1F),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '你目前還沒有家族',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text('建立自己的家族，或透過家族 ID 查詢並申請加入。'),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          FilledButton.icon(
                            onPressed: _create,
                            icon: const Icon(Icons.add),
                            label: const Text('建立家族'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _join,
                            icon: const Icon(Icons.search),
                            label: const Text('查詢並申請加入'),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else ...[
                _FamilyCard(
                  family: _family!,
                  membership: _membership ?? const {},
                ),
                if (_membership?['status'] == 'active' &&
                    (_family?['id']?.toString().isNotEmpty ?? false)) ...[
                  const SizedBox(height: 16),
                  FamilyMembers(
                    key: ValueKey('${_family!['id']}-$_invitationRevision'),
                    familyId: _family!['id'].toString(),
                    isOwner: _membership?['role'] == 'owner',
                    onChanged: () => setState(() => _invitationRevision++),
                  ),
                ],
                if (_membership?['status'] == 'active' &&
                    (_membership?['role'] == 'owner' ||
                        _membership?['role'] == 'agent') &&
                    (_family?['id']?.toString().isNotEmpty ?? false)) ...[
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: _invite,
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const Text('邀請成員'),
                    ),
                  ),
                ],
                if (_membership?['status'] == 'active' &&
                    _membership?['role'] == 'owner' &&
                    (_family?['id']?.toString().isNotEmpty ?? false)) ...[
                  const SizedBox(height: 16),
                  InvitedMembers(
                    key: ValueKey('${_family!['id']}-$_invitationRevision'),
                    familyId: _family!['id'].toString(),
                    onChanged: () => setState(() => _invitationRevision++),
                  ),
                  const SizedBox(height: 16),
                  InvitedMembers(
                    key: ValueKey(
                      'pending-${_family!['id']}-$_invitationRevision',
                    ),
                    familyId: _family!['id'].toString(),
                    pending: true,
                    onChanged: () => setState(() => _invitationRevision++),
                  ),
                ],
              ],
              if (!_loading &&
                  _loadError == null &&
                  !(_membership?['status'] == 'active' &&
                      _membership?['role'] == 'owner')) ...[
                const SizedBox(height: 16),
                MyMemberships(
                  key: ValueKey(_membershipRevision),
                  onChanged: () {
                    setState(() => _membershipRevision++);
                    _load();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    child: Padding(padding: const EdgeInsets.all(24), child: child),
  );
}

class _FamilyCard extends StatelessWidget {
  const _FamilyCard({required this.family, required this.membership});
  final Map<String, dynamic> family;
  final Map<String, dynamic> membership;
  @override
  Widget build(BuildContext context) {
    final role = switch (membership['role']) {
      'owner' => '家族長',
      'agent' => '經紀',
      'member' => '成員',
      _ => '未知',
    };
    final imageUrl = family['imageUrl']?.toString() ?? '';
    final id = family['id']?.toString() ?? '';
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: imageUrl.isEmpty
                    ? const SizedBox(
                        width: 72,
                        height: 72,
                        child: ColoredBox(
                          color: Color(0xFFFFF6D9),
                          child: Icon(
                            Icons.groups,
                            color: Color(0xFFFFBC1F),
                            size: 36,
                          ),
                        ),
                      )
                    : Image.network(
                        imageUrl,
                        width: 72,
                        height: 72,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox(
                          width: 72,
                          height: 72,
                          child: Icon(Icons.groups, size: 36),
                        ),
                      ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      family['name']?.toString() ?? '',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (membership.isNotEmpty) ...[
                      Text('我的身分：$role'),
                      const SizedBox(height: 6),
                    ],
                    SelectableText('家族 ID：$id'),
                  ],
                ),
              ),
              if (id.isNotEmpty)
                IconButton(
                  tooltip: '複製家族 ID',
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: id));
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('已複製家族 ID')));
                    }
                  },
                  icon: const Icon(Icons.copy_outlined),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            '家族介紹',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            (family['description']?.toString().isNotEmpty ?? false)
                ? family['description'].toString()
                : '尚未填寫家族介紹',
            style: const TextStyle(color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

class _CreateFamilyDialog extends StatefulWidget {
  const _CreateFamilyDialog({required this.api});
  final FamilyApi api;
  @override
  State<_CreateFamilyDialog> createState() => _CreateFamilyDialogState();
}

class _CreateFamilyDialogState extends State<_CreateFamilyDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  Uint8List? _imageBytes;
  String? _imageName;
  String? _uploadedImageUrl;
  bool _busy = false;
  String _busyLabel = '建立中…';
  String? _message;
  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (!mounted || result == null) return;
      final file = result.files.single;
      if (file.bytes == null || file.bytes!.isEmpty) {
        setState(() => _message = '無法讀取圖片，請重新選擇');
        return;
      }
      setState(() {
        _imageBytes = file.bytes;
        _imageName = file.name;
        _uploadedImageUrl = null;
        _message = null;
      });
    } catch (_) {
      if (mounted) setState(() => _message = '無法選擇圖片，請重新嘗試');
    }
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (_imageBytes != null && _uploadedImageUrl == null) {
        setState(() => _busyLabel = '圖片上傳中…');
        _uploadedImageUrl = await UploadApi().uploadFamilyImage(_imageBytes!);
      }
      if (!mounted) return;
      setState(() => _busyLabel = '建立中…');
      _data(
        await widget.api.createFamily(
          name: _name.text.trim(),
          description: _description.text,
          imageUrl: _uploadedImageUrl,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = _error(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: const Text('建立家族'),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  maxLength: 80,
                  decoration: const InputDecoration(labelText: '家族名稱 *'),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? '請輸入家族名稱' : null,
                ),
                TextFormField(
                  controller: _description,
                  maxLength: 2000,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: '家族介紹（選填）'),
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '家族圖片（選填）',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const SizedBox(height: 8),
                if (_imageBytes != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      _imageBytes!,
                      width: 120,
                      height: 120,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(
                        width: 120,
                        height: 120,
                        child: Center(child: Text('無法預覽圖片')),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _imageName ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _pickImage,
                      icon: const Icon(Icons.image_outlined),
                      label: Text(_imageBytes == null ? '選擇圖片' : '更換圖片'),
                    ),
                    if (_imageBytes != null)
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _imageBytes = null;
                                _imageName = null;
                                _uploadedImageUrl = null;
                              }),
                        child: const Text('移除圖片'),
                      ),
                  ],
                ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _message!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? _busyLabel : '建立家族'),
        ),
      ],
    ),
  );
}

class _JoinFamilyDialog extends StatefulWidget {
  const _JoinFamilyDialog({required this.api});
  final FamilyApi api;
  @override
  State<_JoinFamilyDialog> createState() => _JoinFamilyDialogState();
}

class _JoinFamilyDialogState extends State<_JoinFamilyDialog> {
  final _id = TextEditingController();
  bool _busy = false;
  bool _submitted = false;
  String? _message;
  Map<String, dynamic>? _family;
  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final id = _id.text.trim();
    if (id.isEmpty) {
      setState(() {
        _message = '請輸入家族 ID';
        _family = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
      _family = null;
      _submitted = false;
    });
    try {
      final family = _map(_data(await widget.api.getFamily(id)));
      if (family['id'] == null) throw Exception('找不到家族');
      if (mounted) {
        setState(() {
          _family = family;
          _busy = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = _error(error);
        });
      }
    }
  }

  Future<void> _apply() async {
    if (_busy || _family == null) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      _data(await widget.api.joinFamily(_family!['id'].toString()));
      if (mounted) {
        setState(() {
          _busy = false;
          _submitted = true;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = _error(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final membership = _map(_family?['myMembership']);
    final status = membership['status'];
    return AlertDialog(
      title: const Text('查詢家族'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _id,
                enabled: !_busy,
                decoration: const InputDecoration(
                  labelText: '家族 ID',
                  hintText: '輸入家族 ID',
                ),
                onChanged: (_) => setState(() {
                  _family = null;
                  _message = null;
                  _submitted = false;
                }),
                onSubmitted: (_) => _search(),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy ? null : _search,
                icon: const Icon(Icons.search),
                label: Text(_busy ? '處理中…' : '查詢'),
              ),
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _message!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_family != null) ...[
                const Divider(height: 32),
                _FamilyCard(family: _family!, membership: const {}),
                if (_submitted || status == 'pending')
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('申請審核中，請等待家族長審核。'),
                  )
                else if (status == 'invited')
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('你已收到此家族的邀請，請透過邀請回覆功能處理。'),
                  )
                else if (status == 'active')
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('你已是此家族成員。'),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('關閉'),
        ),
        if (_family != null &&
            !_submitted &&
            status != 'pending' &&
            status != 'invited' &&
            status != 'active')
          FilledButton(
            onPressed: _busy ? null : _apply,
            child: Text(_busy ? '送出中…' : '申請加入'),
          ),
      ],
    );
  }
}

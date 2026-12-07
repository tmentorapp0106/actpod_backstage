String contractStatus(Map<String, dynamic> item) => switch (item['status']) {
  'draft' => '草稿',
  'pending' => '待簽署',
  'accepted' => item['isEffective'] == true ? '已簽署・生效中' : '已簽署・目前未生效',
  'rejected' => '已拒絕',
  'terminated' => '已終止',
  _ => item['status']?.toString() ?? '未知狀態',
};

String contractDate(dynamic value) {
  if (value is! String) return '未設定';
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  final tw = date.toUtc().add(const Duration(hours: 8));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${tw.year}/${two(tw.month)}/${two(tw.day)} ${two(tw.hour)}:${two(tw.minute)}';
}

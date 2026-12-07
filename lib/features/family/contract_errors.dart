String contractError(dynamic code, dynamic message) => switch (code) {
  'FAMILY_INVALID_REQUEST' => '欄位、分潤比例或篩選條件有誤，請確認後重試。',
  'FAMILY_CONTRACT_NOT_FOUND' => '找不到合約。',
  'FAMILY_CONTRACT_FORBIDDEN' => '沒有操作或查看此合約的權限。',
  'FAMILY_CONTRACT_INVALID_STATE' => '合約狀態已變更，請重新載入。',
  'FAMILY_CONTRACT_INVALID_PERIOD' => '合約期間無效，請重新設定開始與結束時間。',
  'FAMILY_CONTRACT_INVALID_PARTICIPANT' => '合約當事人資格不符，請確認成員與經紀身分。',
  'FAMILY_INVALID_AGENT' => '經紀必須是同家族的有效家族長或經紀。',
  'FAMILY_CONTRACT_PERIOD_OVERLAP' => '此創作者已有期間重疊的已簽署合約。',
  'FAMILY_CONTRACT_CONFLICT' => '合約已變更，請重新載入後再操作。',
  'FAMILY_EXIT_IN_PROGRESS' => '相關成員正在退出家族，暫時無法操作。',
  'FAMILY_DISABLED' => '家族已停用。',
  _ => message is String && message.isNotEmpty ? message : '操作失敗，請稍後再試。',
};

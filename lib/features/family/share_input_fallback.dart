import 'package:flutter/material.dart';

class ShareInput extends StatelessWidget {
  const ShareInput({
    super.key,
    required this.controller,
    required this.enabled,
    required this.validator,
  });
  final TextEditingController controller;
  final bool enabled;
  final String? Function(String?) validator;
  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    enabled: enabled,
    keyboardType: TextInputType.text,
    decoration: const InputDecoration(
      labelText: '經紀分潤 *',
      suffixText: '%',
      helperText: '0～100%，最多兩位小數',
    ),
    validator: validator,
  );
}

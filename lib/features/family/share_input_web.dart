import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

class ShareInput extends StatefulWidget {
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
  State<ShareInput> createState() => _ShareInputState();
}

class _ShareInputState extends State<ShareInput> {
  static int _nextId = 0;
  late final String _viewType;
  late final web.HTMLInputElement _input;
  late final JSFunction _onInput;
  final _field = GlobalKey<FormFieldState<String>>();

  @override
  void initState() {
    super.initState();
    _viewType = 'family-share-input-${_nextId++}';
    _input = web.HTMLInputElement()
      ..type = 'text'
      ..inputMode = 'decimal'
      ..value = widget.controller.text
      ..disabled = !widget.enabled
      ..setAttribute('aria-label', '經紀分潤百分比')
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.border = 'none'
      ..style.outline = 'none'
      ..style.background = 'transparent'
      ..style.font = 'inherit'
      ..style.color = 'inherit';
    _onInput = ((web.Event event) {
      final text = _input.value;
      if (widget.controller.text != text) widget.controller.text = text;
      _field.currentState?.didChange(text);
    }).toJS;
    _input.addEventListener('input', _onInput);
    widget.controller.addListener(_syncController);
    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int _) => _input,
    );
  }

  void _syncController() {
    if (_input.value != widget.controller.text) {
      _input.value = widget.controller.text;
    }
  }

  @override
  void didUpdateWidget(covariant ShareInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncController);
      widget.controller.addListener(_syncController);
      _syncController();
    }
    _input.disabled = !widget.enabled;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncController);
    _input.removeEventListener('input', _onInput);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormField<String>(
    key: _field,
    initialValue: widget.controller.text,
    validator: widget.validator,
    enabled: widget.enabled,
    builder: (field) => InputDecorator(
      isEmpty: widget.controller.text.isEmpty,
      decoration: InputDecoration(
        labelText: '經紀分潤 *',
        floatingLabelBehavior: FloatingLabelBehavior.always,
        suffixText: '%',
        helperText: '0～100%，最多兩位小數',
        errorText: field.errorText,
        enabled: widget.enabled,
      ),
      child: SizedBox(height: 24, child: HtmlElementView(viewType: _viewType)),
    ),
  );
}

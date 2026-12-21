import 'package:flutter/material.dart';
import '../services/database_service.dart';

/// Reusable Hybrid Dropdown with an inline Custom Textbox on EVERY dropdown.
/// Loads and persists custom technician values automatically in SQLite.
class CustomizableDropdown extends StatefulWidget {
  final String label;
  final String fieldKey;
  final List<String> masterOptions;
  final String value;
  final ValueChanged<String> onChanged;

  const CustomizableDropdown({
    super.key,
    required this.label,
    required this.fieldKey,
    required this.masterOptions,
    required this.value,
    required this.onChanged,
  });

  @override
  State<CustomizableDropdown> createState() => _CustomizableDropdownState();
}

class _CustomizableDropdownState extends State<CustomizableDropdown> {
  static const _customSentinel = '__CUSTOM_ENTRY__';
  List<String> _savedCustom = [];
  bool _isTypingCustom = false;
  late TextEditingController _customCtrl;

  @override
  void initState() {
    super.initState();
    _customCtrl = TextEditingController();
    _loadCustom();
  }

  Future<void> _loadCustom() async {
    final items = await DatabaseService.instance.getCustomDropdownValues(widget.fieldKey);
    if (mounted) setState(() => _savedCustom = items);
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  Future<void> _commitCustom() async {
    final text = _customCtrl.text.trim();
    if (text.isEmpty) return;
    await DatabaseService.instance.saveCustomDropdownValue(widget.fieldKey, text);
    await _loadCustom();
    widget.onChanged(text);
    _customCtrl.clear();
    if (mounted) setState(() => _isTypingCustom = false);
  }

  @override
  Widget build(BuildContext context) {
    final combined = <String>{
      ..._savedCustom,
      ...widget.masterOptions,
      if (widget.value.isNotEmpty) widget.value,
    }.toList();

    final currentDropVal = _isTypingCustom
        ? _customSentinel
        : (combined.contains(widget.value) ? widget.value : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          value: currentDropVal,
          isExpanded: true,
          decoration: InputDecoration(labelText: widget.label),
          items: [
            ...combined.map((opt) => DropdownMenuItem(
                  value: opt,
                  child: Text(opt, overflow: TextOverflow.ellipsis),
                )),
            const DropdownMenuItem(
              value: _customSentinel,
              child: Text(
                '+ Custom / Type New...',
                style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0369A1)),
              ),
            ),
          ],
          onChanged: (selected) {
            if (selected == _customSentinel) {
              setState(() => _isTypingCustom = true);
            } else if (selected != null) {
              setState(() => _isTypingCustom = false);
              widget.onChanged(selected);
            }
          },
        ),
        if (_isTypingCustom) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _customCtrl,
                  autofocus: true,
                  onSubmitted: (_) => _commitCustom(),
                  decoration: InputDecoration(
                    hintText: 'Type custom ${widget.label.toLowerCase()}...',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _commitCustom, child: const Text('Add')),
            ],
          ),
        ],
      ],
    );
  }
}

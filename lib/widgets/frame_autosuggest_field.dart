import 'package:flutter/material.dart';
import '../services/database_service.dart';

/// Manual Frame / Member Number field with real-time auto-suggestions from tank history.
class FrameAutoSuggestField extends StatefulWidget {
  final String tankId;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;

  const FrameAutoSuggestField({
    super.key,
    required this.tankId,
    required this.controller,
    this.onChanged,
  });

  @override
  State<FrameAutoSuggestField> createState() => _FrameAutoSuggestFieldState();
}

class _FrameAutoSuggestFieldState extends State<FrameAutoSuggestField> {
  List<String> _history = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final items = await DatabaseService.instance.getFrameSuggestions(widget.tankId);
    if (mounted) setState(() => _history = items);
  }

  @override
  Widget build(BuildContext context) {
    return Autocomplete<String>(
      initialValue: TextEditingValue(text: widget.controller.text),
      optionsBuilder: (TextEditingValue val) {
        final q = val.text.toLowerCase();
        if (q.isEmpty) return _history.take(6);
        return _history.where((opt) => opt.toLowerCase().contains(q));
      },
      onSelected: (selection) {
        widget.controller.text = selection;
        widget.onChanged?.call(selection);
      },
      fieldViewBuilder: (ctx, fieldCtrl, focusNode, onSubmitted) {
        fieldCtrl.addListener(() {
          if (widget.controller.text != fieldCtrl.text) {
            widget.controller.text = fieldCtrl.text;
            widget.onChanged?.call(fieldCtrl.text);
          }
        });
        return TextField(
          controller: fieldCtrl,
          focusNode: focusNode,
          decoration: const InputDecoration(
            labelText: 'No. / Frame Range (e.g., 45, FR 40-45, BET. 11 & 12)',
            suffixIcon: Icon(Icons.history, size: 18),
          ),
        );
      },
    );
  }
}

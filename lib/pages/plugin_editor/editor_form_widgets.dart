import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/connected_button_group.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/utils/apple_design.dart';

class EditorTextField extends StatelessWidget {
  const EditorTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.helper,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? helper;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final design = KazumiDesignTokens.of(context);
    final monospace = maxLines > 1;
    if (design.apple) {
      final field = CupertinoTextField(
        controller: controller,
        minLines: 1,
        maxLines: maxLines,
        autocorrect: false,
        enableSuggestions: false,
        placeholder: hint ?? '未填写',
        placeholderStyle: TextStyle(color: design.tertiaryLabel),
        style: monospace
            ? text.bodyMedium?.copyWith(fontFamily: 'monospace')
            : text.bodyLarge,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: design.tertiaryFill,
          borderRadius: BorderRadius.circular(12),
        ),
      );
      final helperText = helper;
      return Padding(
        padding: EdgeInsets.fromLTRB(
            16, 12, 16, helperText == null ? 12 : 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label,
                style: text.bodySmall?.copyWith(color: design.secondaryLabel)),
            const SizedBox(height: 6),
            field,
            if (helperText != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text(helperText,
                    style: text.bodySmall
                        ?.copyWith(color: design.secondaryLabel)),
              ),
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: helper == null ? 0 : 12),
      child: TextField(
        controller: controller,
        statesController: SplitListRow.statesOf(context),
        minLines: 1,
        maxLines: maxLines,
        autocorrect: false,
        enableSuggestions: false,
        style: monospace
            ? text.bodyMedium?.copyWith(fontFamily: 'monospace')
            : text.bodyLarge,
        decoration: splitListFieldDecoration(
          label: label,
          hint: hint ?? '未填写',
          helper: helper,
        ),
      ),
    );
  }
}

class EditorSegmentedField<T> extends StatelessWidget {
  const EditorSegmentedField({
    super.key,
    required this.label,
    required this.value,
    required this.segments,
    required this.onChanged,
    this.description,
  });

  final String label;
  final T value;
  final List<ButtonSegment<T>> segments;
  final ValueChanged<T> onChanged;
  final String Function(T value)? description;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(label,
              style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
          _buildSegments(context),
          if (description != null)
            Text(description!(value),
                style:
                    text.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _buildSegments(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final wrap = constraints.maxWidth <
            segments.length * MediaQuery.textScalerOf(context).scale(76);
        final color = Theme.of(context).colorScheme.surfaceContainerHighest;
        if (!wrap) {
          return ConnectedButtonGroup<T>(
            segments: segments,
            selected: value,
            color: color,
            onSelected: onChanged,
          );
        }
        return Wrap(spacing: 4, runSpacing: 4, children: [
          for (final segment in segments)
            ConnectedButtonGroup<T>(
              expanded: false,
              segments: [segment],
              selected: value,
              color: color,
              onSelected: onChanged,
            ),
        ]);
      });
}

class EditorSwitchField extends StatelessWidget {
  const EditorSwitchField({
    super.key,
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final design = KazumiDesignTokens.of(context);
    if (design.apple) {
      return InkWell(
        onTap: () => onChanged(!value),
        statesController: SplitListRow.statesOf(context),
        overlayColor: KazumiDesignTokens.rowOverlay(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: MergeSemantics(
            child: Semantics(
              checked: value,
              label: title,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title),
                        Text(description,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: design.secondaryLabel)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  CupertinoSwitch(value: value, onChanged: onChanged),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return SwitchListTile(
      statesController: SplitListRow.statesOf(context),
      title: Text(title),
      subtitle: Text(description),
      value: value,
      onChanged: onChanged,
    );
  }
}

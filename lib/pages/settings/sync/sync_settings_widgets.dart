import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:kazumi/bean/settings/settings_large_app_bar.dart';
import 'package:kazumi/bean/widget/content_section.dart';
import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/bean/widget/state_presentation.dart';
import 'package:kazumi/pages/settings/sync/sync_settings_controller.dart';
import 'package:kazumi/utils/apple_design.dart';

class SyncPageScaffold extends StatelessWidget {
  const SyncPageScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.content,
    this.supporting,
    this.supportingTitle,
    this.canPop = true,
  });

  final String title;
  final String subtitle;
  final Widget content;
  final Widget? supporting;
  final String? supportingTitle;
  final bool canPop;

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: canPop,
        child: Scaffold(
          body: CustomScrollView(slivers: [
            SettingsLargeAppBar(title: title, subtitle: subtitle),
            SliverToBoxAdapter(child: LayoutBuilder(builder: _buildPanes)),
          ]),
        ),
      );

  Widget _buildPanes(BuildContext context, BoxConstraints constraints) {
    final supporting = this.supporting;
    final twoPane = supporting != null && constraints.maxWidth >= 840;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: twoPane ? 1104 : 720),
          child: twoPane
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 24,
                  children: [
                    Expanded(child: content),
                    SizedBox(width: 360, child: supporting),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 32,
                  children: [
                    content,
                    if (supporting != null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                            child: SectionHeader(title: Text(supportingTitle!)),
                          ),
                          supporting,
                        ],
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Fills a narrow list, and stacks once the labels no longer fit side by side.
class _SyncActions extends StatelessWidget {
  const _SyncActions({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final minWidth = MediaQuery.textScalerOf(context).scale(148);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          if (width < (minWidth + 8) * children.length - 8) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: children,
            );
          }
          return Row(
            spacing: 8,
            children: [
              for (final child in children)
                width < 480 ? Expanded(child: child) : child,
            ],
          );
        },
      ),
    );
  }
}

class SyncActionButton extends StatelessWidget {
  const SyncActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.primary = false,
    this.busy = false,
    this.horizontalPadding = 16,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool primary;
  final bool busy;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final build = primary ? FilledButton.icon : FilledButton.tonalIcon;
    return SpringButtonShape(
      style: StateActionButton.styleOf(context, medium: true).copyWith(
        visualDensity: VisualDensity.standard,
        iconSize: const WidgetStatePropertyAll(24),
        textStyle:
            WidgetStatePropertyAll(Theme.of(context).textTheme.titleMedium),
        padding: WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: horizontalPadding)),
      ),
      builder: (style, states) => build(
        style: style,
        statesController: states,
        onPressed: onPressed,
        icon: busy ? const LoadingIndicator(size: 24) : Icon(icon),
        label: Text(label),
      ),
    );
  }
}

class SyncButton extends StatelessWidget {
  const SyncButton({
    super.key,
    required this.progress,
    required this.onPressed,
  });

  final SyncProgress? progress;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final progress = this.progress;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    return AnimatedSize(
      duration: duration,
      alignment: AlignmentDirectional.topStart,
      child: AnimatedSwitcher(
        duration: duration,
        layoutBuilder: (current, previous) => Stack(
          alignment: AlignmentDirectional.topStart,
          children: [...previous, if (current != null) current],
        ),
        child: progress == null
            ? _SyncActions(children: [
                SyncActionButton(
                  label: '立即同步',
                  icon: usesAppleDesign(context)
                      ? CupertinoIcons.arrow_2_circlepath
                      : Icons.sync_rounded,
                  onPressed: onPressed,
                  primary: true,
                  horizontalPadding: 24,
                ),
              ])
            : _buildProgress(context, progress),
      ),
    );
  }

  Widget _buildProgress(BuildContext context, SyncProgress progress) {
    final text = Theme.of(context).textTheme;
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    final title = '正在同步${progress.item.label}';
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            spacing: 16,
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(title, style: text.titleMedium),
                ),
              ),
              if (progress.steps > 1)
                Text(
                  '第 ${progress.step} / ${progress.steps} 步',
                  style: text.labelLarge?.copyWith(color: color),
                ),
            ],
          ),
          LinearProgressIndicator(
            value: progress.value,
            semanticsLabel: title,
          ),
          Text(
            progress.detail,
            style: text.bodyMedium?.copyWith(
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class SyncTextField extends StatefulWidget {
  const SyncTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.errorText,
    this.secret = false,
    this.enabled = true,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? errorText;
  final bool secret;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<SyncTextField> createState() => _SyncTextFieldState();
}

class _SyncTextFieldState extends State<SyncTextField> {
  late bool _obscured = widget.secret;
  final _fieldKey = GlobalKey<FormFieldState<String>>();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(covariant SyncTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    super.dispose();
  }

  // Programmatic controller changes (clearing, autofill, preset switch) must
  // flow back into the FormField state so validate() uses the current text.
  // User typing already calls didChange from onChanged, so only sync a value
  // that actually differs to avoid a duplicated rebuild/validation cycle.
  void _handleControllerChanged() {
    final state = _fieldKey.currentState;
    if (state == null) return;
    if (state.value != widget.controller.text) {
      state.didChange(widget.controller.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (KazumiDesignTokens.of(context).apple) {
      return _buildAppleField(context);
    }
    return TextFormField(
      controller: widget.controller,
      statesController: SplitListRow.statesOf(context),
      enabled: widget.enabled,
      obscureText: _obscured,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      validator: widget.validator,
      forceErrorText: widget.errorText,
      errorBuilder: (context, message) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(message),
      ),
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      decoration: splitListFieldDecoration(
        label: widget.label,
        hint: widget.hint,
        suffixIcon: widget.secret
            ? IconButton(
                tooltip:
                    _obscured ? '显示${widget.label}' : '隐藏${widget.label}',
                onPressed: () => setState(() => _obscured = !_obscured),
                icon: Icon(_obscured
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded),
              )
            : null,
      ),
    );
  }

  Widget _buildAppleField(BuildContext context) {
    final design = KazumiDesignTokens.of(context);
    final suffix = widget.secret
        ? Tooltip(
            message: _obscured ? '显示${widget.label}' : '隐藏${widget.label}',
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size.square(36),
              onPressed: () => setState(() => _obscured = !_obscured),
              child: Icon(
                _obscured ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
                size: 20,
                color: design.secondaryLabel,
              ),
            ),
          )
        : null;
    return FormField<String>(
      key: _fieldKey,
      initialValue: widget.controller.text,
      validator: widget.validator,
      enabled: widget.enabled,
      builder: (state) {
        // Equivalent to TextFormField.forceErrorText: an externally supplied
        // error takes priority over validator errors and is always shown.
        final error =
            widget.errorText ?? (state.hasError ? state.errorText : null);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.label,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: design.secondaryLabel)),
              const SizedBox(height: 6),
              CupertinoTextField(
                controller: widget.controller,
                obscureText: _obscured,
                enabled: widget.enabled,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: widget.keyboardType,
                textInputAction: widget.textInputAction,
                placeholder: widget.hint ?? widget.label,
                placeholderStyle: TextStyle(color: design.tertiaryLabel),
                onChanged: (value) {
                  // The controller listener above has already pushed this
                  // value into the FormField state; only call didChange when
                  // the state is out of date to avoid a double rebuild.
                  if (state.value != value) {
                    state.didChange(value);
                  }
                  widget.onChanged?.call(value);
                },
                onSubmitted: widget.onSubmitted,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: design.tertiaryFill,
                  borderRadius: BorderRadius.circular(12),
                ),
                suffix: suffix,
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class SyncForm extends StatelessWidget {
  const SyncForm({
    super.key,
    required this.fields,
    required this.actions,
    this.error,
  });

  final List<Widget> fields;
  final List<Widget> actions;
  final String? error;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SplitListGroup(children: fields),
          if (error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error!,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
          _SyncActions(children: actions),
        ],
      );
}

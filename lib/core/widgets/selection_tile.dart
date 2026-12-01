import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// An accessible, selectable row for a single choice in a group.
class SelectionTile extends StatefulWidget {
  final String label;
  final String? supportingText;
  final Widget? leading;
  final Widget? trailing;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;
  final FocusNode? focusNode;

  const SelectionTile({
    super.key,
    required this.label,
    this.supportingText,
    this.leading,
    this.trailing,
    this.selected = false,
    this.enabled = true,
    this.onTap,
    this.focusNode,
  });

  @override
  State<SelectionTile> createState() => _SelectionTileState();
}

class _SelectionTileState extends State<SelectionTile> {
  bool _hasFocus = false;

  bool get _isEnabled => widget.enabled && widget.onTap != null;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final borderColor = _hasFocus
        ? AppColors.greenDark
        : widget.selected
            ? AppColors.green
            : AppColors.outlineVariant;

    return Semantics(
      container: true,
      label: widget.label,
      button: true,
      selected: widget.selected,
      enabled: _isEnabled,
      excludeSemantics: true,
      child: Material(
        color: widget.selected
            ? AppColors.actionPrimaryContainer
            : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
          side: BorderSide(
            color: borderColor,
            width: _hasFocus || widget.selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          focusNode: widget.focusNode,
          onFocusChange: (bool hasFocus) {
            setState(() => _hasFocus = hasFocus);
          },
          onTap: _isEnabled ? widget.onTap : null,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
          mouseCursor: _isEnabled
              ? SystemMouseCursors.click
              : SystemMouseCursors.forbidden,
          excludeFromSemantics: true,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(minHeight: AppSpacing.controlHeight),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.medium),
              child: Opacity(
                opacity: _isEnabled ? 1 : 0.58,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (widget.leading != null) ...[
                      widget.leading!,
                      const SizedBox(width: AppSpacing.medium),
                    ],
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.label,
                            style: textTheme.titleMedium?.copyWith(
                              color: AppColors.ink,
                            ),
                          ),
                          if (widget.supportingText != null) ...[
                            const SizedBox(height: AppSpacing.xSmall),
                            Text(
                              widget.supportingText!,
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (widget.trailing != null) ...[
                      const SizedBox(width: AppSpacing.small),
                      widget.trailing!,
                    ] else if (widget.selected) ...[
                      const SizedBox(width: AppSpacing.small),
                      const Icon(
                        Icons.check_circle,
                        color: AppColors.actionPrimaryPressed,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

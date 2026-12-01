import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'selection_tile.dart';

/// An upload entry point with loading, completion, and error feedback.
class UploadTile extends StatelessWidget {
  final String label;
  final String? supportingText;
  final String? errorText;
  final bool isLoading;
  final bool isComplete;
  final bool enabled;
  final VoidCallback? onTap;

  const UploadTile({
    super.key,
    required this.label,
    this.supportingText,
    this.errorText,
    this.isLoading = false,
    this.isComplete = false,
    this.enabled = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final actionable = enabled && !isLoading && onTap != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectionTile(
          label: label,
          supportingText: supportingText,
          enabled: enabled && !isLoading,
          onTap: actionable ? onTap : null,
          leading: const Icon(Icons.upload_file_outlined, color: AppColors.ink),
          trailing: isLoading
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : isComplete
                  ? const Icon(Icons.check_circle, color: AppColors.success)
                  : const Icon(Icons.chevron_right, color: AppColors.inkMuted),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.xSmall,
              left: AppSpacing.medium,
            ),
            child: Text(
              errorText!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.error,
                  ),
            ),
          ),
      ],
    );
  }
}

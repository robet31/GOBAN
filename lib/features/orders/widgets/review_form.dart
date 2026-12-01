import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/outlined_surface.dart';

/// Star rating input widget.
class ReviewForm extends StatefulWidget {
  final void Function(int rating, String? comment) onSubmit;
  final bool isLoading;

  const ReviewForm({
    super.key,
    required this.onSubmit,
    this.isLoading = false,
  });

  @override
  State<ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<ReviewForm> {
  int _rating = 0;
  final _commentController = TextEditingController();

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bagaimana layanan teknisi?',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.medium),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              final starIndex = index + 1;
              return Semantics(
                button: true,
                selected: _rating == starIndex,
                label: '$starIndex dari 5 bintang',
                child: IconButton(
                  tooltip: '$starIndex bintang',
                  onPressed: () => setState(() => _rating = starIndex),
                  icon: AnimatedScale(
                    scale: _rating >= starIndex ? 1.08 : 1,
                    duration: AppMotion.durationFor(context, AppMotion.quick),
                    curve: AppMotion.curveFor(context, AppMotion.standardCurve),
                    child: Icon(
                      _rating >= starIndex ? Icons.star : Icons.star_border,
                      size: 36,
                      color: _rating >= starIndex
                          ? AppColors.statusOrange
                          : AppColors.outline,
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              _ratingLabel,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.inkMuted,
                  ),
            ),
          ),
          const SizedBox(height: AppSpacing.large),
          TextFormField(
            controller: _commentController,
            maxLines: 3,
            maxLength: 1000,
            decoration: const InputDecoration(
              labelText: 'Tulis ulasan (opsional)',
              hintText: 'Ceritakan pengalaman menggunakan layanan teknisi...',
              prefixIcon: Icon(Icons.comment_outlined),
            ),
          ),
          const SizedBox(height: AppSpacing.medium),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _rating == 0 || widget.isLoading
                  ? null
                  : () {
                      widget.onSubmit(
                        _rating,
                        _commentController.text.trim().isEmpty
                            ? null
                            : _commentController.text.trim(),
                      );
                    },
              child: widget.isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Kirim Review'),
            ),
          ),
        ],
      ),
    );
  }

  String get _ratingLabel {
    switch (_rating) {
      case 1:
        return 'Buruk';
      case 2:
        return 'Kurang';
      case 3:
        return 'Cukup';
      case 4:
        return 'Bagus';
      case 5:
        return 'Sangat bagus';
      default:
        return 'Tap untuk memberi rating';
    }
  }
}

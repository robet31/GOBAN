import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/bango_mascot.dart';
import '../widgets/auth_brand_mark.dart';

/// First-use explanation shown before authentication.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.onComplete});

  final Future<void> Function()? onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  var _page = 0;

  static const _pages = <_OnboardingPage>[
    _OnboardingPage(
      pose: BanGoPose.phoneMap,
      title: 'Temukan teknisi di sekitar',
      body:
          'Gunakan peta untuk melihat teknisi terverifikasi dan titik bengkel yang sudah disetujui.',
    ),
    _OnboardingPage(
      pose: BanGoPose.presenting,
      title: 'Pesan layanan motor',
      body:
          'Pilih bengkel, tentukan layanan tambal ban atau servis, lalu kirim permintaan pesanan.',
    ),
    _OnboardingPage(
      pose: BanGoPose.thumbsUp,
      title: 'Pantau status pesanan',
      body:
          'Ikuti perkembangan order melalui timeline status dan rincian biaya. Lokasi teknisi belum dibagikan live.',
    ),
  ];

  Future<void> _complete() => widget.onComplete?.call() ?? Future.value();

  void _next() {
    if (_page == _pages.length - 1) {
      _complete();
      return;
    }
    final duration = AppMotion.durationFor(context, AppMotion.standard);
    if (duration == Duration.zero) {
      _controller.jumpToPage(_page + 1);
    } else {
      _controller.nextPage(
        duration: duration,
        curve: AppMotion.curveFor(context, AppMotion.standardCurve),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _page == _pages.length - 1;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.medium,
                AppSpacing.page,
                AppSpacing.page,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const AuthBrandMark(size: 36),
                          const SizedBox(width: AppSpacing.small),
                          Text(
                            'GO-BAN',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: AppColors.greenDark,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: _complete,
                        child: const Text('Lewati'),
                      ),
                    ],
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _pages.length,
                      onPageChanged: (page) => setState(() => _page = page),
                      itemBuilder: (context, index) => _OnboardingPageView(
                        page: _pages[index],
                        active: index == _page,
                      ),
                    ),
                  ),
                  Semantics(
                    label: 'Halaman ${_page + 1} dari ${_pages.length}',
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        _pages.length,
                        (index) => AnimatedContainer(
                          duration:
                              AppMotion.durationFor(context, AppMotion.quick),
                          curve: AppMotion.curveFor(
                              context, AppMotion.standardCurve),
                          width: index == _page ? 24 : 8,
                          height: 8,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: index == _page
                                ? AppColors.green
                                : AppColors.outlineVariant,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.large),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _next,
                      child: Text(isLast ? 'Mulai' : 'Lanjut'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingPage {
  const _OnboardingPage({
    required this.pose,
    required this.title,
    required this.body,
  });

  final BanGoPose pose;
  final String title;
  final String body;
}

class _OnboardingPageView extends StatelessWidget {
  const _OnboardingPageView({required this.page, required this.active});

  final _OnboardingPage page;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.durationFor(context, AppMotion.deliberate);
    return Semantics(
      label: 'Onboarding ${page.title}',
      child: AnimatedSlide(
        duration: duration,
        curve: AppMotion.curveFor(context, AppMotion.standardCurve),
        offset: active ? Offset.zero : const Offset(.08, 0),
        child: AnimatedOpacity(
          duration: duration,
          opacity: active ? 1 : 0,
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.large),
                      decoration: const BoxDecoration(
                        color: AppColors.greenLight,
                        shape: BoxShape.circle,
                      ),
                      child:
                          BanGoMascot(pose: page.pose, width: 180, height: 180),
                    ),
                    const SizedBox(height: AppSpacing.large),
                    Text(
                      page.title,
                      style: Theme.of(context).textTheme.displaySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.small),
                    Text(
                      page.body,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: AppColors.inkMuted,
                          ),
                      textAlign: TextAlign.center,
                    ),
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

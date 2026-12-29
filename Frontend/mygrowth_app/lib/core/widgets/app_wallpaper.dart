import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// The shared MyGrowth wallpaper.
///
/// The same photo sits behind the member home page and the navigation rail.
/// [AppChrome] paints it once behind every route, so the whole app shares one
/// backdrop. In the dark mood the photo is replaced by the flat page colour.
class AppWallpaper extends StatelessWidget {
  const AppWallpaper({super.key, required this.child});

  /// Bundled photo used by the home page, the navigation and every screen.
  ///
  /// The photo is stored at 2x (1188 x 2560) so it stays crisp on desktop,
  /// where `BoxFit.cover` stretches it well beyond its natural width.
  static const String asset = 'assets/images/app_background.jpg';

  /// How strongly the page colour is washed over the photo. Keep this light so
  /// the photo stays clear and obvious behind the content.
  static const double washOpacity = 0.25;

  final Widget child;

  /// The photo treatment for a page background, or `null` in the dark mood.
  ///
  /// Pass [wash] as `null` for the full-strength version used behind the
  /// navigation rail and drawer.
  static DecorationImage? image(
    BuildContext context, {
    double? wash = washOpacity,
  }) {
    if (Theme.of(context).brightness == Brightness.dark) return null;
    return DecorationImage(
      image: const AssetImage(asset),
      fit: BoxFit.cover,
      // Cubic sampling keeps the upscaled photo from looking soft and blocky.
      filterQuality: FilterQuality.high,
      colorFilter: wash == null
          ? null
          : ColorFilter.mode(
              AppColors.background.withValues(alpha: wash),
              BlendMode.srcATop,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.background,
        image: image(context),
      ),
      child: child,
    );
  }
}

/// App-wide chrome: paints the shared wallpaper behind every route and makes
/// Material scaffolds transparent so the photo is visible on every page.
///
/// Cards, sheets, dialogs and the app bar keep their own opaque surfaces, so
/// only the page canvas lets the wallpaper through.
class AppChrome extends StatelessWidget {
  const AppChrome({
    super.key,
    required this.child,
    this.onOpenNotes,
  });

  final Widget child;
  final VoidCallback? onOpenNotes;

  @override
  Widget build(BuildContext context) {
    return AppWallpaper(
      child: Theme(
        data: Theme.of(context)
            .copyWith(scaffoldBackgroundColor: Colors.transparent),
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            if (onOpenNotes != null)
              Consumer(
                builder: (context, ref, _) {
                  final signedIn = ref.watch(
                    authControllerProvider.select((state) => state.user != null),
                  );
                  if (!signedIn) return const SizedBox.shrink();

                  final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
                  final bottom = keyboardInset > 0
                      ? keyboardInset + AppSpacing.sm
                      : (Breakpoints.isCompact(context) ? 88.0 : 24.0);
                  return Positioned(
                    right: AppSpacing.md,
                    bottom: bottom,
                    child: FloatingActionButton.small(
                      heroTag: 'global-notes-shortcut',
                      tooltip: 'Open notes',
                      onPressed: onOpenNotes,
                      child: const Icon(Icons.note_alt_outlined),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

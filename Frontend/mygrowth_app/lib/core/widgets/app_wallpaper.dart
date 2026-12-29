import 'dart:math' as math;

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
class AppChrome extends ConsumerWidget {
  const AppChrome({super.key, required this.child, this.onOpenNotes});

  final Widget child;
  final VoidCallback? onOpenNotes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(
      authControllerProvider.select((state) => state.user != null),
    );
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final notesButtonBottom = keyboardInset > 0
        ? keyboardInset + AppSpacing.sm
        : (Breakpoints.isCompact(context) ? 100.0 : 24.0);

    return AppWallpaper(
      child: Theme(
        data: Theme.of(context)
            .copyWith(scaffoldBackgroundColor: Colors.transparent),
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            if (signedIn && onOpenNotes != null)
              Positioned.fill(
                child: _DraggableNotesShortcut(
                  bottomInset: notesButtonBottom,
                  onPressed: onOpenNotes!,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A compact Notes shortcut that can be dragged out of the way on any page.
class _DraggableNotesShortcut extends StatefulWidget {
  const _DraggableNotesShortcut({
    required this.bottomInset,
    required this.onPressed,
  });

  final double bottomInset;
  final VoidCallback onPressed;

  @override
  State<_DraggableNotesShortcut> createState() =>
      _DraggableNotesShortcutState();
}

class _DraggableNotesShortcutState extends State<_DraggableNotesShortcut> {
  static const double _buttonSize = 48;
  static const double _edgeGap = 12;
  Offset? _position;

  @override
  Widget build(BuildContext context) {
    final topSafeInset = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxLeft = math
            .max(_edgeGap, constraints.maxWidth - _buttonSize - _edgeGap)
            .toDouble();
        final minTop = topSafeInset + _edgeGap;
        final maxTop = math
            .max(
              minTop,
              constraints.maxHeight - _buttonSize - widget.bottomInset,
            )
            .toDouble();
        final defaultPosition = Offset(maxLeft, maxTop);
        final position = _position == null
            ? defaultPosition
            : Offset(
                _position!.dx.clamp(_edgeGap, maxLeft).toDouble(),
                _position!.dy.clamp(minTop, maxTop).toDouble(),
              );

        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: position.dx,
              top: position.dy,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (details) {
                  setState(() {
                    _position = Offset(
                      (position.dx + details.delta.dx)
                          .clamp(_edgeGap, maxLeft)
                          .toDouble(),
                      (position.dy + details.delta.dy)
                          .clamp(minTop, maxTop)
                          .toDouble(),
                    );
                  });
                },
                child: SizedBox.square(
                  dimension: _buttonSize,
                  child: FloatingActionButton.small(
                    heroTag: 'global-notes-shortcut',
                    tooltip: 'Notes (drag to move)',
                    onPressed: widget.onPressed,
                    child: const Icon(Icons.note_alt_outlined),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

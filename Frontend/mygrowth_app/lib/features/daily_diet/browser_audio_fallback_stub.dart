import 'package:flutter/widgets.dart';

/// The native HTML audio element is only available in a web browser.
class BrowserAudioFallback extends StatelessWidget {
  const BrowserAudioFallback({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

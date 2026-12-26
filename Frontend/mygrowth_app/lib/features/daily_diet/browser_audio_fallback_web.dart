import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// Uses the browser's own audio controls if the just_audio web plugin fails.
class BrowserAudioFallback extends StatefulWidget {
  const BrowserAudioFallback({super.key, required this.url});

  final String url;

  @override
  State<BrowserAudioFallback> createState() => _BrowserAudioFallbackState();
}

class _BrowserAudioFallbackState extends State<BrowserAudioFallback> {
  static int _nextViewId = 0;
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType = 'mygrowth-audio-fallback-${_nextViewId++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final audio = web.document.createElement('audio') as web.HTMLAudioElement;
      audio.controls = true;
      audio.preload = 'metadata';
      audio.setAttribute('playsinline', '');
      audio.style.width = '100%';
      audio.src = widget.url;
      return audio;
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 48,
    child: HtmlElementView(viewType: _viewType),
  );
}

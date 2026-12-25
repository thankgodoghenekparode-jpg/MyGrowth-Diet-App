import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_back_button.dart';
import 'epub_book.dart';

/// Reads an EPUB by parsing the archive and rendering its chapters as text.
///
/// The WebView-based epub.js viewer shows a blank page for the programme's
/// EPUB 3 books on the web, so this reader keeps the content visible on every
/// platform without an iframe or remote script.
class EpubReaderScreen extends StatefulWidget {
  const EpubReaderScreen({
    super.key,
    required this.title,
    required this.url,
    this.epubBytes,
  });

  final String title;
  final String url;

  /// Optional preloaded bytes, used by tests and by callers that already
  /// downloaded the book. When null the file is downloaded from [url].
  final Uint8List? epubBytes;

  @override
  State<EpubReaderScreen> createState() => _EpubReaderScreenState();
}

class _EpubReaderScreenState extends State<EpubReaderScreen> {
  EpubBook? _book;
  Object? _error;
  bool _loading = true;
  int _chapterIndex = 0;
  final PageController _pageController = PageController();
  int? _swipePointer;
  Offset? _swipeStart;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      Uint8List bytes;
      if (widget.epubBytes != null) {
        bytes = widget.epubBytes!;
      } else {
        final uri = Uri.parse(widget.url);
        final response = await http
            .get(uri)
            .timeout(const Duration(seconds: 30));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw StateError('Download failed (HTTP ${response.statusCode})');
        }
        bytes = response.bodyBytes;
      }
      final book = parseEpub(bytes);
      if (!mounted) return;
      setState(() {
        _book = book;
        _chapterIndex = 0;
        _loading = false;
      });
      if (_pageController.hasClients) _pageController.jumpToPage(0);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _showChapter(int index) {
    final book = _book;
    if (book == null) return;
    if (index < 0 || index >= book.chapters.length) return;
    if (!_pageController.hasClients || index == _chapterIndex) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_swipePointer != null) return;
    _swipePointer = event.pointer;
    _swipeStart = event.position;
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _swipePointer) return;
    final start = _swipeStart;
    _swipePointer = null;
    _swipeStart = null;
    if (start == null) return;

    final delta = event.position - start;
    if (delta.dx.abs() < 64 || delta.dx.abs() < delta.dy.abs() * 1.25) return;
    _showChapter(_chapterIndex + (delta.dx < 0 ? 1 : -1));
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _swipePointer) return;
    _swipePointer = null;
    _swipeStart = null;
  }

  void _openTableOfContents() {
    final book = _book;
    if (book == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Contents',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: book.chapters.length,
                  itemBuilder: (context, index) {
                    final chapter = book.chapters[index];
                    final selected = index == _chapterIndex;
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: selected
                            ? AppColors.navy700
                            : AppColors.surfaceMuted,
                        child: Text(
                          '${index + 1}',
                          style: TextStyle(
                            color: selected ? Colors.white : AppColors.inkMuted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      title: Text(
                        chapter.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: selected,
                      onTap: () {
                        _showChapter(index);
                        Navigator.of(sheetContext).pop();
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final book = _book;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (book != null)
            IconButton(
              tooltip: 'Contents',
              icon: const Icon(Icons.list_rounded),
              onPressed: _openTableOfContents,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null || book == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 40),
                    const SizedBox(height: 12),
                    Text(
                      'This book could not be opened. Check your internet '
                      'connection and try again.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          : _buildBook(theme, book),
    );
  }

  Widget _buildBook(ThemeData theme, EpubBook book) {
    return Column(
      children: [
        Expanded(
          child: Listener(
            onPointerDown: _handlePointerDown,
            onPointerUp: _handlePointerUp,
            onPointerCancel: _handlePointerCancel,
            child: PageView.builder(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: book.chapters.length,
              onPageChanged: (index) {
                if (_chapterIndex != index) {
                  setState(() => _chapterIndex = index);
                }
              },
              itemBuilder: (context, index) {
                final chapter = book.chapters[index];
                return ListView(
                  key: PageStorageKey('epub-chapter-$index'),
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                  children: [
                    Text(chapter.title, style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 16),
                    if (chapter.blocks.isNotEmpty)
                      for (final block in chapter.blocks)
                        _buildBlock(theme, block)
                    else
                      for (final paragraph in chapter.paragraphs)
                        _buildBlock(
                          theme,
                          EpubBlock(
                            type: EpubBlockType.paragraph,
                            text: paragraph,
                          ),
                        ),
                  ],
                );
              },
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              border: Border(top: Divider.createBorderSide(context)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Previous chapter',
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: _chapterIndex > 0
                        ? () => _showChapter(_chapterIndex - 1)
                        : null,
                  ),
                  Expanded(
                    child: Text(
                      '${_chapterIndex + 1} / ${book.chapters.length}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next chapter',
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: _chapterIndex < book.chapters.length - 1
                        ? () => _showChapter(_chapterIndex + 1)
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBlock(ThemeData theme, EpubBlock block) {
    switch (block.type) {
      case EpubBlockType.heading:
        final style = switch (block.level) {
          1 => theme.textTheme.headlineSmall,
          2 => theme.textTheme.titleLarge,
          3 => theme.textTheme.titleMedium,
          _ => theme.textTheme.titleSmall,
        };
        return Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Text(
            block.text,
            style: style?.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      case EpubBlockType.quote:
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          decoration: BoxDecoration(
            color: AppColors.navy50,
            border: Border(
              left: BorderSide(color: AppColors.gold600, width: 3),
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SelectableText(
            block.text,
            style: theme.textTheme.bodyLarge?.copyWith(
              height: 1.65,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
      case EpubBlockType.listItem:
        return Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  '),
              Expanded(
                child: SelectableText(
                  block.text,
                  style: theme.textTheme.bodyLarge?.copyWith(height: 1.65),
                ),
              ),
            ],
          ),
        );
      case EpubBlockType.image:
        final bytes = block.imageBytes;
        if (bytes == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 520),
              child: Image.memory(
                bytes,
                fit: BoxFit.contain,
                semanticLabel: block.altText,
                errorBuilder: (_, _, _) => block.altText == null
                    ? const SizedBox.shrink()
                    : Text(block.altText!),
              ),
            ),
          ),
        );
      case EpubBlockType.paragraph:
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: SelectableText(
            block.text,
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.7),
          ),
        );
    }
  }
}

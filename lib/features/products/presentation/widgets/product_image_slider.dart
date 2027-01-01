import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';

class ProductImageSlider extends StatefulWidget {
  final List<String> images;
  final String thumbnail;

  const ProductImageSlider({
    super.key,
    required this.images,
    this.thumbnail = '',
  });

  @override
  State<ProductImageSlider> createState() =>
      _ProductImageSliderState();
}

class _ProductImageSliderState
    extends State<ProductImageSlider> {

  int _currentIndex = 0;

  List<String> _getImages(ProductImageSlider source) {
    final images = source.images
        .map((image) => image.trim())
        .where((image) => image.isNotEmpty)
        .toSet()
        .toList();

    if (images.isEmpty &&
        source.thumbnail.trim().isNotEmpty) {
      images.add(source.thumbnail.trim());
    }

    return images;
  }

  @override
  void didUpdateWidget(
    covariant ProductImageSlider oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (_getImages(oldWidget).join('\n') !=
        _getImages(widget).join('\n')) {
      _currentIndex = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    final images = _getImages(widget);

    return Column(
      children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: Container(
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            clipBehavior: Clip.antiAlias,
            child: images.isEmpty
                ? _placeholder(context)
                : Semantics(
                    label: l10n.productImages,
                    child: PageView.builder(
                      key: ValueKey(images.join('\n')),
                      itemCount: images.length,
                      onPageChanged: (index) {
                        setState(() {
                          _currentIndex = index;
                        });
                      },
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: Image.network(
                            images[index],
                            fit: BoxFit.contain,
                            cacheWidth: 800,
                            loadingBuilder: (
                              context,
                              child,
                              loadingProgress,
                            ) {
                              if (loadingProgress == null) {
                                return child;
                              }

                              return const Center(
                                child:
                                    CircularProgressIndicator(),
                              );
                            },
                            errorBuilder: (
                              context,
                              error,
                              stackTrace,
                            ) {
                              return _placeholder(context);
                            },
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ),

        if (images.length > 1) ...[
          const SizedBox(height: 12),

          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: List.generate(
              images.length,
              (index) {
                final selected = index == _currentIndex;

                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: selected ? 20 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: selected
                        ? colors.primary
                        : colors.outlineVariant,
                    borderRadius: BorderRadius.circular(8),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _placeholder(BuildContext context) {
    return Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        size: 64,
        color: Theme.of(context)
            .colorScheme
            .onSurfaceVariant,
      ),
    );
  }
}
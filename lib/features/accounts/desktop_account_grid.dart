import 'package:flutter/material.dart';

class DesktopAccountGrid extends StatelessWidget {
  const DesktopAccountGrid({super.key, required this.cards});

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1320),
          child: LayoutBuilder(builder: (context, box) {
            const gap = 14.0;
            const targetWidth = 320.0;
            final columns = ((box.maxWidth + gap) / (targetWidth + gap))
                .floor()
                .clamp(1, 3);
            final cardWidth = (box.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final card in cards)
                  SizedBox(key: card.key, width: cardWidth, child: card),
              ],
            );
          }),
        ),
      );
}

import 'package:fl_clash/xboard/ui/ink_card.dart';
import 'package:flutter/material.dart';

class HomeSummaryCard extends StatelessWidget {
  const HomeSummaryCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.footer,
    this.onTap,
  });

  final String title;
  final Widget child;
  final Widget? trailing;
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    final footer = this.footer;
    final heading = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (trailing != null)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * .45,
                ),
                child: trailing,
              ),
          ],
        ),
      ),
    );
    const padding = EdgeInsets.fromLTRB(22, 10, 22, 22);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: footer == null
          ? MainAxisAlignment.start
          : MainAxisAlignment.spaceBetween,
      spacing: 4,
      children: [heading, child, if (footer != null) footer],
    );
    return InkCard(
      padding: onTap == null ? padding : EdgeInsets.zero,
      child: onTap == null
          ? content
          : Semantics(
              button: true,
              child: InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: content),
              ),
            ),
    );
  }
}

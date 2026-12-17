import 'package:fl_clash/xboard/ui/ink_card.dart';
import 'package:flutter/material.dart';

class HomeSummaryCard extends StatelessWidget {
  const HomeSummaryCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.footer,
    this.onHeaderTap,
  });

  final String title;
  final Widget child;
  final Widget? trailing;
  final Widget? footer;
  final VoidCallback? onHeaderTap;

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
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            if (trailing != null)
              ConstrainedBox(
                constraints:
                    BoxConstraints(maxWidth: constraints.maxWidth * .45),
                child: trailing,
              ),
          ],
        ),
      ),
    );
    return InkCard(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: footer == null
            ? MainAxisAlignment.start
            : MainAxisAlignment.spaceBetween,
        spacing: 4,
        children: [
          if (onHeaderTap == null)
            heading
          else
            Semantics(
              button: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(4),
                onTap: onHeaderTap,
                child: heading,
              ),
            ),
          child,
          if (footer != null) footer,
        ],
      ),
    );
  }
}

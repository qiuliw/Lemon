import 'package:flutter/material.dart';

/// Stacks the dashboard on phones and pairs summaries in wider windows.
class HomeLayout extends StatelessWidget {
  const HomeLayout({
    super.key,
    required this.usage,
    required this.connection,
    required this.mode,
    required this.tun,
    required this.apps,
    this.overrideEntry,
    required this.clashSettings,
    this.pairClashSettings = false,
  });

  final Widget usage;
  final Widget connection;
  final Widget mode;
  final Widget tun;
  final Widget apps;
  final Widget? overrideEntry;
  final Widget clashSettings;
  final bool pairClashSettings;

  static const gap = 12.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final wide = constraints.maxWidth >= 690 * scale;
        final showControlPair = constraints.maxWidth >= 270 * scale;
        final overrideEntry = this.overrideEntry;
        final shortcuts = overrideEntry == null
            ? tun
            : showControlPair
            ? IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: gap,
                  children: [
                    Expanded(child: tun),
                    Expanded(child: overrideEntry),
                  ],
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: gap,
                children: [tun, overrideEntry],
              );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: gap,
          children: [
            if (wide)
              _pair(connection, usage, minHeight: 200)
            else ...[
              usage,
              connection,
            ],
            if (wide)
              _pair(mode, shortcuts, minHeight: 68)
            else ...[
              mode,
              shortcuts,
            ],
            if (wide && pairClashSettings)
              _pair(apps, clashSettings, minHeight: 244)
            else ...[
              apps,
              clashSettings,
            ],
          ],
        );
      },
    );
  }

  Widget _pair(Widget first, Widget second, {required double minHeight}) {
    final constraints = BoxConstraints(minHeight: minHeight);
    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
      columnWidths: const {1: FixedColumnWidth(gap)},
      children: [
        TableRow(
          children: [
            ConstrainedBox(constraints: constraints, child: first),
            const SizedBox(),
            ConstrainedBox(constraints: constraints, child: second),
          ],
        ),
      ],
    );
  }
}

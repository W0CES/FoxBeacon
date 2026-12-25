import 'package:flutter/material.dart';

/// A compact, consistently styled card for one category of hunt settings.
class FoxSettingsSection extends StatelessWidget {
  const FoxSettingsSection({
    super.key,
    required this.title,
    required this.children,
    this.expanded = true,
    this.summary,
    this.onExpandedChanged,
  });

  final String title;
  final List<Widget> children;
  final bool expanded;
  final String? summary;
  final ValueChanged<bool>? onExpandedChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: onExpandedChanged != null,
            expanded: onExpandedChanged == null ? null : expanded,
            child: InkWell(
              onTap: onExpandedChanged == null
                  ? null
                  : () => onExpandedChanged!(!expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (!expanded && summary != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                summary!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (onExpandedChanged != null) ...[
                      const SizedBox(width: 8),
                      Icon(expanded ? Icons.expand_less : Icons.expand_more),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
        ],
      ),
    );
  }
}

/// Keep compact paired inputs on normal phones, but stack them if narrow or
/// the user has enlarged the system font enough to make the row cramped.
class FoxSettingsPair extends StatelessWidget {
  const FoxSettingsPair({
    super.key,
    required this.first,
    required this.second,
    this.firstFlex = 1,
    this.secondFlex = 1,
  });

  final Widget first, second;
  final int firstFlex, secondFlex;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 260 ||
          MediaQuery.textScalerOf(context).scale(14) > 19) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(height: 10), second],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: firstFlex, child: first),
          const SizedBox(width: 10),
          Expanded(flex: secondFlex, child: second),
        ],
      );
    },
  );
}

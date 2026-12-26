import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme.dart';

/// Asks for one of [servers], or null when the sheet is dismissed.
Future<ServerConfig?> pickServer(
  BuildContext context, {
  required List<ServerConfig> servers,
  required String title,
  ServerConfig? current,
}) {
  final query = TextEditingController();

  return showModalBottomSheet<ServerConfig>(
    context: context,
    isScrollControlled: true,
    backgroundColor: VeilColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            final needle = query.text.trim().toLowerCase();
            final matches = needle.isEmpty
                ? servers
                : servers
                    .where((s) =>
                        s.displayName.toLowerCase().contains(needle) ||
                        s.displayLocation.toLowerCase().contains(needle) ||
                        s.country.toLowerCase().contains(needle) ||
                        s.address.toLowerCase().contains(needle))
                    .toList();

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(title,
                        style: VeilText.display(size: 15, weight: 600)),
                  ),
                ),
                if (servers.length > 6)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                    child: TextField(
                      controller: query,
                      style: VeilText.ui(size: 13),
                      onChanged: (_) => setSheetState(() {}),
                      decoration: InputDecoration(
                        isDense: true,
                        prefixIcon: Icon(Icons.search_rounded,
                            size: 17, color: VeilColors.muted),
                        hintText: 'Search locations',
                      ),
                    ),
                  ),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: matches.length,
                    itemBuilder: (context, i) {
                      final s = matches[i];
                      final isCurrent = current != null && s.uid == current.uid;
                      return ListTile(
                        dense: true,
                        selected: isCurrent,
                        leading: Text(
                          s.country.isEmpty ? '—' : s.country.toUpperCase(),
                          style: VeilText.mono(size: 11, weight: 600),
                        ),
                        title: Text(s.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VeilText.ui(
                                size: 13,
                                weight: isCurrent ? 600 : 400,
                                color: isCurrent
                                    ? VeilColors.accent
                                    : VeilColors.text)),
                        subtitle: Text(s.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VeilText.mono(
                                size: 10.5, color: VeilColors.muted)),
                        trailing: isCurrent
                            ? Icon(Icons.check_rounded,
                                size: 16, color: VeilColors.accent)
                            : null,
                        onTap: () => Navigator.pop(context, s),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
              ],
            );
          },
        ),
      ),
    ),
  );
}

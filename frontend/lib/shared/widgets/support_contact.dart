import 'package:flutter/material.dart';

import '../models/session.dart';

/// Who to contact. Details that SAARK has not configured are left out.
class SupportContact extends StatelessWidget {
  const SupportContact({super.key, required this.info});

  /// Null while loading or when the server cannot be reached.
  final AppInfo? info;

  @override
  Widget build(BuildContext context) {
    final name = info?.supportName ?? '';
    final details = [
      info?.email ?? '',
      info?.phone ?? '',
    ].where((detail) => detail.isNotEmpty);
    return SelectableText(
      [
        'Contact your ${name.isEmpty ? 'SAARK administrator' : name}',
        ...details,
      ].join('\n'),
      style: const TextStyle(height: 1.5),
    );
  }
}

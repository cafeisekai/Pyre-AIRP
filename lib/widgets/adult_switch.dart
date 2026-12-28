import 'package:flutter/material.dart';

import '../services/age_guard.dart';

/// Sakelar 18+ yang terkunci selama isi kartu menunjukkan siswa sekolah atau
/// usia di bawah 18. Kunci yang sesungguhnya ada di `isAdultChat`.
class AdultSwitch extends StatelessWidget {
  final String title;
  final bool value;
  final List<TextEditingController> fields;
  final ValueChanged<bool> onChanged;
  const AdultSwitch({
    super.key,
    required this.title,
    required this.value,
    required this.fields,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge(fields),
        builder: (context, _) {
          final block = adultBlockReason([for (final f in fields) f.text]);
          return SwitchListTile(
            title: Text(title),
            subtitle: Text(block == null
                ? 'Mode adegan dewasa hanya aktif bila semua tokoh dan '
                    'persona di chat ditandai 18+.'
                : 'Terkunci: $block. Mode dewasa tidak tersedia untuk siswa '
                    'sekolah atau tokoh di bawah 18 tahun.'),
            value: value && block == null,
            contentPadding: EdgeInsets.zero,
            dense: true,
            onChanged: block == null ? onChanged : null,
          );
        },
      );
}

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme.dart';

/// Practical tips for using the AI Character Creator, shown by the "?"
/// icon inside the Creator itself. Kept short and actionable — the full
/// conceptual walkthrough (phases, building modes, how the build runs)
/// lives in More → Character Creator → "How the Character Creator works".
class CharacterCreatorHelpScreen extends StatelessWidget {
  const CharacterCreatorHelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tips Creator')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          _h2('Lampiran (tombol +)'),
          _bullet('Gambar: model visi menggambarkan tampilannya, lalu asisten '
              'memakainya sebagai acuan. Perlu penyedia dengan visi.'),
          _bullet('Kartu karakter (PNG atau JSON): untuk diubah atau dijadikan '
              'contoh.'),
          _bullet('Dokumen (TXT, MD, PDF): untuk latar dunia. PDF hasil pindai '
              'tidak terbaca.'),
          _h2('Supaya hasilnya bagus'),
          _bullet('Mulai dari kesan, bukan daftar. "Putri yang jatuh, dingin di '
              'luar, rapuh di dalam" lebih berguna daripada nama dan umur.'),
          _bullet('Punya gambar acuan? Lampirkan di awal.'),
          _bullet('Minta perubahan dengan jelas: "ubah umurnya jadi 22", bukan '
              '"buat lebih tua".'),
          _bullet('Katakan "bangun" atau ketik /build kalau sudah siap. Lembar '
              'memang kosong sampai saat itu.'),
          _bullet('Periksa semua kolom sebelum menyimpan.'),
          _h2('Kalau ada masalah'),
          _bullet('Belum ada penyedia: tambahkan di Lainnya → Koneksi API.'),
          _bullet('Analisis gambar gagal: pilih penyedia dengan visi di Lainnya '
              '→ Koneksi API.'),
          _bullet('Kolom kosong atau gagal dibangun: ketik /build lagi, atau '
              'pakai model yang lebih kuat.'),
          _bullet('Perubahan kecil mengubah seluruh kartu: modelnya mengabaikan '
              'petunjuk. Pakai model lain untuk mengubah kartu.'),
          _bullet('Hasil terpotong: naikkan batas token balasan di pengaturan '
              'Creator.'),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  static Widget _h2(String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 6),
        child: Text(
          text,
          style: TextStyle(
            color: EmberColors.primary,
            fontWeight: FontWeight.w700,
            fontSize: 11,
            letterSpacing: 1.2,
          ),
        ),
      );

  static Widget _bullet(String text) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(right: 8, top: 6),
              child: Icon(LucideIcons.circle, size: 4, color: EmberColors.textMid),
            ),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: EmberColors.textHigh,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      );
}

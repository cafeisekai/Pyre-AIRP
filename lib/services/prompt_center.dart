// Daftar semua prompt yang bisa diubah di Pusat Prompt. Teks bawaannya tetap
// tinggal di berkas masing-masing; di sini hanya nama, penjelasan, dan rujukan.
// Yang sengaja tidak ada: aturan usia (age_guard.dart) dan kontrak format JSON
// yang dibaca ulang aplikasi.

import 'card_tidy.dart' show kCardTidyPrompt;
import '../models/models.dart';
import 'card_assist_prompts.dart';
import 'chat_prompt_builder.dart';
import 'creator_build_prompts.dart';
import 'lorebook_architect_prompts.dart';
import 'memory.dart';
import 'story_roadmap.dart';

class PromptDef {
  /// Kunci di `ChatSettings.promptOverrides`. Jangan diubah setelah dirilis.
  final String id;
  final String title;
  final String note;
  final String builtIn;

  /// Bagian yang wajib tetap ada, karena dipakai atau dibaca ulang aplikasi.
  final List<String> keep;
  const PromptDef(this.id, this.title, this.note, this.builtIn,
      {this.keep = const []});
}

/// Bagian [def] yang wajib ada tetapi hilang dari [text].
List<String> missingPromptParts(PromptDef def, String text) =>
    [for (final k in def.keep) if (!text.contains(k)) k];

final Map<String, List<PromptDef>> kPromptGroups = {
  'Chat': [
    const PromptDef('chat.utama', 'Prompt utama',
        'Peran narator, format balasan, dan gaya bahasa.', kDefaultMainPrompt,
        keep: [
          '{{description}}', '{{personality}}', '{{scenario}}', '{{persona}}', //
        ]),
    const PromptDef('chat.pengingat', 'Pengingat akhir',
        'Dikirim setelah riwayat, paling dekat ke balasan.',
        kDefaultPostHistory),
    const PromptDef('chat.grup', 'Adegan grup',
        'Cara menarasikan beberapa karakter sekaligus.', kGroupScenePrompt),
    const PromptDef('chat.tiru', 'Tulis sebagai aku',
        'Menyusun pesanmu dari sudut pandang persona.', kDefaultImpersonation),
    const PromptDef('chat.panduan', 'Panduan balasan',
        'Pembungkus instruksi sekali pakai.', kGuideNotePrompt,
        keep: ['{{panduan}}']),
    const PromptDef('chat.skrip', 'Skrip cerita',
        'Cara model mendekati kejadian yang direncanakan.', kRoadmapFraming),
    const PromptDef('chat.pembuka', 'Pembuka baru',
        'Menulis pesan pembuka dari skenario.', kOpenerPrompt,
        keep: ['{{skenario}}']),
    const PromptDef('chat.lanjut', 'Lanjutkan balasan',
        'Menyambung balasan yang terpotong.', kDefaultContinue),
    const PromptDef('chat.lanjut.grup', 'Lanjutkan adegan grup',
        'Menyambung adegan dengan beberapa karakter.', kGroupContinuePrompt,
        keep: ['{{ekor}}']),
    const PromptDef('chat.lanjut.pengguna', 'Lanjutkan pesanku',
        'Menyambung pesanmu sendiri.', kUserContinuePrompt,
        keep: ['{{ekor}}']),
    const PromptDef('chat.lanjut.impor', 'Lanjutkan untuk preset impor',
        'Dipakai bila preset aktif tidak punya prompt lanjutan.',
        kPlainContinuePrompt,
        keep: ['{{ekor}}']),
  ],
  'Ingatan': [
    PromptDef('memori.ringkasan', 'Bab ringkasan',
        'Menulis kelanjutan cerita di tiap checkpoint.',
        MemorySettings.defaultSummaryPrompt),
    const PromptDef('memori.status', 'Status cerita',
        'Mencatat yang sudah terjadi, sedang berlangsung, dan baru rencana.',
        kStatusInstruction,
        keep: [kStatusMarker]),
    const PromptDef('memori.pengetahuan', 'Siapa tahu apa',
        'Mencatat pengetahuan dan rahasia tiap tokoh.', kKnowledgeInstruction,
        keep: [kKnowledgeMarker]),
    PromptDef('memori.sheet', 'Pembaruan Live Sheet',
        'Mencatat perubahan keadaan tokoh.',
        LiveSheetSettings.defaultUpdatePrompt,
        keep: const ['NO_CHANGE', 'ENTITY:']),
    PromptDef('memori.sheet.awal', 'Pengisian awal Live Sheet',
        'Menyusun keadaan awal satu tokoh.', LiveSheetSettings.defaultSeedPrompt),
  ],
  'Kartu dan lorebook': [
    const PromptDef('kartu.karakter', 'Asisten karakter',
        'Obrolan saat membuat karakter.', kCardAssistantPrompt,
        keep: ['[[BUILD_SHEET]]']),
    const PromptDef('kartu.skenario', 'Asisten skenario',
        'Obrolan saat membuat skenario.', kScenarioArchitectPrompt,
        keep: ['[[BUILD_SHEET]]']),
    const PromptDef('kartu.persona', 'Asisten persona',
        'Obrolan saat membuat persona.', kPersonaArchitectPrompt,
        keep: ['[[BUILD_SHEET]]']),
    const PromptDef('kartu.ubah', 'Asisten pengubah kartu',
        'Obrolan saat mengubah kartu yang ada.', kCardEditorFreeFormPrompt,
        keep: ['[[BUILD_SHEET']),
    const PromptDef('kartu.aturan', 'Aturan mutu kartu',
        'Bahasa, format, dan kedalaman isi setiap kolom.', kCardQualityRules),
    const PromptDef('kartu.pedoman.karakter', 'Pedoman karakter',
        'Yang membuat sebuah karakter hidup.', kCharacterCraftDoctrine),
    const PromptDef('kartu.pedoman.skenario', 'Pedoman skenario',
        'Yang membuat sebuah latar bergerak.', kScenarioCraftDoctrine),
    const PromptDef('kartu.pedoman.persona', 'Pedoman persona',
        'Yang perlu diketahui dunia tentangmu.', kPersonaCraftDoctrine),
    const PromptDef('kartu.suasana', 'Membaca suasana',
        'Mencocokkan genre dan nada.', kReadTheVibeShared),
    const PromptDef('kartu.obrolan', 'Gaya obrolan asisten',
        'Cara asisten bertanya dan menawarkan.', kFreeformModeAppendix),
    const PromptDef('kartu.perbaikan', 'Perbaikan setelah jadi',
        'Mengubah bagian tertentu tanpa menulis ulang kartu.',
        kPostBuildRefineGuidance),
    const PromptDef('kartu.sunting', 'Sunting deskripsi',
        'Mengubah teks deskripsi seperlunya.', kSurgicalDescriptionEditSystem),
    const PromptDef('kartu.gambar', 'Analisis gambar',
        'Menggambarkan gambar referensi.', kImageAnalysisPrompt),
    const PromptDef('kartu.rapikan', 'Perapian kartu impor',
        'Memindahkan isi kartu impor ke template.', kCardTidyPrompt),
    const PromptDef('kartu.lorebook', 'Penulis lorebook',
        'Menyusun entri lorebook.', kLorebookEntryArchitectPrompt,
        keep: [kBuildEntryMarker]),
  ],
};

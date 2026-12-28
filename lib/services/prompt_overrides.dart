// Prompt yang diubah pengguna di Pusat Prompt. Tanpa impor, supaya berkas
// prompt mana pun bisa memakainya. Diisi oleh `AppStore.chatSettings`.

Map<String, String> promptOverrides = const {};

/// Teks prompt [id]: milik pengguna bila ada, selain itu [builtIn].
String promptText(String id, String builtIn) {
  final mine = promptOverrides[id];
  return mine == null || mine.trim().isEmpty ? builtIn : mine;
}

/// Ganti penanda `{{nama}}` pada [text] dengan [values].
String fillPrompt(String text, Map<String, String> values) =>
    text.replaceAllMapped(
        RegExp(r'\{\{(\w+)\}\}'), (m) => values[m[1]] ?? m[0]!);

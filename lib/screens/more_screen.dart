import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../state/app_store.dart';
import '../theme.dart';
import '../services/lan_client.dart';
import '../services/update_check.dart';
import 'update_screen.dart';
import 'api_connections_screen.dart';
import 'lan_connect_screen.dart';
import 'network_settings_screen.dart';
import 'backup_restore_screen.dart';
import 'botbooru_profile_screen.dart';
import 'character_creator_screen.dart';
import 'chat_settings_screen.dart';
import 'prompt_center_screen.dart';
import 'theme_settings_screen.dart';
import 'about_pyre_screen.dart';
import 'desktop_shortcuts_screen.dart';
import 'storage_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final activeProviderName = store.activeProvider?.name ?? 'Belum diatur';
    final botbooruHandle =
        store.botbooruUsername.isEmpty ? 'Belum diatur' : store.botbooruUsername;

    return Scaffold(
      appBar: AppBar(title: const Text('Lainnya')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          _MoreCard(rows: [
            _MoreRow(
              icon: LucideIcons.plug,
              label: 'Koneksi API',
              trailing: activeProviderName,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const ApiConnectionsScreen()),
              ),
            ),
            // Wave BC: BotBooru handle for the Character Creator's
            // {{creator}} substitution. Goes here next to API
            // Connections so identity-on-the-network configs cluster.
            // Wave CY.18.31: relabelled to "Profile" — the BotBooru
            // framing was niche, the screen itself explains usage.
            _MoreRow(
              icon: LucideIcons.circleUserRound,
              label: 'Profil',
              trailing: botbooruHandle,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const BotbooruProfileScreen()),
              ),
            ),
            // Wave CY.18.91: "Theme" placeholder removed. It showed
            // "Ember (dark)" with no onTap — a tease that suggested
            // configurability that doesn't exist yet. Theme variants
            // can come back when there's actually more than one to
            // pick from.
          ]),
          const SizedBox(height: 12),
          // 2026-07-03: "Display" and "Theme" were two rows for one concept
          // (how the app looks). Merged into a single "Appearance" screen
          // holding theme palette, accent, app text size, and layout — which
          // now also sync together as one unit.
          _MoreCard(rows: [
            _MoreRow(
              icon: LucideIcons.palette,
              label: 'Tampilan',
              trailing: _themeName(store.uiPrefs.activeThemeId),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const ThemeSettingsScreen()),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          // Wave CY.18.193: Presets + Long-term Memory moved INTO Chat
          // Settings (a hub). 2026-07-03 (Gui): Lorebooks left More for
          // good — they now live in the library tab as a third segment
          // next to Characters + Personas (content, not a setting).
          // Card2 = Character Creator + Chat Settings.
          _MoreCard(rows: [
            // Wave CY.18.32: consolidated "Character Creator prompt"
            // + "Character Creator help" into a single entry that
            // opens the unified CharacterCreatorScreen.
            //
            // Wave CY.18.108: the separate "Creator Prompts" row was
            // folded INTO this screen — the forkable architect-prompt
            // preset now lives inside Character Creator (replacing the
            // old read-only base-prompt viewers). One creator-config
            // entry now, not two.
            _MoreRow(
              icon: LucideIcons.wandSparkles,
              label: 'Pengaturan Creator',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const CharacterCreatorScreen()),
              ),
            ),
            _MoreRow(
              icon: LucideIcons.squarePen,
              label: 'Pusat Prompt',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PromptCenterScreen()),
              ),
            ),
            _MoreRow(
              icon: LucideIcons.messageCircle,
              label: 'Pengaturan Chat',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const ChatSettingsScreen()),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          _MoreCard(rows: [
            _MoreRow(
              icon: LucideIcons.hardDrive,
              label: 'Penyimpanan',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const StorageScreen()),
              ),
            ),
            _MoreRow(
              icon: LucideIcons.archiveRestore,
              label: 'Cadangan & Pulihkan',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const BackupRestoreScreen()),
              ),
            ),
            // WS-J: "Import from SillyTavern" moved INTO the Backup & Restore
            // screen (backup + import belong together). Reachable there now.
            if (AppUpdate.supported)
              _MoreRow(
                icon: LucideIcons.packageOpen,
                label: 'Pembaruan aplikasi',
                trailing: AppUpdate.instance.info == null
                    ? null
                    : '${AppUpdate.instance.info!.latestVersion} tersedia',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const UpdateScreen()),
                ),
              ),
            // Privacy + About merged into a single full screen. The
            // screen handles the brand summary, the privacy statement,
            // and the legal links — covers everything a user looking
            // for "what does this app do with my data" would expect to
            // find in one place.
            _MoreRow(
              icon: LucideIcons.info,
              label: 'Tentang aplikasi',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AboutPyreScreen()),
              ),
            ),
          ]),
          // Wave CY.18.69: LAN client entry for mobile + web. Mirror
          // of the desktop's "Network (LAN sync)" row — on the client
          // side it's a connect/disconnect flow rather than a
          // server-toggle. Hidden on desktop because the desktop IS
          // the server (it doesn't pair to itself).
          if (kIsWeb ||
              Platform.isAndroid ||
              Platform.isIOS) ...[
            const SizedBox(height: 12),
            _MoreCard(rows: [
              _MoreRow(
                icon: LucideIcons.wifi,
              label: 'Hubungkan ke LAN',
                trailing:
                    LanClient.instance.isPaired ? 'Terpasang' : 'Belum terpasang',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const LanConnectScreen()),
                ),
              ),
            ]),
          ],
          // Wave CY.18.46: desktop-only section. Phone / tablet / web
          // builds skip this entirely so the More screen stays
          // identical on mobile.
          //
          // Wave CY.18.90: trimmed back to the LAN sync + Desktop
          // Shortcuts entries. The wide-layout toggle moved into
          // DesktopShortcutsScreen along with the remappable
          // shortcuts list; "Keyboard shortcuts" was renamed to
          // "Desktop Shortcuts" and now opens the configuration
          // screen instead of the palette.
          if (!kIsWeb &&
              (Platform.isWindows ||
                  Platform.isLinux ||
                  Platform.isMacOS)) ...[
            const SizedBox(height: 12),
            _MoreCard(rows: [
              _MoreRow(
                icon: LucideIcons.keyboard,
              label: 'Pintasan Desktop',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const DesktopShortcutsScreen()),
                ),
              ),
              // Wave CY.18.68: LAN sync server settings — desktop only
              // since the server can't run inside a browser tab or on
              // mobile (which is a client, not a server, in this app).
              _MoreRow(
                icon: LucideIcons.network,
              label: 'Jaringan (sinkron LAN)',
                trailing:
                    store.uiPrefs.lanServerEnabled ? 'Aktif' : 'Mati',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const NetworkSettingsScreen()),
                ),
              ),
            ]),
          ],
          const _VersionFooter(),
        ],
      ),
    );
  }
}

class _VersionFooter extends StatelessWidget {
  const _VersionFooter();

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: PackageInfo.fromPlatform(),
        builder: (_, p) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text(
            'Pyre AIRP ${p.data?.version ?? ''}',
            textAlign: TextAlign.center,
            style: TextStyle(color: EmberColors.textDim, fontSize: 11),
          ),
        ),
      );
}

class _MoreCard extends StatelessWidget {
  final List<_MoreRow> rows;
  const _MoreCard({required this.rows});

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      children.add(rows[i]);
      if (i < rows.length - 1) {
        children.add(Divider(
          color: EmberColors.stroke,
          height: 1,
          indent: 16,
          endIndent: 16,
        ));
      }
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Column(children: children),
    );
  }
}

class _MoreRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? trailing;
  final VoidCallback? onTap;
  const _MoreRow({
    required this.icon,
    required this.label,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: EmberColors.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
            if (trailing != null) ...[
              Text(
                trailing!,
                style:
                    TextStyle(color: EmberColors.textMid, fontSize: 13),
              ),
              const SizedBox(width: 6),
            ],
            Icon(LucideIcons.chevronRight,
                color: EmberColors.textDim, size: 22),
          ],
        ),
      ),
    );
  }
}

// The previous _showAbout() dialog + _AboutLink widget + URL
// placeholders moved into about_pyre_screen.dart. The full-screen
// About now hosts the brand summary, the privacy statement, and the
// hosted legal links in one place.

/// Returns the display name of the palette with the given [id], for use as
/// the trailing label on the "Theme" More row.
String _themeName(String id) => kThemeModes[paletteById(id).id]!;

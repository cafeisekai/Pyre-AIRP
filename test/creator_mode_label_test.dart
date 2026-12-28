// Wave CY.18.200: unit tests for creatorModeLabel — truth table covering
// all documented mode values + null / unknown inputs.

import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/services/creator_cascade.dart';

void main() {
  group('creatorModeLabel', () {
    test('character mode → "Buat karakter"', () {
      expect(
        creatorModeLabel(mode: 'character', editingPersonaId: null),
        'Buat karakter',
      );
    });

    test('scenario mode → "Buat skenario"', () {
      expect(
        creatorModeLabel(mode: 'scenario', editingPersonaId: null),
        'Buat skenario',
      );
    });

    test('persona mode + no editingPersonaId → "Buat persona"', () {
      expect(
        creatorModeLabel(mode: 'persona', editingPersonaId: null),
        'Buat persona',
      );
    });

    test('lorebook mode → "Buat lorebook"', () {
      expect(
        creatorModeLabel(mode: 'lorebook', editingPersonaId: null),
        'Buat lorebook',
      );
    });

    test('persona mode + editingPersonaId set → "Ubah persona"', () {
      expect(
        creatorModeLabel(mode: 'persona', editingPersonaId: 'persona-abc'),
        'Ubah persona',
      );
    });

    test('edit mode + no editingPersonaId → "Ubah kartu"', () {
      expect(
        creatorModeLabel(mode: 'edit', editingPersonaId: null),
        'Ubah kartu',
      );
    });

    test('edit mode + editingPersonaId set → "Ubah persona"', () {
      expect(
        creatorModeLabel(mode: 'edit', editingPersonaId: 'persona-xyz'),
        'Ubah persona',
      );
    });

    test('null mode → null (no badge)', () {
      expect(creatorModeLabel(mode: null, editingPersonaId: null), isNull);
    });

    test('unknown mode string → null (no badge)', () {
      expect(
        creatorModeLabel(mode: 'future_mode', editingPersonaId: null),
        isNull,
      );
    });
  });
}

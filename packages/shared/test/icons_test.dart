import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

void main() {
  test('every icon id is registered', () {
    expect(kIconRegistry.length, MishkatIconId.values.length);
    for (final id in MishkatIconId.values) {
      expect(kIconRegistry[id], isNotNull, reason: id.name);
    }
  });

  test('every function has its own distinct symbol', () {
    final symbols = kIconRegistry.values.map((i) => '${i.fontFamily}:${i.codePoint}').toSet();
    expect(symbols.length, kIconRegistry.length);
  });

  test('core functions required by the specification exist', () {
    const required = <MishkatIconId>[
      MishkatIconId.quran, MishkatIconId.surahs, MishkatIconId.juz, MishkatIconId.tafsir,
      MishkatIconId.recitation, MishkatIconId.repeat, MishkatIconId.bookmark,
      MishkatIconId.favorite, MishkatIconId.adhkar, MishkatIconId.tasbih, MishkatIconId.prayer,
      MishkatIconId.share, MishkatIconId.download, MishkatIconId.search, MishkatIconId.settings,
      MishkatIconId.themes, MishkatIconId.sound,
    ];
    for (final id in required) {
      expect(kIconRegistry.containsKey(id), isTrue, reason: id.name);
    }
  });
}

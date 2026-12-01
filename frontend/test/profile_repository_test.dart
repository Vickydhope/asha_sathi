import 'package:flutter_test/flutter_test.dart';
import 'package:intake_app/features/intake/data/visit_history_repository_impl.dart';
import 'package:intake_app/features/intake/domain/entities/intake_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('visit language survives a reload', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(ProfileRepositoryImpl(prefs).language, isNull); // first run: app default

    await ProfileRepositoryImpl(prefs).setLanguage(AppLanguage.mr);
    expect(ProfileRepositoryImpl(prefs).language, AppLanguage.mr); // new instance = reload
  });

  test('an unknown saved value falls back to the default', () async {
    SharedPreferences.setMockInitialValues({'language': 'xx'});
    final prefs = await SharedPreferences.getInstance();
    expect(ProfileRepositoryImpl(prefs).language, isNull);
  });

  test('voice settings survive a reload; default = server', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final first = ProfileRepositoryImpl(prefs).voice;
    expect(first.provider, VoiceProvider.auto);
    expect(first.speaker, isNull);

    await ProfileRepositoryImpl(prefs).setVoice(
      const VoiceSettings(
        provider: VoiceProvider.sarvam,
        speaker: 'ritu',
        pace: 1.2,
      ),
    );
    final v = ProfileRepositoryImpl(prefs).voice;
    expect((v.provider, v.speaker, v.pace), (VoiceProvider.sarvam, 'ritu', 1.2));

    // "Default" speaker clears the saved one.
    await ProfileRepositoryImpl(prefs).setVoice(v.copyWith(speaker: () => null));
    expect(ProfileRepositoryImpl(prefs).voice.speaker, isNull);

    // Mute-while-speaking is on by default and remembered once switched off.
    expect(first.muteWhileSpeaking, isTrue);
    await ProfileRepositoryImpl(prefs).setVoice(v.copyWith(muteWhileSpeaking: false));
    expect(ProfileRepositoryImpl(prefs).voice.muteWhileSpeaking, isFalse);
  });
}

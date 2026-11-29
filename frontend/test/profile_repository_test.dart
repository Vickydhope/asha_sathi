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
}

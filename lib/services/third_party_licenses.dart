import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The licences of what reads aloud, for Flutter's licence page: the
/// RHVoice engine, the Macedonian language data, the Suze voice and the
/// libraries RHVoice is built with. The texts are in assets/licenses, taken
/// from ios/ThirdParty/RHVoice-spm and ios/Runner/RHVoiceData, which the
/// Android build uses too.
const List<(List<String>, String)> kReadAloudLicenses = [
  (['RHVoice', 'RHVoice-spm'], 'assets/licenses/rhvoice.txt'),
  (['RHVoice Macedonian'], 'assets/licenses/rhvoice-macedonian.txt'),
  (['Suze'], 'assets/licenses/suze.txt'),
  (['Boost', 'UTF8-CPP'], 'assets/licenses/boost.txt'),
  (['RapidXml'], 'assets/licenses/rapidxml.txt'),
];

/// Adds [kReadAloudLicenses] to the licence page. Only the phone apps ship
/// the voice; [platform] and [bundle] are for tests.
void registerReadAloudLicenses({
  TargetPlatform? platform,
  AssetBundle? bundle,
}) {
  final target = platform ?? defaultTargetPlatform;
  if (kIsWeb ||
      (target != TargetPlatform.iOS && target != TargetPlatform.android)) {
    return;
  }
  final assets = bundle ?? rootBundle;
  LicenseRegistry.addLicense(() async* {
    for (final (packages, path) in kReadAloudLicenses) {
      yield LicenseEntryWithLineBreaks(
        packages,
        await assets.loadString(path, cache: false),
      );
    }
  });
}

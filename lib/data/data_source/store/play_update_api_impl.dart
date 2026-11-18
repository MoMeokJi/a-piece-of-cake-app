import 'package:cake/data/data_source/store/play_update_api.dart';
import 'package:in_app_update/in_app_update.dart';

class PlayUpdateApiImpl implements PlayUpdateApi {
  @override
  Future<PlayUpdateInfo> fetch() async {
    final info = await InAppUpdate.checkForUpdate();
    return PlayUpdateInfo(
      updateAvailable:
          info.updateAvailability == UpdateAvailability.updateAvailable,
      availableVersionCode: info.availableVersionCode,
    );
  }
}

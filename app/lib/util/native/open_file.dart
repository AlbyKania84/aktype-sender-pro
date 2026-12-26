import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/native/channel/android_channel.dart' as android_channel;
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/widget/dialogs/cannot_open_file_dialog.dart';
import 'package:localsend_app/widget/dialogs/error_dialog.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:logging/logging.dart';
import 'package:open_file/open_file.dart';
import 'package:permission_handler/permission_handler.dart';

final _logger = Logger('OpenFile');

/// Opens the selected file which is stored on the device.
Future<void> openFile(
  BuildContext context,
  FileType fileType,
  String filePath, {
  void Function()? onDeleteTap,
}) async {
  if ((fileType == FileType.apk || filePath.toLowerCase().endsWith('.apk')) && checkPlatform([TargetPlatform.android])) {
    await Permission.requestInstallPackages.request();
  }

  if (checkPlatform([TargetPlatform.android])) {
    try {
      await android_channel.openFileAndroid(filePath);
    } on PlatformException catch (e) {
      _logger.warning('Could not open $filePath', e);
      if (!context.mounted) {
        return;
      }
      if (e.code == 'NOT_FOUND') {
        await CannotOpenFileDialog.open(context, filePath, onDeleteTap);
      } else {
        await showDialog(
          context: context,
          builder: (_) => ErrorDialog(error: e.code == 'NO_APP' ? t.dialogs.cannotOpenFile.noApp : '${e.message}'),
        );
      }
    }
    return;
  }

  final fileOpenResult = await OpenFile.open(filePath);
  if (fileOpenResult.type != ResultType.done && context.mounted) {
    await CannotOpenFileDialog.open(context, filePath, onDeleteTap);
  }
}

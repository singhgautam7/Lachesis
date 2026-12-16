import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Asks where to save (the system file dialog, no storage permission).
/// Returns false when the user cancelled.
class SaveFileService {
  const SaveFileService();

  Future<bool> saveBytes(String fileName, Uint8List bytes, {String mimeType = 'application/octet-stream'}) async {
    final uri = await FilePicker.saveFile(fileName: fileName, bytes: bytes, mimeType: mimeType, dialogTitle: 'Save');
    return uri != null;
  }

  /// A file of any size, streamed so it is never read whole into memory.
  Future<bool> saveFile(File file, String fileName, {String mimeType = 'application/octet-stream'}) async {
    if (FilePicker.supportsSaveFileFromStream) {
      final uri = await FilePicker.saveFileFromStream(
        fileName: fileName,
        data: file.openRead().map(Uint8List.fromList),
        mimeType: mimeType,
        dialogTitle: 'Save',
      );
      return uri != null;
    }
    return saveBytes(fileName, await file.readAsBytes(), mimeType: mimeType);
  }
}

import 'package:file_picker/file_picker.dart';
import 'package:shelf_plus/features/local_media/domain/local_media_models.dart';

/// [LocalDirectoryPicker] backed by `file_picker`.
class FilePickerDirectoryPicker implements LocalDirectoryPicker {
  /// Creates a [FilePickerDirectoryPicker].
  const new();

  @override
  Future<String?> pickDirectory() async {
    final uri = await FilePicker.pickDirectory();
    if (uri == null) return null;
    return uri.scheme == 'file' ? uri.toFilePath() : uri.toString();
  }
}

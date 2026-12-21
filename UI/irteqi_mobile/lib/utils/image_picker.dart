import 'package:file_picker/file_picker.dart';

import '../providers/api_client.dart';

/// Odabir slike sa telefona. Tip i veličina se provjeravaju odmah, a API ih provjerava ponovo.
class ImagePickerHelper {
  static const maxBytes = 2 * 1024 * 1024;
  static const _mimeTypes = {'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp'};

  /// Vraća null ako korisnik odustane; baca [ApiException] ako slika ne odgovara.
  static Future<UploadFile?> pick() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: _mimeTypes.keys.toList());
    if (file == null) return null;
    final mimeType = _mimeTypes[file.name.split('.').last.toLowerCase()];
    if (mimeType == null) throw ApiException('Dozvoljene su samo slike JPG, PNG i WebP.');
    final bytes = await file.xFile.readAsBytes();
    if (bytes.length > maxBytes) throw ApiException('Slika može imati najviše 2 MB.');
    return UploadFile(field: 'image', name: file.name, bytes: bytes, mimeType: mimeType);
  }
}

import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class ImagePickerWidget extends StatefulWidget {
  @override
  State<ImagePickerWidget> createState() => _ImagePickerState();
}

class _ImagePickerState extends State<ImagePickerWidget> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _imageBytes;

  Future<void> _pickImage(ImageSource source) async {
    final image = await _picker.pickImage(source: source);
    if (image == null || !mounted) return;
    final bytes = await image.readAsBytes();
    if (!mounted) return;
    setState(() => _imageBytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final imageBytes = _imageBytes;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.photoTitle)),
      body: SingleChildScrollView(
        child: Column(
          children: [
            if (imageBytes == null)
              Center(child: SizedBox(height: 200, child: Text(l10n.photoPrompt)))
            else
              Image.memory(
                imageBytes,
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ElevatedButton(
              onPressed: _picker.supportsImageSource(ImageSource.camera)
                  ? () => _pickImage(ImageSource.camera)
                  : null,
              child: Text(l10n.photoTake),
            ),
            ElevatedButton(
              onPressed: () => _pickImage(ImageSource.gallery),
              child: Text(l10n.photoChoose),
            ),
          ],
        ),
      ),
    );
  }
}

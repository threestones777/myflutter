import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:intaroado/pages/photo.dart';
import 'package:material_ui/material_ui.dart';

import 'localized_app.dart';

class _GalleryOnlyPicker extends ImagePickerPlatform {
  @override
  bool supportsImageSource(ImageSource source) => source == ImageSource.gallery;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    if (source != ImageSource.gallery) throw UnsupportedError('Camera');
    final asset = await rootBundle.load('assets/logo.jpg');
    return XFile.fromData(asset.buffer.asUint8List(), name: 'photo.jpg');
  }
}

void main() {
  testWidgets('Gallery-only platform previews a selection from its bytes', (
    tester,
  ) async {
    final previous = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = _GalleryOnlyPicker();
    addTearDown(() => ImagePickerPlatform.instance = previous);

    await tester.pumpWidget(localizedApp(ImagePickerWidget()));
    final camera = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, '拍照'),
    );
    expect(camera.onPressed, isNull);

    await tester.tap(find.text('选择照片'));
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('请选择图片或拍照'), findsNothing);
  });
}

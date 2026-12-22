import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/comfy_frontend_preview482.dart';

void main() {
  test('common ComfyUI frontend preview compiles and constructs', () {
    const preview = ComfyFrontendPreview482(height: 320);
    expect(preview.height, 320);
    expect(preview.createState(), isNotNull);
  });
}

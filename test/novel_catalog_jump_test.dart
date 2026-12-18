import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/pages/novel_reader.dart';

void main() {
  test('目录快速跳转按钮随滚动位置在三个动作间切换', () {
    const currentOffset = 2880.0;
    const maxScrollExtent = 6000.0;
    const viewport = 600.0;

    expect(
      catalogJumpActionForScroll(
        pixels: 0,
        maxScrollExtent: maxScrollExtent,
        currentChapterOffset: currentOffset,
        viewportDimension: viewport,
      ),
      NovelCatalogJumpAction.current,
    );
    expect(
      catalogJumpActionForScroll(
        pixels: currentOffset,
        maxScrollExtent: maxScrollExtent,
        currentChapterOffset: currentOffset,
        viewportDimension: viewport,
      ),
      NovelCatalogJumpAction.bottom,
    );
    expect(
      catalogJumpActionForScroll(
        pixels: maxScrollExtent,
        maxScrollExtent: maxScrollExtent,
        currentChapterOffset: currentOffset,
        viewportDimension: viewport,
      ),
      NovelCatalogJumpAction.top,
    );
    expect(
      catalogJumpActionForScroll(
        pixels: currentOffset + viewport / 2 + 1,
        maxScrollExtent: maxScrollExtent,
        currentChapterOffset: currentOffset,
        viewportDimension: viewport,
      ),
      NovelCatalogJumpAction.current,
    );
  });

  test('快速跳转目标落在目录范围内', () {
    const currentOffset = 2880.0;
    const maxScrollExtent = 6000.0;

    expect(
      catalogJumpTargetFor(
        action: NovelCatalogJumpAction.current,
        currentChapterOffset: currentOffset,
        maxScrollExtent: maxScrollExtent,
      ),
      currentOffset,
    );
    expect(
      catalogJumpTargetFor(
        action: NovelCatalogJumpAction.bottom,
        currentChapterOffset: currentOffset,
        maxScrollExtent: maxScrollExtent,
      ),
      maxScrollExtent,
    );
    expect(
      catalogJumpTargetFor(
        action: NovelCatalogJumpAction.top,
        currentChapterOffset: currentOffset,
        maxScrollExtent: maxScrollExtent,
      ),
      0,
    );
    expect(
      catalogJumpTargetFor(
        action: NovelCatalogJumpAction.current,
        currentChapterOffset: 9000,
        maxScrollExtent: maxScrollExtent,
      ),
      maxScrollExtent,
    );
  });
}

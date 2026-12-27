import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:keepbest/core/analysis/photo_analysis.dart';
import 'package:keepbest/core/junk/junk_photos.dart';
import 'package:keepbest/core/photo_info.dart';

import '../gray_image.dart';

typedef Pattern = int Function(double x, double y);

/// Vạch đen trắng rõ cạnh.
int sharp(double x, double y) => (x * 12).floor().isEven ? 40 : 220;

/// Cùng kiểu vạch nhưng chuyển màu từ từ, như ảnh mất nét.
int blurred(double x, double y) =>
    (130 + 90 * math.sin(x * 8 * math.pi)).round();

int black(double x, double y) => 3;

PhotoInfo photo(
  Pattern pattern, {
  String id = 'a',
  int width = 3000,
  int height = 3000,
  int thumbnail = 256,
  bool isFavorite = false,
  bool isScreenshot = false,
}) => PhotoInfo(
  id: id,
  takenAt: DateTime(2026),
  width: width,
  height: height,
  isFavorite: isFavorite,
  isScreenshot: isScreenshot,
  analysis: analyzePhoto(grayImage(thumbnail, thumbnail, pattern)),
);

void main() {
  group('ảnh chụp màn hình', () {
    test('nhận theo thư mục, không phân biệt hoa thường', () {
      expect(isScreenshotFolder('Pictures/Screenshots/'), isTrue);
      expect(isScreenshotFolder('DCIM/Screenshots'), isTrue);
      expect(
        isScreenshotFolder('/storage/emulated/0/DCIM/screenshots'),
        isTrue,
      );
    });

    test('không đoán từ tên gần giống hay thư mục khác', () {
      expect(isScreenshotFolder('Pictures/My Screenshots Trip/'), isFalse);
      expect(isScreenshotFolder('DCIM/Camera/'), isFalse);
      expect(isScreenshotFolder('Pictures/Zalo/'), isFalse);
      expect(isScreenshotFolder(null), isFalse);
    });
  });

  group('ảnh mờ', () {
    test('mờ toàn bộ thì bắt, nét thì không', () {
      expect(classifyJunk(photo(blurred)), JunkCategory.blurry);
      expect(classifyJunk(photo(sharp)), isNull);
    });

    test('xóa phông có chủ thể nhỏ rõ nét thì không phải ảnh mờ', () {
      int bokeh(double x, double y) =>
          (x - 0.5).abs() < 0.1 && (y - 0.5).abs() < 0.1
          ? sharp(x * 4, y)
          : blurred(x, y);
      expect(classifyJunk(photo(bokeh)), isNull);
    });

    test('ảnh trơn không có gì để đo thì không kết luận là mờ', () {
      expect(classifyJunk(photo((x, y) => 180)), isNull);
      expect(classifyJunk(photo((x, y) => (150 + 40 * y).round())), isNull);
    });

    test('ảnh gốc quá nhỏ hoặc thumbnail quá nhỏ thì không xét', () {
      expect(classifyJunk(photo(blurred, width: 300)), isNull);
      expect(classifyJunk(photo(blurred, thumbnail: 128)), isNull);
    });

    test('đo trên cùng cỡ: thumbnail to hay nhỏ cho kết quả gần nhau', () {
      double sharpness(int size) =>
          analyzePhoto(grayImage(size, size, blurred)).regionSharpness!;
      expect(sharpness(512), closeTo(sharpness(256), 1));
      expect(classifyJunk(photo(blurred, thumbnail: 700)), JunkCategory.blurry);
      expect(classifyJunk(photo(sharp, thumbnail: 700)), isNull);
    });
  });

  group('ảnh quá tối', () {
    test('gần như đen thì bắt', () {
      expect(classifyJunk(photo(black)), JunkCategory.dark);
    });

    test('ảnh đêm có một ngọn đèn nhỏ thì không bắt', () {
      final night = photo(
        (x, y) => (x - 0.5).abs() < 0.03 && (y - 0.3).abs() < 0.03 ? 230 : 5,
      );
      expect(night.analysis!.brightness, lessThan(darkMaxBrightness));
      expect(classifyJunk(night), isNull);
    });

    test('vài điểm nhiễu sáng không làm ảnh đen thoát', () {
      var count = 0;
      final noisy = photo((x, y) => count++ % 5000 == 0 ? 255 : 3);
      expect(classifyJunk(noisy), JunkCategory.dark);
    });
  });

  test('thuộc nhiều mục thì theo thứ tự: chụp màn hình, quá tối, mờ', () {
    expect(
      classifyJunk(photo(black, isScreenshot: true)),
      JunkCategory.screenshot,
    );
    expect(
      classifyJunk(photo(blurred, isScreenshot: true)),
      JunkCategory.screenshot,
    );
    // Vừa đủ điều kiện quá tối vừa đủ điều kiện mờ.
    final both = PhotoInfo(
      id: 'both',
      takenAt: DateTime(2026),
      width: 3000,
      height: 3000,
      analysis: const PhotoAnalysis(
        hash: 0,
        sharpness: 0,
        brightness: darkMaxBrightness,
        regionSharpness: 0,
        contrast: blurryMinContrast,
        highlight: darkMaxHighlight,
      ),
    );
    expect(classifyJunk(both), JunkCategory.dark);
  });

  test('mỗi ảnh chỉ ở một mục; bỏ ảnh yêu thích, ảnh loại trừ, ảnh lỗi', () {
    final junk = findJunk(
      [
        photo(black, id: 's', isScreenshot: true),
        photo(black, id: 'd'),
        photo(blurred, id: 'b'),
        photo(sharp, id: 'ok'),
        photo(black, id: 'sf', isScreenshot: true, isFavorite: true),
        photo(black, id: 'df', isFavorite: true),
        photo(blurred, id: 'bf', isFavorite: true),
        photo(blurred, id: 'kept'),
        PhotoInfo(
          id: 'broken',
          takenAt: DateTime(2026),
          width: 3000,
          height: 3000,
          isScreenshot: true,
        ),
      ],
      excludedIds: {'kept'},
    );
    expect(
      {
        for (final MapEntry(:key, :value) in junk.entries)
          key: [for (final p in value) p.id],
      },
      {
        JunkCategory.screenshot: ['s'],
        JunkCategory.dark: ['d'],
        JunkCategory.blurry: ['b'],
      },
    );
  });
}

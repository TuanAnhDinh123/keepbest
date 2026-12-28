import 'package:keepbest/features/duplicates/duplicates_controller.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Bảng chỉnh mức giống nhau, mở từ nút cạnh tiêu đề “Ảnh trùng”.
class ThresholdSheet extends StatefulWidget {
  const ThresholdSheet({super.key, required this.controller});

  final DuplicatesController controller;

  @override
  State<ThresholdSheet> createState() => _ThresholdSheetState();
}

class _ThresholdSheetState extends State<ThresholdSheet> {
  static const _maxThreshold = 20;

  /// Giá trị tạm khi đang kéo thanh trượt, thả tay mới gom nhóm lại.
  double? _dragged;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final value = _dragged ?? widget.controller.threshold.toDouble();
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  Strings.thresholdTitle,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Slider(
                  value: value,
                  max: _maxThreshold.toDouble(),
                  divisions: _maxThreshold,
                  label: '${value.round()}',
                  onChanged: widget.controller.working
                      ? null
                      : (value) => setState(() => _dragged = value),
                  onChangeEnd: (value) {
                    setState(() => _dragged = null);
                    widget.controller.setThreshold(value.round());
                  },
                ),
                const DefaultTextStyle(
                  style: TextStyle(
                    fontFamily: 'BeVietnamPro',
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                  child: Row(
                    children: [
                      Expanded(child: Text(Strings.strict)),
                      Text(Strings.loose),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

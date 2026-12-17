import 'package:material_ui/material_ui.dart';

import 'supplies.dart';

enum PictureKind { queen, dig, carry, food, water, attack }

const _cream = Color(0xfffff4cc);
const _gold = Color(0xffffd45b);
const _ink = Color(0xff06231e);

class ActionPicture extends CustomPainter {
  const ActionPicture(this.key);
  final PictureKind key;
  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint()..color = _cream;
    void shape(Path p, Color color) {
      canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..color = _ink,
      );
      canvas.drawPath(p, brush..color = color);
    }

    switch (key) {
      case PictureKind.food:
      case PictureKind.water:
        drawSupplies(
          canvas,
          const Offset(17, 32),
          .56,
          water: key == PictureKind.water,
          cargo: true,
        );
      case PictureKind.queen:
        shape(
          Path()
            ..moveTo(5, 27)
            ..lineTo(2, 9)
            ..lineTo(11, 15)
            ..lineTo(17, 5)
            ..lineTo(23, 15)
            ..lineTo(32, 9)
            ..lineTo(29, 27)
            ..close(),
          _gold,
        );
        canvas.drawCircle(const Offset(17, 19), 3, brush..color = Colors.red);
      case PictureKind.attack:
        shape(
          Path()
            ..moveTo(7, 20)
            ..lineTo(24, 3)
            ..lineTo(32, 2)
            ..lineTo(31, 10)
            ..lineTo(14, 27)
            ..close(),
          _cream,
        );
        canvas.drawPath(
          Path()
            ..moveTo(4, 30)
            ..lineTo(11, 23)
            ..moveTo(5, 17)
            ..lineTo(17, 29),
          Paint()
            ..color = const Color(0xffba652a)
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 5,
        );
      case PictureKind.dig:
        canvas.drawLine(
          const Offset(10, 24),
          const Offset(27, 7),
          Paint()
            ..color = const Color(0xffa05e31)
            ..strokeWidth = 5,
        );
        canvas.drawCircle(
          const Offset(27, 7),
          5,
          Paint()
            ..color = _cream
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
        shape(
          Path()
            ..moveTo(2, 32)
            ..lineTo(4, 21)
            ..lineTo(10, 15)
            ..lineTo(19, 24)
            ..lineTo(13, 30)
            ..close(),
          const Color(0xffc5e4e8),
        );
      case PictureKind.carry:
        shape(Path()..addOval(const Rect.fromLTWH(8, 2, 18, 23)), _cream);
        canvas.drawPath(
          Path()
            ..moveTo(3, 19)
            ..quadraticBezierTo(17, 38, 31, 19),
          Paint()
            ..style = PaintingStyle.stroke
            ..color = _gold
            ..strokeWidth = 5,
        );
    }
  }

  @override
  bool shouldRepaint(ActionPicture oldDelegate) => oldDelegate.key != key;
}

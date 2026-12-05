import 'package:material_ui/material_ui.dart';

abstract final class SlotColors {
  static const orange = Color(0xfffc8019);
  static const strong = Color(0xffff5200);
  static const pressed = Color(0xffe85a00);
  static const darkOrange = Color(0xffff702a);
  static const canvas = Color(0xfff5f6f8);
  static const night = Color(0xff101114);
  static const charcoal = Color(0xff1b1c21);
  static const raised = Color(0xff25272e);
  static const input = Color(0xff22242a);
  static const ink = Color(0xff161a24);
  static const snow = Color(0xfff4f4f5);
  static const subtle = Color(0xff686b78);
  static const nightSubtle = Color(0xffa5a7b0);
  static const line = Color(0xffe8e9ed);
  static const nightLine = Color(0xff34363d);
  static const divider = Color(0xffecedef);
  static const nightDivider = Color(0xff292b31);
  static const soft = Color(0xfffff3e8);
  static const nightSoft = Color(0xff392318);
  static const orangeBorder = Color(0xffffd8b5);
  static const danger = Color(0xffd93636);
  static const nightDanger = Color(0xffff6b6b);
  static const dangerSurface = Color(0xfffff0f0);
  static const nightDangerSurface = Color(0xff391f22);

  static Color success(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff49cb88)
      : const Color(0xff1b873f);
  static Color successSurface(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff173326)
      : const Color(0xffeaf7ee);
  static Color warning(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xffffb454)
      : const Color(0xff9a5204);
}

abstract final class SlotSpace {
  static const gap = 8.0;
  static const page = 16.0;
  static const section = 24.0;
  static const hit = 48.0;
  static const action = 54.0;
  static const radius = 14.0;
}

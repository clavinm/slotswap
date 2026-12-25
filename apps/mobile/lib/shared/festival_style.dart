import 'package:material_ui/material_ui.dart';

class Festival {
  const Festival({
    required this.id,
    required this.name,
    required this.headline,
    required this.button,
    required this.destination,
    required this.icon,
    required this.sky,
    required this.glow,
    required this.gold,
  });
  final String id, name, headline, button;
  final String? destination;
  final bool icon;
  final Color sky, glow, gold;
  String get image => 'assets/festivals/$id.webp';

  Color tint(Color base, double strength) => Color.lerp(base, glow, strength)!;
  Color get primary => Color.lerp(glow, sky, .44)!;
  Color get light => tint(Colors.white, .32);
  Color get soft => tint(Colors.white, .13);
  Color get deep => Color.lerp(sky, Colors.black, .38)!;

  static Festival? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FestivalScope>()?.festival;
}

/// One calendar selection above the app's navigators, dialogs and overlays.
class FestivalScope extends InheritedWidget {
  const FestivalScope({
    super.key,
    required this.festival,
    required super.child,
  });
  final Festival? festival;
  @override
  bool updateShouldNotify(FestivalScope old) =>
      old.festival?.id != festival?.id;
}

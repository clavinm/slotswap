import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'phone_sign_in.dart';

class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key, this.returnToCaller = false});
  final bool returnToCaller;

  @override
  Widget build(BuildContext context) {
    void exit() {
      if (returnToCaller && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        context.go('/account');
      }
    }

    return PhoneSignIn(onBack: exit, onSignedIn: exit);
  }
}

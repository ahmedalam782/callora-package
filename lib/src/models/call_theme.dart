import 'package:material_ui/material_ui.dart';

class CallTheme {
  final CallerTheme callerTheme;
  final ReceiverTheme receiverTheme;
  CallTheme({required this.callerTheme, required this.receiverTheme});
}
//   CallTheme({
//     CallerTheme? callerTheme,
//     ReceiverTheme? receiverTheme,
//   })  : callerTheme = callerTheme ??
//             CallerTheme(
//               backgroundGradient: LinearGradient(
//                 colors: [Colors.grey.shade200, Colors.grey.shade400],
//                 begin: Alignment.topLeft,
//                 end: Alignment.bottomRight,
//               ),
//               textColor: Colors.black,
//               buttonBackgroundColor: Colors.grey.shade500,
//               iconColor: Colors.white,
//               glowColor: Colors.blue,
//             ),
//         receiverTheme = receiverTheme ??
//             ReceiverTheme(
//               backgroundGradient: LinearGradient(
//                 colors: [Colors.grey.shade200, Colors.grey.shade400],
//                 begin: Alignment.topLeft,
//                 end: Alignment.bottomRight,
//               ),
//               textColor: Colors.black,
//               buttonBackgroundColor: Colors.grey.shade500,
//               iconColor: Colors.white,
//               glowColor: Colors.blue,
//             );
// }

class CallerTheme {
  final LinearGradient? backgroundGradient;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? buttonBackgroundColor;
  final Color? iconColor;
  final Color? glowColor;

  CallerTheme({
    this.backgroundGradient,
    this.backgroundColor,
    this.textColor,
    this.buttonBackgroundColor,
    this.iconColor,
    this.glowColor,
  });
}

class ReceiverTheme {
  final LinearGradient? backgroundGradient;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? buttonBackgroundColor;
  final Color? iconColor;
  final Color? glowColor;

  ReceiverTheme({
    this.backgroundGradient,
    this.backgroundColor,
    this.textColor,
    this.buttonBackgroundColor,
    this.iconColor,
    this.glowColor,
  });
}

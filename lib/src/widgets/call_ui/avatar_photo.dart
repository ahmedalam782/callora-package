// The contact's photo, shown only when it is a usable portrait.
import 'package:material_ui/material_ui.dart';

import '../call_photo.dart';

class AvatarPhoto extends StatelessWidget {
  const AvatarPhoto({super.key, required this.url, required this.size});

  final String url;
  final double size;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: CallPhotoCheck.isUsable(url, forceRejectCodes: true),
      builder: (context, snapshot) {
        if (snapshot.data != true) return const SizedBox.shrink();
        return Image.network(
          url,
          headers: CallPhotoCheck.headersFor(url),
          cacheWidth: (size * 3).ceil(),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        );
      },
    );
  }
}

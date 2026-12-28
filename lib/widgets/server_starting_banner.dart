import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Shown over every screen while a request waits for the server to start.
class ServerStartingBanner extends StatelessWidget {
  const ServerStartingBanner({super.key, required this.starting});

  final ValueListenable<bool> starting;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Positioned(
      left: 16,
      right: 16,
      bottom: 16,
      child: IgnorePointer(
        child: SafeArea(
          child: ValueListenableBuilder<bool>(
            valueListenable: starting,
            builder: (context, visible, _) => !visible
                ? const SizedBox.shrink()
                : Material(
                    color: colors.inverseSurface,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        'Starting the server. This can take up to a minute…',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.onInverseSurface),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

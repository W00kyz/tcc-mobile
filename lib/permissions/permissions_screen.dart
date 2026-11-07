import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:route_monitor/l10n/strings.dart';
import 'package:route_monitor/monitoring/monitoring_providers.dart';
import 'package:route_monitor/permissions/permission_providers.dart';
import 'package:route_monitor/permissions/permission_states.dart';
import 'package:route_monitor/ui/app_theme.dart';

/// First-access permissions onboarding. The router holds a signed-in worker
/// here (no back arrow, outside the tab shell) until every required
/// permission is granted and they tap "Continuar"; "o tempo todo" is
/// recommended, never required.
///
///     GoRoute(path: '/permissoes', builder: (_, _) => const PermissionsScreen())
class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});

  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends ConsumerState<PermissionsScreen> {
  /// Asked at least once: a denial after that is better solved in the
  /// system settings, since Android stops showing its dialog.
  final Set<AppPermission> _attempted = {};

  Future<void> _request(AppPermission permission) async {
    setState(() => _attempted.add(permission));
    try {
      await ref.read(permissionStatesProvider.notifier).request(permission);
    } on Object {
      // INTENTIONAL: permission_handler throws when a request is already
      // running (a double tap). The notifier re-read the states anyway, so
      // the switch shows what the OS says; the error needs no handling.
    }
  }

  @override
  Widget build(BuildContext context) {
    final states = ref.watch(permissionStatesProvider).value ?? const {};
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _PermissionsHeader(),
              const SizedBox(height: 16),
              Expanded(child: _permissionList(states)),
              const SizedBox(height: 16),
              _ContinueButton(enabled: allRequiredGranted(states)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _permissionList(PermissionStates states) {
    return ListView(
      children: [
        for (final permission in AppPermission.values)
          _PermissionTile(
            permission: permission,
            granted: states[permission] ?? false,
            enabled: _canAsk(permission, states),
            offerSettings: _offersSettings(permission, states),
            onRequest: () => _request(permission),
          ),
      ],
    );
  }

  /// "Always" waits for "while in use": the OS refuses it otherwise.
  bool _canAsk(AppPermission permission, PermissionStates states) {
    if (permission != AppPermission.locationAlways) return true;
    return states[AppPermission.location] ?? false;
  }

  bool _offersSettings(AppPermission permission, PermissionStates states) {
    return permission.isRequired &&
        _attempted.contains(permission) &&
        !(states[permission] ?? false);
  }
}

class _PermissionsHeader extends StatelessWidget {
  const _PermissionsHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.permissionsTitle,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text(AppStrings.permissionsIntro),
      ],
    );
  }
}

/// One permission: a switch on when granted (it cannot be revoked from here)
/// and, once refused, the way to the system settings.
class _PermissionTile extends ConsumerWidget {
  const _PermissionTile({
    required this.permission,
    required this.granted,
    required this.enabled,
    required this.offerSettings,
    required this.onRequest,
  });

  final AppPermission permission;
  final bool granted;
  final bool enabled;
  final bool offerSettings;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: granted,
          title: Text(_labels[permission]!),
          subtitle: Text(_reasons[permission]!),
          onChanged: _onChanged,
        ),
        if (offerSettings) _SettingsHint(onOpen: () => _openSettings(ref)),
      ],
    );
  }

  /// A granted switch keeps a callback that does nothing: a null one paints
  /// the switch dimmed, which reads as "unavailable", not "granted". Only a
  /// permission that cannot be asked yet (always, before location) is null.
  ValueChanged<bool>? get _onChanged {
    if (granted) return (_) {};
    return enabled ? (_) => onRequest() : null;
  }

  Future<void> _openSettings(WidgetRef ref) {
    return ref.read(permissionPortProvider).openSettings();
  }

  static const Map<AppPermission, String> _labels = {
    AppPermission.location: AppStrings.permissionLocationLabel,
    AppPermission.camera: AppStrings.permissionCameraLabel,
    AppPermission.notifications: AppStrings.permissionNotificationsLabel,
    AppPermission.locationAlways: AppStrings.permissionAlwaysLabel,
  };

  static const Map<AppPermission, String> _reasons = {
    AppPermission.location: AppStrings.permissionLocationWhy,
    AppPermission.camera: AppStrings.permissionCameraWhy,
    AppPermission.notifications: AppStrings.permissionNotificationsWhy,
    AppPermission.locationAlways: AppStrings.permissionAlwaysWhy,
  };
}

class _SettingsHint extends StatelessWidget {
  const _SettingsHint({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<FieldPalette>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.permissionsSettingsHint,
          style: TextStyle(color: palette?.brick),
        ),
        TextButton(
          onPressed: onOpen,
          child: const Text(AppStrings.permissionsOpenSettings),
        ),
      ],
    );
  }
}

class _ContinueButton extends ConsumerWidget {
  const _ContinueButton({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FilledButton(
      onPressed: enabled
          ? () => ref.read(onboardingPendingProvider.notifier).finish()
          : null,
      child: const Text(AppStrings.permissionsContinue),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/notifications_service.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appUser = ref.watch(appUserProvider);
    final locale = ref.watch(localeProvider);
    final lang = locale.languageCode;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(lang == 'fr' ? 'Mon compte' : 'Account'),
      ),
      body: appUser.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Center(child: Text('$e')),
        data: (user) => ListView(
          padding: const EdgeInsets.fromLTRB(Sp.md, Sp.md, Sp.md, Sp.xl),
          children: [
            // Profile card
            if (user == null)
              _GuestCard(lang: lang)
            else
              _ProfileCard(name: user.name, email: user.email),

            const SizedBox(height: Sp.lg),

            // Account section
            _SectionLabel(
                label: lang == 'fr' ? 'Mes commandes' : 'Shopping'),
            _MenuCard(items: [
              _MenuItem(
                icon: Icons.shopping_bag_outlined,
                label: lang == 'fr' ? 'Mes commandes' : 'My orders',
                onTap: () => context.push('/orders'),
              ),
              _MenuItem(
                icon: Icons.favorite_border_rounded,
                label: lang == 'fr' ? 'Mes favoris' : 'Wishlist',
                onTap: () => context.push('/wishlist'),
              ),
              _MenuItem(
                icon: Icons.location_on_outlined,
                label: lang == 'fr' ? 'Mes adresses' : 'My addresses',
                onTap: () => context.push('/addresses'),
              ),
            ]),

            const SizedBox(height: Sp.lg),

            // Preferences section
            _SectionLabel(
                label: lang == 'fr' ? 'Préférences' : 'Preferences'),
            _MenuCard(items: [
              _MenuItem(
                icon: Icons.language_rounded,
                label: lang == 'fr' ? 'Langue' : 'Language',
                trailing: Text(
                  locale.languageCode == 'fr' ? 'Français' : 'English',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.navy, fontWeight: FontWeight.w600),
                ),
                onTap: () => ref.read(localeProvider.notifier).toggle(),
              ),
              _MenuItem(
                icon: Icons.help_outline_rounded,
                label: lang == 'fr' ? 'Nous contacter' : 'Contact us',
                onTap: () => context.push('/contact'),
              ),
            ]),

            // Admin section
            if (user?.isAdmin ?? false) ...[
              const SizedBox(height: Sp.lg),
              _SectionLabel(label: 'Admin'),
              _MenuCard(items: [
                _MenuItem(
                  icon: Icons.admin_panel_settings_outlined,
                  label: lang == 'fr' ? 'Panneau admin' : 'Admin panel',
                  iconColor: AppColors.navy,
                  labelStyle: AppTextStyles.titleSm
                      .copyWith(color: AppColors.navy),
                  onTap: () => context.push('/admin'),
                ),
              ]),
            ],

            // Sign out
            if (user != null) ...[
              const SizedBox(height: Sp.lg),
              _MenuCard(items: [
                _MenuItem(
                  icon: Icons.logout_rounded,
                  label: lang == 'fr' ? 'Se déconnecter' : 'Log out',
                  iconColor: AppColors.error,
                  labelStyle: AppTextStyles.titleSm
                      .copyWith(color: AppColors.error),
                  onTap: () async {
                    await ref
                        .read(notificationsServiceProvider)
                        .clearForCurrentUser(wasAdmin: user.isAdmin);
                    await ref.read(authServiceProvider).signOut();
                  },
                ),
              ]),
              const SizedBox(height: Sp.md),
              _MenuCard(items: [
                _MenuItem(
                  icon: Icons.delete_forever_rounded,
                  label: lang == 'fr'
                      ? 'Supprimer mon compte'
                      : 'Delete my account',
                  iconColor: AppColors.error,
                  labelStyle: AppTextStyles.titleSm
                      .copyWith(color: AppColors.error),
                  onTap: () => _DeleteAccountFlow.start(context, ref, lang),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── Guest card ───────────────────────────────────────────────────────────
class _GuestCard extends StatelessWidget {
  const _GuestCard({required this.lang});
  final String lang;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Sp.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Rd.lg),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.cream,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person_outline_rounded,
                size: 36, color: AppColors.navy),
          ),
          const SizedBox(height: Sp.md),
          Text(
            lang == 'fr' ? 'Connectez-vous' : 'Sign in to your account',
            style: AppTextStyles.titleMd,
          ),
          const SizedBox(height: Sp.xs),
          Text(
            lang == 'fr'
                ? 'Pour accéder à vos commandes et favoris'
                : 'To access your orders and wishlist',
            style: AppTextStyles.bodySecondary,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Sp.md),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => context.push('/login'),
              child: Text(
                lang == 'fr' ? 'Se connecter / S\'inscrire' : 'Log in / Sign up',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Profile card ─────────────────────────────────────────────────────────
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.name, required this.email});
  final String? name;
  final String email;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Sp.md),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.goldDark, AppColors.gold, AppColors.goldLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(Rd.lg),
        boxShadow: AppShadows.raised,
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(60),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: const Icon(Icons.person_rounded,
                color: Colors.white, size: 28),
          ),
          const SizedBox(width: Sp.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name ?? 'Krishna Customer',
                  style: AppTextStyles.titleMd
                      .copyWith(color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  email,
                  style: AppTextStyles.caption
                      .copyWith(color: Colors.white60),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Section label ────────────────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Sp.sm),
      child: Text(label, style: AppTextStyles.caption.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
        color: AppColors.textSecondary,
      )),
    );
  }
}

// ─── Menu card ────────────────────────────────────────────────────────────
class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.items});
  final List<_MenuItem> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Rd.md),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        children: List.generate(items.length * 2 - 1, (i) {
          if (i.isOdd) {
            return const Padding(
              padding: EdgeInsets.only(left: 52),
              child: Divider(height: 1),
            );
          }
          return items[i ~/ 2];
        }),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
    this.iconColor,
    this.labelStyle,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Widget? trailing;
  final Color? iconColor;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Rd.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: Sp.md, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 22, color: iconColor ?? AppColors.textSecondary),
            const SizedBox(width: Sp.md),
            Expanded(
              child: Text(
                label,
                style: labelStyle ?? AppTextStyles.titleSm,
              ),
            ),
            trailing ??
                const Icon(Icons.chevron_right_rounded,
                    size: 20, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

// ─── Delete account flow ─────────────────────────────────────────────────
//
// Three-step interaction:
//   1. Confirmation dialog with a strong, irreversible-action warning.
//   2. Reauthentication — Firebase rejects the delete call if the last
//      sign-in is older than ~5 minutes. We prompt for the password
//      (email/password users) or trigger a fresh Google sign-in.
//   3. Call AuthService.deleteAccount() which anonymizes orders, wipes
//      addresses + PII, clears the FCM token, and deletes the auth user.
class _DeleteAccountFlow {
  static Future<void> start(
    BuildContext context,
    WidgetRef ref,
    String lang,
  ) async {
    final auth = ref.read(authServiceProvider);
    final notifications = ref.read(notificationsServiceProvider);

    final usedGoogle = auth.currentUserUsedGoogle;

    // 1. Confirmation
    final confirmed = await _showConfirmDialog(context, lang);
    if (confirmed != true || !context.mounted) return;

    // 2. Reauthentication
    final reauthOk =
        await _reauthenticate(context, ref, lang, usedGoogle: usedGoogle);
    if (!reauthOk || !context.mounted) return;

    // 3. Delete
    final loaderCtx = _showBlockingLoader(context, lang);
    try {
      await notifications.clearForCurrentUser();
      await auth.deleteAccount();
    } catch (e, s) {
      AppLogger.error('auth.deleteAccount', error: e, stack: s);
      if (loaderCtx != null && loaderCtx.mounted) {
        Navigator.of(loaderCtx).pop();
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              lang == 'fr'
                  ? 'Échec de la suppression : $e'
                  : 'Could not delete account: $e',
            ),
          ),
        );
      }
      return;
    }
    if (loaderCtx != null && loaderCtx.mounted) {
      Navigator.of(loaderCtx).pop();
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            lang == 'fr'
                ? 'Votre compte a été supprimé.'
                : 'Your account has been deleted.',
          ),
        ),
      );
      // Route back to home — auth stream now reports `signed-out`.
      context.go('/');
    }
  }

  static Future<bool?> _showConfirmDialog(
      BuildContext context, String lang) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          lang == 'fr' ? 'Supprimer le compte ?' : 'Delete your account?',
        ),
        content: Text(
          lang == 'fr'
              ? 'Cette action est irréversible. Vos adresses et préférences '
                  'seront supprimées. Vos commandes passées seront conservées '
                  'pour la comptabilité, mais anonymisées.'
              : 'This is irreversible. Your addresses and preferences will '
                  'be deleted. Past orders are kept for accounting but will '
                  'be anonymized.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(lang == 'fr' ? 'Annuler' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(lang == 'fr' ? 'Supprimer' : 'Delete'),
          ),
        ],
      ),
    );
  }

  static Future<bool> _reauthenticate(
    BuildContext context,
    WidgetRef ref,
    String lang, {
    required bool usedGoogle,
  }) async {
    final auth = ref.read(authServiceProvider);

    if (usedGoogle) {
      // Trigger a fresh Google sign-in. The user picks their account,
      // and Firebase accepts the resulting credential as a reauth.
      try {
        await auth.reauthenticateWithGoogle();
        return true;
      } catch (e, s) {
        AppLogger.error('auth.reauthGoogle', error: e, stack: s);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                lang == 'fr'
                    ? 'Reconnexion Google annulée.'
                    : 'Google sign-in cancelled.',
              ),
            ),
          );
        }
        return false;
      }
    }

    // Email / password — ask for the password in a dialog.
    final controller = TextEditingController();
    bool obscure = true;
    bool busy = false;
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            lang == 'fr' ? 'Confirmer le mot de passe' : 'Confirm your password',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                lang == 'fr'
                    ? 'Pour des raisons de sécurité, saisissez votre mot de '
                        'passe pour supprimer votre compte.'
                    : 'For security, enter your password to delete your account.',
                style: AppTextStyles.caption,
              ),
              const SizedBox(height: Sp.sm),
              TextField(
                controller: controller,
                obscureText: obscure,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: lang == 'fr' ? 'Mot de passe' : 'Password',
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                    ),
                    onPressed: () => setLocal(() => obscure = !obscure),
                  ),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 6),
                Text(error!,
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.error)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx, false),
              child: Text(lang == 'fr' ? 'Annuler' : 'Cancel'),
            ),
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      setLocal(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await auth.reauthenticateWithPassword(
                          controller.text,
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e, s) {
                        AppLogger.error('auth.reauthPassword',
                            error: e, stack: s);
                        setLocal(() {
                          busy = false;
                          error = lang == 'fr'
                              ? 'Mot de passe incorrect.'
                              : 'Incorrect password.';
                        });
                      }
                    },
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: busy
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(lang == 'fr' ? 'Continuer' : 'Continue'),
            ),
          ],
        ),
      ),
    );
    return ok == true;
  }

  /// Pops up a non-dismissable loader during the delete network round-trip.
  /// Returns the dialog's context so the caller can pop it.
  static BuildContext? _showBlockingLoader(
    BuildContext context,
    String lang,
  ) {
    BuildContext? dialogCtx;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        dialogCtx = ctx;
        return AlertDialog(
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  lang == 'fr'
                      ? 'Suppression du compte…'
                      : 'Deleting your account…',
                ),
              ),
            ],
          ),
        );
      },
    );
    return dialogCtx;
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/core/constants/app_assets.dart';
import 'package:store/core/errors/exceptions.dart';
import 'package:store/l10n/app_localizations.dart';

import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';
import '../widgets/login_form.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  // Map authentication errors to localized messages.

  String _getErrorMessage(AppLocalizations l10n, ApiErrorType errorType) {
    switch (errorType) {
      case ApiErrorType.connection:
        return l10n.connectionError;

      case ApiErrorType.timeout:
        return l10n.timeoutError;

      case ApiErrorType.unauthorized:
      case ApiErrorType.validation:
        return l10n.invalidCredentials;

      case ApiErrorType.forbidden:
        return l10n.forbiddenError;

      case ApiErrorType.notFound:
        return l10n.notFoundError;

      case ApiErrorType.rateLimited:
        return l10n.rateLimitedError;

      case ApiErrorType.server:
        return l10n.serverError;

      case ApiErrorType.badCertificate:
        return l10n.badCertificateError;

      case ApiErrorType.cancelled:
        return l10n.cancelledError;

      case ApiErrorType.unknown:
        return l10n.unknownError;
    }
  }

  // Display authentication feedback.

  void _showMessage(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: TextStyle(
              color: isError
                  ? colorScheme.onError
                  : colorScheme.onInverseSurface,
            ),
          ),

          backgroundColor: isError
              ? colorScheme.error
              : colorScheme.inverseSurface,

          behavior: SnackBarBehavior.floating,

          duration: const Duration(seconds: 3),

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isDark = theme.brightness == Brightness.dark;

    return BlocListener<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is AuthAuthenticated) {
          _showMessage(context, l10n.loginSuccess);
        }

        if (state is AuthFailure) {
          _showMessage(
            context,
            _getErrorMessage(l10n, state.errorType),
            isError: true,
          );
        }

        if (state is AuthSessionExpired) {
          _showMessage(context, l10n.sessionExpired, isError: true);
        }
      },

      child: Scaffold(
        backgroundColor: colors.surface,

        body: Stack(
          fit: StackFit.expand,

          children: [
            // Application background.
            _buildBackground(context),

            // Login content.
            SafeArea(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,

                onTap: () {
                  FocusScope.of(context).unfocus();
                },

                child: Center(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,

                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 32,
                    ),

                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),

                      child: Container(
                        padding: const EdgeInsets.all(24),

                        decoration: BoxDecoration(
                          color: colors.surface.withValues(
                            alpha: isDark ? 0.94 : 0.88,
                          ),

                          borderRadius: BorderRadius.circular(28),

                          border: Border.all(
                            color: colors.outlineVariant.withValues(
                              alpha: 0.35,
                            ),
                          ),

                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.20 : 0.07,
                              ),

                              blurRadius: 32,

                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),

                        child: Column(
                          mainAxisSize: MainAxisSize.min,

                          crossAxisAlignment: CrossAxisAlignment.stretch,

                          children: [
                            // Application icon.
                            Center(child: _buildLogo(context)),

                            const SizedBox(height: 20),

                            // Application title.
                            Text(
                              l10n.appTitle,

                              textAlign: TextAlign.center,

                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.bold,

                                color: colors.primary,
                              ),
                            ),

                            const SizedBox(height: 28),

                            // Welcome message.
                            Text(
                              l10n.welcomeBack,

                              textAlign: TextAlign.center,

                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),

                            const SizedBox(height: 8),

                            Text(
                              l10n.loginSubtitle,

                              textAlign: TextAlign.center,

                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),

                            const SizedBox(height: 32),

                            // Login form.
                            const LoginForm(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Build login background with dark mode support.

  Widget _buildBackground(BuildContext context) {
    final theme = Theme.of(context);

    final isDark = theme.brightness == Brightness.dark;

    return Image.asset(
      AppAssets.loginBackground,

      width: double.infinity,
      height: double.infinity,

      fit: BoxFit.cover,

      alignment: Alignment.bottomCenter,

      excludeFromSemantics: true,

      color: isDark ? Colors.black.withValues(alpha: 0.78) : null,

      colorBlendMode: BlendMode.srcOver,

      errorBuilder: (context, error, stackTrace) {
        return ColoredBox(color: theme.colorScheme.surface);
      },
    );
  }

  // Build application logo.

  Widget _buildLogo(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: 88,
      height: 88,

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),

            blurRadius: 12,

            offset: const Offset(0, 4),
          ),
        ],
      ),

      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),

        child: Image.asset(
          AppAssets.appIcon,

          fit: BoxFit.cover,

          excludeFromSemantics: true,

          errorBuilder: (context, error, stackTrace) {
            return ColoredBox(
              color: colors.primaryContainer,

              child: Icon(
                Icons.storefront_rounded,
                size: 46,
                color: colors.onPrimaryContainer,
              ),
            );
          },
        ),
      ),
    );
  }
}

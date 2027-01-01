import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/core/constants/app_assets.dart';
import 'package:store/l10n/app_localizations.dart';

import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  static const Color _backgroundColor =
      Color(0xFF073A42);

  static const Color _foregroundColor =
      Color(0xFFFFF5E4);

  static const Color _accentColor =
      Color(0xFF78DCA7);

  static const Color _errorColor =
      Color(0xFFFFB4AB);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,

      body: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, state) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final isLandscape =
                  constraints.maxWidth >
                  constraints.maxHeight;

              if (isLandscape) {
                return SafeArea(
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildBackground(
                          fit: BoxFit.contain,
                        ),
                      ),

                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            padding:
                                const EdgeInsets.all(24),

                            child: _buildStatus(
                              context,
                              state,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }

              return Stack(
                fit: StackFit.expand,

                children: [
                  // Splash background and store logo.

                  _buildBackground(
                    fit: BoxFit.cover,
                  ),

                  // Application title and session status.

                  SafeArea(
                    child: Align(
                      alignment: Alignment.bottomCenter,

                      child: FractionallySizedBox(
                        widthFactor: 1,
                        heightFactor: 0.40,

                        child: SingleChildScrollView(
                          padding:
                              const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),

                          child: Center(
                            child: ConstrainedBox(
                              constraints:
                                  const BoxConstraints(
                                maxWidth: 440,
                              ),

                              child: _buildStatus(
                                context,
                                state,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  // Build splash image.

  Widget _buildBackground({
    required BoxFit fit,
  }) {
    return Image.asset(
      AppAssets.splash,

      width: double.infinity,
      height: double.infinity,

      fit: fit,

      excludeFromSemantics: true,

      errorBuilder: (context, error, stackTrace) {
        return const ColoredBox(
          color: _backgroundColor,

          child: Center(
            child: Icon(
              Icons.storefront_rounded,
              size: 100,
              color: _accentColor,
            ),
          ),
        );
      },
    );
  }

  // Build application title and authentication status.

  Widget _buildStatus(
    BuildContext context,
    AuthState state,
  ) {
    final l10n = AppLocalizations.of(context);

    final theme = Theme.of(context);

    final hasError = state is AuthSessionFailure;

    return Column(
      mainAxisSize: MainAxisSize.min,

      children: [
        // Application title.

        Text(
          l10n.appTitle,

          textAlign: TextAlign.center,

          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: _foregroundColor,
          ),
        ),

        const SizedBox(height: 28),

        // Session restoration failure.

        if (hasError) ...[
          const Icon(
            Icons.error_outline_rounded,
            color: _errorColor,
            size: 38,
          ),

          const SizedBox(height: 12),

          Text(
            l10n.sessionRestoreFailed,

            textAlign: TextAlign.center,

            style: theme.textTheme.bodyLarge?.copyWith(
              color: _foregroundColor,
            ),
          ),

          const SizedBox(height: 16),

          FilledButton.icon(
            onPressed: () {
              context
                  .read<AuthCubit>()
                  .restoreSession();
            },

            style: FilledButton.styleFrom(
              backgroundColor: _accentColor,
              foregroundColor: _backgroundColor,
            ),

            icon: const Icon(
              Icons.refresh_rounded,
            ),

            label: Text(l10n.retry),
          ),
        ] else ...[
          // Session loading indicator.

          const SizedBox(
            width: 30,
            height: 30,

            child: CircularProgressIndicator(
              color: _accentColor,
              strokeWidth: 3,
            ),
          ),

          const SizedBox(height: 16),

          Text(
            l10n.checkingSession,

            textAlign: TextAlign.center,

            style: theme.textTheme.bodyMedium?.copyWith(
              color: _foregroundColor,
            ),
          ),
        ],
      ],
    );
  }
}
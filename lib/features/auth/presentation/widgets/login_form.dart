import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/l10n/app_localizations.dart';

import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';

class LoginForm extends StatefulWidget {
  const LoginForm({super.key});

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _formKey = GlobalKey<FormState>();

  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  final _passwordFocusNode = FocusNode();

  bool _obscurePassword = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _passwordFocusNode.dispose();

    super.dispose();
  }

  void _togglePasswordVisibility() {
    setState(() {
      _obscurePassword = !_obscurePassword;
    });
  }

  void _submit() {
    final cubit = context.read<AuthCubit>();

    if (cubit.state is AuthLoading ||
        cubit.state is AuthCheckingSession) {
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    cubit.login(
      username: _usernameController.text.trim(),
      password: _passwordController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) {
        final isLoading = state is AuthLoading;

        final isBusy =
            isLoading || state is AuthCheckingSession;

        return AutofillGroup(
          child: Form(
            key: _formKey,
            autovalidateMode:
                AutovalidateMode.onUserInteraction,

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,

              children: [
                // Username

                TextFormField(
                  controller: _usernameController,
                  enabled: !isBusy,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  enableSuggestions: false,

                  autofillHints: const [
                    AutofillHints.username,
                  ],

                  decoration: InputDecoration(
                    labelText: l10n.username,
                    hintText: l10n.enterUsername,

                    prefixIcon: const Icon(
                      Icons.person_outline_rounded,
                    ),

                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(14),
                    ),
                  ),

                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty) {
                      return l10n.usernameRequired;
                    }

                    return null;
                  },

                  onFieldSubmitted: (_) {
                    _passwordFocusNode.requestFocus();
                  },
                ),

                const SizedBox(height: 20),

                // Password

                TextFormField(
                  controller: _passwordController,
                  focusNode: _passwordFocusNode,
                  enabled: !isBusy,
                  obscureText: _obscurePassword,
                  keyboardType:
                      TextInputType.visiblePassword,
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,

                  autofillHints: const [
                    AutofillHints.password,
                  ],

                  decoration: InputDecoration(
                    labelText: l10n.password,
                    hintText: l10n.enterPassword,

                    prefixIcon: const Icon(
                      Icons.lock_outline_rounded,
                    ),

                    suffixIcon: IconButton(
                      onPressed: isBusy
                          ? null
                          : _togglePasswordVisibility,

                      tooltip: _obscurePassword
                          ? l10n.showPassword
                          : l10n.hidePassword,

                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),

                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(14),
                    ),
                  ),

                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return l10n.passwordRequired;
                    }

                    return null;
                  },

                  onFieldSubmitted: (_) => _submit(),
                ),

                const SizedBox(height: 28),

                // Login button

                FilledButton(
                  onPressed: isBusy ? null : _submit,

                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),

                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(14),
                    ),
                  ),

                  child: isLoading
                      ? Row(
                          mainAxisAlignment:
                              MainAxisAlignment.center,
                          children: [
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            ),

                            const SizedBox(width: 12),

                            Flexible(
                              child: Text(l10n.loggingIn),
                            ),
                          ],
                        )
                      : Text(
                          l10n.login,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
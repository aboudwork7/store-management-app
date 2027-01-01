import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/core/database/app_database.dart';
import 'package:store/core/errors/exceptions.dart';
import 'package:store/core/network/api_client.dart';
import 'package:store/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:store/features/auth/presentation/cubit/auth_state.dart';
import 'package:store/l10n/app_localizations.dart';

import '../../data/dao/user_override_dao.dart';
import '../../data/datasources/users_remote_datasource.dart';
import '../../data/models/address_model.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/users_repository.dart';
import '../cubit/users_cubit.dart';
import '../cubit/users_state.dart';
import '../widgets/user_card.dart';

enum _UserField {
  firstName,
  lastName,
  username,
  email,
  phone,
  age,
  image,
  street,
  city,
  state,
  stateCode,
  postalCode,
  country,
  companyName,
  jobTitle,
  department,
}

class UserFormScreen extends StatelessWidget {
  final UserModel? user;

  const UserFormScreen({
    super.key,
    this.user,
  });

  @override
  Widget build(BuildContext context) {
    final authState = context.read<AuthCubit>().state;
    final l10n = AppLocalizations.of(context);

    if (authState is! AuthAuthenticated) {
      return Scaffold(
        body: Center(
          child: Text(l10n.sessionExpired),
        ),
      );
    }

    return BlocProvider(
      create: (context) {
        final repository = UsersRepository(
          UsersRemoteDataSource(
            context.read<ApiClient>().dio,
          ),
          UserOverrideDao(
            context.read<AppDatabase>(),
          ),
          accountId: authState.user.id,
        );

        return UserDetailsCubit(
          repository,
          initialUser: user,
        );
      },
      child: _UserFormView(user: user),
    );
  }
}

class _UserFormView extends StatefulWidget {
  final UserModel? user;

  const _UserFormView({
    this.user,
  });

  @override
  State<_UserFormView> createState() =>
      _UserFormViewState();
}

class _UserFormViewState
    extends State<_UserFormView> {
  final _formKey = GlobalKey<FormState>();

  late final Map<_UserField, TextEditingController>
      _controllers;

  String _selectedGender = '';
  String _selectedRole = 'user';

  bool get _isEditing => widget.user != null;

  @override
  void initState() {
    super.initState();

    final user = widget.user;

    final values = <_UserField, String>{
      _UserField.firstName: user?.firstName ?? '',
      _UserField.lastName: user?.lastName ?? '',
      _UserField.username: user?.username ?? '',
      _UserField.email: user?.email ?? '',
      _UserField.phone: user?.phone ?? '',
      _UserField.age: user?.age?.toString() ?? '',
      _UserField.image: user?.image ?? '',
      _UserField.street: user?.address.street ?? '',
      _UserField.city: user?.address.city ?? '',
      _UserField.state: user?.address.state ?? '',
      _UserField.stateCode: user?.address.stateCode ?? '',
      _UserField.postalCode: user?.address.postalCode ?? '',
      _UserField.country: user?.address.country ?? '',
      _UserField.companyName: user?.companyName ?? '',
      _UserField.jobTitle: user?.jobTitle ?? '',
      _UserField.department: user?.department ?? '',
    };

    _controllers = values.map(
      (key, value) => MapEntry(
        key,
        TextEditingController(text: value),
      ),
    );

    final gender = user?.gender.toLowerCase() ?? '';

    _selectedGender = ['', 'male', 'female'].contains(gender)
        ? gender
        : '';

    final role = user?.role.toLowerCase() ?? 'user';

    _selectedRole =
        ['admin', 'moderator', 'user'].contains(role)
            ? role
            : 'user';
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<
        UserDetailsCubit,
        UserDetailsState>(
      builder: (context, state) {
        return PopScope<dynamic>(
          canPop: !state.isBusy,
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                _isEditing
                    ? l10n.editUser
                    : l10n.addUser,
              ),
            ),
            body: SafeArea(
              top: false,
              child: Form(
                key: _formKey,
                autovalidateMode:
                    AutovalidateMode.onUserInteraction,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    _buildPersonalSection(context, state),

                    _buildContactSection(context, state),

                    _buildAddressSection(context, state),

                    _buildWorkSection(context, state),

                    if (state.actionErrorType != null) ...[
                      Text(
                        _errorMessage(
                          l10n,
                          state.actionErrorType,
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context)
                              .colorScheme
                              .error,
                        ),
                      ),

                      const SizedBox(height: 16),
                    ],

                    SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        onPressed:
                            state.isBusy ? null : _submit,
                        icon: state.isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(
                          state.isSaving
                              ? l10n.userSaving
                              : l10n.save,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // Personal information.
  Widget _buildPersonalSection(
    BuildContext context,
    UserDetailsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    return _buildSection(
      context,
      title: l10n.userPersonalInformation,
      fields: [
        _buildField(
          field: _UserField.firstName,
          label: l10n.userFirstName,
          enabled: !state.isBusy,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return l10n.userFirstNameRequired;
            }

            return null;
          },
        ),

        _buildField(
          field: _UserField.lastName,
          label: l10n.userLastName,
          enabled: !state.isBusy,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return l10n.userLastNameRequired;
            }

            return null;
          },
        ),

        _buildField(
          field: _UserField.username,
          label: l10n.username,
          enabled: !state.isBusy,
        ),

        _buildField(
          field: _UserField.age,
          label: l10n.userAge,
          enabled: !state.isBusy,
          keyboardType: TextInputType.number,
          validator: (value) {
            final text = value?.trim() ?? '';

            if (text.isNotEmpty &&
                _parseAge(text) == null) {
              return l10n.userAgeInvalid;
            }

            return null;
          },
        ),

        DropdownButtonFormField<String>(
          initialValue: _selectedGender,
          decoration: InputDecoration(
            labelText: l10n.userGender,
            border: const OutlineInputBorder(),
          ),
          items: ['', 'male', 'female'].map((gender) {
            return DropdownMenuItem<String>(
              value: gender,
              child: Text(
                userGenderLabel(l10n, gender),
              ),
            );
          }).toList(),
          onChanged: state.isBusy
              ? null
              : (value) {
                  if (value != null) {
                    setState(() {
                      _selectedGender = value;
                    });
                  }
                },
        ),

        DropdownButtonFormField<String>(
          initialValue: _selectedRole,
          decoration: InputDecoration(
            labelText: l10n.userRole,
            border: const OutlineInputBorder(),
          ),
          items: ['user', 'moderator', 'admin']
              .map((role) {
            return DropdownMenuItem<String>(
              value: role,
              child: Text(
                userRoleLabel(l10n, role),
              ),
            );
          }).toList(),
          onChanged: state.isBusy
              ? null
              : (value) {
                  if (value != null) {
                    setState(() {
                      _selectedRole = value;
                    });
                  }
                },
        ),

        _buildField(
          field: _UserField.image,
          label: l10n.userImageUrl,
          enabled: !state.isBusy,
          keyboardType: TextInputType.url,
          textDirection: TextDirection.ltr,
          validator: (value) {
            final url = value?.trim() ?? '';

            if (url.isNotEmpty && !_isValidUrl(url)) {
              return l10n.userImageUrlInvalid;
            }

            return null;
          },
        ),
      ],
    );
  }

  // Contact information.
  Widget _buildContactSection(
    BuildContext context,
    UserDetailsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    return _buildSection(
      context,
      title: l10n.userContactInformation,
      fields: [
        _buildField(
          field: _UserField.email,
          label: l10n.userEmail,
          enabled: !state.isBusy,
          keyboardType: TextInputType.emailAddress,
          textDirection: TextDirection.ltr,
          validator: (value) {
            final email = value?.trim() ?? '';

            final valid = RegExp(
              r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
            ).hasMatch(email);

            return valid
                ? null
                : l10n.userEmailInvalid;
          },
        ),

        _buildField(
          field: _UserField.phone,
          label: l10n.userPhone,
          enabled: !state.isBusy,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
        ),
      ],
    );
  }

  // Address information.
  Widget _buildAddressSection(
    BuildContext context,
    UserDetailsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    return _buildSection(
      context,
      title: l10n.userAddress,
      fields: [
        _buildField(
          field: _UserField.street,
          label: l10n.userStreet,
          enabled: !state.isBusy,
        ),

        _buildField(
          field: _UserField.city,
          label: l10n.userCity,
          enabled: !state.isBusy,
        ),

        _buildField(
          field: _UserField.state,
          label: l10n.userStateRegion,
          enabled: !state.isBusy,
        ),

        _buildField(
          field: _UserField.stateCode,
          label: l10n.userStateCode,
          enabled: !state.isBusy,
        ),

        _buildField(
          field: _UserField.postalCode,
          label: l10n.userPostalCode,
          enabled: !state.isBusy,
        ),

        _buildField(
          field: _UserField.country,
          label: l10n.userCountry,
          enabled: !state.isBusy,
        ),
      ],
    );
  }

  // Work information.
  Widget _buildWorkSection(
    BuildContext context,
    UserDetailsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    return _buildSection(
      context,
      title: l10n.userWorkInformation,
      fields: [
        _buildField(
          field: _UserField.companyName,
          label: l10n.userCompany,
          enabled: !state.isBusy,
        ),

        _buildField(
          field: _UserField.jobTitle,
          label: l10n.userJobTitle,
          enabled: !state.isBusy,
        ),

        _buildField(
          field: _UserField.department,
          label: l10n.userDepartment,
          enabled: !state.isBusy,
        ),
      ],
    );
  }

  // Reusable form field.
  Widget _buildField({
    required _UserField field,
    required String label,
    required bool enabled,
    TextInputType keyboardType = TextInputType.text,
    TextDirection? textDirection,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: _controllers[field],
      enabled: enabled,
      keyboardType: keyboardType,
      textDirection: textDirection,
      textInputAction: TextInputAction.next,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }

  // Reusable form section.
  Widget _buildSection(
    BuildContext context, {
    required String title,
    required List<Widget> fields,
  }) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium
                    ?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),

              const SizedBox(height: 20),

              for (int i = 0; i < fields.length; i++) ...[
                if (i > 0)
                  const SizedBox(height: 14),

                fields[i],
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _text(_UserField field) {
    return _controllers[field]!.text.trim();
  }

  Future<void> _submit() async {
    final cubit = context.read<UserDetailsCubit>();

    if (cubit.state.isBusy) return;

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    final age = _parseAge(_text(_UserField.age));

    final address = AddressModel(
      street: _text(_UserField.street),
      city: _text(_UserField.city),
      state: _text(_UserField.state),
      stateCode: _text(_UserField.stateCode),
      postalCode: _text(_UserField.postalCode),
      country: _text(_UserField.country),
    );

    final originalUser = widget.user;

    bool saved;

    if (originalUser != null) {
      saved = await cubit.updateUser(
        originalUser.copyWith(
          firstName: _text(_UserField.firstName),
          lastName: _text(_UserField.lastName),
          username: _text(_UserField.username),
          email: _text(_UserField.email),
          phone: _text(_UserField.phone),
          age: age,
          clearAge: age == null,
          gender: _selectedGender,
          role: _selectedRole,
          image: _text(_UserField.image),
          address: address,
          companyName: _text(_UserField.companyName),
          jobTitle: _text(_UserField.jobTitle),
          department: _text(_UserField.department),
        ),
      );
    } else {
      saved = await cubit.addUser(
        firstName: _text(_UserField.firstName),
        lastName: _text(_UserField.lastName),
        username: _text(_UserField.username),
        email: _text(_UserField.email),
        phone: _text(_UserField.phone),
        age: age,
        gender: _selectedGender,
        role: _selectedRole,
        image: _text(_UserField.image),
        address: address,
        companyName: _text(_UserField.companyName),
        jobTitle: _text(_UserField.jobTitle),
        department: _text(_UserField.department),
      );
    }

    if (!mounted) return;

    if (saved) {
      Navigator.pop(context, true);
    }
  }

  // Support Arabic and English digits.
  int? _parseAge(String value) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';

    var normalized = value.trim();

    if (normalized.isEmpty) return null;

    for (var i = 0; i < 10; i++) {
      normalized = normalized
          .replaceAll(arabic[i], '$i')
          .replaceAll(persian[i], '$i');
    }

    if (!RegExp(r'^\d+$').hasMatch(normalized)) {
      return null;
    }

    final age = int.tryParse(normalized);

    if (age == null || age < 0) {
      return null;
    }

    return age;
  }

  bool _isValidUrl(String value) {
    final uri = Uri.tryParse(value);

    return uri != null &&
        (uri.scheme == 'http' ||
            uri.scheme == 'https') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }

  String _errorMessage(
    AppLocalizations l10n,
    ApiErrorType? type,
  ) {
    return switch (type) {
      ApiErrorType.connection => l10n.connectionError,
      ApiErrorType.timeout => l10n.timeoutError,
      ApiErrorType.unauthorized => l10n.unauthorizedError,
      ApiErrorType.forbidden => l10n.forbiddenError,
      ApiErrorType.notFound => l10n.notFoundError,
      ApiErrorType.validation => l10n.validationError,
      ApiErrorType.rateLimited => l10n.rateLimitedError,
      ApiErrorType.server => l10n.serverError,
      ApiErrorType.badCertificate => l10n.badCertificateError,
      ApiErrorType.cancelled => l10n.cancelledError,
      _ => l10n.unknownError,
    };
  }
}
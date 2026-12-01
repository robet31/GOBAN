import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/outlined_surface.dart';
import '../../../core/widgets/selection_tile.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import '../widgets/auth_form_field.dart';

/// Registration screen with role selection (Customer or Teknisi).
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String _selectedRole = 'customer';

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _onRegister() {
    if (_formKey.currentState?.validate() ?? false) {
      context.read<AuthBloc>().add(AuthRegisterRequested(
            email: _emailController.text.trim(),
            password: _passwordController.text,
            fullName: _nameController.text.trim(),
            role: _selectedRole,
            phone: _phoneController.text.trim().isEmpty
                ? null
                : _phoneController.text.trim(),
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(title: const Text('Buat akun')),
      body: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: AppColors.error,
              ),
            );
          } else if (state is AuthAuthenticated) {
            context.go(state.user.role.name == 'technician'
                ? Routes.technicianRegister
                : Routes.home);
          }
        },
        child: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  AppSpacing.medium,
                  AppSpacing.page,
                  AppSpacing.page,
                ),
                child: AutofillGroup(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Mulai dari sini.',
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                        const SizedBox(height: AppSpacing.xSmall),
                        Text(
                          'Pilih peran dan lengkapi data akun Anda.',
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: AppColors.inkMuted,
                                  ),
                        ),
                        const SizedBox(height: AppSpacing.large),
                        Text(
                          'Daftar sebagai',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.small),
                        _RoleOption(
                          label: 'Customer',
                          supportingText: 'Cari tukang tambal ban & servis',
                          icon: Icons.person_outline,
                          selected: _selectedRole == 'customer',
                          onTap: () =>
                              setState(() => _selectedRole = 'customer'),
                        ),
                        const SizedBox(height: AppSpacing.small),
                        _RoleOption(
                          label: 'Teknisi',
                          supportingText: 'Daftar mitra & terima order servis',
                          icon: Icons.handyman_outlined,
                          selected: _selectedRole == 'technician',
                          onTap: () =>
                              setState(() => _selectedRole = 'technician'),
                        ),
                        const SizedBox(height: AppSpacing.large),
                        OutlinedSurface(
                          padding: const EdgeInsets.all(AppSpacing.medium),
                          child: Column(
                            children: [
                              AuthFormField(
                                controller: _nameController,
                                label: 'Nama lengkap',
                                hint: 'Masukkan nama lengkap',
                                icon: Icons.person_outline,
                                validator: Validators.fullName,
                                textCapitalization: TextCapitalization.words,
                                autofillHints: const [AutofillHints.name],
                                textInputAction: TextInputAction.next,
                              ),
                              const SizedBox(height: AppSpacing.medium),
                              AuthFormField(
                                controller: _emailController,
                                label: 'Email',
                                hint: 'contoh@email.com',
                                icon: Icons.mail_outline,
                                validator: Validators.email,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.email],
                                textInputAction: TextInputAction.next,
                              ),
                              const SizedBox(height: AppSpacing.medium),
                              AuthFormField(
                                controller: _phoneController,
                                label: 'Nomor HP (opsional)',
                                hint: '08xxxxxxxxxx',
                                icon: Icons.phone_outlined,
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return null;
                                  }
                                  return Validators.phone(v);
                                },
                                keyboardType: TextInputType.phone,
                                autofillHints: const [
                                  AutofillHints.telephoneNumber
                                ],
                                textInputAction: TextInputAction.next,
                              ),
                              const SizedBox(height: AppSpacing.medium),
                              AuthFormField(
                                controller: _passwordController,
                                label: 'Password',
                                hint: 'Minimal 6 karakter',
                                icon: Icons.lock_outline,
                                validator: Validators.password,
                                obscureText: _obscurePassword,
                                autofillHints: const [
                                  AutofillHints.newPassword
                                ],
                                textInputAction: TextInputAction.next,
                                suffixIcon: _visibilityButton(
                                  _obscurePassword,
                                  () => setState(() =>
                                      _obscurePassword = !_obscurePassword),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.medium),
                              AuthFormField(
                                controller: _confirmPasswordController,
                                label: 'Konfirmasi password',
                                hint: 'Ulangi password',
                                icon: Icons.lock_outline,
                                validator: (value) =>
                                    Validators.confirmPassword(
                                        value, _passwordController.text),
                                obscureText: _obscureConfirm,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _onRegister(),
                                suffixIcon: _visibilityButton(
                                  _obscureConfirm,
                                  () => setState(
                                      () => _obscureConfirm = !_obscureConfirm),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.large),
                        BlocBuilder<AuthBloc, AuthState>(
                          builder: (context, state) => ElevatedButton(
                            onPressed:
                                state is AuthLoading ? null : _onRegister,
                            child: state is AuthLoading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.onPrimary,
                                    ),
                                  )
                                : const Text('Buat akun'),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.medium),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('Sudah punya akun?'),
                            TextButton(
                              onPressed: () => context.pop(),
                              child: const Text('Masuk'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _visibilityButton(bool obscure, VoidCallback onPressed) => IconButton(
        tooltip: obscure ? 'Tampilkan password' : 'Sembunyikan password',
        icon: Icon(
          obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        ),
        onPressed: onPressed,
      );
}

class _RoleOption extends StatelessWidget {
  const _RoleOption({
    required this.label,
    required this.supportingText,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String supportingText;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AnimatedScale(
        duration: AppMotion.durationFor(context, AppMotion.quick),
        curve: AppMotion.curveFor(context, AppMotion.standardCurve),
        scale: selected ? 1 : .985,
        child: SelectionTile(
          label: label,
          supportingText: supportingText,
          selected: selected,
          onTap: onTap,
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: selected ? AppColors.greenLight : AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: selected ? AppColors.greenDark : AppColors.ink,
            ),
          ),
        ),
      );
}

import 'package:flutter/material.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';

/// Reusable email + password form section for Login and Signup screens
/// (Spec 007 / US2).
class EmailAuthSection extends StatefulWidget {
  const EmailAuthSection({
    super.key,
    required this.strings,
    required this.isSignUp,
    required this.isLoading,
    required this.onSubmit,
    this.onForgotPassword,
    this.onValidationError,
  });

  final S strings;
  final bool isSignUp;
  final bool isLoading;
  final void Function(String email, String password) onSubmit;
  final VoidCallback? onForgotPassword;
  final void Function(String message)? onValidationError;

  @override
  State<EmailAuthSection> createState() => _EmailAuthSectionState();
}

class _EmailAuthSectionState extends State<EmailAuthSection> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    final s = widget.strings;
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (email.isEmpty || !emailRegex.hasMatch(email)) {
      _notifyError(s.invalidEmail);
      return;
    }
    if (password.length < 6) {
      _notifyError(s.passwordTooShort);
      return;
    }
    if (widget.isSignUp && password != _confirmController.text) {
      _notifyError(s.passwordsDoNotMatch);
      return;
    }
    widget.onSubmit(email, password);
  }

  void _notifyError(String msg) {
    if (widget.onValidationError != null) {
      widget.onValidationError!(msg);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _label(String text) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
      );

  Widget _fieldBox({required Widget child}) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(s.email),
        const SizedBox(height: 8),
        _fieldBox(
          child: TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              hintText: 'name@example.com',
              hintStyle: TextStyle(color: Colors.grey.shade400),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 16,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _label(s.password),
        const SizedBox(height: 8),
        _fieldBox(
          child: TextField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              hintText: s.enterPassword,
              hintStyle: TextStyle(color: Colors.grey.shade400),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 16,
              ),
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: Colors.grey.shade500,
                ),
              ),
            ),
          ),
        ),
        if (widget.isSignUp) ...[
          const SizedBox(height: 14),
          _label(s.confirmPassword),
          const SizedBox(height: 8),
          _fieldBox(
            child: TextField(
              controller: _confirmController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                hintText: s.confirmPassword,
                hintStyle: TextStyle(color: Colors.grey.shade400),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.mark_email_read_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isAr
                        ? 'سنرسل رابط تفعيل إلى بريدك الإلكتروني. تفقد مجلد البريد العشوائي إذا لم يصلك خلال دقيقة.'
                        : 'We will send a verification link to your email. Check spam/junk if it takes more than a minute.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ] else if (widget.onForgotPassword != null) ...[
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: widget.onForgotPassword,
              child: Text(
                s.forgotPassword,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: widget.isLoading ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            child: widget.isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.2,
                    ),
                  )
                : Text(
                    widget.isSignUp ? s.createAccount : s.signIn,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

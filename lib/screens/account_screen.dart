import 'package:flutter/material.dart';

import '../systems/account_manager.dart';
import '../widgets/glass_card.dart';

/// Sign-in and sign-up form, or the current account when signed in.
/// Closes itself once the player has signed in or out.
class AccountScreen extends StatefulWidget {
  final AccountManager accountManager;

  const AccountScreen({super.key, required this.accountManager});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  static const Color _accent = Color(0xFFFF9EAA);
  static const Color _background = Color(0xFF221E2E);

  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  // Fixed on opening, so the content does not switch just before closing
  late final String? _signedInAs;

  bool _isSignUp = false;
  bool _isBusy = false;
  bool _showPassword = false;
  AccountError? _error;

  @override
  void initState() {
    super.initState();
    _signedInAs = widget.accountManager.username;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isBusy || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isBusy = true;
      _error = null;
    });

    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    final error = _isSignUp
        ? await widget.accountManager.signUp(username, password)
        : await widget.accountManager.signIn(username, password);

    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _isBusy = false;
      _error = error;
    });
  }

  Future<void> _signOut() async {
    setState(() => _isBusy = true);
    await widget.accountManager.signOut();
    if (mounted) Navigator.pop(context);
  }

  void _toggleMode() {
    // Clear the validation messages but keep what was typed
    final username = _usernameController.text;
    final password = _passwordController.text;
    _formKey.currentState!.reset();
    _usernameController.text = username;
    _passwordController.text = password;
    setState(() {
      _isSignUp = !_isSignUp;
      _error = null;
    });
  }

  String _messageFor(AccountError error) {
    return switch (error) {
      AccountError.usernameTaken => 'Bu kullanıcı adı alınmış.',
      AccountError.wrongCredentials => 'Kullanıcı adı veya şifre yanlış.',
      AccountError.weakPassword => 'Bu şifre çok zayıf, başka bir şifre dene.',
      AccountError.tooManyAttempts =>
        'Çok fazla deneme yapıldı, biraz sonra tekrar dene.',
      AccountError.noConnection =>
        'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.',
      AccountError.unknown => 'Bir sorun oluştu, tekrar dene.',
    };
  }

  String? _validateUsername(String? value) {
    if (AccountManager.isValidUsername((value ?? '').trim())) return null;
    return '3-20 karakter: İngilizce harf, rakam veya _';
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Şifreni yaz';
    if (_isSignUp && password.length < AccountManager.minPasswordLength) {
      return 'En az ${AccountManager.minPasswordLength} karakter olmalı';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final signedInAs = _signedInAs;

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          signedInAs != null ? 'Hesabım' : (_isSignUp ? 'Hesap Aç' : 'Giriş Yap'),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: GlassCard(
                padding: const EdgeInsets.all(24.0),
                borderRadius: BorderRadius.circular(24.0),
                child: signedInAs != null ? _buildAccount(signedInAs) : _buildForm(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccount(String username) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.account_circle_rounded, color: _accent, size: 64),
        const SizedBox(height: 12),
        Text(
          username,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 24),
        OutlinedButton(
          onPressed: _isBusy ? null : _signOut,
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white70,
            minimumSize: const Size.fromHeight(52),
          ),
          child: const Text('ÇIKIŞ YAP'),
        ),
      ],
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _usernameController,
              enabled: !_isBusy,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.next,
              autofillHints: [
                _isSignUp ? AutofillHints.newUsername : AutofillHints.username,
              ],
              validator: _validateUsername,
              decoration: const InputDecoration(
                labelText: 'Kullanıcı adı',
                errorMaxLines: 2,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordController,
              enabled: !_isBusy,
              obscureText: !_showPassword,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              autofillHints: [
                _isSignUp ? AutofillHints.newPassword : AutofillHints.password,
              ],
              validator: _validatePassword,
              decoration: InputDecoration(
                labelText: 'Şifre',
                suffixIcon: IconButton(
                  tooltip: _showPassword ? 'Şifreyi gizle' : 'Şifreyi göster',
                  icon: Icon(_showPassword
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded),
                  onPressed: () => setState(() => _showPassword = !_showPassword),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Oyun kayıtların ve uygulamayı kullandığın saatler hesabına eklenir ve sunucuda saklanır.',
              style: TextStyle(color: Colors.white60, fontSize: 12),
            ),
            if (_isSignUp) ...[
              const SizedBox(height: 8),
              const Text(
                'Şifreni unutursan uygulamadan sıfırlayamazsın, bir yere not et.',
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(
                _messageFor(_error!),
                style: const TextStyle(color: _accent, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isBusy ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: _background,
                minimumSize: const Size.fromHeight(52),
              ),
              child: _isBusy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      _isSignUp ? 'HESAP AÇ' : 'GİRİŞ YAP',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _isBusy ? null : _toggleMode,
              style: TextButton.styleFrom(foregroundColor: Colors.white70),
              child: Text(
                _isSignUp ? 'Hesabın var mı? Giriş yap' : 'Hesabın yok mu? Hesap aç',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

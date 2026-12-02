import 'package:flutter/material.dart';
import '../services/auth_service.dart';

enum _Mode { signIn, register, reset }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  _Mode _mode = _Mode.signIn;
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _setMode(_Mode m) => setState(() {
        _mode = m;
        _error = null;
        _info = null;
      });

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      switch (_mode) {
        case _Mode.signIn:
          await AuthService.instance.signIn(_email.text, _password.text);
          break;
        case _Mode.register:
          await AuthService.instance
              .register(_name.text, _email.text, _password.text);
          break;
        case _Mode.reset:
          await AuthService.instance.sendPasswordReset(_email.text);
          if (mounted) {
            setState(() => _info = 'Password reset email sent. Check your inbox.');
          }
          break;
      }
      // Signed in: go back to the page the visitor came from.
      if (!mounted) return;
      if (_mode != _Mode.reset) Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) setState(() => _error = authErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRegister = _mode == _Mode.register;
    final isReset = _mode == _Mode.reset;
    final subtitle = isRegister
        ? 'Create your account'
        : isReset
            ? 'Reset your password'
            : 'Sign in to change settings and use the team board';
    final buttonLabel = isRegister
        ? 'Create account'
        : isReset
            ? 'Send reset email'
            : 'Sign in';

    return Scaffold(
      appBar: AppBar(title: const Text('Staff sign in')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(Icons.sensors,
                          size: 48, color: theme.colorScheme.primary),
                      const SizedBox(height: 8),
                      Text('Classroom Monitor',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 4),
                      Text(subtitle,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 24),
                      if (isRegister) ...[
                        TextFormField(
                          controller: _name,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Your name',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Enter your name'
                              : null,
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || !v.contains('@'))
                            ? 'Enter a valid email'
                            : null,
                      ),
                      if (!isReset) ...[
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _password,
                          obscureText: _hidePassword,
                          onFieldSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              tooltip: _hidePassword ? 'Show' : 'Hide',
                              icon: Icon(_hidePassword
                                  ? Icons.visibility
                                  : Icons.visibility_off),
                              onPressed: () => setState(
                                  () => _hidePassword = !_hidePassword),
                            ),
                          ),
                          validator: (v) => (v == null || v.length < 6)
                              ? 'At least 6 characters'
                              : null,
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        Text(_error!,
                            style: TextStyle(color: theme.colorScheme.error)),
                      ],
                      if (_info != null) ...[
                        const SizedBox(height: 16),
                        Text(_info!),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(buttonLabel),
                      ),
                      const SizedBox(height: 8),
                      if (_mode == _Mode.signIn) ...[
                        TextButton(
                          onPressed: () => _setMode(_Mode.register),
                          child: const Text('Create an account'),
                        ),
                        TextButton(
                          onPressed: () => _setMode(_Mode.reset),
                          child: const Text('Forgot password?'),
                        ),
                      ] else
                        TextButton(
                          onPressed: () => _setMode(_Mode.signIn),
                          child: const Text('Back to sign in'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
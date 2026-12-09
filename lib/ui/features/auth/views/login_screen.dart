import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/roles.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../core/app_scope.dart';
import '../../../core/widgets/app_toast.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isRegistering = false;
  bool _showPassword = false;
  String _selectedRole = '';
  String _inlineError = '';

  final _usernameController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _usernameController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final services = AppScope.of(context);
    final authVm = services.authViewModel;
    if (authVm.isSubmitting) return;

    final username = _usernameController.text.trim();
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final password = _passwordController.text;

    if (username.isEmpty ||
        password.isEmpty ||
        (_isRegistering && (firstName.isEmpty || _selectedRole.isEmpty))) {
      setState(() {
        _inlineError = _isRegistering
            ? 'Please complete all required fields.'
            : 'Please enter your username and password.';
      });
      return;
    }

    if (_isRegistering && password.length < 8) {
      setState(() {
        _inlineError = 'Password must be at least 8 characters.';
      });
      return;
    }

    setState(() => _inlineError = '');

    if (_isRegistering) {
      final result = await authVm.register(
        username: username,
        firstName: firstName,
        lastName: lastName,
        role: _selectedRole,
        password: password,
      );
      if (!mounted) return;
      if (result.success) {
        setState(() {
          _isRegistering = false;
          _firstNameController.clear();
          _lastNameController.clear();
          _selectedRole = '';
          _passwordController.clear();
          _inlineError = '';
        });
        AppToast.show(
          context,
          type: AppToastType.success,
          title: 'Account created',
          message: 'Enter your password to sign in.',
        );
      } else {
        final msg = result.error ?? 'Unable to create account.';
        setState(() => _inlineError = msg);
        AppToast.show(
          context,
          type: AppToastType.error,
          title: 'Registration failed',
          message: msg,
        );
      }
      return;
    }

    final result = await authVm.login(
      username: username,
      password: password,
    );
    if (!mounted) return;
    if (result.success) {
      AppToast.show(
        context,
        type: AppToastType.success,
        title: 'Login successful',
        message: 'Welcome back to PPGS Asset Management.',
      );
    } else {
      final msg = result.error ?? 'Invalid username or password.';
      setState(() => _inlineError = msg);
      AppToast.show(
        context,
        type: AppToastType.error,
        title: 'Sign-in failed',
        message: msg,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final semantic = context.semanticColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: semantic.background,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: services.authViewModel,
          builder: (context, _) {
            final loading = services.authViewModel.isSubmitting;
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 32,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Brand block
                      Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white : Colors.transparent,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Image.asset(
                              'assets/images/mobile-logo.png',
                              width: 132,
                              height: 132,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'PPGS ASSET MANAGEMENT',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: semantic.blueTintFg,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _isRegistering ? 'Create Account' : 'Welcome Back',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: semantic.foreground,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _isRegistering
                                ? 'Register to access PPGS Asset Management Mobile'
                                : 'Sign in to manage assets and submit repair requests',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: semantic.mutedInk,
                              fontSize: 15,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Card
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: semantic.card,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: semantic.divider),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x0F0F172A),
                              blurRadius: 16,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_isRegistering) ...[
                              _FieldLabel(
                                _selectedRole == UserRole.office
                                    ? 'Office name'
                                    : 'First name',
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _firstNameController,
                                enabled: !loading,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  hintText: _selectedRole == UserRole.office
                                      ? 'Enter office name'
                                      : 'Enter your first name',
                                ),
                              ),
                              const SizedBox(height: 16),
                              _FieldLabel(
                                _selectedRole == UserRole.office
                                    ? 'Contact person (Optional)'
                                    : 'Last name',
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _lastNameController,
                                enabled: !loading,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  hintText: _selectedRole == UserRole.office
                                      ? 'Enter contact person'
                                      : 'Enter your last name',
                                ),
                              ),
                              const SizedBox(height: 16),
                              const _FieldLabel('Role'),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: UserRole.signupOptions.map((option) {
                                  final selected = _selectedRole == option.value;
                                  return ChoiceChip(
                                    label: Text(option.label),
                                    selected: selected,
                                    onSelected: loading
                                        ? null
                                        : (_) => setState(
                                              () => _selectedRole = option.value,
                                            ),
                                    selectedColor: semantic.blueTintBg,
                                    backgroundColor: semantic.card,
                                    side: BorderSide(
                                      color: selected
                                          ? semantic.primary
                                          : semantic.border,
                                    ),
                                    labelStyle: TextStyle(
                                      color: selected
                                          ? semantic.blueTintFg
                                          : semantic.secondaryInk,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 16),
                            ],

                            const _FieldLabel('Username'),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _usernameController,
                              enabled: !loading,
                              autocorrect: false,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                hintText: 'Enter your username',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                            ),
                            const SizedBox(height: 16),

                            const _FieldLabel('Password'),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _passwordController,
                              enabled: !loading,
                              obscureText: !_showPassword,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                hintText: _isRegistering
                                    ? 'Minimum 8 characters'
                                    : 'Enter your password',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  tooltip: _showPassword
                                      ? 'Hide password'
                                      : 'Show password',
                                  onPressed: () => setState(
                                    () => _showPassword = !_showPassword,
                                  ),
                                  icon: Icon(
                                    _showPassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                  ),
                                ),
                              ),
                            ),

                            if (_inlineError.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: semantic.danger.background,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: semantic.danger.border,
                                  ),
                                ),
                                child: Text(
                                  _inlineError,
                                  style: TextStyle(
                                    color: semantic.danger.foreground,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: 18),
                            FilledButton(
                              onPressed: loading ? null : _submit,
                              child: loading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _isRegistering
                                          ? 'Create Account'
                                          : 'Sign In',
                                    ),
                            ),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: loading
                                  ? null
                                  : () => setState(() {
                                        _isRegistering = !_isRegistering;
                                        _inlineError = '';
                                      }),
                              child: Text(
                                _isRegistering
                                    ? 'Already have an account? Sign in'
                                    : 'New to PPGS? Create an account',
                                style: TextStyle(
                                  color: semantic.blueTintFg,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Physical Plant & General Services • LCCB',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: semantic.mutedInk,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),
                      Text(
                        'La Consolacion College Bacolod',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: semantic.mutedInk,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Text(
      text,
      style: TextStyle(
        color: semantic.secondaryInk,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

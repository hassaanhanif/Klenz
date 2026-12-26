import 'package:flutter/material.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../state/klenz_app_state.dart';
import 'admin_panel_screen.dart';
import 'main_shell.dart';

Future<void> showServerConfigDialog(BuildContext context) async {
  final state = KlenzScope.of(context);
  final controller = TextEditingController(text: state.apiBaseUrl);
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: KlenzColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text('Backend Server URL', style: KlenzTheme.heading(20)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Android Emulator: http://10.0.2.2:8000/api/v1\nPhysical Phone: http://<YOUR_PC_IP>:8000/api/v1',
            style: KlenzTheme.body(12.5),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: 'http://10.0.2.2:8000/api/v1'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: KlenzColors.blue,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
          ),
          onPressed: () async {
            await state.setApiBaseUrl(controller.text);
            if (ctx.mounted) Navigator.pop(ctx);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

class _AuthBrandHeader extends StatelessWidget {
  const _AuthBrandHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: KlenzColors.blue,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(Icons.verified_user_rounded, color: KlenzColors.lime, size: 20),
            ),
            const SizedBox(width: 9),
            Text('KLENZ', style: KlenzTheme.heading(22)),
          ],
        ),
        KlenzCircleIconButton(
          icon: Icons.settings_ethernet_rounded,
          tooltip: 'Backend URL',
          onPressed: () => showServerConfigDialog(context),
        ),
      ],
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = KlenzScope.of(context);
    try {
      await state.login(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
      );
      if (!mounted) return;
      final isAdmin = state.currentUser?.isAdmin == true;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => isAdmin ? const AdminPanelScreen() : const MainShell(),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final raw = e.toString();
      final friendly = raw.toLowerCase().contains('cannot reach backend')
          ? 'Unable to connect to the server. Please check your internet connection and try again.'
          : raw;
      setState(() => _error = friendly);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KlenzColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _AuthBrandHeader(),
                const SizedBox(height: 36),
                Text('Welcome back', style: KlenzTheme.heading(30)),
                const SizedBox(height: 6),
                Text(
                  'Sign in to audit your health insurance claims.',
                  style: KlenzTheme.body(14.5),
                ),
                const SizedBox(height: 28),
                if (_error != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: KlenzColors.highBg,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      _error!,
                      style: KlenzTheme.body(13, color: KlenzColors.highText, weight: FontWeight.w500),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    hintText: 'Email address',
                    prefixIcon: Icon(Icons.email_outlined, color: KlenzColors.blue, size: 20),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Please enter your email address';
                    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
                    return ok ? null : 'Please enter a valid email address';
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _passCtrl,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    hintText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded, color: KlenzColors.blue, size: 20),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: KlenzColors.muted,
                        size: 20,
                      ),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Please enter your password';
                    return null;
                  },
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
                    ),
                    child: Text(
                      'Forgot password?',
                      style: KlenzTheme.body(13, color: KlenzColors.blue, weight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                KlenzButton(
                  label: 'Sign in',
                  variant: KlenzButtonVariant.blue,
                  trailingIcon: Icons.arrow_forward_rounded,
                  height: 56,
                  isLoading: _loading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text("Don't have an account? ", style: KlenzTheme.body(13.5)),
                    GestureDetector(
                      onTap: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (_) => const RegisterScreen()),
                      ),
                      child: Text(
                        'Create account',
                        style: KlenzTheme.body(13.5, color: KlenzColors.blue, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                // Dedicated Admin Panel entry button on the Sign In screen
                KlenzCard(
                  color: KlenzColors.ink,
                  showShadow: false,
                  radius: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AdminLoginScreen()),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: KlenzColors.lime,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.admin_panel_settings_outlined, color: KlenzColors.ink, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Admin panel',
                              style: KlenzTheme.body(14.5, color: Colors.white, weight: FontWeight.w700),
                            ),
                            Text(
                              'Sign in with administrator credentials',
                              style: KlenzTheme.body(12, color: Colors.white.withValues(alpha: 0.72)),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_rounded, color: KlenzColors.lime, size: 20),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = KlenzScope.of(context);
    try {
      await state.login(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
      );
      if (!mounted) return;
      if (state.currentUser?.isAdmin != true) {
        await state.logout();
        setState(() {
          _error = 'Access denied: this account does not have admin privileges.';
          _loading = false;
        });
        return;
      }
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AdminPanelScreen()),
        (route) => route.isFirst,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KlenzColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KlenzCircleIconButton(
                  icon: Icons.chevron_left_rounded,
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: KlenzColors.lime,
                    borderRadius: BorderRadius.circular(KlenzRadii.pill),
                  ),
                  child: Text(
                    'Restricted access',
                    style: KlenzTheme.body(11.5, color: KlenzColors.ink, weight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 14),
                Text('Admin sign in', style: KlenzTheme.heading(30)),
                const SizedBox(height: 6),
                Text(
                  'Secure login for KLENZ administrators only. Non-admin accounts are blocked.',
                  style: KlenzTheme.body(14),
                ),
                const SizedBox(height: 24),
                if (_error != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: KlenzColors.highBg,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      _error!,
                      style: KlenzTheme.body(13, color: KlenzColors.highText, weight: FontWeight.w500),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    hintText: 'Admin email',
                    prefixIcon: Icon(Icons.admin_panel_settings_outlined, color: KlenzColors.blue, size: 20),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Please enter your email address';
                    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
                    return ok ? null : 'Please enter a valid email address';
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _passCtrl,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    hintText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded, color: KlenzColors.blue, size: 20),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: KlenzColors.muted,
                        size: 20,
                      ),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Please enter your password';
                    return null;
                  },
                ),
                const SizedBox(height: 22),
                KlenzButton(
                  label: 'Open admin panel',
                  variant: KlenzButtonVariant.ink,
                  trailingIcon: Icons.arrow_forward_rounded,
                  height: 56,
                  isLoading: _loading,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _policyCtrl = TextEditingController();
  bool _termsAccepted = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _policyCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_termsAccepted) {
      setState(() => _error = 'Please accept the Terms & Conditions to continue.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await KlenzScope.of(context).register(
        fullName: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        password: _passCtrl.text,
        confirmPassword: _confirmCtrl.text,
        policyHolderId: _policyCtrl.text.trim(),
        termsAccepted: _termsAccepted,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MainShell()),
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KlenzColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _AuthBrandHeader(),
                const SizedBox(height: 28),
                Text('Create account', style: KlenzTheme.heading(30)),
                const SizedBox(height: 6),
                Text(
                  'Start making your claims reject-proof.',
                  style: KlenzTheme.body(14.5),
                ),
                const SizedBox(height: 22),
                if (_error != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: KlenzColors.highBg,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(_error!, style: KlenzTheme.body(13, color: KlenzColors.highText)),
                  ),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Full name',
                    prefixIcon: Icon(Icons.person_outline_rounded, color: KlenzColors.blue, size: 20),
                  ),
                  validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your full name' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    hintText: 'Email address',
                    prefixIcon: Icon(Icons.email_outlined, color: KlenzColors.blue, size: 20),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Please enter your email address';
                    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
                    return ok ? null : 'Please enter a valid email address';
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    hintText: 'Phone number (optional)',
                    prefixIcon: Icon(Icons.phone_outlined, color: KlenzColors.blue, size: 20),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    hintText: 'Password (8+ chars, letter & number)',
                    prefixIcon: Icon(Icons.lock_outline_rounded, color: KlenzColors.blue, size: 20),
                  ),
                  validator: (v) {
                    if (v == null || v.length < 8) return 'Minimum 8 characters';
                    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
                      return 'Include at least 1 letter and 1 number';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    hintText: 'Confirm password',
                    prefixIcon: Icon(Icons.lock_reset_rounded, color: KlenzColors.blue, size: 20),
                  ),
                  validator: (v) => v != _passCtrl.text ? 'Passwords do not match' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _policyCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Policy holder ID (optional)',
                    prefixIcon: Icon(Icons.shield_outlined, color: KlenzColors.blue, size: 20),
                  ),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: KlenzColors.blue,
                  value: _termsAccepted,
                  onChanged: (v) => setState(() => _termsAccepted = v ?? false),
                  title: Text(
                    'I agree to the KLENZ Terms & Conditions (pre-submission audit support only).',
                    style: KlenzTheme.body(12.5),
                  ),
                ),
                const SizedBox(height: 12),
                KlenzButton(
                  label: 'Create account',
                  variant: KlenzButtonVariant.blue,
                  trailingIcon: Icons.arrow_forward_rounded,
                  height: 56,
                  isLoading: _loading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Already have an account? ', style: KlenzTheme.body(13.5)),
                    GestureDetector(
                      onTap: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                      ),
                      child: Text(
                        'Sign in',
                        style: KlenzTheme.body(13.5, color: KlenzColors.blue, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  bool _loading = false;
  String? _message;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_emailCtrl.text.contains('@')) return;
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final msg = await KlenzScope.of(context).forgotPassword(_emailCtrl.text.trim());
      setState(() => _message = msg);
    } catch (e) {
      setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KlenzColors.bg,
      appBar: AppBar(title: const Text('Reset password')),
      body: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter your registered email address to request password reset instructions.',
              style: KlenzTheme.body(14.5),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                hintText: 'Email address',
                prefixIcon: Icon(Icons.email_outlined, color: KlenzColors.blue),
              ),
            ),
            const SizedBox(height: 20),
            KlenzButton(
              label: 'Send reset link',
              isLoading: _loading,
              onPressed: _submit,
            ),
            if (_message != null) ...[
              const SizedBox(height: 18),
              KlenzCard(
                color: KlenzColors.soft,
                showShadow: false,
                child: Text(_message!, style: KlenzTheme.body(13.5, color: KlenzColors.ink)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

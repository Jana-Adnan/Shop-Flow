// lib/screens/register_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../utils/constants.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey   = GlobalKey<FormState>();
  final _nameCtrl  = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl  = TextEditingController();
  String _role   = 'buyer';
  bool _obscure  = true;
  bool _loading  = false;
  String? _error;

  // The dispose function ensures that all TextEditingControllers are properly closed 
  // when the widget is removed from the tree to prevent memory leaks.
  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  // The _register function handles the user registration flow.
  // 1. It validates the form input using the GlobalKey.
  // 2. It calls the ApiService's register method to create an account in Firebase and sub-systems.
  // 3. It automatically performs a login after successful registration to establish the session.
  // 4. It navigates to the Home screen and clears the navigation stack.
  // PURPOSE: To onboard new users into the ShopFlow ecosystem with a specific role.
  // This part needs to be fixed because it is performing two separate network calls (register then login) 
  // without a single transaction context, which might leave the user registered but not logged in if the second call fails.
  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _error = null; });
    try {
      // 1. Register the account
      await context.read<ApiService>().register(
            email:       _emailCtrl.text,
            password:    _passCtrl.text,
            displayName: _nameCtrl.text,
            role:        _role,
          );
      
      // 2. Log in automatically after registration
      await context.read<ApiService>().login(
        email: _emailCtrl.text,
        password: _passCtrl.text,
      );

      // 3. Navigate to home
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
      }
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = "An unexpected error occurred. Please try again.");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // The build method renders the registration form, including role selection and input validation.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person_outlined),
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Name required' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Email required';
                    if (!v.contains('@')) return 'Enter a valid email';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passCtrl,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Password (min 6 chars)',
                    prefixIcon: const Icon(Icons.lock_outlined),
                    suffixIcon: IconButton(
                      icon: Icon(_obscure
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined),
                      onPressed: () =>
                          setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Password required';
                    if (v.length < 6) return 'At least 6 characters';
                    return null;
                  },
                ),
                const SizedBox(height: 24),
                const Text('Account type',
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: AppConstants.kPrimary)),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _RoleTile(
                    label: 'Buyer',
                    subtitle: 'Browse & purchase',
                    icon: Icons.shopping_cart_outlined,
                    selected: _role == 'buyer',
                    onTap: () => setState(() => _role = 'buyer'),
                  )),
                  const SizedBox(width: 12),
                  Expanded(child: _RoleTile(
                    label: 'Seller',
                    subtitle: 'List & manage products',
                    icon: Icons.store_outlined,
                    selected: _role == 'seller',
                    onTap: () => setState(() => _role = 'seller'),
                  )),
                ]),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  _ErrorBox(message: _error!),
                ],
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _loading ? null : _register,
                  child: _loading
                      ? const SizedBox(height: 20, width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('Create Account'),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Already have an account?',
                        style: TextStyle(color: Colors.grey[600])),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Sign In'),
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

// Custom widget for a selectable role card (Buyer vs Seller).
// It changes its appearance based on the 'selected' boolean.
class _RoleTile extends StatelessWidget {
  final String label, subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _RoleTile({required this.label, required this.subtitle,
      required this.icon, required this.selected, required this.onTap});

  // The build method for the role card.
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? AppConstants.kPrimary : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppConstants.kPrimary : Colors.grey.shade300,
            width: 2,
          ),
        ),
        child: Column(children: [
          Icon(icon, size: 28,
              color: selected ? Colors.white : Colors.grey[600]),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(
              fontWeight: FontWeight.bold,
              color: selected ? Colors.white : AppConstants.kPrimary)),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(fontSize: 11,
              color: selected ? Colors.white70 : Colors.grey[500]),
              textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

// Simple widget to display error messages in a styled red box.
class _ErrorBox extends StatelessWidget {
  final String message;
  const _ErrorBox({required this.message});
  
  // Renders the error message with a red background and border.
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Text(message, style: TextStyle(color: Colors.red.shade700)),
    );
  }
}

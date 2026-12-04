import 'package:flutter/material.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:helpdesk_app/config/api_config.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  // Palet Warna
  static const Color mintGreen = Color(0xFF48CEA4);
  static const Color errorRed = Color(0xFFFF5252);

  // Controller untuk membaca inputan teks
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  // Variabel State
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isMismatch = false;

  @override
  void initState() {
    super.initState();
    // Memantau setiap perubahan teks pada kolom password
    _passwordController.addListener(_checkPasswordMatch);
    _confirmPasswordController.addListener(_checkPasswordMatch);
  }

  void _checkPasswordMatch() {
    final pass = _passwordController.text;
    final confirm = _confirmPasswordController.text;

    // Munculkan error HANYA jika kolom confirm sudah diisi dan isinya tidak sama
    if (confirm.isNotEmpty && pass != confirm) {
      if (!_isMismatch) setState(() => _isMismatch = true);
    } else {
      if (_isMismatch) setState(() => _isMismatch = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Tombol Back
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Icon(Icons.arrow_back, color: colorScheme.onSurface),
              ),
              const SizedBox(height: 32),

              // 2. Header
              Text(
                'Register Account',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Request access to Corporate IT Support.',
                style: TextStyle(
                  fontSize: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 40),

              // 3. Form Inputs
              _buildTextField(
                hint: 'Full Name',
                icon: Icons.person_outline,
                controller: _nameController,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                hint: 'Corporate Email',
                icon: Icons.email_outlined,
                controller: _emailController,
              ),
              const SizedBox(height: 16),

              // Kolom Password Pertama
              _buildPasswordField(
                hint: 'Password',
                controller: _passwordController,
                isObscured: _obscurePassword,
                onToggleVisibility: () {
                  setState(() {
                    _obscurePassword = !_obscurePassword;
                  });
                },
              ),
              const SizedBox(height: 16),

              // Kolom Confirm Password (Dinamis)
              _buildConfirmPasswordField(),

              const SizedBox(height: 40),

              // 4. Tombol Register
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    // 1. Validasi Input Kosong & Password Match
                    if (_isMismatch) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Tolong perbaiki password Anda'),
                        ),
                      );
                      return;
                    }

                    final name = _nameController.text.trim();
                    final email = _emailController.text.trim();
                    final password = _passwordController.text;

                    if (name.isEmpty || email.isEmpty || password.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Semua kolom harus diisi!'),
                        ),
                      );
                      return;
                    }

                    // 2. Tampilkan indikator loading (Opsional tapi bagus untuk UX)
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Sedang mendaftarkan akun...'),
                      ),
                    );

                    // 3. Panggil API Backend Spring Boot
                    final url = Uri.parse(
                      '${ApiConfig.baseUrl}/api/auth/register',
                    );

                    try {
                      final response = await http.post(
                        url,
                        headers: {'Content-Type': 'application/json'},
                        body: jsonEncode({
                          'name': name,
                          'email': email,
                          'password': password,
                        }),
                      );

                      if (response.statusCode == 200) {
                        // Sukses masuk database
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Registrasi Berhasil! Silakan Sign In.',
                              ),
                              backgroundColor: mintGreen,
                            ),
                          );
                          Navigator.pop(context); // Kembali ke Login
                        }
                      } else {
                        // Gagal (misal: Email sudah terdaftar)
                        final data = jsonDecode(response.body);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                data['message'] ?? 'Registrasi gagal',
                              ),
                              backgroundColor: errorRed,
                            ),
                          );
                        }
                      }
                    } catch (e) {
                      // Error jaringan / Server mati
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Error jaringan: Tidak dapat terhubung ke server.',
                            ),
                            backgroundColor: errorRed,
                          ),
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: mintGreen,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Sign Up ->',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // 5. Footer
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Already have an account? ',
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(context), // Kembali ke Login
                    child: const Text(
                      'Sign In',
                      style: TextStyle(
                        color: mintGreen,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Widget Bantuan ---

  Widget _buildTextField({
    required String hint,
    required IconData icon,
    required TextEditingController controller,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return TextField(
      controller: controller,
      style: TextStyle(color: colorScheme.onSurface),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: colorScheme.onSurfaceVariant),
        prefixIcon: Icon(icon, color: colorScheme.onSurfaceVariant),
        filled: true,
        fillColor: theme.cardColor,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: mintGreen),
        ),
      ),
    );
  }

  Widget _buildPasswordField({
    required String hint,
    required TextEditingController controller,
    required bool isObscured,
    required VoidCallback onToggleVisibility,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return TextField(
      controller: controller,
      obscureText: isObscured,
      style: TextStyle(color: colorScheme.onSurface),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: colorScheme.onSurfaceVariant),
        prefixIcon: Icon(
          Icons.lock_outline,
          color: colorScheme.onSurfaceVariant,
        ),
        suffixIcon: IconButton(
          icon: Icon(
            isObscured
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            color: colorScheme.onSurfaceVariant,
          ),
          onPressed: onToggleVisibility,
        ),
        filled: true,
        fillColor: theme.cardColor,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: mintGreen),
        ),
      ),
    );
  }

  Widget _buildConfirmPasswordField() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _confirmPasswordController,
          obscureText: _obscureConfirmPassword,
          style: TextStyle(
            color: _isMismatch ? errorRed : colorScheme.onSurface,
          ),
          decoration: InputDecoration(
            hintText: 'Confirm Password',
            hintStyle: TextStyle(
              color: _isMismatch
                  ? errorRed.withValues(alpha: 0.6)
                  : colorScheme.onSurfaceVariant,
            ),
            prefixIcon: Icon(
              Icons.lock_outline,
              color: _isMismatch ? errorRed : colorScheme.onSurfaceVariant,
            ),
            suffixIcon: IconButton(
              icon: Icon(
                _obscureConfirmPassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: _isMismatch ? errorRed : colorScheme.onSurfaceVariant,
              ),
              onPressed: () {
                setState(() {
                  _obscureConfirmPassword = !_obscureConfirmPassword;
                });
              },
            ),
            filled: true,
            fillColor: _isMismatch
                ? errorRed.withValues(alpha: 0.08)
                : theme.cardColor,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: _isMismatch ? errorRed : colorScheme.outline,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: _isMismatch ? errorRed : mintGreen),
            ),
          ),
        ),
        // Pesan Error akan muncul HANYA jika _isMismatch bernilai true
        if (_isMismatch)
          Padding(
            padding: const EdgeInsets.only(top: 8.0, left: 4.0),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: errorRed,
                  size: 16,
                ),
                const SizedBox(width: 4),
                const Text(
                  'ERROR: Passwords do not match!',
                  style: TextStyle(color: errorRed, fontSize: 12),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

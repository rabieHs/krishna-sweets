import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/contact_info.dart';
import '../../../shared/services/contact_info_service.dart';
import 'admin_guard.dart';

class AdminContactInfoScreen extends ConsumerStatefulWidget {
  const AdminContactInfoScreen({super.key});

  @override
  ConsumerState<AdminContactInfoScreen> createState() =>
      _AdminContactInfoScreenState();
}

class _AdminContactInfoScreenState
    extends ConsumerState<AdminContactInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final List<TextEditingController> _phones = [];
  bool _busy = false;
  bool _seeded = false;

  @override
  void dispose() {
    _email.dispose();
    for (final c in _phones) {
      c.dispose();
    }
    super.dispose();
  }

  void _seedFrom(ContactInfo info) {
    if (_seeded) return;
    _seeded = true;
    _email.text = info.email;
    _phones.clear();
    if (info.phones.isEmpty) {
      _phones.add(TextEditingController());
    } else {
      for (final p in info.phones) {
        _phones.add(TextEditingController(text: p));
      }
    }
  }

  void _addPhone() {
    setState(() => _phones.add(TextEditingController()));
  }

  void _removePhone(int i) {
    setState(() {
      _phones[i].dispose();
      _phones.removeAt(i);
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final info = ContactInfo(
        email: _email.text.trim(),
        phones: _phones
            .map((c) => c.text.trim())
            .where((p) => p.isNotEmpty)
            .toList(),
      );
      await ref.read(contactInfoServiceProvider).save(info);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Contact info updated')),
        );
      }
    } catch (e, s) {
      AppLogger.error('admin.saveContactInfo', error: e, stack: s);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(contactInfoStreamProvider);

    return AdminGuard(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Contact info')),
        body: async.when(
          loading: () => const Center(
              child: CircularProgressIndicator(strokeWidth: 2)),
          error: (e, _) => Center(child: Text('$e')),
          data: (info) {
            _seedFrom(info);
            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(Sp.md),
                children: [
                  Container(
                    padding: const EdgeInsets.all(Sp.md),
                    decoration: BoxDecoration(
                      color: AppColors.goldPale,
                      borderRadius: BorderRadius.circular(Rd.md),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline_rounded,
                            size: 18, color: AppColors.goldDark),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'These details are shown publicly on the Contact screen. '
                            'Address and hours stay fixed.',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.goldDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Sp.lg),

                  Text('Email address', style: AppTextStyles.titleMd),
                  const SizedBox(height: Sp.xs),
                  Text(
                    'Used as the destination for the contact form.',
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: Sp.sm),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      hintText: 'info@example.com',
                      prefixIcon: Icon(Icons.email_outlined, size: 20),
                    ),
                    validator: (v) {
                      final s = v?.trim() ?? '';
                      if (s.isEmpty) return 'Required';
                      if (!s.contains('@') || !s.contains('.')) {
                        return 'Enter a valid email';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: Sp.lg),

                  Row(
                    children: [
                      Text('Phone numbers', style: AppTextStyles.titleMd),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: _busy ? null : _addPhone,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add'),
                      ),
                    ],
                  ),
                  Text(
                    'French numbers are auto-converted to international format on tap.',
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: Sp.sm),

                  for (var i = 0; i < _phones.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _phones[i],
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                hintText: '06 12 34 56 78',
                                prefixIcon:
                                    const Icon(Icons.phone_outlined, size: 20),
                                labelText: 'Phone ${i + 1}',
                              ),
                            ),
                          ),
                          if (_phones.length > 1)
                            IconButton(
                              onPressed:
                                  _busy ? null : () => _removePhone(i),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.error,
                              ),
                            ),
                        ],
                      ),
                    ),

                  const SizedBox(height: Sp.lg),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _busy ? null : _save,
                      icon: _busy
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.save_rounded, size: 18),
                      label: const Text('Save changes'),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/address.dart';
import '../../../shared/services/address_service.dart';
import '../../../shared/services/geocoding_service.dart';

class AddressEditScreen extends ConsumerStatefulWidget {
  const AddressEditScreen({super.key, this.initial});
  final DeliveryAddress? initial;

  @override
  ConsumerState<AddressEditScreen> createState() => _State();
}

class _State extends ConsumerState<AddressEditScreen> {
  final _form = GlobalKey<FormState>();
  late final _label =
      TextEditingController(text: widget.initial?.label ?? '');
  late final _name =
      TextEditingController(text: widget.initial?.fullName ?? '');
  late final _phone =
      TextEditingController(text: widget.initial?.phone ?? '');
  late final _street =
      TextEditingController(text: widget.initial?.street ?? '');
  late final _city =
      TextEditingController(text: widget.initial?.city ?? 'Paris');
  late final _postal =
      TextEditingController(text: widget.initial?.postalCode ?? '');
  late bool _isDefault = widget.initial?.isDefault ?? false;

  /// Coords picked from a BAN suggestion. When set, save() skips the
  /// fallback geocoding step entirely. Cleared if the user edits the
  /// street field after picking a suggestion (since they may have changed
  /// it to something we no longer have coords for).
  GeoCoords? _pickedCoords;

  // ─── Autocomplete state ───────────────────────────────────────────────
  Timer? _debounce;
  List<AddressSuggestion> _suggestions = const [];
  bool _suggesting = false;
  bool _suppressSearch = false;
  final _streetFocus = FocusNode();

  bool _busy = false;
  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    _street.addListener(_onStreetChanged);
    // Initial coords (when editing) — preserve them unless the street
    // field is touched.
    if (widget.initial?.lat != null && widget.initial?.lng != null) {
      _pickedCoords = GeoCoords(
        widget.initial!.lat!,
        widget.initial!.lng!,
      );
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _street.removeListener(_onStreetChanged);
    _streetFocus.dispose();
    _label.dispose();
    _name.dispose();
    _phone.dispose();
    _street.dispose();
    _city.dispose();
    _postal.dispose();
    super.dispose();
  }

  void _onStreetChanged() {
    if (_suppressSearch) return;
    // User typed something different from the picked suggestion — drop
    // the cached coords so save() falls back to geocoding the new text.
    _pickedCoords = null;

    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _runSuggest);
  }

  Future<void> _runSuggest() async {
    final q = _street.text.trim();
    if (q.length < 3) {
      if (_suggestions.isNotEmpty) {
        setState(() => _suggestions = const []);
      }
      return;
    }
    setState(() => _suggesting = true);
    final results = await ref.read(geocodingServiceProvider).suggest(q);
    if (!mounted) return;
    setState(() {
      _suggestions = results;
      _suggesting = false;
    });
  }

  void _pickSuggestion(AddressSuggestion s) {
    // Auto-fill all three fields from the suggestion. Suppress the
    // listener so we don't immediately re-trigger a search on the
    // programmatic write.
    _suppressSearch = true;
    _street.text = s.street;
    _postal.text = s.postcode;
    _city.text = s.city;
    _suppressSearch = false;
    _pickedCoords = s.coords;
    setState(() => _suggestions = const []);
    FocusScope.of(context).unfocus();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);

    final street = _street.text.trim();
    final city = _city.text.trim();
    final postal = _postal.text.trim();

    // If the user picked a BAN suggestion, we already have coords. Skip
    // the geocode round-trip and save directly. Otherwise fall back to
    // the resolve() path.
    GeoCoords? coords = _pickedCoords;
    coords ??= await ref.read(geocodingServiceProvider).resolve(
          street: street,
          city: city,
          postalCode: postal,
        );

    final addr = DeliveryAddress(
      id: widget.initial?.id ?? '',
      label: _label.text.trim(),
      fullName: _name.text.trim(),
      phone: _phone.text.trim(),
      street: street,
      city: city,
      postalCode: postal,
      isDefault: _isDefault,
      lat: coords?.lat,
      lng: coords?.lng,
    );
    try {
      if (_isEdit) {
        await ref.read(addressServiceProvider).update(addr);
      } else {
        await ref.read(addressServiceProvider).add(addr);
      }
      if (mounted) {
        if (coords == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Address saved, but we could not locate it on the map. '
                'Delivery may be unavailable for this address — try picking '
                'a suggestion next time.',
              ),
            ),
          );
        }
        context.pop();
      }
    } catch (e, s) {
      AppLogger.error(
        _isEdit ? 'address.update' : 'address.add',
        error: e,
        stack: s,
        context: {'addressId': addr.id, 'city': addr.city},
      );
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
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit address' : 'Add address'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _field(_label, 'Label (Home, Work…)', required: false),
            _field(_name, 'Full name'),
            _field(_phone, 'Phone', keyboard: TextInputType.phone),

            // Street + autocomplete dropdown.
            _streetField(),

            _field(_postal, 'Postal code'),
            _field(_city, 'City'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Set as default'),
              value: _isDefault,
              onChanged: (v) => setState(() => _isDefault = v),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(_isEdit ? 'Save' : 'Add'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _streetField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _street,
            focusNode: _streetFocus,
            decoration: InputDecoration(
              labelText: 'Street',
              hintText: 'Start typing — we will suggest French addresses',
              suffixIcon: _suggesting
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        height: 16,
                        width: 16,
                        child:
                            CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : (_pickedCoords != null
                      ? const Icon(Icons.check_rounded,
                          color: AppColors.success)
                      : null),
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Required' : null,
          ),
          if (_suggestions.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(Rd.sm),
                boxShadow: AppShadows.card,
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                children: [
                  for (final s in _suggestions)
                    InkWell(
                      onTap: () => _pickSuggestion(s),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        child: Row(
                          children: [
                            const Icon(Icons.place_outlined,
                                size: 18, color: AppColors.goldDark),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                s.label,
                                style: AppTextStyles.body,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController c,
    String label, {
    TextInputType? keyboard,
    bool required = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: label),
        validator: (v) {
          if (!required) return null;
          if (v == null || v.trim().isEmpty) return 'Required';
          return null;
        },
      ),
    );
  }
}

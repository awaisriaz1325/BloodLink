import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/core/config/medical_config.dart';
import 'package:bloodlink/core/format/date_format.dart';
import 'package:bloodlink/features/profile/data/firestore_profile_repository.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/profile_validators.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:bloodlink/features/profile/presentation/blood_group_chips.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:bloodlink/features/card_scan/presentation/card_scan_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Setup step 2: name, phone and, for donors, blood details.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({required this.role, this.initial, super.key});

  final UserRole role;

  /// Set when editing an existing profile instead of finishing setup.
  final UserProfile? initial;

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  final _phone = TextEditingController();
  BloodGroup? _bloodGroup;
  DateTime? _lastDonation;
  bool _available = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authStateProvider).value;
    final initial = widget.initial;
    _name = TextEditingController(
      text: initial?.displayName ?? user?.displayName ?? '',
    );
    if (initial != null) {
      _bloodGroup = initial.bloodGroup;
      _lastDonation = initial.lastDonationAt;
      _available = initial.available;
      ref.read(profileRepositoryProvider).readPhone(initial.uid).then((phone) {
        if (mounted && phone != null && _phone.text.isEmpty) {
          _phone.text = ProfileValidators.displayPhone(phone);
        }
      }, onError: (Object _) {});
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _lastDonation ?? now,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
      helpText: 'Last donation date',
    );
    if (picked != null) setState(() => _lastDonation = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    // Belt and braces: never save a donor without a blood group.
    if (widget.role.includesDonor && _bloodGroup == null) return;
    final user = ref.read(authStateProvider).value;
    if (user == null) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(profileRepositoryProvider)
          .saveProfile(
            UserProfile(
              uid: user.uid,
              displayName: _name.text.trim(),
              role: widget.role,
              bloodGroup: _bloodGroup,
              available: _available,
              lastDonationAt: _lastDonation,
              donationCount: widget.initial?.donationCount ?? 0,
              criticalCount: widget.initial?.criticalCount ?? 0,
              isAdmin: widget.initial?.isAdmin ?? false,
            ),
            phone: ProfileValidators.normalisePhone(_phone.text)!,
            email: user.email,
          );
      // In setup, the router moves to home once the profile streams back.
      if (widget.initial != null && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Profile saved.')));
        if (context.canPop()) context.pop();
      }
    } on FirebaseException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.code == 'permission-denied'
                ? 'The server refused the save. Security rules may not be '
                      'published yet.'
                : 'Could not save your profile. Check your connection and '
                      'try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  final _groupField = GlobalKey<FormFieldState<BloodGroup>>();

  /// Reads the group off a donor card; fills it only if the user agrees.
  Future<void> _scanCard() async {
    final read = await ref.read(cardScanLauncherProvider)(context);
    if (read == null || !mounted) return;
    final use = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('We read ${read.label}. Use it?'),
        content: const Text('Check it against your card first.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Use it'),
          ),
        ],
      ),
    );
    if (use != true || !mounted) return;
    setState(() => _bloodGroup = read);
    _groupField.currentState?.didChange(read);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final donor = widget.role.includesDonor;

    return Scaffold(
      appBar: widget.initial != null
          ? AppBar(title: const Text('Edit profile'))
          : AppBar(
              leading: BackButton(
                onPressed: () => context.go(AppRoutes.setupRole),
              ),
              title: const Text('Step 2 of 2'),
            ),
      body: SafeArea(
        // A Column (not a lazy ListView) so every field is built and
        // Form.validate() checks all of them, even ones scrolled off-screen.
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Your profile', style: theme.textTheme.headlineSmall),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: 'Full name',
                    border: OutlineInputBorder(),
                  ),
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: ProfileValidators.name,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _phone,
                  decoration: const InputDecoration(
                    labelText: 'Mobile number',
                    hintText: '0300 1234567',
                    helperText:
                        'Private. Shared only after you and the other person '
                        'both agree.',
                    helperMaxLines: 2,
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  validator: ProfileValidators.phone,
                ),
                if (donor) ...[
                  const SizedBox(height: 24),
                  FormField<BloodGroup>(
                    key: _groupField,
                    initialValue: widget.initial?.bloodGroup,
                    validator: (value) =>
                        value == null ? 'Choose your blood group' : null,
                    builder: (field) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Blood group', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        BloodGroupChips(
                          selected: _bloodGroup,
                          onSelected: (group) {
                            setState(() => _bloodGroup = group);
                            field.didChange(group);
                          },
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _scanCard,
                          icon: const Icon(Icons.document_scanner_outlined),
                          label: const Text('Scan donor card'),
                        ),
                        if (field.hasError)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              field.errorText!,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event),
                    title: const Text('Last donation'),
                    subtitle: Text(
                      _lastDonation == null
                          ? 'Never, or not sure'
                          : formatDate(_lastDonation!),
                    ),
                    trailing: _lastDonation == null
                        ? null
                        : IconButton(
                            tooltip: 'Clear date',
                            icon: const Icon(Icons.clear),
                            onPressed: () =>
                                setState(() => _lastDonation = null),
                          ),
                    onTap: _pickDate,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Available to donate'),
                    subtitle: const Text('You can turn this off any time.'),
                    value: _available,
                    onChanged: (value) => setState(() => _available = value),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(MedicalConfig.eligibilityDisclaimer),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 32),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(widget.initial != null ? 'Save' : 'Finish'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../data/user_profile.dart';
import '../data/user_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/pb_widgets.dart';

/// Read-only profile summary shown in the Profile tab.
///
/// Tapping a preference opens the existing edit form, so the profile data and
/// Firestore behaviour are unchanged.
class ProfileOverviewScreen extends StatelessWidget {
  const ProfileOverviewScreen({
    super.key,
    required this.userId,
    required this.email,
    required this.userRepository,
    this.onSignOut,
  });

  final String userId;
  final String email;
  final UserRepository userRepository;
  final VoidCallback? onSignOut;

  Future<void> _edit(BuildContext context, UserProfile? profile) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ProfileScreen(
          userId: userId,
          email: profile?.email.isNotEmpty == true ? profile!.email : email,
          userRepository: userRepository,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: StreamBuilder<UserProfile?>(
        stream: userRepository.watchProfile(userId),
        builder: (context, snapshot) {
          final profile = snapshot.data;
          final displayName = _displayName(profile);
          final emailAddress = profile?.email.isNotEmpty == true
              ? profile!.email
              : email;
          final diet = dietaryPreferenceLabel(
            profile?.dietaryPreference ?? DietaryPreference.none,
          );
          final allergens =
              (profile?.allergens ?? const <String>{})
                  .map(allergenLabel)
                  .toList()
                ..sort();
          return PbScrollBody(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            children: [
              Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: const BoxDecoration(
                      color: AppColors.primarySoft,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const PbGhostMark(size: 36),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: AppText.pageTitle.copyWith(fontSize: 22),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          emailAddress,
                          style: AppText.muted,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              const PbSectionHeader(label: 'Preferences'),
              const SizedBox(height: 4),
              const PbDivider(),
              _ProfileRow(
                label: 'Dietary preference',
                value: diet,
                onTap: () => _edit(context, profile),
              ),
              const PbDivider(),
              _ProfileRow(
                label: 'Allergens to avoid',
                value: allergens.isEmpty
                    ? 'None selected'
                    : allergens.join(', '),
                onTap: () => _edit(context, profile),
              ),
              const SizedBox(height: 24),
              const PbSectionHeader(label: 'Account'),
              const SizedBox(height: 4),
              const PbDivider(),
              _ProfileRow(
                label: 'Display name',
                value: (profile?.displayName.trim().isEmpty ?? true)
                    ? 'Not set'
                    : profile!.displayName.trim(),
                onTap: () => _edit(context, profile),
              ),
              const PbDivider(),
              _ProfileRow(label: 'Email', value: emailAddress),
              const SizedBox(height: 28),
              PbSecondaryButton(
                label: 'Log out',
                icon: Icons.logout_rounded,
                onPressed: onSignOut,
              ),
              const SizedBox(height: 14),
              Text(
                'Preferences personalise food ideas. They are not medical '
                'advice.',
                textAlign: TextAlign.center,
                style: AppText.small,
              ),
            ],
          );
        },
      ),
    );
  }

  String _displayName(UserProfile? profile) {
    final name = profile?.displayName.trim() ?? '';
    if (name.isNotEmpty) return name;
    final address = profile?.email.isNotEmpty == true ? profile!.email : email;
    if (address.contains('@')) return address.split('@').first;
    return 'Your profile';
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: Row(
          children: [
            Expanded(child: Text(label, style: AppText.cardTitle)),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: AppText.muted,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.faint,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The editable profile form. Kept as a separate page so the Profile tab can
/// present a calm summary while all existing editing behaviour is preserved.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.userId,
    required this.email,
    required this.userRepository,
  });

  final String userId;
  final String email;
  final UserRepository userRepository;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _displayNameController = TextEditingController();
  DietaryPreference _dietaryPreference = DietaryPreference.none;
  Set<String> _allergens = <String>{};
  String _email = '';
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _email = widget.email;
    _loadProfile();
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final profile = await widget.userRepository.fetchProfile(widget.userId);
      if (!mounted) return;
      setState(() {
        if (profile != null) {
          _email = profile.email.isEmpty ? widget.email : profile.email;
          _displayNameController.text = profile.displayName;
          _dietaryPreference = profile.dietaryPreference;
          _allergens = <String>{...profile.allergens};
        }
      });
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _error = 'Unable to load your profile: $error');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveProfile() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await widget.userRepository.updateProfile(
        uid: widget.userId,
        displayName: _displayNameController.text,
        dietaryPreference: _dietaryPreference,
        allergens: _allergens,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile saved.')));
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _error = 'Unable to save your profile: $error');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return PbPageScaffold(
      title: 'Edit profile',
      subtitle: 'Set a display name and food preferences.',
      onRefresh: _loadProfile,
      children: [
        PbSurface(
          color: AppColors.primarySoft,
          borderColor: AppColors.primarySoft,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(Icons.mail_outline_rounded, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _email.isEmpty ? 'Signed in' : _email,
                      style: AppText.cardTitle,
                    ),
                    const SizedBox(height: 2),
                    Text('Email address', style: AppText.small),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          PbMessageCard(message: _error!, isError: true),
        ],
        const SizedBox(height: 18),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('profile-display-name'),
                controller: _displayNameController,
                decoration: const InputDecoration(
                  labelText: 'Display name',
                  helperText: 'Optional. Up to 60 characters.',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
                validator: (value) => (value ?? '').trim().length > 60
                    ? 'Use 60 characters or fewer.'
                    : null,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<DietaryPreference>(
                key: const Key('profile-diet'),
                initialValue: _dietaryPreference,
                decoration: const InputDecoration(
                  labelText: 'Dietary preference',
                  border: OutlineInputBorder(),
                ),
                items: DietaryPreference.values
                    .map(
                      (preference) => DropdownMenuItem(
                        value: preference,
                        child: Text(dietaryPreferenceLabel(preference)),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _dietaryPreference = value);
                  }
                },
              ),
              const SizedBox(height: 22),
              const Text('Allergens to avoid', style: AppText.sectionTitle),
              const SizedBox(height: 4),
              Text(
                'Food ideas that list one of these allergens are hidden. '
                'Always check ingredients and labels yourself.',
                style: AppText.small,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final allergen in allergenOptions)
                    PbFilterChip(
                      chipKey: Key('profile-allergen-$allergen'),
                      label: allergenLabel(allergen),
                      selected: _allergens.contains(allergen),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _allergens.add(allergen);
                          } else {
                            _allergens.remove(allergen);
                          }
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  key: const Key('profile-save'),
                  onPressed: _isSaving ? null : _saveProfile,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined, size: 18),
                  label: Text(_isSaving ? 'Saving…' : 'Save profile'),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Preferences are used only to personalise food ideas in this '
                'app. They are not medical advice.',
                style: AppText.small,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

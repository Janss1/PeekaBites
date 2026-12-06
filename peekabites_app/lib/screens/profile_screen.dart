import 'package:material_ui/material_ui.dart';

import '../data/user_profile.dart';
import '../data/user_repository.dart';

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
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: _loadProfile,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Your profile',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Set a display name and food preferences. Preferences filter the '
            'food ideas shown in the app.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.mail_outline),
              title: Text(_email.isEmpty ? 'Signed in' : _email),
              subtitle: const Text('Email address'),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            _ProfileMessage(message: _error!, isError: true),
          ],
          const SizedBox(height: 16),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                const SizedBox(height: 12),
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
                const SizedBox(height: 20),
                Text(
                  'Allergens to avoid',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Food ideas that list one of these allergens are hidden. '
                  'Always check ingredients and labels yourself.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final allergen in allergenOptions)
                      FilterChip(
                        key: Key('profile-allergen-$allergen'),
                        label: Text(allergenLabel(allergen)),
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
                const SizedBox(height: 20),
                FilledButton.icon(
                  key: const Key('profile-save'),
                  onPressed: _isSaving ? null : _saveProfile,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_isSaving ? 'Saving…' : 'Save profile'),
                ),
                const SizedBox(height: 12),
                Text(
                  'Preferences are used only to personalise food ideas in this '
                  'app. They are not medical advice.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileMessage extends StatelessWidget {
  const _ProfileMessage({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: isError
          ? Theme.of(context).colorScheme.errorContainer
          : Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(message),
  );
}

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text.dart';
import '../../../core/state/user_state.dart';
import '../models/profile_model.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.args});

  final ProfileScreenArgs args;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late AmityProfile _profile;
  late final TextEditingController _nameController;
  late final TextEditingController _branchController;
  late final TextEditingController _yearController;
  late final TextEditingController _bioController;
  late final TextEditingController _photoController;
  late final TextEditingController _interestsController;

  bool get _isEditable => widget.args.isEditable;

  @override
  void initState() {
    super.initState();
    _profile = widget.args.profile;
    _nameController = TextEditingController(text: _profile.name);
    _branchController = TextEditingController(text: _profile.branch);
    _yearController = TextEditingController(text: _profile.year);
    _bioController = TextEditingController(text: _profile.bio);
    _photoController = TextEditingController(text: _profile.imageUrl);
    _interestsController =
        TextEditingController(text: _profile.interests.join(', '));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _branchController.dispose();
    _yearController.dispose();
    _bioController.dispose();
    _photoController.dispose();
    _interestsController.dispose();
    super.dispose();
  }

  void _saveProfile() {
    final updated = _profile.copyWith(
      name: _nameController.text.trim(),
      branch: _branchController.text.trim(),
      year: _yearController.text.trim(),
      bio: _bioController.text.trim(),
      imageUrl: _photoController.text.trim().isEmpty
          ? _profile.imageUrl
          : _photoController.text.trim(),
      interests: _interestsController.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      isSelf: true,
    );
    updateUserProfile(updated);
    setState(() {
      _profile = updated;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile updated')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resolved = _profile;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.args.isSelf ? 'My Profile' : AppText.profile),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding:
              const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        resolved.imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: AppColors.surface,
                          alignment: Alignment.center,
                          child: const Icon(Icons.person, size: 48),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withOpacity(0.1),
                              Colors.black.withOpacity(0.6),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              resolved.name,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${resolved.branch} • ${resolved.year}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.white.withOpacity(0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (_isEditable)
                _EditableForm(
                  nameController: _nameController,
                  branchController: _branchController,
                  yearController: _yearController,
                  bioController: _bioController,
                  photoController: _photoController,
                  interestsController: _interestsController,
                  onSave: _saveProfile,
                )
              else
                _ReadOnlyDetails(profile: resolved),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditableForm extends StatelessWidget {
  const _EditableForm({
    required this.nameController,
    required this.branchController,
    required this.yearController,
    required this.bioController,
    required this.photoController,
    required this.interestsController,
    required this.onSave,
  });

  final TextEditingController nameController;
  final TextEditingController branchController;
  final TextEditingController yearController;
  final TextEditingController bioController;
  final TextEditingController photoController;
  final TextEditingController interestsController;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Your details',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: nameController,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: branchController,
          decoration: const InputDecoration(labelText: 'Branch'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: yearController,
          decoration: const InputDecoration(labelText: 'Year'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: bioController,
          minLines: 3,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Bio',
            hintText: 'Share a short intro',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: interestsController,
          decoration: const InputDecoration(
            labelText: 'Interests (comma separated)',
            hintText: 'e.g. Music, Startups, Sports',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: photoController,
          decoration: const InputDecoration(
            labelText: 'Photo URL (optional)',
            hintText: 'Paste an image link or leave for placeholder',
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'No uploads in Phase‑1. Use a link or keep the placeholder.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: onSave,
          child: const Text(AppText.save),
        ),
      ],
    );
  }
}

class _ReadOnlyDetails extends StatelessWidget {
  const _ReadOnlyDetails({required this.profile});

  final AmityProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'About',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            profile.bio,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
        if (profile.interests.isNotEmpty) ...[
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: profile.interests
                  .map(
                    (item) => Chip(
                      label: Text(item),
                      backgroundColor: AppColors.surface,
                      side: BorderSide(color: AppColors.border),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
        const SizedBox(height: 24),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ProfileRow(
                label: 'Branch',
                value: profile.branch,
              ),
              const SizedBox(height: 12),
              _ProfileRow(
                label: 'Year',
                value: profile.year,
              ),
              const SizedBox(height: 12),
              const _ProfileRow(
                label: 'College',
                value: 'Amity University',
              ),
              const SizedBox(height: 12),
              const _ProfileRow(
                label: 'Chat',
                value: 'Chat unlocks in a later phase',
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Back'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Like sent. Chat will unlock later.'),
                    ),
                  );
                },
                child: const Text('Like'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      ],
    );
  }
}

class ProfileScreenArgs {
  const ProfileScreenArgs({
    required this.profile,
    this.isEditable = false,
    this.isSelf = false,
  });

  final AmityProfile profile;
  final bool isEditable;
  final bool isSelf;
}


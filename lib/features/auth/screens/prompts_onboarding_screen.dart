import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/services/user_service.dart';
import '../../profile/models/profile_prompt_model.dart';
import '../../profile/services/profile_prompt_service.dart';
import '../../profile/data/prompt_catalog.dart';

// ─── PREMIUM SYSTEM DESIGN TOKENS ────────────────────────────────────────
const _kPink = Color(0xFFE88FA3);
const _kPinkSoft = Color(0xFFFFF0F3);
const _kCardRadius = 24.0;
const _kFieldRadius = 16.0;

class PromptsOnboardingScreen extends StatefulWidget {
  const PromptsOnboardingScreen({super.key});

  @override
  State<PromptsOnboardingScreen> createState() => _PromptsOnboardingScreenState();
}

class _PromptsOnboardingScreenState extends State<PromptsOnboardingScreen> {
  final ProfilePromptService _promptService = ProfilePromptService();
  final UserService _userService = UserService();
  final List<ProfilePrompt> _selectedPrompts = [];
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_userService.persistOnboardingStep(OnboardingSteps.prompts));
  }

  void _addOrEditPrompt([ProfilePrompt? existingPrompt]) async {
    HapticFeedback.lightImpact();
    final result = await showModalBottomSheet<ProfilePrompt>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _PromptEditorSheet(
        existingPrompt: existingPrompt,
        existingPrompts: _selectedPrompts,
      ),
    );

    if (result != null) {
      setState(() {
        if (existingPrompt != null) {
          final index = _selectedPrompts.indexWhere((e) => e.promptId == existingPrompt.promptId);
          if (index != -1) _selectedPrompts[index] = result;
        } else {
          _selectedPrompts.add(result);
        }
      });
    }
  }

  void _removePrompt(String promptId) {
    HapticFeedback.heavyImpact(); // Fixed compiled error here
    setState(() {
      _selectedPrompts.removeWhere((e) => e.promptId == promptId);
    });
  }

  Future<void> _handleContinue() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      if (_selectedPrompts.isNotEmpty) {
        await _promptService.savePrompts(_selectedPrompts);
      }
      await _userService.persistOnboardingStep(OnboardingSteps.interests);
      if (mounted) {
        Navigator.pushReplacementNamed(context, AppRoutes.interests);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving prompts: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canAddMore = _selectedPrompts.length < 3;

    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Structural Magazine Header Area
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Profile Prompts',
                        style: AppThemeKit.headlineMedium(context).copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 26,
                          letterSpacing: -0.6,
                          color: context.colors.textPrimary,
                        ),
                      ),
                      TextButton(
                        onPressed: _isSaving ? null : _handleContinue,
                        style: TextButton.styleFrom(foregroundColor: context.colors.textSecondary),
                        child: Text(
                          'Skip',
                          style: AppThemeKit.bodyMedium(context).copyWith(
                            color: context.colors.textSecondary.withOpacity(0.6),
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Answer context-rich questions to reveal your identity. Choose up to 3 stories.',
                    style: AppThemeKit.bodyMedium(context).copyWith(
                      color: context.colors.textSecondary.withOpacity(0.7),
                      height: 1.4,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            
            // Scaled Card Core Stack View
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                physics: const BouncingScrollPhysics(),
                children: [
                  ..._selectedPrompts.map((prompt) => Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _OnboardingPromptCard(
                          prompt: prompt,
                          onEdit: () => _addOrEditPrompt(prompt),
                          onDelete: () => _removePrompt(prompt.promptId),
                        ),
                      )),
                  if (canAddMore) ...[
                    const SizedBox(height: 4),
                    _AddPromptPlaceholder(onTap: () => _addOrEditPrompt()),
                  ],
                ],
              ),
            ),
            
            // Bottom Action Anchor Layout Row
            Padding(
              padding: const EdgeInsets.all(24),
              child: ElevatedButton(
                onPressed: _isSaving ? null : _handleContinue,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _selectedPrompts.isEmpty ? context.colors.textSecondary.withOpacity(0.08) : _kPink,
                  foregroundColor: _selectedPrompts.isEmpty ? context.colors.textSecondary : Colors.white,
                  disabledBackgroundColor: context.colors.textSecondary.withOpacity(0.05),
                  minimumSize: const Size(double.infinity, 56),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_kFieldRadius)),
                  elevation: 0,
                ),
                child: _isSaving
                    ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                    : Text(
                        _selectedPrompts.isEmpty ? 'Skip for now' : 'Continue Workflow',
                        style: TextStyle(
                          fontSize: 15, 
                          fontWeight: FontWeight.w800, 
                          letterSpacing: 0.2,
                          color: _selectedPrompts.isEmpty ? context.colors.textSecondary.withOpacity(0.6) : Colors.white
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// PREMIUM ONBOARDING PROMPT CARD
// ─────────────────────────────────────────────
class _OnboardingPromptCard extends StatelessWidget {
  final ProfilePrompt prompt;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _OnboardingPromptCard({required this.prompt, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(_kCardRadius),
        border: Border.all(color: _kPink.withOpacity(0.12), width: 1),
        boxShadow: [
          BoxShadow(
            color: context.colors.textPrimary.withOpacity(0.02),
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_kCardRadius),
        child: Stack(
          children: [
            Positioned(
              right: -6,
              bottom: -16,
              child: Icon(Icons.format_quote_rounded, size: 76, color: _kPink.withOpacity(0.06)),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(width: 6, height: 6, decoration: const BoxDecoration(color: _kPink, shape: BoxShape.circle)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          prompt.question.toUpperCase(),
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _kPink, letterSpacing: 0.6),
                        ),
                      ),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: onEdit,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(color: context.colors.background.withOpacity(0.5), shape: BoxShape.circle),
                          child: Icon(Icons.edit_outlined, size: 14, color: context.colors.textSecondary),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: onDelete,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.06), shape: BoxShape.circle),
                          child: const Icon(Icons.delete_outline_rounded, size: 14, color: Colors.redAccent),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(right: 20),
                    child: Text(
                      '"${prompt.answer}"',
                      style: TextStyle(
                        color: context.colors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        fontStyle: FontStyle.italic,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// PRESTIGE INTERACTIVE SCALING ADD CARD
// ─────────────────────────────────────────────
class _AddPromptPlaceholder extends StatefulWidget {
  final VoidCallback onTap;
  const _AddPromptPlaceholder({required this.onTap});

  @override
  State<_AddPromptPlaceholder> createState() => _AddPromptPlaceholderState();
}

class _AddPromptPlaceholderState extends State<_AddPromptPlaceholder> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: const Duration(milliseconds: 120), vsync: this);
    _scale = Tween<double>(begin: 1.0, end: 0.97).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) {
        _controller.reverse();
        widget.onTap();
      },
      onTapCancel: () => _controller.reverse(),
      child: ScaleTransition(
        scale: _scale,
        child: Container(
          height: 96,
          decoration: BoxDecoration(
            color: context.colors.surface.withOpacity(0.4),
            borderRadius: BorderRadius.circular(_kCardRadius),
            border: Border.all(color: _kPink.withOpacity(0.25), width: 1.5),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(color: _kPinkSoft, shape: BoxShape.circle),
                child: const Icon(Icons.add_rounded, color: _kPink, size: 18),
              ),
              const SizedBox(width: 12),
              const Text(
                'Craft a Story Prompt',
                style: TextStyle(color: _kPink, fontWeight: FontWeight.w700, fontSize: 14.5, letterSpacing: -0.1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// LUXURY BOTTOM SHEET PROMPT EDITOR
// ─────────────────────────────────────────────
class _PromptEditorSheet extends StatefulWidget {
  final ProfilePrompt? existingPrompt;
  final List<ProfilePrompt> existingPrompts;

  const _PromptEditorSheet({this.existingPrompt, required this.existingPrompts});

  @override
  State<_PromptEditorSheet> createState() => _PromptEditorSheetState();
}

class _PromptEditorSheetState extends State<_PromptEditorSheet> {
  final ProfilePromptService _promptService = ProfilePromptService();
  String? _selectedQuestion;
  final TextEditingController _answerController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.existingPrompt != null) {
      _selectedQuestion = widget.existingPrompt!.question;
      _answerController.text = widget.existingPrompt!.answer;
    }
  }

  void _showQuestionPicker() async {
    HapticFeedback.selectionClick();
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _QuestionPickerSheet(selectedQuestion: _selectedQuestion),
    );
    if (result != null) setState(() => _selectedQuestion = result);
  }

  void _save() {
    final prompt = ProfilePrompt(
      promptId: widget.existingPrompt?.promptId ?? const Uuid().v4(),
      question: _selectedQuestion ?? '',
      answer: _answerController.text.trim(),
    );

    final error = _promptService.validatePrompt(prompt, widget.existingPrompts, isUpdate: widget.existingPrompt != null);
    if (error != null) {
      HapticFeedback.vibrate();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: Colors.redAccent),
      );
      return;
    }

    Navigator.pop(context, prompt);
  }

  @override
  Widget build(BuildContext context) {
    final isButtonActive = _selectedQuestion != null && _answerController.text.trim().isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: context.colors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 30, spreadRadius: 5)],
      ),
      padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).viewInsets.bottom + 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: context.colors.textSecondary.withOpacity(0.15), borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            widget.existingPrompt != null ? 'Refine Prompt' : 'Craft Prompt',
            style: TextStyle(color: context.colors.textPrimary, fontWeight: FontWeight.w800, fontSize: 19, letterSpacing: -0.3),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          
          // Narrative Anchor Dropdown Trigger Block
          GestureDetector(
            onTap: _showQuestionPicker,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                color: context.colors.surface,
                borderRadius: BorderRadius.circular(_kFieldRadius),
                border: Border.all(color: _selectedQuestion != null ? _kPink.withOpacity(0.3) : context.colors.textPrimary.withOpacity(0.06)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _selectedQuestion ?? 'Select a structural narrative...',
                      style: TextStyle(
                        color: _selectedQuestion != null ? context.colors.textPrimary : context.colors.textSecondary.withOpacity(0.6),
                        fontWeight: _selectedQuestion != null ? FontWeight.w600 : FontWeight.w400,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Icon(Icons.keyboard_arrow_down_rounded, color: _selectedQuestion != null ? _kPink : context.colors.textSecondary.withOpacity(0.6)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // Form Editor Stack With Custom Characters Count Metric
          Stack(
            children: [
              TextField(
                controller: _answerController,
                maxLines: 4,
                maxLength: 150,
                style: TextStyle(color: context.colors.textPrimary, fontSize: 15, fontWeight: FontWeight.w500, height: 1.45),
                buildCounter: (context, {required currentLength, required isFocused, maxLength}) => const SizedBox.shrink(),
                decoration: InputDecoration(
                  hintText: 'Type your narrative answer here...',
                  hintStyle: TextStyle(color: context.colors.textSecondary.withOpacity(0.4), fontSize: 14, fontWeight: FontWeight.w400),
                  filled: true,
                  fillColor: context.colors.surface,
                  contentPadding: const EdgeInsets.fromLTRB(18, 18, 18, 36),
                  counterText: "",
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(_kFieldRadius),
                    borderSide: BorderSide(color: context.colors.textPrimary.withOpacity(0.06)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(_kFieldRadius),
                    borderSide: const BorderSide(color: _kPink, width: 1.3),
                  ),
                ),
                onChanged: (val) => setState(() {}),
              ),
              Positioned(
                bottom: 12,
                right: 14,
                child: Text(
                  '${_answerController.text.length}/150',
                  style: TextStyle(
                    color: _answerController.text.length >= 140 ? Colors.redAccent : context.colors.textSecondary.withOpacity(0.4),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          
          ElevatedButton(
            onPressed: isButtonActive ? _save : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: _kPink,
              foregroundColor: Colors.white,
              disabledBackgroundColor: context.colors.textSecondary.withOpacity(0.08),
              disabledForegroundColor: context.colors.textSecondary.withOpacity(0.3),
              minimumSize: const Size(double.infinity, 54),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_kFieldRadius)),
              elevation: 0,
            ),
            child: Text(
              'Lock Answer Layout',
              style: TextStyle(
                fontWeight: FontWeight.w800, 
                fontSize: 15, 
                letterSpacing: 0.2, 
                color: isButtonActive ? Colors.white : context.colors.textSecondary.withOpacity(0.4)
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// PREMIUM QUESTION PICKER ROLLING SHEET
// ─────────────────────────────────────────────
class _QuestionPickerSheet extends StatelessWidget {
  final String? selectedQuestion;
  const _QuestionPickerSheet({this.selectedQuestion});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.65,
      decoration: BoxDecoration(
        color: context.colors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 16),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(color: context.colors.textSecondary.withOpacity(0.15), borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 20),
          Text(
            'Choose a Concept',
            style: TextStyle(color: context.colors.textPrimary, fontWeight: FontWeight.w800, fontSize: 18, letterSpacing: -0.2),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: PromptCatalog.questions.length,
              physics: const BouncingScrollPhysics(),
              separatorBuilder: (_, __) => Divider(color: context.colors.textPrimary.withOpacity(0.03), height: 1),
              itemBuilder: (context, index) {
                final question = PromptCatalog.questions[index];
                final isSelected = question == selectedQuestion;

                return InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    Navigator.pop(context, question);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            question,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              color: isSelected ? _kPink : context.colors.textPrimary,
                              height: 1.35,
                            ),
                          ),
                        ),
                        if (isSelected) ...[
                          const SizedBox(width: 12),
                          const Icon(Icons.check_circle_rounded, color: _kPink, size: 20),
                        ]
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
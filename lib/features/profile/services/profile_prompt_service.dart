import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../shared/services/auth_service.dart';
import '../models/profile_prompt_model.dart';

class ProfilePromptService {
  static final ProfilePromptService _instance = ProfilePromptService._internal();
  factory ProfilePromptService() => _instance;
  ProfilePromptService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();

  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _firestore.collection('users');

  DocumentReference<Map<String, dynamic>>? get _currentUserDoc {
    final uid = _authService.currentUser?.uid;
    if (uid == null) return null;
    return _usersCollection.doc(uid);
  }

  /// Validation Logic
  String? validatePrompt(ProfilePrompt prompt, List<ProfilePrompt> existingPrompts, {bool isUpdate = false}) {
    final question = prompt.question.trim();
    final answer = prompt.answer.trim();

    if (question.isEmpty) return 'Question cannot be empty';
    if (answer.isEmpty) return 'Answer cannot be empty';
    if (answer.length > 150) return 'Answer must be 150 characters or less';
    
    // Check for duplicate questions (only if not updating the same prompt)
    final isDuplicate = existingPrompts.any((e) => e.question == question && (!isUpdate || e.promptId != prompt.promptId));
    if (isDuplicate) return 'You have already used this prompt';

    if (!isUpdate && existingPrompts.length >= 3) {
      return 'Maximum 3 prompts allowed';
    }

    return null;
  }

  /// Load prompts for the current user
  Future<List<ProfilePrompt>> loadPrompts() async {
    final doc = _currentUserDoc;
    if (doc == null) return [];

    try {
      final snapshot = await doc.get();
      final data = snapshot.data();
      if (data == null || data['prompts'] == null) return [];

      return (data['prompts'] as List)
          .map((e) => ProfilePrompt.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      debugPrint('Error loading prompts: $e');
      return [];
    }
  }

  /// Save all prompts for the current user
  Future<void> savePrompts(List<ProfilePrompt> prompts) async {
    final doc = _currentUserDoc;
    if (doc == null) throw Exception('User not authenticated');

    // Backend-level validation
    if (prompts.length > 3) throw Exception('Maximum 3 prompts allowed');
    
    final sanitizedPrompts = prompts.map((p) {
      final sanitized = p.copyWith(
        question: p.question.trim(),
        answer: p.answer.trim(),
      );
      if (sanitized.question.isEmpty || sanitized.answer.isEmpty) {
        throw Exception('Question and answer cannot be empty');
      }
      if (sanitized.answer.length > 150) {
        throw Exception('Answer exceeds 150 characters');
      }
      return sanitized;
    }).toList();

    try {
      await doc.update({
        'prompts': sanitizedPrompts.map((e) => e.toMap()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Error saving prompts: $e');
      throw Exception('Failed to save prompts');
    }
  }

  /// Add a new prompt
  Future<void> addPrompt(ProfilePrompt prompt) async {
    final prompts = await loadPrompts();
    
    final error = validatePrompt(prompt, prompts);
    if (error != null) throw Exception(error);

    prompts.add(prompt);
    await savePrompts(prompts);
  }

  /// Update an existing prompt
  Future<void> updatePrompt(ProfilePrompt updatedPrompt) async {
    final prompts = await loadPrompts();
    
    final error = validatePrompt(updatedPrompt, prompts, isUpdate: true);
    if (error != null) throw Exception(error);

    final index = prompts.indexWhere((e) => e.promptId == updatedPrompt.promptId);
    if (index != -1) {
      prompts[index] = updatedPrompt;
      await savePrompts(prompts);
    }
  }

  /// Delete a prompt
  Future<void> deletePrompt(String promptId) async {
    final prompts = await loadPrompts();
    prompts.removeWhere((e) => e.promptId == promptId);
    await savePrompts(prompts);
  }
}

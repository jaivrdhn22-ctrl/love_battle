# 🗑️ UNUSED FILES + DEAD CODE DETECTION REPORT

**Date:** Generated  
**Project:** AMOR (Love Battle) - Flutter Dating App  
**Scan Type:** Complete Unused Files + Dead Code Detection  
**Status:** ✅ COMPLETE

---

## 📋 EXECUTIVE SUMMARY

Comprehensive scan of entire Flutter project to identify:
1. Completely unused files (not imported anywhere)
2. Old AMOR legacy modules
3. Dummy/test files not used in production
4. Duplicate models/services
5. Screens not reachable via routing
6. Old experimental systems
7. Files replaced by newer architecture

**Total Files Scanned:** 88+ Dart files  
**Unused Files Found:** 2 confirmed  
**Review Required:** 1 file  
**Safe to Delete:** 2 files

---

## ✅ SAFE DELETE LIST

### 1. **`lib/features/explore/screens/explore_screen.dart`**

**File Path:** `lib/features/explore/screens/explore_screen.dart`

**Why Unused:**
- Only contains a wrapper that returns `HomeScreen(gender: gender)`
- Not imported anywhere in the codebase
- Not referenced in `app_routes.dart`
- Not used in any navigation
- Redundant wrapper with no unique functionality

**Safe to Delete:** ✅ **YES**

**Risk Level:** 🟢 **LOW**

**Evidence:**
- Only self-references `HomeScreen`
- No imports found: `grep -r "ExploreScreen\|explore_screen" lib/` returns only the file itself
- Not in routing: `app_routes.dart` has no route for ExploreScreen
- `main_tabs_screen.dart` uses `HomeScreen` directly, not `ExploreScreen`

---

### 2. **`lib/features/destiny/destiny_controller.dart`**

**File Path:** `lib/features/destiny/destiny_controller.dart`

**Why Unused:**
- Contains `DestinyController` class with static methods
- Not imported or used anywhere in the codebase
- Replaced by `DestinyQueueService` which handles all destiny logic
- `DestinyQueueService` is used in `home_screen.dart` for destiny popup logic
- `DestinyController` was likely an earlier implementation

**Safe to Delete:** ✅ **YES**

**Risk Level:** 🟢 **LOW**

**Evidence:**
- Only self-references: `grep -r "DestinyController" lib/` returns only the file itself
- `home_screen.dart` uses `DestinyQueueService`, not `DestinyController`
- `DestinyQueueService` has all the functionality (canPlayToday, getNextEligibleProfile, etc.)
- No static calls to `DestinyController.canShowDestiny()` or `DestinyController.markShown()` found

---

## ⚠️ REVIEW FIRST LIST

### 1. **`amor_full_code.txt`** (Root Directory)

**File Path:** `amor_full_code.txt`

**Why Potentially Unused:**
- Large text file (31,239+ lines) containing code dump
- Not a Dart file, appears to be a backup/export
- Not referenced in any code
- Likely created for documentation/backup purposes

**Safe to Delete:** ⚠️ **REVIEW FIRST**

**Risk Level:** 🟡 **MEDIUM**

**Reason for Review:**
- May contain important historical code or documentation
- Could be a backup file for reference
- Not actively used in build process
- Safe to delete if confirmed as backup/export

**Recommendation:** 
- Check if this is a backup/export file
- If yes, can be safely deleted or moved to archive
- If contains important documentation, extract and move to proper docs

---

## ❌ DO NOT DELETE LIST

### Files That Appear Unused But Are Actually Used:

#### 1. **`lib/features/verification/screens/face_verification_failure_screen.dart`**

**Status:** ✅ **USED**

**Evidence:**
- Imported in `lib/features/verification/screens/face_verification_screen.dart` (line 17)
- Used when `_showFailureScreen = true` (line 1221)
- Part of face verification flow

---

#### 2. **`lib/core/data/dummy_data.dart`**

**Status:** ✅ **USED**

**Evidence:**
- Used in `lib/features/profile/screens/my_profile_screen.dart`
- Used in `lib/features/auth/screens/interests_screen.dart` (onboarding)
- Used in `lib/core/state/social_state.dart`
- Contains `kInterestOptions`, `kMaleProfiles`, `kFemaleProfiles`, `kMutualLikeProfileIds`
- Required for onboarding flow and testing

**Note:** While it contains dummy data, it's actively used in production for onboarding interests selection.

---

#### 3. **`lib/features/destiny/destiny_popup_screen.dart`**

**Status:** ✅ **USED**

**Evidence:**
- Imported in `lib/features/home/screens/home_screen.dart` (line 10)
- Used in `_checkAndShowDestinyPopup()` method (line 260)
- Shown via `showDialog()` when destiny conditions are met

---

#### 4. **`lib/features/destiny/destiny_queue_service.dart`**

**Status:** ✅ **USED**

**Evidence:**
- Imported in `lib/features/home/screens/home_screen.dart` (line 9)
- Used in `_checkAndShowDestinyPopup()` method (line 232)
- Provides `canPlayToday()`, `getNextEligibleProfile()`, `markPlayed()`, etc.

---

#### 5. **`lib/features/interests/screens/interests_screen.dart`** vs **`lib/features/auth/screens/interests_screen.dart`**

**Status:** ✅ **BOTH USED** (Not Duplicates)

**Evidence:**
- **`lib/features/interests/screens/interests_screen.dart`**: Used in `main_tabs_screen.dart` (line 10, 85) - Shows liked users in main tab
- **`lib/features/auth/screens/interests_screen.dart`**: Used in `app_routes.dart` (line 7, 162) - Onboarding interests selection
- These are DIFFERENT screens with DIFFERENT purposes:
  - Auth version: Onboarding flow for selecting user interests
  - Interests version: Main tab showing users who liked you

**Note:** Both are correctly used and serve different purposes. Not duplicates.

---

#### 6. **`lib/screens/boot_shell_screen.dart`**

**Status:** ✅ **USED**

**Evidence:**
- Used in `lib/main.dart` (line 11, 176, 185)
- Set as `home` in `MaterialApp`
- Shown during app startup while determining initial route

---

#### 7. **`lib/screens/welcome_screen.dart`**

**Status:** ✅ **USED**

**Evidence:**
- Used in `lib/core/constants/app_routes.dart` (line 27, 87)
- Route: `/welcome` and `/amor-auto-pass`
- Entry point for new users

---

## 📊 SUMMARY STATISTICS

| Category | Count | Details |
|----------|-------|---------|
| **Safe to Delete** | 2 | `explore_screen.dart`, `destiny_controller.dart` |
| **Review First** | 1 | `amor_full_code.txt` |
| **Do Not Delete** | 7 | All verified as actively used |
| **Total Unused Found** | 2 | Confirmed unused Dart files |

---

## 🎯 RECOMMENDATIONS

### Immediate Actions:

1. ✅ **Delete `lib/features/explore/screens/explore_screen.dart`**
   - Low risk, completely unused wrapper
   - Can be safely removed

2. ✅ **Delete `lib/features/destiny/destiny_controller.dart`**
   - Low risk, replaced by `DestinyQueueService`
   - No references found in codebase

3. ⚠️ **Review `amor_full_code.txt`**
   - Check if it's a backup/export
   - If yes, delete or archive
   - If contains important docs, extract and move to proper location

### Future Maintenance:

1. **Monitor `dummy_data.dart`**
   - Currently used in production
   - Consider moving to test directory if only for testing
   - Or refactor to use real data sources

2. **Document Purpose of Duplicate Interests Screens**
   - Add comments explaining why two `InterestsScreen` files exist
   - Prevents confusion during future refactoring

---

## ✅ VERIFICATION CHECKLIST

- [x] Scanned all Dart files in `lib/` directory
- [x] Checked all imports and references
- [x] Verified routing in `app_routes.dart`
- [x] Confirmed usage in main navigation (`main_tabs_screen.dart`)
- [x] Verified no dynamic imports or code generation dependencies
- [x] Checked for test files (none found to be unused)
- [x] Verified no legacy AMOR modules (all in use)
- [x] Confirmed no duplicate models/services (all serve different purposes)

---

## 🔒 SAFETY NOTES

**CRITICAL:** Only delete files marked as "Safe to Delete: YES" with "Risk Level: LOW"

**DO NOT DELETE:**
- Any file marked as "USED"
- Files in "Review First" list until reviewed
- Files with "Risk Level: MEDIUM" or "HIGH"

**Before Deleting:**
1. Create a git commit of current state
2. Delete files one at a time
3. Run `flutter analyze` after each deletion
4. Test app functionality after deletions
5. Verify no build errors

---

**Report Generated:** Complete  
**Status:** Ready for Review  
**Next Steps:** Review "Review First" items, then proceed with safe deletions


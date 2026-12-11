import 'dart:async';
import 'dart:io' show File;
import 'dart:typed_data';
import 'dart:ui' show PlatformDispatcher;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:project2/firebase_options.dart';
import 'package:project2/models/journal_entry.dart';
import 'package:project2/screens/auth_screen.dart';
import 'package:project2/screens/reminder_settings_screen.dart';
import 'package:project2/services/auth_service.dart';
import 'package:project2/services/firebase_observability_service.dart';
import 'package:project2/services/journal_repository.dart';
import 'package:project2/services/journal_image_storage_service.dart';
import 'package:project2/services/notification_service.dart';
import 'package:project2/services/reflective_prompt_engine.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  const useFirebaseEmulators = bool.fromEnvironment(
    'MENTAL_ZEN_USE_FIREBASE_EMULATORS',
    defaultValue: false,
  );
  if (kDebugMode && useFirebaseEmulators) {
    const hostOverride = String.fromEnvironment('MENTAL_ZEN_EMULATOR_HOST');
    final host = hostOverride.isNotEmpty
        ? hostOverride
        : defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';

    // Configure emulators before any service accesses Auth or Firestore.
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    await JournalImageStorageService.instance.useStorageEmulator(host, 9199);
  }

  // Capture uncaught Flutter framework errors in Crashlytics.
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;

  // Capture uncaught asynchronous errors outside the Flutter framework.
  PlatformDispatcher.instance.onError = (error, stack) {
    unawaited(
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true),
    );
    return true;
  };

  // In-app defaults keep the app usable if Remote Config cannot be reached.
  await FirebaseObservabilityService.instance.initialize();

  try {
    await NotificationService.instance.initialize();
  } catch (error, stack) {
    debugPrint('Mental Zen notification initialization failed: $error');
    unawaited(
      FirebaseCrashlytics.instance.recordError(
        error,
        stack,
        reason: 'Notification service initialization failed',
      ),
    );
  }

  runApp(const MentalZenApp());
}

class MentalZenApp extends StatelessWidget {
  const MentalZenApp({super.key});

  static const Color sage = Color(0xFF718879);
  static const Color cream = Color(0xFFF7F6F1);
  static const Color ink = Color(0xFF29352E);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mental Zen',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: cream,
        colorScheme: ColorScheme.fromSeed(
          seedColor: sage,
          brightness: Brightness.light,
          surface: cream,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: cream,
          foregroundColor: ink,
          elevation: 0,
          centerTitle: false,
        ),
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            color: ink,
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
          ),
          titleLarge: TextStyle(
            color: ink,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
          titleMedium: TextStyle(
            color: ink,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          bodyMedium: TextStyle(
            color: Color(0xFF66716A),
            fontSize: 14,
            height: 1.45,
          ),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.instance.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: MentalZenApp.sage),
            ),
          );
        }
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Unable to check your sign-in status. Restart the app and try again.',
                ),
              ),
            ),
          );
        }
        return snapshot.data == null
            ? const AuthScreen()
            : const MainNavigation();
      },
    );
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  final JournalRepository _journalRepository = JournalRepository();
  int _selectedIndex = 0;
  int _streamVersion = 0;
  late Stream<List<JournalEntry>> _entriesStream;
  late final StreamSubscription<String> _notificationRouteSubscription;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _createEntriesStream();
    _selectedIndex = _indexForNotificationRoute(
      NotificationService.instance.takeInitialRoute(),
    );
    unawaited(
      FirebaseObservabilityService.instance.logScreenView(
        _screenNameForIndex(_selectedIndex),
      ),
    );
    _notificationRouteSubscription = NotificationService
        .instance
        .navigationStream
        .listen((route) {
          if (!mounted) return;
          final nextIndex = _indexForNotificationRoute(route);
          setState(() => _selectedIndex = nextIndex);
          unawaited(
            FirebaseObservabilityService.instance.logScreenView(
              _screenNameForIndex(nextIndex),
            ),
          );
        });
  }

  int _indexForNotificationRoute(String? route) {
    switch (route) {
      case 'journal':
        return 1;
      case 'insights':
        return 2;
      case 'resources':
        return 3;
      case 'reminders':
        return 4;
      case 'home':
      default:
        return 0;
    }
  }

  String _screenNameForIndex(int index) {
    switch (index) {
      case 1:
        return 'journal';
      case 2:
        return 'insights';
      case 3:
        return 'resources';
      case 4:
        return 'reminders';
      case 0:
      default:
        return 'home';
    }
  }

  void _selectTab(int index) {
    setState(() => _selectedIndex = index);
    unawaited(
      FirebaseObservabilityService.instance.logScreenView(
        _screenNameForIndex(index),
      ),
    );
  }

  @override
  void dispose() {
    _notificationRouteSubscription.cancel();
    super.dispose();
  }

  void _createEntriesStream() {
    _entriesStream = _journalRepository.watchEntries(_uid);
  }

  Future<void> _openEntryEditor({
    JournalEntry? entry,
    int? initialMoodScore,
  }) async {
    final result = await showDialog<JournalEntry>(
      context: context,
      builder: (context) => EntryEditorDialog(
        uid: _uid,
        entry: entry,
        initialMoodScore: initialMoodScore,
      ),
    );

    if (!mounted || result == null) return;

    try {
      await _journalRepository.saveEntry(_uid, result);
      final previousImagePath = entry?.imagePath;
      if (previousImagePath != null && previousImagePath != result.imagePath) {
        try {
          await JournalImageStorageService.instance.deleteJournalImage(
            previousImagePath,
          );
        } catch (cleanupError) {
          debugPrint(
            'Could not clean up replaced journal image: $cleanupError',
          );
        }
      }
      // Event names only: never send journal text, mood scores, or emotion tags.
      unawaited(FirebaseObservabilityService.instance.logContentSaved());
      if (result.moodScore != null) {
        unawaited(FirebaseObservabilityService.instance.logCheckInCompleted());
      }
    } on FirebaseException catch (error) {
      if (result.imagePath != null && result.imagePath != entry?.imagePath) {
        try {
          await JournalImageStorageService.instance.deleteJournalImage(
            result.imagePath!,
          );
        } catch (cleanupError) {
          debugPrint('Could not clean up an unreferenced image: $cleanupError');
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save entry: ${error.message ?? error.code}'),
        ),
      );
    } catch (_) {
      if (result.imagePath != null && result.imagePath != entry?.imagePath) {
        try {
          await JournalImageStorageService.instance.deleteJournalImage(
            result.imagePath!,
          );
        } catch (cleanupError) {
          debugPrint('Could not clean up an unreferenced image: $cleanupError');
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save this entry. Please try again.'),
        ),
      );
    }
  }

  Future<void> _deleteEntry(JournalEntry entry) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: const Text(
          'This permanently removes the entry from your Mental Zen account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep entry'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (shouldDelete != true || !mounted) return;

    try {
      await _journalRepository.deleteEntry(_uid, entry.id);
      if (entry.imagePath != null) {
        try {
          await JournalImageStorageService.instance.deleteJournalImage(
            entry.imagePath!,
          );
        } catch (cleanupError) {
          debugPrint('Could not clean up deleted journal image: $cleanupError');
        }
      }
      unawaited(FirebaseObservabilityService.instance.logContentDeleted());
    } on FirebaseException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not delete entry: ${error.message ?? error.code}',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete this entry. Please try again.'),
        ),
      );
    }
  }

  Widget _buildContent(List<JournalEntry> entries) {
    final pages = [
      HomeScreen(
        entries: entries,
        onAddMood: (score) => _openEntryEditor(initialMoodScore: score),
        onOpenJournal: () => setState(() => _selectedIndex = 1),
        onEditEntry: (entry) => _openEntryEditor(entry: entry),
      ),
      JournalScreen(
        entries: entries,
        onAddEntry: () => _openEntryEditor(),
        onEditEntry: (entry) => _openEntryEditor(entry: entry),
        onDeleteEntry: _deleteEntry,
      ),
      InsightsScreen(entries: entries),
      const ResourcesScreen(),
      ReminderSettingsScreen(uid: _uid),
    ];

    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _selectedIndex, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectTab,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFE5ECE6),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Journal',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights_rounded),
            label: 'Insights',
          ),
          NavigationDestination(
            icon: Icon(Icons.spa_outlined),
            selectedIcon: Icon(Icons.spa_rounded),
            label: 'Resources',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_none_rounded),
            selectedIcon: Icon(Icons.notifications_active_rounded),
            label: 'Reminders',
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<JournalEntry>>(
      key: ValueKey(_streamVersion),
      stream: _entriesStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 42),
                    const SizedBox(height: 12),
                    const Text(
                      'Your journal could not be loaded.',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Check your connection and Firestore security rules, then try again.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () {
                        setState(() {
                          _createEntriesStream();
                          _streamVersion++;
                        });
                      },
                      child: const Text('Try again'),
                    ),
                    TextButton(
                      onPressed: AuthService.instance.signOut,
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: MentalZenApp.sage),
            ),
          );
        }
        return _buildContent(snapshot.data!);
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.entries,
    required this.onAddMood,
    required this.onOpenJournal,
    required this.onEditEntry,
    super.key,
  });

  final List<JournalEntry> entries;
  final ValueChanged<int> onAddMood;
  final VoidCallback onOpenJournal;
  final ValueChanged<JournalEntry> onEditEntry;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int? _selectedMoodScore;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final todayEntries = widget.entries.where(
      (entry) => _isSameDay(entry.entryDate, today),
    );
    final latestEntries = widget.entries.take(2).toList();

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              _BrandHeader(
                trailing: PopupMenuButton<String>(
                  tooltip: 'Account options',
                  onSelected: (value) {
                    if (value == 'about') {
                      _showAboutDialog(context);
                    } else if (value == 'signOut') {
                      AuthService.instance.signOut();
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'about',
                      child: Text('About Mental Zen'),
                    ),
                    PopupMenuItem(value: 'signOut', child: Text('Sign out')),
                  ],
                  icon: const Icon(Icons.account_circle_outlined),
                ),
              ),
              const SizedBox(height: 28),
              Text(
                _formatDate(today).toUpperCase(),
                style: const TextStyle(
                  color: Color(0xFF87928A),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                FirebaseObservabilityService.instance.homeGreeting,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 7),
              const Text('A little time for yourself can make a difference.'),
              const SizedBox(height: 24),
              _PrototypeNotice(),
              const SizedBox(height: 18),
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'How are you feeling today?',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: MentalZenApp.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Check in with yourself. There is no wrong answer.',
                    ),
                    const SizedBox(height: 17),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 5,
                      runSpacing: 10,
                      children: Mood.values
                          .map(
                            (mood) => _MoodButton(
                              mood: mood,
                              selected: _selectedMoodScore == mood.score,
                              onTap: () => setState(
                                () => _selectedMoodScore = mood.score,
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _selectedMoodScore == null
                            ? null
                            : () {
                                final score = _selectedMoodScore!;
                                widget.onAddMood(score);
                                setState(() => _selectedMoodScore = null);
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: MentalZenApp.sage,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('Continue check-in'),
                      ),
                    ),
                    if (todayEntries.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'You already have an entry dated today. You can add another or edit it in your journal.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 23),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Your journal',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  TextButton(
                    onPressed: widget.onOpenJournal,
                    child: const Text('View all'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (latestEntries.isEmpty)
                _SectionCard(
                  child: Row(
                    children: [
                      _IconTile(
                        icon: Icons.edit_note_rounded,
                        color: const Color(0xFFF0EDE3),
                        iconColor: const Color(0xFF8A826D),
                      ),
                      const SizedBox(width: 13),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Your space to reflect',
                              style: TextStyle(
                                color: MentalZenApp.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text('Your saved entries will appear here.'),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...latestEntries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: EntryPreviewCard(
                      entry: entry,
                      onTap: () => widget.onEditEntry(entry),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              Text(
                'A thought for today',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFFE9EEE8),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.format_quote_rounded,
                      color: MentalZenApp.sage,
                      size: 28,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'What is one small thing you can give yourself credit for today?',
                      style: TextStyle(
                        color: Color(0xFF405448),
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const _NonClinicalDisclosure(),
            ]),
          ),
        ),
      ],
    );
  }
}

class JournalScreen extends StatelessWidget {
  const JournalScreen({
    required this.entries,
    required this.onAddEntry,
    required this.onEditEntry,
    required this.onDeleteEntry,
    super.key,
  });

  final List<JournalEntry> entries;
  final VoidCallback onAddEntry;
  final ValueChanged<JournalEntry> onEditEntry;
  final ValueChanged<JournalEntry> onDeleteEntry;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              const _BrandHeader(),
              const SizedBox(height: 30),
              Text(
                'Your journal',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 7),
              const Text('A private place to put your thoughts into words.'),
              const SizedBox(height: 18),
              const _PrototypeNotice(),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onAddEntry,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Write an entry'),
                  style: FilledButton.styleFrom(
                    backgroundColor: MentalZenApp.sage,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (entries.isEmpty)
                const _EmptyState(
                  icon: Icons.menu_book_outlined,
                  title: 'Your journal is empty',
                  message: 'Start with a mood check-in or write a few words about your day. Your entries will appear here.',
                )
              else ...[
                Text(
                  '${entries.length} ${entries.length == 1 ? 'entry' : 'entries'}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                ...entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: EntryPreviewCard(
                      entry: entry,
                      onTap: () => onEditEntry(entry),
                      onDelete: () => onDeleteEntry(entry),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const _NonClinicalDisclosure(),
            ]),
          ),
        ),
      ],
    );
  }
}

class EntryEditorDialog extends StatefulWidget {
  const EntryEditorDialog({
    required this.uid,
    this.entry,
    this.initialMoodScore,
    super.key,
  });

  final String uid;
  final JournalEntry? entry;
  final int? initialMoodScore;

  @override
  State<EntryEditorDialog> createState() => _EntryEditorDialogState();
}

class _EntryEditorDialogState extends State<EntryEditorDialog> {
  static const List<String> _emotionOptions = [
    'Calm',
    'Grateful',
    'Hopeful',
    'Tired',
    'Anxious',
    'Frustrated',
    'Lonely',
    'Motivated',
    'Overwhelmed',
    'Content',
  ];

  final ImagePicker _imagePicker = ImagePicker();
  late final TextEditingController _textController;
  late DateTime _entryDate;
  late int? _moodScore;
  late Set<String> _selectedEmotions;
  XFile? _pickedImage;
  bool _removeExistingImage = false;
  bool _isSaving = false;
  double _uploadProgress = 0;
  String? _validationMessage;
  String? _imageMessage;

  bool get _isEditing => widget.entry != null;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _textController = TextEditingController(text: entry?.text ?? '');
    _entryDate = entry?.entryDate ?? DateTime.now();
    _moodScore = entry?.moodScore ?? widget.initialMoodScore;
    _selectedEmotions = {...?entry?.emotions};
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: _entryDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      helpText: 'Choose entry date',
    );
    if (chosen != null && mounted) setState(() => _entryDate = chosen);
  }

  Future<void> _chooseImage() async {
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (image == null || !mounted) return;

      JournalImageStorageService.validateImage(
        image.name,
        await image.length(),
      );
      if (!mounted) return;
      setState(() {
        _pickedImage = image;
        _removeExistingImage = false;
        _imageMessage = null;
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() => _imageMessage = error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _imageMessage = 'Could not select that image. $error');
    }
  }

  void _removeImage() {
    setState(() {
      _pickedImage = null;
      _removeExistingImage = widget.entry?.imagePath != null;
      _imageMessage = null;
    });
  }

  Future<void> _save() async {
    final text = _textController.text.trim();
    if (_moodScore == null && text.isEmpty) {
      setState(
        () => _validationMessage =
            'Choose a mood or write something before saving.',
      );
      return;
    }
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
      _uploadProgress = 0;
      _validationMessage = null;
      _imageMessage = null;
    });

    final now = DateTime.now();
    final entryId = widget.entry?.id ?? now.microsecondsSinceEpoch.toString();
    final date = DateTime(
      _entryDate.year,
      _entryDate.month,
      _entryDate.day,
      now.hour,
      now.minute,
    );
    String? imagePath = widget.entry?.imagePath;
    if (_removeExistingImage) imagePath = null;

    try {
      if (_pickedImage != null) {
        imagePath = await JournalImageStorageService.instance
            .uploadJournalImage(
              uid: widget.uid,
              entryId: entryId,
              image: _pickedImage!,
              onProgress: (progress) {
                if (mounted) setState(() => _uploadProgress = progress);
              },
            );
      }

      final entry = JournalEntry(
        id: entryId,
        entryDate: date,
        createdAt: widget.entry?.createdAt ?? now,
        moodScore: _moodScore,
        emotions: _selectedEmotions.toList()..sort(),
        text: text,
        imagePath: imagePath,
      );
      if (!mounted) {
        if (imagePath != null && imagePath != widget.entry?.imagePath) {
          await JournalImageStorageService.instance.deleteJournalImage(
            imagePath,
          );
        }
        return;
      }
      Navigator.pop(context, entry);
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _imageMessage = 'Image upload failed: ${error.message ?? error.code}';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _imageMessage = 'Could not save this entry. $error';
      });
    }
  }

  Widget _buildImageSection() {
    final existingPath = widget.entry?.imagePath;
    final hasStoredImage = existingPath != null && !_removeExistingImage;

    Widget preview;
    if (_pickedImage != null) {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.file(
          File(_pickedImage!.path),
          width: double.infinity,
          height: 150,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              const _ImagePlaceholder(message: 'Image preview unavailable'),
        ),
      );
    } else if (hasStoredImage) {
      preview = JournalImagePreview(path: existingPath, height: 150);
    } else {
      preview = const _ImagePlaceholder(
        message: 'Attach an optional photo to this journal entry.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Photo attachment (Optional)',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        preview,
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton.icon(
              onPressed: _isSaving ? null : _chooseImage,
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
              label: Text(
                hasStoredImage || _pickedImage != null
                    ? 'Change photo'
                    : 'Add photo',
              ),
            ),
            if (hasStoredImage || _pickedImage != null)
              TextButton.icon(
                onPressed: _isSaving ? null : _removeImage,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Remove photo'),
              ),
          ],
        ),
        if (_isSaving && _pickedImage != null) ...[
          const SizedBox(height: 4),
          LinearProgressIndicator(value: _uploadProgress),
          const SizedBox(height: 4),
          Text(
            'Uploading photo: ${(_uploadProgress * 100).round()}%',
            style: const TextStyle(fontSize: 12),
          ),
        ],
        if (_imageMessage != null) ...[
          const SizedBox(height: 5),
          Text(
            _imageMessage!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEditing ? 'Edit entry' : 'New journal entry'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Entry date',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 7),
              OutlinedButton.icon(
                onPressed: _isSaving ? null : _chooseDate,
                icon: const Icon(Icons.calendar_today_outlined, size: 17),
                label: Text(_formatDate(_entryDate)),
              ),
              const SizedBox(height: 16),
              const Text(
                'How are you feeling?',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 7,
                runSpacing: 8,
                children: Mood.values.map((mood) {
                  final selected = mood.score == _moodScore;
                  return ChoiceChip(
                    label: Text('${mood.emoji} ${mood.label}'),
                    selected: selected,
                    onSelected: _isSaving
                        ? null
                        : (_) => setState(() {
                            _moodScore = selected ? null : mood.score;
                          }),
                    selectedColor: const Color(0xFFE5ECE6),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Text(
                'What emotions are present? (Optional)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 7,
                runSpacing: 5,
                children: _emotionOptions.map((emotion) {
                  return FilterChip(
                    label: Text(emotion),
                    selected: _selectedEmotions.contains(emotion),
                    onSelected: _isSaving
                        ? null
                        : (selected) => setState(() {
                            if (selected) {
                              _selectedEmotions.add(emotion);
                            } else {
                              _selectedEmotions.remove(emotion);
                            }
                          }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              _buildImageSection(),
              const SizedBox(height: 16),
              const Text(
                'Journal (Optional for a mood-only check-in)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _textController,
                enabled: !_isSaving,
                minLines: 4,
                maxLines: 7,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Write whatever feels useful to remember...',
                  filled: true,
                  fillColor: const Color(0xFFF8F8F5),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE4E8E2)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE4E8E2)),
                  ),
                ),
              ),
              if (_validationMessage != null) ...[
                const SizedBox(height: 5),
                Text(
                  _validationMessage!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _save,
          style: FilledButton.styleFrom(
            backgroundColor: MentalZenApp.sage,
            foregroundColor: Colors.white,
          ),
          child: Text(_isSaving ? 'Saving...' : 'Save entry'),
        ),
      ],
    );
  }
}

class JournalImagePreview extends StatefulWidget {
  const JournalImagePreview({required this.path, this.height = 100, super.key});

  final String path;
  final double height;

  @override
  State<JournalImagePreview> createState() => _JournalImagePreviewState();
}

class _JournalImagePreviewState extends State<JournalImagePreview> {
  late Future<Uint8List> _imageBytes;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(covariant JournalImagePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) _loadImage();
  }

  void _loadImage() {
    _imageBytes = JournalImageStorageService.instance.downloadJournalImage(
      widget.path,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _imageBytes,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ImagePlaceholder(
            message: 'Photo unavailable',
            height: widget.height,
          );
        }
        if (!snapshot.hasData) {
          return SizedBox(
            height: widget.height,
            child: const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.memory(
            snapshot.data!,
            width: double.infinity,
            height: widget.height,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => _ImagePlaceholder(
              message: 'Photo unavailable',
              height: widget.height,
            ),
          ),
        );
      },
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder({required this.message, this.height = 110});

  final String message;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F5F1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: Color(0xFF7A857D)),
      ),
    );
  }
}

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({required this.entries, super.key});

  final List<JournalEntry> entries;

  @override
  Widget build(BuildContext context) {
    final moodEntries =
        entries.where((entry) => entry.moodScore != null).toList()
          ..sort((a, b) => b.entryDate.compareTo(a.entryDate));

    final recent = moodEntries.take(7).toList();
    final enoughData = recent.length >= 3;
    final average = enoughData
        ? recent.map((entry) => entry.moodScore!).reduce((a, b) => a + b) /
              recent.length
        : 0.0;
    final averageMood = enoughData ? Mood.fromScore(average.round()) : null;
    final promptResult = ReflectivePromptEngine.generate(
      recent.map((entry) => entry.moodScore!),
    );
    final reflectivePromptsEnabled =
        FirebaseObservabilityService.instance.reflectivePromptsEnabled;
    final evaluation = ReflectivePromptEngine.evaluateSyntheticScenarios();

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              const _BrandHeader(),
              const SizedBox(height: 30),
              Text(
                'Your insights',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 7),
              const Text(
                'A gentle look at the check-ins you choose to record.',
              ),
              const SizedBox(height: 20),
              _PrototypeNotice(),
              const SizedBox(height: 18),
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Recent mood check-ins',
                      style: TextStyle(
                        color: MentalZenApp.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text('${recent.length} of 7 most recent mood entries'),
                    const SizedBox(height: 14),
                    if (!enoughData)
                      const Text(
                        'Add at least 3 mood check-ins to see a simple summary. With less data, Mental Zen avoids drawing conclusions.',
                      )
                    else ...[
                      Row(
                        children: [
                          Container(
                            height: 54,
                            width: 54,
                            decoration: BoxDecoration(
                              color: averageMood!.color,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              averageMood.emoji,
                              style: const TextStyle(fontSize: 26),
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Average score: ${average.toStringAsFixed(1)} / 5',
                                  style: const TextStyle(
                                    color: MentalZenApp.ink,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Closest mood label: ${averageMood.label}',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ...recent.map((entry) {
                        final mood = Mood.fromScore(entry.moodScore!);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Text(
                                mood.emoji,
                                style: const TextStyle(fontSize: 19),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(_formatDate(entry.entryDate)),
                              ),
                              Text(
                                mood.label,
                                style: const TextStyle(
                                  color: MentalZenApp.ink,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'A question to reflect on',
                      style: TextStyle(
                        color: MentalZenApp.ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      reflectivePromptsEnabled
                          ? promptResult.prompt
                          : ReflectivePromptEngine.fixedBaselinePrompt,
                    ),
                    const SizedBox(height: 9),
                    Text(
                      reflectivePromptsEnabled
                          ? 'Pattern: ${ReflectivePromptEngine.labelFor(promptResult.pattern)}'
                          : 'Personalized prompts are currently turned off by app configuration.',
                      style: const TextStyle(
                        color: MentalZenApp.sage,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      reflectivePromptsEnabled ? promptResult.rationale : 'The app is showing the fixed-wording fallback. Your mood and journal data remain in your private Firestore account.',
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'This is a bounded, rule-based reflection aid, not a diagnosis or clinical assessment. It may not describe your experience.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _SectionCard(
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  title: const Text(
                    'How reflective prompts are evaluated',
                    style: TextStyle(
                      color: MentalZenApp.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: const Text(
                    'Synthetic scenarios, fixed-wording baseline, and privacy boundary',
                  ),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ReflectivePromptEngine.privacyBoundary,
                            style: const TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Scenario pattern match: ${evaluation.personalizedMatches}/${evaluation.eligibleScenarios} (${(evaluation.personalizedCoverage * 100).toStringAsFixed(0)}%)',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: MentalZenApp.ink,
                            ),
                          ),
                          Text(
                            'Fixed wording baseline: ${evaluation.baselineContextMatches}/${evaluation.eligibleScenarios} pattern-specific matches; it returns the same generic question for every pattern.',
                            style: const TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Sparse-data abstention: ${evaluation.correctAbstentions}/${evaluation.sparseScenarios} correct.',
                            style: const TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Metric limitation: these results measure agreement with hand-authored synthetic labels, not whether people find the prompts helpful. No clinical outcome or user benefit is inferred. With fewer than three valid ratings, the engine abstains and shows fixed wording.',
                            style: TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Fixed-wording baseline:',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          const Text(
                            ReflectivePromptEngine.fixedBaselinePrompt,
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const _NonClinicalDisclosure(),
            ]),
          ),
        ),
      ],
    );
  }
}

class ResourcesScreen extends StatelessWidget {
  const ResourcesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              const _BrandHeader(),
              const SizedBox(height: 30),
              Text(
                'A little support',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 7),
              const Text(
                'Small practices and trusted places to find additional support.',
              ),
              const SizedBox(height: 20),
              _ResourceCard(
                icon: Icons.air_rounded,
                title: 'A moment to breathe',
                description: 'Pause for a comfortable breath. Notice the feeling of your feet on the floor and the space around you.',
              ),
              const SizedBox(height: 10),
              _ResourceCard(
                icon: Icons.edit_note_rounded,
                title: 'Try a short reflection',
                description: 'Write down one thing that felt difficult, one thing that helped, and one thing you need next.',
              ),
              const SizedBox(height: 10),
              _ResourceCard(
                icon: Icons.people_outline_rounded,
                title: 'Reach out to someone you trust',
                description: 'Consider contacting a friend, family member, or qualified professional for support.',
              ),
              const SizedBox(height: 18),
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Need immediate support?',
                      style: TextStyle(
                        color: MentalZenApp.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'In the United States, call or text 988 to reach the Suicide & Crisis Lifeline. If you or someone else is in immediate danger, call 911 or go to the nearest emergency department.',
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Mental Zen is not a crisis service, medical provider, or substitute for professional care.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const _NonClinicalDisclosure(),
              if (kDebugMode) ...[
                const SizedBox(height: 18),
                _SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Developer verification',
                        style: TextStyle(
                          color: MentalZenApp.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'This debug-only button intentionally crashes the app so you can verify that Firebase Crashlytics receives a test report. Do not use it during normal app use.',
                        style: TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: FirebaseCrashlytics.instance.crash,
                        icon: const Icon(Icons.bug_report_outlined),
                        label: const Text('Send Crashlytics test crash'),
                      ),
                    ],
                  ),
                ),
              ],
            ]),
          ),
        ),
      ],
    );
  }
}

class _ResourceCard extends StatelessWidget {
  const _ResourceCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _IconTile(
            icon: icon,
            color: const Color(0xFFE5ECE6),
            iconColor: MentalZenApp.sage,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: MentalZenApp.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(description),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class EntryPreviewCard extends StatelessWidget {
  const EntryPreviewCard({
    required this.entry,
    required this.onTap,
    this.onDelete,
    super.key,
  });

  final JournalEntry entry;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final mood = entry.moodScore == null
        ? null
        : Mood.fromScore(entry.moodScore!);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFECEDE7)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (mood != null) ...[
                Container(
                  height: 43,
                  width: 43,
                  decoration: BoxDecoration(
                    color: mood.color,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(mood.emoji, style: const TextStyle(fontSize: 22)),
                ),
                const SizedBox(width: 12),
              ] else ...[
                const _IconTile(
                  icon: Icons.edit_note_rounded,
                  color: Color(0xFFF0EDE3),
                  iconColor: Color(0xFF8A826D),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_formatDate(entry.entryDate)}${mood == null ? '' : ' · ${mood.label}'}',
                      style: const TextStyle(
                        color: MentalZenApp.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    if (entry.emotions.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        entry.emotions.join(' · '),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                    if (entry.text.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        entry.text,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ] else ...[
                      const SizedBox(height: 5),
                      const Text(
                        'Mood check-in',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                    if (entry.imagePath != null) ...[
                      const SizedBox(height: 9),
                      JournalImagePreview(path: entry.imagePath!, height: 92),
                    ],
                  ],
                ),
              ),
              if (onDelete != null)
                IconButton(
                  tooltip: 'Delete entry',
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF87928A),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({this.trailing});

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          height: 42,
          width: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFE5ECE6),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.spa_rounded, color: MentalZenApp.sage),
        ),
        const SizedBox(width: 11),
        const Text(
          'MENTAL ZEN',
          style: TextStyle(
            color: Color(0xFF52685A),
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
            fontSize: 13,
          ),
        ),
        const Spacer(),
        ?trailing,
      ],
    );
  }
}

class _PrototypeNotice extends StatelessWidget {
  const _PrototypeNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5DF),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFF0E4C8)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: Color(0xFF8A7445), size: 19),
          SizedBox(width: 9),
          Expanded(
            child: Text(
              'Your entries are saved to your private Firebase account. Only the signed-in account can read or change its journal records.',
              style: TextStyle(
                color: Color(0xFF6D5A35),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NonClinicalDisclosure extends StatelessWidget {
  const _NonClinicalDisclosure();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'Mental Zen supports journaling and self-reflection. It does not diagnose, treat, or replace professional mental health care.',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 11, color: Color(0xFF89928B), height: 1.4),
    );
  }
}

class _MoodButton extends StatelessWidget {
  const _MoodButton({
    required this.mood,
    required this.selected,
    required this.onTap,
  });

  final Mood mood;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 53,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE5ECE6) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? MentalZenApp.sage : Colors.transparent,
            width: 1.4,
          ),
        ),
        child: Column(
          children: [
            Container(
              height: 39,
              width: 39,
              decoration: BoxDecoration(
                color: mood.color,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(mood.emoji, style: const TextStyle(fontSize: 21)),
            ),
            const SizedBox(height: 5),
            Text(
              mood.label,
              style: const TextStyle(
                color: Color(0xFF69756D),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFECEDE7)),
      ),
      child: child,
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.icon,
    required this.color,
    required this.iconColor,
  });

  final IconData icon;
  final Color color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      width: 46,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: iconColor, size: 26),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      child: Column(
        children: [
          Container(
            height: 68,
            width: 68,
            decoration: const BoxDecoration(
              color: Color(0xFFE5ECE6),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: MentalZenApp.sage, size: 31),
          ),
          const SizedBox(height: 13),
          Text(
            title,
            style: const TextStyle(
              color: MentalZenApp.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

String _formatDate(DateTime date) {
  const weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${weekdays[date.weekday - 1]}, ${months[date.month - 1]} ${date.day}, ${date.year}';
}

bool _isSameDay(DateTime first, DateTime second) {
  return first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;
}

void _showAboutDialog(BuildContext context) {
  showAboutDialog(
    context: context,
    applicationName: 'Mental Zen',
    applicationVersion: '0.2.0',
    applicationLegalese: 'A private journaling and self-reflection project. Not a medical service.',
  );
}

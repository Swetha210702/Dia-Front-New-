import 'brand.dart';

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design.dart';
import 'shell.dart';
import 'forms.dart';
import 'fruits.dart';
import 'screens.dart';
import 'workspace.dart';
import 'connection.dart';
import 'team.dart';

const firebase = FirebaseOptions(
  apiKey: 'AIzaSyCF82V1fqIDsVyvnYIV09xwn2tnpgTxNXQ',
  appId: '1:35982429054:web:19816d8760c621a91a812f',
  messagingSenderId: '35982429054',
  projectId: 'dia-frontend',
  authDomain: 'dia-frontend.firebaseapp.com',
  storageBucket: 'dia-frontend.firebasestorage.app',
);

FirebaseOptions nativeFirebaseOptions() {
  const apiKey = String.fromEnvironment('DIA_FIREBASE_API_KEY');
  const appId = String.fromEnvironment('DIA_FIREBASE_APP_ID');
  if (defaultTargetPlatform == TargetPlatform.windows) {
    return firebase;
  }
  if (apiKey.isEmpty || appId.isEmpty) {
    throw StateError(
      'Register this platform in the dia-frontend Firebase project.',
    );
  }
  return FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: firebase.messagingSenderId,
    projectId: firebase.projectId,
    storageBucket: firebase.storageBucket,
    iosBundleId:
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)
        ? 'com.dietograms.dietograms'
        : null,
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: practiceTheme(Brightness.light),
      home: const Scaffold(
        body: Center(child: FruitLoader(label: 'Checking your session…')),
      ),
    ),
  );
  Object? failure;
  try {
    await Firebase.initializeApp(
      options: kIsWeb ? firebase : nativeFirebaseOptions(),
    ).timeout(const Duration(seconds: 20));
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
      // Optional web transport workaround for networks that buffer live streams.
      webExperimentalForceLongPolling:
          kIsWeb && bool.fromEnvironment('DIA_FIRESTORE_FORCE_LONG_POLLING'),
      webExperimentalAutoDetectLongPolling:
          kIsWeb && !bool.fromEnvironment('DIA_FIRESTORE_FORCE_LONG_POLLING'),
    );
  } catch (error) {
    failure = error;
  }
  runApp(Dietograms(startupFailure: failure));
}

class Dietograms extends StatefulWidget {
  const Dietograms({super.key, this.startupFailure});
  final Object? startupFailure;
  @override
  State<Dietograms> createState() => _DietogramsState();
}

class _DietogramsState extends State<Dietograms> {
  late final auth = initialResponseTimeout(
    FirebaseAuth.instance.authStateChanges(),
  );
  bool dark = false;
  @override
  void initState() {
    super.initState();
    unawaited(loadTheme());
  }

  Future<void> loadTheme() async {
    try {
      final preferences = await SharedPreferences.getInstance().timeout(
        const Duration(seconds: 3),
      );
      if (mounted) {
        setState(() => dark = preferences.getBool('dietograms.dark') ?? false);
      }
    } catch (_) {
      /* A preference failure must not block sign-in. */
    }
  }

  void toggleTheme() {
    setState(() => dark = !dark);
    unawaited(saveTheme(dark));
  }

  Future<void> saveTheme(bool value) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool('dietograms.dark', value);
    } catch (_) {
      /* Keep the chosen theme for this session. */
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Dietograms',
    debugShowCheckedModeBanner: false,
    theme: practiceTheme(Brightness.light),
    darkTheme: practiceTheme(Brightness.dark),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    onGenerateInitialRoutes: (name) => [
      MaterialPageRoute<void>(
        settings: RouteSettings(name: name),
        builder: (_) => gate(),
      ),
    ],
    home: gate(),
  );

  Widget gate() => widget.startupFailure != null
      ? Login(
          onTheme: toggleTheme,
          connectionError: widget.startupFailure is StateError
              ? 'Firebase configuration is required for this build.'
              : 'Firebase did not connect. Check your connection and retry.',
          onRetryConnection: () => main(),
        )
      : StreamBuilder<User?>(
          stream: auth,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Login(
                onTheme: toggleTheme,
                connectionError: 'The sign-in session could not be checked. Retry the connection.',
                onRetryConnection: () => main(),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(
                  child: FruitLoader(label: 'Checking your session…'),
                ),
              );
            }
            final user = snapshot.data;
            if (user == null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) {
                  Navigator.of(context).popUntil((route) => route.isFirst);
                }
              });
            }
            return user == null
                ? Login(onTheme: toggleTheme)
                : WorkspaceChooser(
                    key: ValueKey(user.uid),
                    user: user,
                    dark: dark,
                    toggle: toggleTheme,
                  );
          },
        );
}

class Login extends StatefulWidget {
  const Login({
    super.key,
    this.onTheme,
    this.connectionError,
    this.onRetryConnection,
  });
  final VoidCallback? onTheme, onRetryConnection;
  final String? connectionError;
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final email = TextEditingController(), password = TextEditingController();
  bool working = false;
  String error = '';
  bool showPassword = false;
  bool remember = false;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> authenticate({bool reset = false}) async {
    if (working) return;
    if (!email.text.contains('@') || (!reset && password.text.isEmpty)) {
      setState(
        () =>
            error = 'Enter your email address${reset ? '' : ' and password'}.',
      );
      return;
    }
    setState(() {
      working = true;
      error = '';
    });
    try {
      if (reset) {
        await FirebaseAuth.instance
            .sendPasswordResetEmail(email: email.text.trim())
            .timeout(const Duration(seconds: 20));
        if (mounted) {
          message(
            context,
            'If an account matches, a reset link has been sent.',
          );
        }
      } else {
        if (kIsWeb) {
          await FirebaseAuth.instance.setPersistence(
            remember ? Persistence.LOCAL : Persistence.SESSION,
          );
        }
        await FirebaseAuth.instance
            .signInWithEmailAndPassword(
              email: email.text.trim(),
              password: password.text,
            )
            .timeout(const Duration(seconds: 20));
      }
    } on TimeoutException {
      if (mounted) {
        setState(
          () => error = 'The request is taking too long. Check your connection before trying again.',
        );
      }
    } on FirebaseAuthException catch (exception) {
      if (!mounted) return;
      if (reset && exception.code == 'user-not-found') {
        message(context, 'If an account matches, a reset link has been sent.');
      } else {
        setState(
          () => error = exception.code == 'network-request-failed'
              ? 'Check your internet connection and try again.'
              : reset
              ? 'Password reset is unavailable. Try again later.'
              : 'Check your email and password.',
        );
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> googleSignIn() async {
    if (working) return;
    setState(() {
      working = true;
      error = '';
    });
    try {
      await FirebaseAuth.instance.setPersistence(
        remember ? Persistence.LOCAL : Persistence.SESSION,
      );
      await FirebaseAuth.instance.signInWithPopup(
        GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}),
      );
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(
          () => error = switch (e.code) {
            'popup-closed-by-user' || 'cancelled-popup-request' =>
              'Google sign-in was cancelled. You can try again.',
            'popup-blocked' => 'Allow the Google sign-in pop-up and try again.',
            'operation-not-allowed' =>
              'Google sign-in needs to be enabled in Firebase.',
            'unauthorized-domain' =>
              'This website address needs to be authorized in Firebase.',
            _ => 'Google sign-in could not be completed. Try again.',
          },
        );
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget brand() => const DietogramsLogo(
      width: 250,
      height: 88,
      alignment: Alignment.centerLeft,
    );
    final form = Card(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'DIETOGRAMS PROFESSIONAL',
                style: theme.textTheme.bodySmall?.copyWith(
                  letterSpacing: 2,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Welcome to your workspace.',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 10),
              Text(
                'Sign in to continue.',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
              if (widget.onRetryConnection != null)
                OutlinedButton.icon(
                  onPressed: widget.onRetryConnection,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry connection'),
                ),
              const SizedBox(height: 28),
              TextField(
                controller: email,
                enabled: !working && widget.connectionError == null,
                decoration: const InputDecoration(labelText: 'Email address'),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
              ),
              const SizedBox(height: 18),
              TextField(
                controller: password,
                enabled: !working && widget.connectionError == null,
                obscureText: !showPassword,
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    tooltip: showPassword ? 'Hide password' : 'Show password',
                    onPressed: () =>
                        setState(() => showPassword = !showPassword),
                    icon: Icon(
                      showPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                    ),
                  ),
                ),
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => authenticate(),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: working || widget.connectionError != null
                      ? null
                      : () => authenticate(reset: true),
                  child: const Text('Forgot password?'),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text(
                  'Remember me',
                  style: TextStyle(fontSize: 12),
                ),
                value: remember,
                onChanged: working
                    ? null
                    : (value) => setState(() => remember = value ?? false),
              ),
              if (error.isNotEmpty || widget.connectionError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    widget.connectionError ?? error,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              FilledButton(
                onPressed: working || widget.connectionError != null
                    ? null
                    : authenticate,
                child: Text(working ? 'Signing in…' : 'Sign in'),
              ),
              if (kIsWeb) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: working || widget.connectionError != null
                      ? null
                      : googleSignIn,
                  child: const Text('Continue with Google'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 700 ? 20 : 48,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1150),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: 'Change theme',
                      onPressed: widget.onTheme,
                      icon: Icon(
                        theme.brightness == Brightness.dark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  LayoutBuilder(
                    builder: (context, box) {
                      final story = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          brand(),
                          const SizedBox(height: 34),
                          Text(
                            'THOUGHTFUL NUTRITION. SIMPLER WORKDAYS.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              letterSpacing: 2,
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Your nutrition practice.\nConnected in one place.',
                            style: theme.textTheme.headlineLarge?.copyWith(
                              fontSize: box.maxWidth < 650 ? 32 : 46,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Text(
                            'Your clients, their progress, and every plan that helps them move forward.',
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.8,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (MediaQuery.sizeOf(context).width > 760) ...[
                            const SizedBox(height: 25),
                            const LoginFruitIllustration(),
                            const SizedBox(height: 25),
                            Text(
                              'Designed for the people behind healthier lives.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                          const SizedBox(height: 30),
                        ],
                      );
                      if (box.maxWidth < 850) {
                        return Column(children: [story, form]);
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 55),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(child: story),
                            const SizedBox(width: 80),
                            SizedBox(width: 440, child: form),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Dietograms · Nutrition Intelligence.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

bool requiresOwnerSetup(Workspace workspace) =>
    workspace.isOwner && workspace.get('settings/profile')['onboarded'] != true;

class Connected extends StatefulWidget {
  const Connected({
    super.key,
    required this.user,
    required this.dark,
    required this.toggle,
    this.workspaceId,
    this.onSwitchWorkspace,
  });
  final User user;
  final String? workspaceId;
  final VoidCallback? onSwitchWorkspace;
  final bool dark;
  final VoidCallback toggle;
  @override
  State<Connected> createState() => _ConnectedState();
}

class _ConnectedState extends State<Connected> {
  late Workspace workspace;

  @override
  void initState() {
    super.initState();
    workspace = Workspace(
      FirebaseFirestore.instance,
      widget.user.uid,
      workspaceId: widget.workspaceId,
      accountName: widget.user.displayName ?? '',
      accountEmail: widget.user.email ?? '',
    )..connect();
  }

  @override
  void dispose() {
    workspace.dispose();
    super.dispose();
  }

  void retry() {
    final previous = workspace;
    setState(
      () => workspace = Workspace(
        FirebaseFirestore.instance,
        widget.user.uid,
        workspaceId: widget.workspaceId,
        accountName: widget.user.displayName ?? '',
        accountEmail: widget.user.email ?? '',
      )..connect(),
    );
    previous.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: workspace,
    builder: (context, _) {
      if (!workspace.loaded || workspace.error != null) {
        if (workspace.error != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              Navigator.of(context).popUntil((route) => route.isFirst);
            }
          });
        }
        return Scaffold(
          appBar: AppBar(
            title: const Text('Dietograms'),
            actions: [
              TextButton(
                onPressed: FirebaseAuth.instance.signOut,
                child: const Text('Sign out'),
              ),
            ],
          ),
          body: Center(
            child: workspace.error == null
                ? const FruitLoader(label: 'Loading your workspace…')
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(switch (workspace.error) {
                        TimeoutException() => 'Your workspace did not respond. Check your connection and retry.',
                        FirebaseException(code: 'permission-denied') => 'Firebase denied access to your workspace. Check the Firestore rules.',
                        _ => 'Could not connect to your workspace.',
                      }),
                      TextButton(
                        onPressed: retry,
                        child: const Text('Retry connection'),
                      ),
                    ],
                  ),
          ),
        );
      }
      if (requiresOwnerSetup(workspace)) {
        return Onboarding(workspace: workspace, user: widget.user);
      }
      return PracticeShell(
        workspace: workspace,
        dark: widget.dark,
        toggle: widget.toggle,
        signOut: FirebaseAuth.instance.signOut,
        onSwitchWorkspace: widget.onSwitchWorkspace,
      );
    },
  );
}

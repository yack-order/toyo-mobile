import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'toyo.dart';
import 'profile.dart';
import 'submit.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ToyoApp(api: Toyo()));
}

const teal = Color(0xff006357);
const ink = Color(0xff122e32);

ThemeData theme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors = ColorScheme.fromSeed(seedColor: teal, brightness: brightness)
      .copyWith(
        primary: dark ? const Color(0xff78ddc3) : teal,
        surface: dark ? const Color(0xff112527) : const Color(0xfff6f6f0),
        onSurface: dark ? Colors.white : ink,
      );
  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? Colors.white10 : Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(60, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface,
      indicatorColor: dark ? Colors.teal.shade800 : const Color(0xffc0eddb),
      height: 72,
    ),
  );
}

class ToyoApp extends StatefulWidget {
  const ToyoApp({super.key, required this.api});
  final Toyo api;
  @override
  State<ToyoApp> createState() => _ToyoAppState();
}

class _ToyoAppState extends State<ToyoApp> {
  int tab = 0;
  bool busy = false, ready = false;
  String? error;
  Toyo get api => widget.api;
  @override
  void initState() {
    super.initState();
    initialize();
  }

  Future<void> initialize() async {
    try {
      await api.restore();
      if (!mounted) return;
      setState(() {
        ready = true;
        error = null;
      });
      if (api.signedIn) await fetchAccount();
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Unable to access private storage. Unlock your phone and try again.',
        );
      }
    }
  }

  Future<void> fetchAccount() async {
    try {
      await api.reload();
      if (mounted) setState(() => error = null);
    } on Problem catch (failure) {
      if (failure.status == 401) {
        await api.signOut();
      }
      if (mounted) setState(() => error = failure.message);
    } catch (e) {
      if (mounted) setState(() => error = describeFailure(e));
    }
  }

  Future<void> changeSession(bool login) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (login) {
        await api.authenticate();
        await fetchAccount();
      } else {
        await api.signOut();
        if (mounted) setState(() => tab = 0);
      }
    } on PlatformException catch (e) {
      if (mounted && e.code != 'CANCELED') {
        setState(
          () => error = 'Could not finish authentication. Please retry.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = describeFailure(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mode = api.account?['preferences']?['theme'];
    return MaterialApp(
      title: 'TOYO',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeMode: mode == 'dark'
          ? ThemeMode.dark
          : mode == 'light'
          ? ThemeMode.light
          : ThemeMode.system,
      home: Scaffold(
        appBar: AppBar(
          title: const Row(
            children: [
              Icon(Icons.style_rounded, color: Color(0xffeb734f), size: 30),
              SizedBox(width: 9),
              Text(
                'TOYO',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          actions: [
            if (ready && !busy)
              TextButton.icon(
                onPressed: () => api.signedIn
                    ? setState(() => tab = 1)
                    : changeSession(true),
                icon: Icon(
                  api.signedIn
                      ? Icons.account_circle_outlined
                      : Icons.login_rounded,
                ),
                label: Text(api.signedIn ? 'My profile' : 'Sign in'),
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                children: [
                  if (busy || (!ready && error == null))
                    const LinearProgressIndicator(),
                  if (error != null)
                    ListTile(
                      title: Text(error!),
                      trailing: TextButton(
                        onPressed: !ready
                            ? initialize
                            : api.signedIn
                            ? fetchAccount
                            : () => changeSession(true),
                        child: const Text('Retry'),
                      ),
                    ),
                  if (ready)
                    Expanded(
                      child: AbsorbPointer(
                        absorbing: busy,
                        child: IndexedStack(
                          index: tab,
                          children: [
                            SubmitLinks(
                              api: api,
                              login: () => changeSession(true),
                              onAccount: () => setState(() => tab = 1),
                            ),
                            if (api.signedIn)
                              Profile(
                                key: ValueKey(api.identity),
                                api: api,
                                logout: () => changeSession(false),
                                updated: () => setState(() {}),
                              )
                            else
                              Welcome(
                                login: () => changeSession(true),
                                submit: () => setState(() => tab = 0),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.add_link),
              label: 'Submit Links',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              label: 'Account',
            ),
          ],
        ),
      ),
    );
  }
}

String describeFailure(Object e) =>
    e is Problem ? e.message : 'Something went wrong. Please try again.';

class TitleLine extends StatelessWidget {
  final String title;
  const TitleLine(this.title, {super.key});
  @override
  Widget build(BuildContext context) => Text(
    title,
    style: Theme.of(context).textTheme.headlineLarge!.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -1.1,
    ),
  );
}

class WebLink extends StatelessWidget {
  final String label, path;
  const WebLink(this.label, this.path, {super.key});
  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.open_in_new, size: 17),
    label: Text(label),
    onPressed: () async {
      try {
        await openSite(path);
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Unable to open the TOYO website.')),
          );
        }
      }
    },
  );
}

class Welcome extends StatelessWidget {
  const Welcome({super.key, required this.login, required this.submit});
  final VoidCallback login, submit;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(22),
    children: [
      const TitleLine('Your TOYO account'),
      const SizedBox(height: 20),
      const Text(
        'Sign in to see your points, manage preferences and keep your submissions together.',
        style: TextStyle(fontSize: 17, height: 1.45),
      ),
      const SizedBox(height: 24),
      FilledButton(onPressed: login, child: const Text('Sign in')),
      OutlinedButton(onPressed: login, child: const Text('Create account')),
      const SizedBox(height: 16),
      const Text(
        'Both use a code sent to your email. A new email creates an account. Your first sign-in links guest submissions and eligible points from this phone to that account.',
      ),
      TextButton(onPressed: submit, child: const Text('Continue as guest')),
      const Wrap(
        children: [
          WebLink('Terms', '/terms'),
          WebLink('Privacy', '/privacy'),
          WebLink('Delete account', '/privacy/delete'),
        ],
      ),
    ],
  );
}

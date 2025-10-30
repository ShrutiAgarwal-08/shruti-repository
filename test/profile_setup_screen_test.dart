import 'package:assisted_living/app/routes/app_routes.dart';
import 'package:assisted_living/app/routes/route_generator.dart';
import 'package:assisted_living/bloc/auth/auth_bloc.dart';
import 'package:assisted_living/bloc/initial_profile_setup/initial_profile_setup_bloc.dart';
import 'package:assisted_living/presentation/screens/profile_setup_screen.dart';
import 'package:assisted_living/presentation/widgets/custom_button.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeStorage implements Storage {
  final Map<String, String?> _store = {};

  @override
  dynamic read(String key) => _store[key];

  @override
  Future<void> write(String key, value) async {
    _store[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _store.remove(key);
  }

  @override
  Future<void> clear() async {
    _store.clear();
  }

  @override
  Future<void> close() {
    throw UnimplementedError();
  }
}

class _FakeAssetLoader extends AssetLoader {
  const _FakeAssetLoader();

  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async {
    // Add all keys strings your widgets assert against
    return {
      "splash": {
        "moto": "Care. Connect. Comfort",
        "tagLine": "For Elders, With Elders",
        "getStarted": "Get started",
      },
      "exceptions": {
        "fetchExceptionMsg": "Internet connection error",
        "somethingWentWrongExceptionMsg": "Something went wrong",
        "unauthorizedRequestExceptionMsg":
            "Multiple device logins detected. Please relaunch the application to proceed.",
        "badRequestExceptionMsg": "Invalid request",
      },
      "errors": {
        "mobileNumberNotRegistered": "This mobile number is not registered.",
        "mobileNumberNotFilled": "Please enter mobile number",
        "invalidInputExceptionMsg": "Invalid input",
      },
      "profileSetup": {
        "profileSetup": "Profile Setup",
        "fullName": "Name",
        "birthYear": "Birth year",
        "gender": "Gender",
        "email": "Email",
        "fullNameHint": "Enter value",
        "emailHint": "Enter your email",
        "birthYearHint": "Select year",
        "save": "Save",
        "male": "Male",
        "female": "Female",
      },
      "updatePopup": {
        "mandatoryUpdateText":
            "A new version is required to continue using the app.",
        "flexibleUpdateText":
            "A newer version is available. Would you like to update now?",
      },
      "drawer": {
        "diary": "Diary",
        "feedback": "Feedback",
        "settings": "Settings",
        "contactUs": "Contact Us",
        "about": "About",
        "helpAndSupport": "Help & Support",
        "logOut": "Log Out",
        "language": "Language",
        "addMember": "Add Member",
        "editProfile": "Edit Profile",
      },
    };
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({
      'i18n_lang': 'en', // seed whatever your app reads
    });
    HydratedBloc.storage = FakeStorage();
    await EasyLocalization.ensureInitialized();
  });

  tearDown(() async {
    await HydratedBloc.storage.clear();
  });

  group('Profile Setup form validation', () {
    Future<void> pumpProfileSetup(WidgetTester tester) async {
      // make the surface roomy to avoid overflow with big paddings/fonts
      // tester.binding.window.physicalSizeTestValue = const Size(1440, 3040);
      tester.view.physicalSize = const Size(2000, 4000);
      // tester.binding.window.devicePixelRatioTestValue = 1.0;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        // tester.binding.window.clearPhysicalSizeTestValue();
        tester.view.resetPhysicalSize();
        // tester.binding.window.clearDevicePixelRatioTestValue();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('en'), Locale('hi')],
          fallbackLocale: const Locale('en'),
          startLocale: const Locale('en'),
          assetLoader: const _FakeAssetLoader(),
          path: 'unused',
          child: Builder(
            builder: (context) {
              return MultiBlocProvider(
                providers: [
                  BlocProvider(create: (_) => AuthBloc()),
                  BlocProvider(create: (_) => InitialProfileSetupBloc()),
                ],
                child: MaterialApp(
                  // 🔑 these three lines connect EasyLocalization to MaterialApp
                  locale: context.locale,
                  supportedLocales: context.supportedLocales,
                  localizationsDelegates: context.localizationDelegates,

                  initialRoute: AppRoutes.profileSetup,
                  onGenerateRoute: RouteGenerator.generateRoute,
                ),
              );
            },
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Profile Setup'), findsOneWidget);
    }

    CustomButton saveBtn(WidgetTester t) =>
        t.widget<CustomButton>(find.byKey(const Key('saveContinueBtn')));
    InitialProfileSetupBloc blocOf(WidgetTester t) =>
        BlocProvider.of<InitialProfileSetupBloc>(
          t.element(find.byType(ProfileSetup)),
        );

    testWidgets('Save button disabled until required fields valid', (
      tester,
    ) async {
      await pumpProfileSetup(tester);

      // Initially disabled
      expect(saveBtn(tester).isValid, isFalse);

      // Full name must be first + last
      await tester.enterText(
        find.byKey(const Key('fullNameField')),
        'Shruti A',
      );
      await tester.pump();
      expect(
        saveBtn(tester).isValid,
        isFalse,
        reason: 'birth year + gender missing',
      );

      // Drive the dropdown/radio via bloc
      final bloc = blocOf(tester);
      bloc.add(BirthYearChanged(DateTime.now().year.toString()));
      bloc.add(GenderChanged('Male'));
      await tester.pump();

      expect(
        saveBtn(tester).isValid,
        isTrue,
        reason: 'required fields satisfied',
      );
    });

    testWidgets('Email must be valid if provided', (tester) async {
      await pumpProfileSetup(tester);

      // Required fields
      await tester.enterText(
        find.byKey(const Key('fullNameField')),
        'Shruti A',
      );
      final bloc = blocOf(tester);
      bloc.add(BirthYearChanged(DateTime.now().year.toString()));
      bloc.add(GenderChanged('Female'));
      await tester.pump();
      expect(
        saveBtn(tester).isValid,
        isTrue,
        reason: 'email is optional if empty',
      );

      // Invalid email disables
      await tester.enterText(find.byKey(const Key('emailField')), 'bademail');
      await tester.pump();
      expect(saveBtn(tester).isValid, isFalse);

      // Valid email enables
      await tester.enterText(
        find.byKey(const Key('emailField')),
        'jane@example.com',
      );
      await tester.pump();
      expect(saveBtn(tester).isValid, isTrue);
    });

    testWidgets('Click Save & Continue navigates to dashboard', (tester) async {
      await pumpProfileSetup(tester);

      // Fill valid data
      await tester.enterText(
        find.byKey(const Key('fullNameField')),
        'Shruti A',
      );
      final bloc = blocOf(tester);
      bloc.add(BirthYearChanged(DateTime.now().year.toString()));
      bloc.add(GenderChanged('Male'));
      await tester.enterText(
        find.byKey(const Key('emailField')),
        'mark@domain.com',
      );
      await tester.pump();
      expect(saveBtn(tester).isValid, isTrue);

      // Tap save
      await tester.tap(find.byKey(const Key('saveContinueBtn')));
      await tester.pumpAndSettle();

      // Reached dashboard
      expect(find.text('Shruti A'), findsOneWidget);
    });
  });
}

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// Application name.
  ///
  /// In en, this message translates to:
  /// **'ParaBeacon'**
  String get appTitle;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @submit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get submit;

  /// No description provided for @preferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get preferences;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @aboutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'App details, version, and licenses'**
  String get aboutSubtitle;

  /// No description provided for @aboutDescription.
  ///
  /// In en, this message translates to:
  /// **'A cross-platform paraglider flight assistant with live vario audio, BLE sensors, mapping, and flight logging.'**
  String get aboutDescription;

  /// No description provided for @aboutApplicationDetails.
  ///
  /// In en, this message translates to:
  /// **'Application details'**
  String get aboutApplicationDetails;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get aboutVersion;

  /// No description provided for @aboutBuildNumber.
  ///
  /// In en, this message translates to:
  /// **'Build number'**
  String get aboutBuildNumber;

  /// No description provided for @aboutPackageId.
  ///
  /// In en, this message translates to:
  /// **'Package ID'**
  String get aboutPackageId;

  /// No description provided for @aboutPlatform.
  ///
  /// In en, this message translates to:
  /// **'Platform'**
  String get aboutPlatform;

  /// No description provided for @aboutAuthor.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get aboutAuthor;

  /// No description provided for @aboutPlatformWeb.
  ///
  /// In en, this message translates to:
  /// **'Web'**
  String get aboutPlatformWeb;

  /// No description provided for @aboutPlatformAndroid.
  ///
  /// In en, this message translates to:
  /// **'Android'**
  String get aboutPlatformAndroid;

  /// No description provided for @aboutPlatformIos.
  ///
  /// In en, this message translates to:
  /// **'iOS'**
  String get aboutPlatformIos;

  /// No description provided for @aboutPlatformLinux.
  ///
  /// In en, this message translates to:
  /// **'Linux'**
  String get aboutPlatformLinux;

  /// No description provided for @aboutPlatformMacos.
  ///
  /// In en, this message translates to:
  /// **'macOS'**
  String get aboutPlatformMacos;

  /// No description provided for @aboutPlatformWindows.
  ///
  /// In en, this message translates to:
  /// **'Windows'**
  String get aboutPlatformWindows;

  /// No description provided for @aboutPlatformFuchsia.
  ///
  /// In en, this message translates to:
  /// **'Fuchsia'**
  String get aboutPlatformFuchsia;

  /// No description provided for @aboutOpenSourceLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get aboutOpenSourceLicenses;

  /// No description provided for @aboutOpenSourceLicensesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View licenses for this app and its dependencies'**
  String get aboutOpenSourceLicensesSubtitle;

  /// No description provided for @aboutLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading app details…'**
  String get aboutLoading;

  /// No description provided for @aboutSphereTitle.
  ///
  /// In en, this message translates to:
  /// **'Contributor'**
  String get aboutSphereTitle;

  /// No description provided for @aboutSphereHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to rotate · it spins slowly on its own'**
  String get aboutSphereHint;

  /// No description provided for @aboutSphereSemantics.
  ///
  /// In en, this message translates to:
  /// **'Interactive 3D sphere displaying information.'**
  String get aboutSphereSemantics;

  /// No description provided for @preferencesSectionAccountFlight.
  ///
  /// In en, this message translates to:
  /// **'Accounts & flight'**
  String get preferencesSectionAccountFlight;

  /// No description provided for @preferencesSectionMapDisplay.
  ///
  /// In en, this message translates to:
  /// **'Map & display'**
  String get preferencesSectionMapDisplay;

  /// No description provided for @preferencesSectionSensorsRecording.
  ///
  /// In en, this message translates to:
  /// **'Sensors & recording'**
  String get preferencesSectionSensorsRecording;

  /// No description provided for @preferencesSectionAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio & announcements'**
  String get preferencesSectionAudio;

  /// No description provided for @interfaceConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Dashboard layout'**
  String get interfaceConfiguration;

  /// No description provided for @interfaceConfigurationImport.
  ///
  /// In en, this message translates to:
  /// **'Import dashboard layout'**
  String get interfaceConfigurationImport;

  /// No description provided for @interfaceConfigurationExport.
  ///
  /// In en, this message translates to:
  /// **'Export dashboard layout'**
  String get interfaceConfigurationExport;

  /// No description provided for @interfaceConfigurationImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace dashboard layout?'**
  String get interfaceConfigurationImportTitle;

  /// No description provided for @interfaceConfigurationImportConfirmation.
  ///
  /// In en, this message translates to:
  /// **'This replaces all dashboard pages and controls with the imported layout. Theme, language, account settings and flight records are not changed.'**
  String get interfaceConfigurationImportConfirmation;

  /// No description provided for @interfaceConfigurationImported.
  ///
  /// In en, this message translates to:
  /// **'Dashboard layout imported.'**
  String get interfaceConfigurationImported;

  /// No description provided for @interfaceConfigurationImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to import this dashboard layout. Check that the file is valid and compatible.'**
  String get interfaceConfigurationImportFailed;

  /// No description provided for @interfaceConfigurationExported.
  ///
  /// In en, this message translates to:
  /// **'Dashboard layout is ready to share.'**
  String get interfaceConfigurationExported;

  /// No description provided for @interfaceConfigurationExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to export the dashboard layout.'**
  String get interfaceConfigurationExportFailed;

  /// No description provided for @units.
  ///
  /// In en, this message translates to:
  /// **'Units'**
  String get units;

  /// No description provided for @unitsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose default units for dashboard controls'**
  String get unitsSubtitle;

  /// No description provided for @displaySettings.
  ///
  /// In en, this message translates to:
  /// **'Display settings'**
  String get displaySettings;

  /// No description provided for @displaySettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Configure default numeric precision'**
  String get displaySettingsSubtitle;

  /// No description provided for @defaultPrecision.
  ///
  /// In en, this message translates to:
  /// **'Default precision'**
  String get defaultPrecision;

  /// No description provided for @defaultPrecisionDescription.
  ///
  /// In en, this message translates to:
  /// **'When on, GPS accuracy, altitude, speed, climb rate and wind speed use one decimal place by default. When off, they use whole numbers. Custom precision settings are unchanged.'**
  String get defaultPrecisionDescription;

  /// No description provided for @largerFont.
  ///
  /// In en, this message translates to:
  /// **'Larger font'**
  String get largerFont;

  /// No description provided for @largerFontDescription.
  ///
  /// In en, this message translates to:
  /// **'Enlarge numeric readouts and tighten the spacing within dashboard controls.'**
  String get largerFontDescription;

  /// No description provided for @otherSettings.
  ///
  /// In en, this message translates to:
  /// **'Other settings'**
  String get otherSettings;

  /// No description provided for @otherSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Additional preferences'**
  String get otherSettingsSubtitle;

  /// No description provided for @networkUserAgentTitle.
  ///
  /// In en, this message translates to:
  /// **'Network User-Agent'**
  String get networkUserAgentTitle;

  /// No description provided for @networkUserAgentSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Applied to app network requests. Nominatim requests retain ParaBeacon identification; browsers and native map SDKs may override it.'**
  String get networkUserAgentSubtitle;

  /// No description provided for @networkUserAgentInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid User-Agent (1–512 characters, no control characters).'**
  String get networkUserAgentInvalid;

  /// No description provided for @networkUserAgentReset.
  ///
  /// In en, this message translates to:
  /// **'Use Chrome default'**
  String get networkUserAgentReset;

  /// No description provided for @paraBeaconServerAddressTitle.
  ///
  /// In en, this message translates to:
  /// **'ParaBeacon server address'**
  String get paraBeaconServerAddressTitle;

  /// No description provided for @paraBeaconServerAddressSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use a public server origin. HTTPS is recommended; HTTP sends data without encryption, so use it only with a trusted server. Local and private-network addresses are blocked. The address is saved immediately and takes effect on the next app startup; the current server stays active until then.'**
  String get paraBeaconServerAddressSubtitle;

  /// No description provided for @paraBeaconServerAddressSaved.
  ///
  /// In en, this message translates to:
  /// **'Server address saved. It will take effect the next time you start the app.'**
  String get paraBeaconServerAddressSaved;

  /// No description provided for @paraBeaconServerAddressInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a reachable public HTTP or HTTPS address, such as https://www.parabeacon.icu, with no path, username, or query.'**
  String get paraBeaconServerAddressInvalid;

  /// No description provided for @paraBeaconServerAddressReset.
  ///
  /// In en, this message translates to:
  /// **'Use default server'**
  String get paraBeaconServerAddressReset;

  /// No description provided for @shareCardMapSource.
  ///
  /// In en, this message translates to:
  /// **'Share card map source'**
  String get shareCardMapSource;

  /// No description provided for @shareCardMapSourceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose the basemap behind the flight track. None disables map tiles; selected tiles may be downloaded when sharing.'**
  String get shareCardMapSourceSubtitle;

  /// No description provided for @verticalSpeedAverageWindow.
  ///
  /// In en, this message translates to:
  /// **'Vertical speed averaging window'**
  String get verticalSpeedAverageWindow;

  /// No description provided for @competitionTaskRadiusReduction.
  ///
  /// In en, this message translates to:
  /// **'Competition cylinder radius reduction'**
  String get competitionTaskRadiusReduction;

  /// No description provided for @competitionTaskRadiusReductionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Applied to navigation and task geometry; displayed and exported task radii stay unchanged.'**
  String get competitionTaskRadiusReductionSubtitle;

  /// No description provided for @verticalSpeedAverageWindowBadge.
  ///
  /// In en, this message translates to:
  /// **'AVG · {seconds} s'**
  String verticalSpeedAverageWindowBadge(String seconds);

  /// No description provided for @flightDetailOutlierFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter climb/sink outliers'**
  String get flightDetailOutlierFilter;

  /// No description provided for @flightDetailOutlierFilterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use a local median/MAD check for flight details only. Saved samples are never changed.'**
  String get flightDetailOutlierFilterSubtitle;

  /// No description provided for @flightDetailOutlierSensitivity.
  ///
  /// In en, this message translates to:
  /// **'MAD sensitivity'**
  String get flightDetailOutlierSensitivity;

  /// No description provided for @flightDetailOutlierWindow.
  ///
  /// In en, this message translates to:
  /// **'Comparison window'**
  String get flightDetailOutlierWindow;

  /// No description provided for @flightDetailOutlierMaximumRate.
  ///
  /// In en, this message translates to:
  /// **'Maximum vertical speed'**
  String get flightDetailOutlierMaximumRate;

  /// No description provided for @unitAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get unitAltitude;

  /// No description provided for @unitSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get unitSpeed;

  /// No description provided for @unitVerticalSpeed.
  ///
  /// In en, this message translates to:
  /// **'Vertical speed'**
  String get unitVerticalSpeed;

  /// No description provided for @unitDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get unitDistance;

  /// No description provided for @unitPressure.
  ///
  /// In en, this message translates to:
  /// **'Pressure'**
  String get unitPressure;

  /// No description provided for @unitTemperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get unitTemperature;

  /// No description provided for @settingDisplayUnit.
  ///
  /// In en, this message translates to:
  /// **'Display unit'**
  String get settingDisplayUnit;

  /// No description provided for @settingUnitDefault.
  ///
  /// In en, this message translates to:
  /// **'Use Preferences default'**
  String get settingUnitDefault;

  /// No description provided for @unitMeters.
  ///
  /// In en, this message translates to:
  /// **'Meters (m)'**
  String get unitMeters;

  /// No description provided for @unitFeet.
  ///
  /// In en, this message translates to:
  /// **'Feet (ft)'**
  String get unitFeet;

  /// No description provided for @unitKilometersPerHour.
  ///
  /// In en, this message translates to:
  /// **'Kilometers per hour (km/h)'**
  String get unitKilometersPerHour;

  /// No description provided for @unitMetersPerSecond.
  ///
  /// In en, this message translates to:
  /// **'Meters per second (m/s)'**
  String get unitMetersPerSecond;

  /// No description provided for @unitMilesPerHour.
  ///
  /// In en, this message translates to:
  /// **'Miles per hour (mph)'**
  String get unitMilesPerHour;

  /// No description provided for @unitKnots.
  ///
  /// In en, this message translates to:
  /// **'Knots (kn)'**
  String get unitKnots;

  /// No description provided for @unitFeetPerMinute.
  ///
  /// In en, this message translates to:
  /// **'Feet per minute (ft/min)'**
  String get unitFeetPerMinute;

  /// No description provided for @unitAutomaticDistance.
  ///
  /// In en, this message translates to:
  /// **'Automatic (m/km)'**
  String get unitAutomaticDistance;

  /// No description provided for @unitKilometers.
  ///
  /// In en, this message translates to:
  /// **'Kilometers (km)'**
  String get unitKilometers;

  /// No description provided for @unitMiles.
  ///
  /// In en, this message translates to:
  /// **'Miles (mi)'**
  String get unitMiles;

  /// No description provided for @unitHectopascals.
  ///
  /// In en, this message translates to:
  /// **'Hectopascals (hPa)'**
  String get unitHectopascals;

  /// No description provided for @unitInchesOfMercury.
  ///
  /// In en, this message translates to:
  /// **'Inches of mercury (inHg)'**
  String get unitInchesOfMercury;

  /// No description provided for @unitCelsius.
  ///
  /// In en, this message translates to:
  /// **'Celsius (°C)'**
  String get unitCelsius;

  /// No description provided for @unitFahrenheit.
  ///
  /// In en, this message translates to:
  /// **'Fahrenheit (°F)'**
  String get unitFahrenheit;

  /// No description provided for @accounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get accounts;

  /// No description provided for @accountsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage your ParaBeacon, ASFC and XContest accounts'**
  String get accountsSubtitle;

  /// No description provided for @paraBeaconAccount.
  ///
  /// In en, this message translates to:
  /// **'ParaBeacon account'**
  String get paraBeaconAccount;

  /// No description provided for @paraBeaconAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in or create a ParaBeacon account'**
  String get paraBeaconAccountSubtitle;

  /// No description provided for @accountSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get accountSignedIn;

  /// No description provided for @accountNotSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Not signed in'**
  String get accountNotSignedIn;

  /// No description provided for @accountSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get accountSignIn;

  /// No description provided for @accountCreate.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get accountCreate;

  /// No description provided for @accountUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get accountUsername;

  /// No description provided for @accountIdentifier.
  ///
  /// In en, this message translates to:
  /// **'Username or email'**
  String get accountIdentifier;

  /// No description provided for @accountEmailOptional.
  ///
  /// In en, this message translates to:
  /// **'Email (optional)'**
  String get accountEmailOptional;

  /// No description provided for @accountUsernameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your username or email.'**
  String get accountUsernameRequired;

  /// No description provided for @accountUsernameLength.
  ///
  /// In en, this message translates to:
  /// **'Username must be 3–32 characters.'**
  String get accountUsernameLength;

  /// No description provided for @accountEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get accountEmailInvalid;

  /// No description provided for @accountPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get accountPassword;

  /// No description provided for @accountPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your password.'**
  String get accountPasswordRequired;

  /// No description provided for @accountPasswordMinimum.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters.'**
  String get accountPasswordMinimum;

  /// No description provided for @accountPasswordMaximum.
  ///
  /// In en, this message translates to:
  /// **'Password cannot exceed 72 UTF-8 bytes.'**
  String get accountPasswordMaximum;

  /// No description provided for @accountCurrentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get accountCurrentPassword;

  /// No description provided for @accountCurrentPasswordIncorrect.
  ///
  /// In en, this message translates to:
  /// **'The current password is incorrect.'**
  String get accountCurrentPasswordIncorrect;

  /// No description provided for @accountSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Sign in again and retry.'**
  String get accountSessionExpired;

  /// No description provided for @accountNewPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get accountNewPassword;

  /// No description provided for @accountPasswordUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Choose a new password different from your current one.'**
  String get accountPasswordUnchanged;

  /// No description provided for @accountChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get accountChangePassword;

  /// No description provided for @accountPasswordChanged.
  ///
  /// In en, this message translates to:
  /// **'Password changed. Sign in again with your new password.'**
  String get accountPasswordChanged;

  /// No description provided for @accountConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get accountConfirmPassword;

  /// No description provided for @accountPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get accountPasswordMismatch;

  /// No description provided for @accountMemberSince.
  ///
  /// In en, this message translates to:
  /// **'Member since'**
  String get accountMemberSince;

  /// No description provided for @accountDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display name for live tracking'**
  String get accountDisplayName;

  /// No description provided for @accountDisplayNameSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Optional, 1–48 characters. Leave blank to show your username instead.'**
  String get accountDisplayNameSubtitle;

  /// No description provided for @accountDisplayNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use up to 48 characters without line breaks or control characters.'**
  String get accountDisplayNameInvalid;

  /// No description provided for @accountDisplayNameSaved.
  ///
  /// In en, this message translates to:
  /// **'Display name saved.'**
  String get accountDisplayNameSaved;

  /// No description provided for @accountProfileDetailsButton.
  ///
  /// In en, this message translates to:
  /// **'Profile details'**
  String get accountProfileDetailsButton;

  /// No description provided for @accountProfileDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'My profile'**
  String get accountProfileDetailsTitle;

  /// No description provided for @accountProfileSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to view your profile.'**
  String get accountProfileSignInRequired;

  /// No description provided for @accountProfileName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get accountProfileName;

  /// No description provided for @accountProfileIntroduction.
  ///
  /// In en, this message translates to:
  /// **'Introduction'**
  String get accountProfileIntroduction;

  /// No description provided for @accountProfileGender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get accountProfileGender;

  /// No description provided for @accountProfileBirthday.
  ///
  /// In en, this message translates to:
  /// **'Birthday'**
  String get accountProfileBirthday;

  /// No description provided for @accountProfileNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get accountProfileNotSet;

  /// No description provided for @accountGenderMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get accountGenderMale;

  /// No description provided for @accountGenderFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get accountGenderFemale;

  /// No description provided for @accountGenderOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get accountGenderOther;

  /// No description provided for @accountGenderPreferNotToSay.
  ///
  /// In en, this message translates to:
  /// **'Prefer not to say'**
  String get accountGenderPreferNotToSay;

  /// No description provided for @accountIntroductionHint.
  ///
  /// In en, this message translates to:
  /// **'Add a short introduction'**
  String get accountIntroductionHint;

  /// No description provided for @accountProfileFieldSaved.
  ///
  /// In en, this message translates to:
  /// **'Profile details updated.'**
  String get accountProfileFieldSaved;

  /// No description provided for @accountProfileFieldInvalid.
  ///
  /// In en, this message translates to:
  /// **'Check this profile detail and try again.'**
  String get accountProfileFieldInvalid;

  /// No description provided for @accountProfileImage.
  ///
  /// In en, this message translates to:
  /// **'Profile image'**
  String get accountProfileImage;

  /// No description provided for @accountChangeProfileImage.
  ///
  /// In en, this message translates to:
  /// **'Change profile image'**
  String get accountChangeProfileImage;

  /// No description provided for @accountCropProfileImage.
  ///
  /// In en, this message translates to:
  /// **'Edit profile image'**
  String get accountCropProfileImage;

  /// No description provided for @accountCropInstructions.
  ///
  /// In en, this message translates to:
  /// **'Drag to position the image and pinch or use two fingers to zoom.'**
  String get accountCropInstructions;

  /// No description provided for @accountCropAndUpload.
  ///
  /// In en, this message translates to:
  /// **'Crop and upload'**
  String get accountCropAndUpload;

  /// No description provided for @accountRemoveProfileImage.
  ///
  /// In en, this message translates to:
  /// **'Remove profile image'**
  String get accountRemoveProfileImage;

  /// No description provided for @accountResetProfileImage.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get accountResetProfileImage;

  /// No description provided for @accountDownloadProfileImage.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get accountDownloadProfileImage;

  /// No description provided for @accountDownloadingProfileImage.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get accountDownloadingProfileImage;

  /// No description provided for @accountProfileImageDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Profile image saved to your gallery.'**
  String get accountProfileImageDownloaded;

  /// No description provided for @accountProfileImageDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the profile image.'**
  String get accountProfileImageDownloadFailed;

  /// No description provided for @accountProfileImageSaved.
  ///
  /// In en, this message translates to:
  /// **'Profile image updated.'**
  String get accountProfileImageSaved;

  /// No description provided for @accountProfileImageRemoved.
  ///
  /// In en, this message translates to:
  /// **'Profile image removed.'**
  String get accountProfileImageRemoved;

  /// No description provided for @accountInvalidProfileImage.
  ///
  /// In en, this message translates to:
  /// **'Choose a supported image under 32 MB and 12 megapixels.'**
  String get accountInvalidProfileImage;

  /// No description provided for @accountSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get accountSignOut;

  /// No description provided for @accountSignOutOtherDevices.
  ///
  /// In en, this message translates to:
  /// **'Sign out other devices'**
  String get accountSignOutOtherDevices;

  /// No description provided for @accountSignOutOtherDevicesConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out other devices?'**
  String get accountSignOutOtherDevicesConfirmTitle;

  /// No description provided for @accountSignOutOtherDevicesConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Other devices signed in to this account will be signed out. This device stays signed in.'**
  String get accountSignOutOtherDevicesConfirmBody;

  /// No description provided for @accountOtherDevicesSignedOut.
  ///
  /// In en, this message translates to:
  /// **'Other devices signed out.'**
  String get accountOtherDevicesSignedOut;

  /// No description provided for @accountNoOtherDevicesSignedIn.
  ///
  /// In en, this message translates to:
  /// **'No other devices were signed in.'**
  String get accountNoOtherDevicesSignedIn;

  /// No description provided for @accountPleaseWait.
  ///
  /// In en, this message translates to:
  /// **'Please wait…'**
  String get accountPleaseWait;

  /// No description provided for @accountSecureSession.
  ///
  /// In en, this message translates to:
  /// **'Your sign-in token is stored securely on this device.'**
  String get accountSecureSession;

  /// No description provided for @accountErrorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'The username/email or password is incorrect.'**
  String get accountErrorInvalidCredentials;

  /// No description provided for @accountErrorAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'That username or email is already in use.'**
  String get accountErrorAlreadyExists;

  /// No description provided for @accountErrorInvalidInput.
  ///
  /// In en, this message translates to:
  /// **'Check your details and try again.'**
  String get accountErrorInvalidInput;

  /// No description provided for @accountErrorConnection.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to ParaBeacon. Try again.'**
  String get accountErrorConnection;

  /// No description provided for @accountErrorStorage.
  ///
  /// In en, this message translates to:
  /// **'Could not securely store your sign-in on this device.'**
  String get accountErrorStorage;

  /// No description provided for @accountErrorService.
  ///
  /// In en, this message translates to:
  /// **'The account service is temporarily unavailable.'**
  String get accountErrorService;

  /// No description provided for @aircraft.
  ///
  /// In en, this message translates to:
  /// **'Aircraft'**
  String get aircraft;

  /// No description provided for @aircraftSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Configure aircraft type, model and flight performance'**
  String get aircraftSubtitle;

  /// No description provided for @chatTitle.
  ///
  /// In en, this message translates to:
  /// **'Pilot Chat'**
  String get chatTitle;

  /// No description provided for @chatSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Worldwide public chat, pilot-number channels, and direct messages.'**
  String get chatSubtitle;

  /// No description provided for @chatWorldwide.
  ///
  /// In en, this message translates to:
  /// **'Worldwide'**
  String get chatWorldwide;

  /// No description provided for @chatChannel.
  ///
  /// In en, this message translates to:
  /// **'Channel'**
  String get chatChannel;

  /// No description provided for @chatDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get chatDirect;

  /// No description provided for @chatConversations.
  ///
  /// In en, this message translates to:
  /// **'Conversations'**
  String get chatConversations;

  /// No description provided for @chatPilotOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get chatPilotOnline;

  /// No description provided for @chatPilotOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get chatPilotOffline;

  /// No description provided for @chatLastChatTime.
  ///
  /// In en, this message translates to:
  /// **'Last chat {time}'**
  String chatLastChatTime(String time);

  /// No description provided for @chatNotificationChannelName.
  ///
  /// In en, this message translates to:
  /// **'Pilot Chat messages'**
  String get chatNotificationChannelName;

  /// No description provided for @chatNotificationChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'Alerts for new messages from other pilots.'**
  String get chatNotificationChannelDescription;

  /// No description provided for @chatNotificationSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Pilot Chat notifications'**
  String get chatNotificationSettingsTitle;

  /// No description provided for @chatNotificationSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose which new messages appear as Android notifications.'**
  String get chatNotificationSettingsSubtitle;

  /// No description provided for @chatNotificationWorldwide.
  ///
  /// In en, this message translates to:
  /// **'Worldwide messages'**
  String get chatNotificationWorldwide;

  /// No description provided for @chatNotificationChannel.
  ///
  /// In en, this message translates to:
  /// **'Channel messages'**
  String get chatNotificationChannel;

  /// No description provided for @chatNotificationDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct messages'**
  String get chatNotificationDirect;

  /// No description provided for @chatNewMessageFrom.
  ///
  /// In en, this message translates to:
  /// **'New message from {sender}'**
  String chatNewMessageFrom(String sender);

  /// No description provided for @chatUnreadMessages.
  ///
  /// In en, this message translates to:
  /// **'{count} unread messages'**
  String chatUnreadMessages(int count);

  /// No description provided for @chatRead.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get chatRead;

  /// No description provided for @chatNotRead.
  ///
  /// In en, this message translates to:
  /// **'Not read'**
  String get chatNotRead;

  /// No description provided for @chatReaderCount.
  ///
  /// In en, this message translates to:
  /// **'Read by {count}'**
  String chatReaderCount(int count);

  /// No description provided for @chatPinConversation.
  ///
  /// In en, this message translates to:
  /// **'Pin conversation'**
  String get chatPinConversation;

  /// No description provided for @chatUnpinConversation.
  ///
  /// In en, this message translates to:
  /// **'Unpin conversation'**
  String get chatUnpinConversation;

  /// No description provided for @chatConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get chatConnected;

  /// No description provided for @chatConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to chat…'**
  String get chatConnecting;

  /// No description provided for @chatNoMessages.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. Start the conversation.'**
  String get chatNoMessages;

  /// No description provided for @chatSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to send and receive pilot chat messages.'**
  String get chatSignInRequired;

  /// No description provided for @chatMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Write a message'**
  String get chatMessageHint;

  /// No description provided for @chatEmojiPicker.
  ///
  /// In en, this message translates to:
  /// **'Insert emoji'**
  String get chatEmojiPicker;

  /// No description provided for @chatChooseEmoji.
  ///
  /// In en, this message translates to:
  /// **'Choose an emoji'**
  String get chatChooseEmoji;

  /// No description provided for @chatAttachMedia.
  ///
  /// In en, this message translates to:
  /// **'Add to chat'**
  String get chatAttachMedia;

  /// No description provided for @chatSendImage.
  ///
  /// In en, this message translates to:
  /// **'Send image'**
  String get chatSendImage;

  /// No description provided for @chatShareLocation.
  ///
  /// In en, this message translates to:
  /// **'Choose location'**
  String get chatShareLocation;

  /// No description provided for @chatRecordVoice.
  ///
  /// In en, this message translates to:
  /// **'Record voice message'**
  String get chatRecordVoice;

  /// No description provided for @chatStopVoiceRecording.
  ///
  /// In en, this message translates to:
  /// **'Send voice message'**
  String get chatStopVoiceRecording;

  /// No description provided for @chatCancelVoiceRecording.
  ///
  /// In en, this message translates to:
  /// **'Discard voice recording'**
  String get chatCancelVoiceRecording;

  /// No description provided for @chatRecordingVoice.
  ///
  /// In en, this message translates to:
  /// **'Recording voice message'**
  String get chatRecordingVoice;

  /// No description provided for @chatVoicePaused.
  ///
  /// In en, this message translates to:
  /// **'Recording paused'**
  String get chatVoicePaused;

  /// No description provided for @chatPauseVoice.
  ///
  /// In en, this message translates to:
  /// **'Pause recording'**
  String get chatPauseVoice;

  /// No description provided for @chatResumeVoice.
  ///
  /// In en, this message translates to:
  /// **'Resume recording'**
  String get chatResumeVoice;

  /// No description provided for @chatSendingVoice.
  ///
  /// In en, this message translates to:
  /// **'Sending voice message…'**
  String get chatSendingVoice;

  /// No description provided for @chatDiscardingVoice.
  ///
  /// In en, this message translates to:
  /// **'Discarding recording…'**
  String get chatDiscardingVoice;

  /// No description provided for @chatJumpToLatest.
  ///
  /// In en, this message translates to:
  /// **'Jump to latest messages'**
  String get chatJumpToLatest;

  /// No description provided for @chatToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get chatToday;

  /// No description provided for @chatOpenLocation.
  ///
  /// In en, this message translates to:
  /// **'Open location in maps'**
  String get chatOpenLocation;

  /// No description provided for @chatOpenLocationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the map application.'**
  String get chatOpenLocationFailed;

  /// No description provided for @chatChooseLocation.
  ///
  /// In en, this message translates to:
  /// **'Choose location on map'**
  String get chatChooseLocation;

  /// No description provided for @chatNavigate.
  ///
  /// In en, this message translates to:
  /// **'Navigate'**
  String get chatNavigate;

  /// No description provided for @chatNavigateWith.
  ///
  /// In en, this message translates to:
  /// **'Navigate with'**
  String get chatNavigateWith;

  /// No description provided for @chatNoNavigationApps.
  ///
  /// In en, this message translates to:
  /// **'No compatible navigation apps are available.'**
  String get chatNoNavigationApps;

  /// No description provided for @chatNavigationLaunchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the selected navigation app.'**
  String get chatNavigationLaunchFailed;

  /// No description provided for @chatImageMessage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get chatImageMessage;

  /// No description provided for @chatDownloadImage.
  ///
  /// In en, this message translates to:
  /// **'Save image'**
  String get chatDownloadImage;

  /// No description provided for @chatDownloadingImage.
  ///
  /// In en, this message translates to:
  /// **'Saving image…'**
  String get chatDownloadingImage;

  /// No description provided for @chatImageDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Image saved to your gallery.'**
  String get chatImageDownloaded;

  /// No description provided for @chatImageDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the image.'**
  String get chatImageDownloadFailed;

  /// No description provided for @chatVoiceMessage.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get chatVoiceMessage;

  /// No description provided for @chatLocationMessage.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get chatLocationMessage;

  /// No description provided for @chatMediaTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This file is too large or unsupported.'**
  String get chatMediaTooLarge;

  /// No description provided for @chatMediaSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send this attachment. Please try again.'**
  String get chatMediaSendFailed;

  /// No description provided for @chatLocationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not get your current location.'**
  String get chatLocationUnavailable;

  /// No description provided for @chatMicrophoneDenied.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission is required to record a voice message.'**
  String get chatMicrophoneDenied;

  /// No description provided for @chatVoiceRecordFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not record the voice message.'**
  String get chatVoiceRecordFailed;

  /// No description provided for @chatSend.
  ///
  /// In en, this message translates to:
  /// **'Send message'**
  String get chatSend;

  /// No description provided for @chatSearchAccounts.
  ///
  /// In en, this message translates to:
  /// **'Find a pilot'**
  String get chatSearchAccounts;

  /// No description provided for @chatSearchAccountsHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name or username'**
  String get chatSearchAccountsHint;

  /// No description provided for @chatSearchMinimum.
  ///
  /// In en, this message translates to:
  /// **'Enter at least 2 characters to search.'**
  String get chatSearchMinimum;

  /// No description provided for @chatNoAccountsFound.
  ///
  /// In en, this message translates to:
  /// **'No pilots found.'**
  String get chatNoAccountsFound;

  /// No description provided for @chatChangeRecipient.
  ///
  /// In en, this message translates to:
  /// **'Choose another pilot'**
  String get chatChangeRecipient;

  /// No description provided for @chatSelectRecipient.
  ///
  /// In en, this message translates to:
  /// **'Choose a pilot before sending a private message.'**
  String get chatSelectRecipient;

  /// No description provided for @chatChannelNumber.
  ///
  /// In en, this message translates to:
  /// **'Channel {number}'**
  String chatChannelNumber(String number);

  /// No description provided for @chatUsesLiveTrackingFilter.
  ///
  /// In en, this message translates to:
  /// **'Uses your account\'s selected radio-frequency channel.'**
  String get chatUsesLiveTrackingFilter;

  /// No description provided for @chatOpenConversation.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get chatOpenConversation;

  /// No description provided for @chatPilotNotFound.
  ///
  /// In en, this message translates to:
  /// **'This pilot is no longer available.'**
  String get chatPilotNotFound;

  /// No description provided for @chatRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Please wait a moment before sending another message.'**
  String get chatRateLimited;

  /// No description provided for @chatInvalidMessage.
  ///
  /// In en, this message translates to:
  /// **'That message is invalid or too long.'**
  String get chatInvalidMessage;

  /// No description provided for @chatServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Chat is temporarily unavailable.'**
  String get chatServiceUnavailable;

  /// No description provided for @chatPartnerSharingLocation.
  ///
  /// In en, this message translates to:
  /// **'This pilot is sharing their live location'**
  String get chatPartnerSharingLocation;

  /// No description provided for @chatPartnerNotSharingLocation.
  ///
  /// In en, this message translates to:
  /// **'This pilot is not currently sharing their location'**
  String get chatPartnerNotSharingLocation;

  /// No description provided for @chatCheckingLocationStatus.
  ///
  /// In en, this message translates to:
  /// **'Checking location-sharing status…'**
  String get chatCheckingLocationStatus;

  /// No description provided for @liveTracking.
  ///
  /// In en, this message translates to:
  /// **'LiveTracking'**
  String get liveTracking;

  /// No description provided for @liveTrackingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in, then choose whether to share live flight data with XContest, ParaBeacon, or both.'**
  String get liveTrackingSubtitle;

  /// No description provided for @positionSharingTitle.
  ///
  /// In en, this message translates to:
  /// **'Position sharing'**
  String get positionSharingTitle;

  /// No description provided for @positionSharingShareAction.
  ///
  /// In en, this message translates to:
  /// **'Share my position'**
  String get positionSharingShareAction;

  /// No description provided for @positionSharingCountdown.
  ///
  /// In en, this message translates to:
  /// **'This prompt closes in {seconds} sec'**
  String positionSharingCountdown(int seconds);

  /// No description provided for @positionSharingPromptBody.
  ///
  /// In en, this message translates to:
  /// **'Choosing to share resumes your enabled destinations. The first time, it enables services you are currently signed in to. Live data is sent only during active flights.'**
  String get positionSharingPromptBody;

  /// No description provided for @positionSharingDisableAction.
  ///
  /// In en, this message translates to:
  /// **'Disable sharing'**
  String get positionSharingDisableAction;

  /// No description provided for @positionSharingDisableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pause sharing for now. This prompt will appear again the next time you open the app.'**
  String get positionSharingDisableSubtitle;

  /// No description provided for @liveTrackingXContestSync.
  ///
  /// In en, this message translates to:
  /// **'Sync to XContest'**
  String get liveTrackingXContestSync;

  /// No description provided for @liveTrackingXContestSyncSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send live flight data to your XContest account.'**
  String get liveTrackingXContestSyncSubtitle;

  /// No description provided for @liveTrackingXContestSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to XContest to enable this switch.'**
  String get liveTrackingXContestSignInRequired;

  /// No description provided for @liveTrackingParaBeaconSync.
  ///
  /// In en, this message translates to:
  /// **'Sync to ParaBeacon'**
  String get liveTrackingParaBeaconSync;

  /// No description provided for @liveTrackingParaBeaconSyncSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send live flight data to ParaBeacon.'**
  String get liveTrackingParaBeaconSyncSubtitle;

  /// No description provided for @liveTrackingParaBeaconSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to ParaBeacon to enable this switch.'**
  String get liveTrackingParaBeaconSignInRequired;

  /// No description provided for @liveTrackingRequiresXContest.
  ///
  /// In en, this message translates to:
  /// **'Sign in to XContest or ParaBeacon to enable a live-tracking destination.'**
  String get liveTrackingRequiresXContest;

  /// No description provided for @liveTrackingNoDestinationSelected.
  ///
  /// In en, this message translates to:
  /// **'Turn on at least one signed-in destination to share live data.'**
  String get liveTrackingNoDestinationSelected;

  /// No description provided for @liveTrackingProxyToken.
  ///
  /// In en, this message translates to:
  /// **'Proxy access token'**
  String get liveTrackingProxyToken;

  /// No description provided for @liveTrackingProxyTokenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Stored securely on this device and sent only to your configured ParaBeacon proxy.'**
  String get liveTrackingProxyTokenSubtitle;

  /// No description provided for @liveTrackingConfigInvalid.
  ///
  /// In en, this message translates to:
  /// **'Live tracking configuration could not be loaded. Check the bundled JSON configuration.'**
  String get liveTrackingConfigInvalid;

  /// No description provided for @liveTrackingProxyAuthRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the bearer token issued by your ParaBeacon proxy before tracking can start.'**
  String get liveTrackingProxyAuthRequired;

  /// No description provided for @liveTrackingConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to XContest LiveTrack…'**
  String get liveTrackingConnecting;

  /// No description provided for @liveTrackingConnected.
  ///
  /// In en, this message translates to:
  /// **'XContest LiveTrack session active; flight points are uploading.'**
  String get liveTrackingConnected;

  /// No description provided for @liveTrackingRetrying.
  ///
  /// In en, this message translates to:
  /// **'XContest LiveTrack connection failed; queued points will retry automatically.'**
  String get liveTrackingRetrying;

  /// No description provided for @liveTrackingFailed.
  ///
  /// In en, this message translates to:
  /// **'XContest LiveTrack could not start. Check the connection and account.'**
  String get liveTrackingFailed;

  /// No description provided for @liveTrackingClaimContest.
  ///
  /// In en, this message translates to:
  /// **'Claim contest flight'**
  String get liveTrackingClaimContest;

  /// No description provided for @liveTrackingClaimContestSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Claim the flight for an XContest competition'**
  String get liveTrackingClaimContestSubtitle;

  /// No description provided for @liveTrackingClaimContestLockedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Contest claiming is locked after live tracking starts. You can change it for the next flight.'**
  String get liveTrackingClaimContestLockedSubtitle;

  /// No description provided for @liveTrackingXContestAutoUpload.
  ///
  /// In en, this message translates to:
  /// **'Claim to XContest automatically'**
  String get liveTrackingXContestAutoUpload;

  /// No description provided for @liveTrackingXContestAutoUploadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'After landing, wait 60 seconds then upload the IGC privately. Pending uploads retry when the app returns online or to the foreground.'**
  String get liveTrackingXContestAutoUploadSubtitle;

  /// No description provided for @liveTrackingXContestUploadNeedsRelogin.
  ///
  /// In en, this message translates to:
  /// **'Sign out and sign in again to enable uploads from this device.'**
  String get liveTrackingXContestUploadNeedsRelogin;

  /// No description provided for @xcontestUploadStatusNotUploaded.
  ///
  /// In en, this message translates to:
  /// **'Not uploaded'**
  String get xcontestUploadStatusNotUploaded;

  /// No description provided for @xcontestUploadStatusUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading'**
  String get xcontestUploadStatusUploading;

  /// No description provided for @xcontestUploadStatusPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private'**
  String get xcontestUploadStatusPrivate;

  /// No description provided for @xcontestUploadStatusPublic.
  ///
  /// In en, this message translates to:
  /// **'Public'**
  String get xcontestUploadStatusPublic;

  /// No description provided for @xcontestUploadStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed'**
  String get xcontestUploadStatusFailed;

  /// No description provided for @xcontestUploadStatusAlreadyUploaded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded'**
  String get xcontestUploadStatusAlreadyUploaded;

  /// No description provided for @xcontestUploadButton.
  ///
  /// In en, this message translates to:
  /// **'Upload to XContest'**
  String get xcontestUploadButton;

  /// No description provided for @xcontestUploadTitle.
  ///
  /// In en, this message translates to:
  /// **'Upload flight to XContest'**
  String get xcontestUploadTitle;

  /// No description provided for @xcontestUploadSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to XContest before uploading a flight.'**
  String get xcontestUploadSignInRequired;

  /// No description provided for @xcontestUploadNeedsRelogin.
  ///
  /// In en, this message translates to:
  /// **'Sign out and sign in to XContest again to securely authorize flight uploads.'**
  String get xcontestUploadNeedsRelogin;

  /// No description provided for @xcontestUpload14DayWarning.
  ///
  /// In en, this message translates to:
  /// **'Exceeds the XContest 14-day valid claim period and may not count toward points.'**
  String get xcontestUpload14DayWarning;

  /// No description provided for @xcontestUploadExpiredDisabled.
  ///
  /// In en, this message translates to:
  /// **'Flights older than 14 days can no longer be uploaded to XContest.'**
  String get xcontestUploadExpiredDisabled;

  /// No description provided for @xcontestUploadGlider.
  ///
  /// In en, this message translates to:
  /// **'Glider model'**
  String get xcontestUploadGlider;

  /// No description provided for @xcontestUploadTakeoff.
  ///
  /// In en, this message translates to:
  /// **'Takeoff site'**
  String get xcontestUploadTakeoff;

  /// No description provided for @xcontestUploadTakeoffHelper.
  ///
  /// In en, this message translates to:
  /// **'XContest requires the takeoff site name; type one or pick a suggestion'**
  String get xcontestUploadTakeoffHelper;

  /// No description provided for @xcontestUploadPublic.
  ///
  /// In en, this message translates to:
  /// **'Make this flight public'**
  String get xcontestUploadPublic;

  /// No description provided for @xcontestUploadPrivateByDefault.
  ///
  /// In en, this message translates to:
  /// **'Off by default; the flight will be uploaded privately.'**
  String get xcontestUploadPrivateByDefault;

  /// No description provided for @xcontestUploadComment.
  ///
  /// In en, this message translates to:
  /// **'Comment (optional)'**
  String get xcontestUploadComment;

  /// No description provided for @xcontestUploadSuccessPrivate.
  ///
  /// In en, this message translates to:
  /// **'Flight uploaded to XContest as private.'**
  String get xcontestUploadSuccessPrivate;

  /// No description provided for @xcontestUploadSuccessPublic.
  ///
  /// In en, this message translates to:
  /// **'Flight uploaded to XContest as public.'**
  String get xcontestUploadSuccessPublic;

  /// No description provided for @xcontestUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'XContest upload failed. The flight remains saved on this device.'**
  String get xcontestUploadFailed;

  /// No description provided for @xcontestUploadAlreadySubmitted.
  ///
  /// In en, this message translates to:
  /// **'XContest already has this flight: this IGC was submitted before, so nothing was uploaded again.'**
  String get xcontestUploadAlreadySubmitted;

  /// No description provided for @xcontestUploadStagePreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing the IGC file…'**
  String get xcontestUploadStagePreparing;

  /// No description provided for @xcontestUploadStageAuthorising.
  ///
  /// In en, this message translates to:
  /// **'Requesting an upload ticket…'**
  String get xcontestUploadStageAuthorising;

  /// No description provided for @xcontestUploadStageUploading.
  ///
  /// In en, this message translates to:
  /// **'Sending the tracklog…'**
  String get xcontestUploadStageUploading;

  /// No description provided for @xcontestUploadStageClaiming.
  ///
  /// In en, this message translates to:
  /// **'Confirming the claim with XContest…'**
  String get xcontestUploadStageClaiming;

  /// No description provided for @xcontestUploadStageFinishing.
  ///
  /// In en, this message translates to:
  /// **'Finishing…'**
  String get xcontestUploadStageFinishing;

  /// No description provided for @liveTrackingShowPublic.
  ///
  /// In en, this message translates to:
  /// **'Show public tracking'**
  String get liveTrackingShowPublic;

  /// No description provided for @liveTrackingShowPublicSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show other public pilots on the map'**
  String get liveTrackingShowPublicSubtitle;

  /// No description provided for @liveTrackingFlightPublic.
  ///
  /// In en, this message translates to:
  /// **'Make flight public'**
  String get liveTrackingFlightPublic;

  /// No description provided for @liveTrackingFlightPublicSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Publish the completed flight on XContest'**
  String get liveTrackingFlightPublicSubtitle;

  /// No description provided for @liveTrackingFlightPublicLockedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Visibility is locked after live tracking starts. You can change it for the next flight.'**
  String get liveTrackingFlightPublicLockedSubtitle;

  /// No description provided for @liveTrackingShareLocationPublicly.
  ///
  /// In en, this message translates to:
  /// **'Share my live location with other ParaBeacon pilots'**
  String get liveTrackingShareLocationPublicly;

  /// No description provided for @liveTrackingShareLocationPubliclySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show your name and latest location to signed-in ParaBeacon pilots.'**
  String get liveTrackingShareLocationPubliclySubtitle;

  /// No description provided for @liveTrackingShareLocationWhileNotFlying.
  ///
  /// In en, this message translates to:
  /// **'Share location while not flying'**
  String get liveTrackingShareLocationWhileNotFlying;

  /// No description provided for @liveTrackingShareLocationWhileNotFlyingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep sharing your location between flights.'**
  String get liveTrackingShareLocationWhileNotFlyingSubtitle;

  /// No description provided for @liveTrackingChannelNumber.
  ///
  /// In en, this message translates to:
  /// **'Channel number'**
  String get liveTrackingChannelNumber;

  /// No description provided for @liveTrackingChannelNumberSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Filter the map and Channel chat by radio channel. 000000 shows all pilots.'**
  String get liveTrackingChannelNumberSubtitle;

  /// No description provided for @liveTrackingChannelNumberSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Channel number could not be saved. Check your connection and try again.'**
  String get liveTrackingChannelNumberSaveFailed;

  /// No description provided for @liveTrackingTemporaryDisable.
  ///
  /// In en, this message translates to:
  /// **'Temporarily stop sharing'**
  String get liveTrackingTemporaryDisable;

  /// No description provided for @liveTrackingTemporaryDisableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pause all selected destinations without changing their switches.'**
  String get liveTrackingTemporaryDisableSubtitle;

  /// No description provided for @liveTrackingTemporarilyDisabled.
  ///
  /// In en, this message translates to:
  /// **'LiveTracking is temporarily paused.'**
  String get liveTrackingTemporarilyDisabled;

  /// No description provided for @liveTrackingReady.
  ///
  /// In en, this message translates to:
  /// **'Tracking will start automatically when a flight becomes active.'**
  String get liveTrackingReady;

  /// No description provided for @liveTrackingServerTitle.
  ///
  /// In en, this message translates to:
  /// **'ParaBeacon Server'**
  String get liveTrackingServerTitle;

  /// No description provided for @liveTrackingServerAccountRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to a ParaBeacon account to share live telemetry.'**
  String get liveTrackingServerAccountRequired;

  /// No description provided for @liveTrackingServerSyncDisabled.
  ///
  /// In en, this message translates to:
  /// **'ParaBeacon syncing is turned off.'**
  String get liveTrackingServerSyncDisabled;

  /// No description provided for @liveTrackingServerPaused.
  ///
  /// In en, this message translates to:
  /// **'Server sharing is paused by the LiveTracking setting.'**
  String get liveTrackingServerPaused;

  /// No description provided for @liveTrackingServerWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for an active flight.'**
  String get liveTrackingServerWaiting;

  /// No description provided for @liveTrackingServerConnecting.
  ///
  /// In en, this message translates to:
  /// **'Opening a ParaBeacon Server flight session…'**
  String get liveTrackingServerConnecting;

  /// No description provided for @liveTrackingServerActive.
  ///
  /// In en, this message translates to:
  /// **'Realtime flight data is being shared with ParaBeacon Server.'**
  String get liveTrackingServerActive;

  /// No description provided for @liveTrackingServerRetrying.
  ///
  /// In en, this message translates to:
  /// **'Server connection failed; buffered flight data will retry automatically.'**
  String get liveTrackingServerRetrying;

  /// No description provided for @liveTrackingServerFailed.
  ///
  /// In en, this message translates to:
  /// **'Flight data could not be shared. Check the server connection and account.'**
  String get liveTrackingServerFailed;

  /// No description provided for @aircraftFaiClass.
  ///
  /// In en, this message translates to:
  /// **'FAI class'**
  String get aircraftFaiClass;

  /// No description provided for @aircraftFaiParaglider.
  ///
  /// In en, this message translates to:
  /// **'Paraglider (FAI-3)'**
  String get aircraftFaiParaglider;

  /// No description provided for @aircraftFaiHangGlider.
  ///
  /// In en, this message translates to:
  /// **'Hangglider (FAI-1)'**
  String get aircraftFaiHangGlider;

  /// No description provided for @aircraftFaiRigidWing.
  ///
  /// In en, this message translates to:
  /// **'Rigid Wing (FAI-5)'**
  String get aircraftFaiRigidWing;

  /// No description provided for @aircraftFaiRigidWingFai2.
  ///
  /// In en, this message translates to:
  /// **'Rigid Wing (FAI-2)'**
  String get aircraftFaiRigidWingFai2;

  /// No description provided for @aircraftFaiPoweredParagliderFoot.
  ///
  /// In en, this message translates to:
  /// **'RPF (Paramotor - foot launched)'**
  String get aircraftFaiPoweredParagliderFoot;

  /// No description provided for @aircraftFaiPoweredParagliderTrike.
  ///
  /// In en, this message translates to:
  /// **'RPL (Paramotor - landplane/trike)'**
  String get aircraftFaiPoweredParagliderTrike;

  /// No description provided for @aircraftFaiPoweredAircraft.
  ///
  /// In en, this message translates to:
  /// **'RAL (Landplane/Movable aerodynamic control)'**
  String get aircraftFaiPoweredAircraft;

  /// No description provided for @aircraftFaiRigidWingPowered.
  ///
  /// In en, this message translates to:
  /// **'RWL (Landplane/Weight-shift control)'**
  String get aircraftFaiRigidWingPowered;

  /// No description provided for @aircraftFaiRigidWingFootLaunched.
  ///
  /// In en, this message translates to:
  /// **'RWF (Foot-launched/Weight-shift control)'**
  String get aircraftFaiRigidWingFootLaunched;

  /// No description provided for @aircraftFaiRigidGlider.
  ///
  /// In en, this message translates to:
  /// **'RGL (Landplane/autogyro)'**
  String get aircraftFaiRigidGlider;

  /// No description provided for @aircraftCategoryStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get aircraftCategoryStandard;

  /// No description provided for @aircraftCategoryPerformance.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get aircraftCategoryPerformance;

  /// No description provided for @aircraftCategoryCompetition.
  ///
  /// In en, this message translates to:
  /// **'Competition'**
  String get aircraftCategoryCompetition;

  /// No description provided for @aircraftCategoryFlexWing.
  ///
  /// In en, this message translates to:
  /// **'Flex wing'**
  String get aircraftCategoryFlexWing;

  /// No description provided for @aircraftCategoryRigidWing.
  ///
  /// In en, this message translates to:
  /// **'Rigid wing'**
  String get aircraftCategoryRigidWing;

  /// No description provided for @aircraftCategoryClass1.
  ///
  /// In en, this message translates to:
  /// **'Class 1'**
  String get aircraftCategoryClass1;

  /// No description provided for @aircraftCategoryClass5.
  ///
  /// In en, this message translates to:
  /// **'Class 5'**
  String get aircraftCategoryClass5;

  /// No description provided for @aircraftManufacturer.
  ///
  /// In en, this message translates to:
  /// **'Manufacturer'**
  String get aircraftManufacturer;

  /// No description provided for @aircraftSelectManufacturer.
  ///
  /// In en, this message translates to:
  /// **'Type or select a manufacturer'**
  String get aircraftSelectManufacturer;

  /// No description provided for @aircraftModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get aircraftModel;

  /// No description provided for @aircraftSelectModel.
  ///
  /// In en, this message translates to:
  /// **'Type or select a model'**
  String get aircraftSelectModel;

  /// No description provided for @aircraftName.
  ///
  /// In en, this message translates to:
  /// **'Aircraft name'**
  String get aircraftName;

  /// No description provided for @aircraftParagliderCategory.
  ///
  /// In en, this message translates to:
  /// **'Paraglider category'**
  String get aircraftParagliderCategory;

  /// No description provided for @aircraftHangGliderCategory.
  ///
  /// In en, this message translates to:
  /// **'Hang glider category'**
  String get aircraftHangGliderCategory;

  /// No description provided for @aircraftTandem.
  ///
  /// In en, this message translates to:
  /// **'Tandem / biplace'**
  String get aircraftTandem;

  /// No description provided for @aircraftTandemSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This aircraft carries two people'**
  String get aircraftTandemSubtitle;

  /// No description provided for @aircraftEngineType.
  ///
  /// In en, this message translates to:
  /// **'Engine type'**
  String get aircraftEngineType;

  /// No description provided for @aircraftEngineNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get aircraftEngineNone;

  /// No description provided for @aircraftEngineElectric.
  ///
  /// In en, this message translates to:
  /// **'Electric'**
  String get aircraftEngineElectric;

  /// No description provided for @aircraftEngineInternalCombustion.
  ///
  /// In en, this message translates to:
  /// **'Internal combustion'**
  String get aircraftEngineInternalCombustion;

  /// No description provided for @aircraftTrimSpeed.
  ///
  /// In en, this message translates to:
  /// **'Trim speed (km/h)'**
  String get aircraftTrimSpeed;

  /// No description provided for @aircraftGoalGlideRatio.
  ///
  /// In en, this message translates to:
  /// **'Goal glide ratio'**
  String get aircraftGoalGlideRatio;

  /// No description provided for @aircraftPositiveNumberRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a positive number.'**
  String get aircraftPositiveNumberRequired;

  /// No description provided for @aircraftSave.
  ///
  /// In en, this message translates to:
  /// **'Save aircraft'**
  String get aircraftSave;

  /// No description provided for @flightDetailAircraft.
  ///
  /// In en, this message translates to:
  /// **'Aircraft'**
  String get flightDetailAircraft;

  /// No description provided for @flightDetailAircraftEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit Aircraft'**
  String get flightDetailAircraftEdit;

  /// No description provided for @flightDetailAircraftClass.
  ///
  /// In en, this message translates to:
  /// **'FAI class'**
  String get flightDetailAircraftClass;

  /// No description provided for @flightDetailAircraftManufacturer.
  ///
  /// In en, this message translates to:
  /// **'Manufacturer'**
  String get flightDetailAircraftManufacturer;

  /// No description provided for @flightDetailAircraftModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get flightDetailAircraftModel;

  /// No description provided for @flightDetailAircraftName.
  ///
  /// In en, this message translates to:
  /// **'Aircraft name'**
  String get flightDetailAircraftName;

  /// No description provided for @flightDetailAircraftCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get flightDetailAircraftCategory;

  /// No description provided for @flightDetailAircraftTandem.
  ///
  /// In en, this message translates to:
  /// **'Tandem'**
  String get flightDetailAircraftTandem;

  /// No description provided for @flightDetailAircraftEngine.
  ///
  /// In en, this message translates to:
  /// **'Engine'**
  String get flightDetailAircraftEngine;

  /// No description provided for @flightDetailAircraftTrimSpeed.
  ///
  /// In en, this message translates to:
  /// **'Trim speed'**
  String get flightDetailAircraftTrimSpeed;

  /// No description provided for @flightDetailAircraftGlideRatio.
  ///
  /// In en, this message translates to:
  /// **'Goal glide ratio'**
  String get flightDetailAircraftGlideRatio;

  /// No description provided for @aircraftTandemYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get aircraftTandemYes;

  /// No description provided for @aircraftTandemNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get aircraftTandemNo;

  /// No description provided for @notSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get notSet;

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get saving;

  /// No description provided for @asfcAccount.
  ///
  /// In en, this message translates to:
  /// **'ASFC account'**
  String get asfcAccount;

  /// No description provided for @asfcAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your ASFC / GoFly account'**
  String get asfcAccountSubtitle;

  /// No description provided for @xcontestAccount.
  ///
  /// In en, this message translates to:
  /// **'XContest account'**
  String get xcontestAccount;

  /// No description provided for @xcontestAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your XContest account'**
  String get xcontestAccountSubtitle;

  /// No description provided for @xcontestUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get xcontestUsername;

  /// No description provided for @xcontestPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get xcontestPassword;

  /// No description provided for @xcontestUserId.
  ///
  /// In en, this message translates to:
  /// **'User ID'**
  String get xcontestUserId;

  /// No description provided for @xcontestFullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get xcontestFullName;

  /// No description provided for @xcontestProfileInformation.
  ///
  /// In en, this message translates to:
  /// **'Account information'**
  String get xcontestProfileInformation;

  /// No description provided for @xcontestSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in to XContest'**
  String get xcontestSignedIn;

  /// No description provided for @xcontestCredentialsRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your XContest username and password.'**
  String get xcontestCredentialsRequired;

  /// No description provided for @xcontestInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'The XContest username or password is incorrect.'**
  String get xcontestInvalidCredentials;

  /// No description provided for @xcontestConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to connect to XContest. Check your network and try again.'**
  String get xcontestConnectionFailed;

  /// No description provided for @xcontestLoginFailed.
  ///
  /// In en, this message translates to:
  /// **'XContest login failed. Try again.'**
  String get xcontestLoginFailed;

  /// No description provided for @asfcUsername.
  ///
  /// In en, this message translates to:
  /// **'Username or mobile'**
  String get asfcUsername;

  /// No description provided for @asfcPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get asfcPassword;

  /// No description provided for @asfcPasswordLogin.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get asfcPasswordLogin;

  /// No description provided for @asfcSmsLogin.
  ///
  /// In en, this message translates to:
  /// **'SMS code'**
  String get asfcSmsLogin;

  /// No description provided for @asfcMobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get asfcMobile;

  /// No description provided for @asfcSmsCode.
  ///
  /// In en, this message translates to:
  /// **'SMS code'**
  String get asfcSmsCode;

  /// No description provided for @asfcCaptcha.
  ///
  /// In en, this message translates to:
  /// **'Image code'**
  String get asfcCaptcha;

  /// No description provided for @asfcRefreshCaptcha.
  ///
  /// In en, this message translates to:
  /// **'Refresh image code'**
  String get asfcRefreshCaptcha;

  /// No description provided for @asfcSendSmsCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get asfcSendSmsCode;

  /// No description provided for @asfcSmsCountdown.
  ///
  /// In en, this message translates to:
  /// **'Retry {seconds}s'**
  String asfcSmsCountdown(int seconds);

  /// No description provided for @asfcMobileRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your mobile number.'**
  String get asfcMobileRequired;

  /// No description provided for @asfcCaptchaRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the image code.'**
  String get asfcCaptchaRequired;

  /// No description provided for @asfcSmsCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the SMS code.'**
  String get asfcSmsCodeRequired;

  /// No description provided for @asfcSmsCredentialsRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your mobile number and SMS code.'**
  String get asfcSmsCredentialsRequired;

  /// No description provided for @asfcCaptchaLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load the image code.'**
  String get asfcCaptchaLoadFailed;

  /// No description provided for @asfcSmsCodeSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to send the SMS code.'**
  String get asfcSmsCodeSendFailed;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get login;

  /// No description provided for @loggingIn.
  ///
  /// In en, this message translates to:
  /// **'Logging in…'**
  String get loggingIn;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logout;

  /// No description provided for @asfcSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get asfcSignedIn;

  /// No description provided for @asfcProfileInformation.
  ///
  /// In en, this message translates to:
  /// **'Account information'**
  String get asfcProfileInformation;

  /// No description provided for @asfcRefreshProfile.
  ///
  /// In en, this message translates to:
  /// **'Refresh account information'**
  String get asfcRefreshProfile;

  /// No description provided for @asfcProfileLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load account information.'**
  String get asfcProfileLoadFailed;

  /// No description provided for @asfcNoProfileInformation.
  ///
  /// In en, this message translates to:
  /// **'No account information is available.'**
  String get asfcNoProfileInformation;

  /// No description provided for @asfcInformationAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get asfcInformationAvailable;

  /// No description provided for @applyForCertificate.
  ///
  /// In en, this message translates to:
  /// **'Apply for certificate'**
  String get applyForCertificate;

  /// No description provided for @certificateDetails.
  ///
  /// In en, this message translates to:
  /// **'Certificate details'**
  String get certificateDetails;

  /// No description provided for @certificateDetailsView.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get certificateDetailsView;

  /// No description provided for @certificateCardView.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get certificateCardView;

  /// No description provided for @certificateSwipeHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe left or right to switch views'**
  String get certificateSwipeHint;

  /// No description provided for @certificateCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Aviation Sports Pilot Certificate'**
  String get certificateCardTitle;

  /// No description provided for @certificateIssued.
  ///
  /// In en, this message translates to:
  /// **'Issued'**
  String get certificateIssued;

  /// No description provided for @certificatePendingApproval.
  ///
  /// In en, this message translates to:
  /// **'Pending approval'**
  String get certificatePendingApproval;

  /// No description provided for @certificatePendingApprovalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your certificate application is being reviewed.'**
  String get certificatePendingApprovalSubtitle;

  /// No description provided for @certificateNumber.
  ///
  /// In en, this message translates to:
  /// **'Certificate number'**
  String get certificateNumber;

  /// No description provided for @certificateLevel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get certificateLevel;

  /// No description provided for @certificateSportCode.
  ///
  /// In en, this message translates to:
  /// **'Sport code'**
  String get certificateSportCode;

  /// No description provided for @certificateValidityStatus.
  ///
  /// In en, this message translates to:
  /// **'Validity status'**
  String get certificateValidityStatus;

  /// No description provided for @certificateValidity.
  ///
  /// In en, this message translates to:
  /// **'Validity period'**
  String get certificateValidity;

  /// No description provided for @certificateIssueDate.
  ///
  /// In en, this message translates to:
  /// **'Issue date'**
  String get certificateIssueDate;

  /// No description provided for @certificatePhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get certificatePhoto;

  /// No description provided for @certificateUpgrade.
  ///
  /// In en, this message translates to:
  /// **'License upgrade'**
  String get certificateUpgrade;

  /// No description provided for @certificateSignInList.
  ///
  /// In en, this message translates to:
  /// **'Sign-in list'**
  String get certificateSignInList;

  /// No description provided for @certificateSignInDate.
  ///
  /// In en, this message translates to:
  /// **'Sign-in date'**
  String get certificateSignInDate;

  /// No description provided for @certificateReviewUnit.
  ///
  /// In en, this message translates to:
  /// **'Reviewer'**
  String get certificateReviewUnit;

  /// No description provided for @certificateNoSignIns.
  ///
  /// In en, this message translates to:
  /// **'No sign-in records'**
  String get certificateNoSignIns;

  /// No description provided for @pilotTrainingRecords.
  ///
  /// In en, this message translates to:
  /// **'Pilot training records'**
  String get pilotTrainingRecords;

  /// No description provided for @pilotTrainingNoRecords.
  ///
  /// In en, this message translates to:
  /// **'No pilot training records'**
  String get pilotTrainingNoRecords;

  /// No description provided for @pilotTrainingLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load pilot training records.'**
  String get pilotTrainingLoadFailed;

  /// No description provided for @pilotTrainingSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to view pilot training records.'**
  String get pilotTrainingSignInRequired;

  /// No description provided for @pilotTrainingRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get pilotTrainingRetry;

  /// No description provided for @pilotTrainingAdd.
  ///
  /// In en, this message translates to:
  /// **'Add training record'**
  String get pilotTrainingAdd;

  /// No description provided for @pilotTrainingSubmit.
  ///
  /// In en, this message translates to:
  /// **'Save record'**
  String get pilotTrainingSubmit;

  /// No description provided for @pilotTrainingSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the training record.'**
  String get pilotTrainingSaveFailed;

  /// No description provided for @pilotTrainingRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get pilotTrainingRequired;

  /// No description provided for @pilotTrainingSelect.
  ///
  /// In en, this message translates to:
  /// **'Select an option'**
  String get pilotTrainingSelect;

  /// No description provided for @pilotTrainingWindEast.
  ///
  /// In en, this message translates to:
  /// **'East'**
  String get pilotTrainingWindEast;

  /// No description provided for @pilotTrainingWindSouthEast.
  ///
  /// In en, this message translates to:
  /// **'Southeast'**
  String get pilotTrainingWindSouthEast;

  /// No description provided for @pilotTrainingWindSouth.
  ///
  /// In en, this message translates to:
  /// **'South'**
  String get pilotTrainingWindSouth;

  /// No description provided for @pilotTrainingWindSouthWest.
  ///
  /// In en, this message translates to:
  /// **'Southwest'**
  String get pilotTrainingWindSouthWest;

  /// No description provided for @pilotTrainingWindWest.
  ///
  /// In en, this message translates to:
  /// **'West'**
  String get pilotTrainingWindWest;

  /// No description provided for @pilotTrainingWindNorthWest.
  ///
  /// In en, this message translates to:
  /// **'Northwest'**
  String get pilotTrainingWindNorthWest;

  /// No description provided for @pilotTrainingWindNorth.
  ///
  /// In en, this message translates to:
  /// **'North'**
  String get pilotTrainingWindNorth;

  /// No description provided for @pilotTrainingWindNorthEast.
  ///
  /// In en, this message translates to:
  /// **'Northeast'**
  String get pilotTrainingWindNorthEast;

  /// No description provided for @pilotTrainingResultFine.
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get pilotTrainingResultFine;

  /// No description provided for @pilotTrainingResultStandard.
  ///
  /// In en, this message translates to:
  /// **'Qualified'**
  String get pilotTrainingResultStandard;

  /// No description provided for @pilotTrainingResultNotStandard.
  ///
  /// In en, this message translates to:
  /// **'Not qualified'**
  String get pilotTrainingResultNotStandard;

  /// No description provided for @pilotTrainingDate.
  ///
  /// In en, this message translates to:
  /// **'Training date'**
  String get pilotTrainingDate;

  /// No description provided for @pilotTrainingLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get pilotTrainingLocation;

  /// No description provided for @pilotTrainingVenueHeight.
  ///
  /// In en, this message translates to:
  /// **'Venue height'**
  String get pilotTrainingVenueHeight;

  /// No description provided for @pilotTrainingMetersUnit.
  ///
  /// In en, this message translates to:
  /// **'m'**
  String get pilotTrainingMetersUnit;

  /// No description provided for @pilotTrainingWindDirection.
  ///
  /// In en, this message translates to:
  /// **'Wind direction'**
  String get pilotTrainingWindDirection;

  /// No description provided for @pilotTrainingWindSpeed.
  ///
  /// In en, this message translates to:
  /// **'Wind speed'**
  String get pilotTrainingWindSpeed;

  /// No description provided for @pilotTrainingSubject.
  ///
  /// In en, this message translates to:
  /// **'Training subject'**
  String get pilotTrainingSubject;

  /// No description provided for @pilotTrainingNumberOfTimes.
  ///
  /// In en, this message translates to:
  /// **'Training count'**
  String get pilotTrainingNumberOfTimes;

  /// No description provided for @pilotTrainingAirbornePeriod.
  ///
  /// In en, this message translates to:
  /// **'Airborne time'**
  String get pilotTrainingAirbornePeriod;

  /// No description provided for @pilotTrainingResult.
  ///
  /// In en, this message translates to:
  /// **'Training result'**
  String get pilotTrainingResult;

  /// No description provided for @pilotTrainingMinutesUnit.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get pilotTrainingMinutesUnit;

  /// No description provided for @asfcFlightRecords.
  ///
  /// In en, this message translates to:
  /// **'ASFC flight records'**
  String get asfcFlightRecords;

  /// No description provided for @asfcFlightSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit flight record'**
  String get asfcFlightSubmit;

  /// No description provided for @asfcFlightEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit flight record'**
  String get asfcFlightEdit;

  /// No description provided for @asfcFlightDetails.
  ///
  /// In en, this message translates to:
  /// **'Flight record details'**
  String get asfcFlightDetails;

  /// No description provided for @asfcFlightNoRecords.
  ///
  /// In en, this message translates to:
  /// **'No ASFC flight records'**
  String get asfcFlightNoRecords;

  /// No description provided for @asfcFlightDate.
  ///
  /// In en, this message translates to:
  /// **'Training date'**
  String get asfcFlightDate;

  /// No description provided for @asfcFlightAddress.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get asfcFlightAddress;

  /// No description provided for @asfcFlightModel.
  ///
  /// In en, this message translates to:
  /// **'Aircraft model'**
  String get asfcFlightModel;

  /// No description provided for @asfcFlightTask.
  ///
  /// In en, this message translates to:
  /// **'Flight task'**
  String get asfcFlightTask;

  /// No description provided for @asfcFlightStartTime.
  ///
  /// In en, this message translates to:
  /// **'Start time'**
  String get asfcFlightStartTime;

  /// No description provided for @asfcFlightEndTime.
  ///
  /// In en, this message translates to:
  /// **'End time'**
  String get asfcFlightEndTime;

  /// No description provided for @asfcFlightTime.
  ///
  /// In en, this message translates to:
  /// **'Flight time'**
  String get asfcFlightTime;

  /// No description provided for @asfcFlightSeatType.
  ///
  /// In en, this message translates to:
  /// **'Seat type'**
  String get asfcFlightSeatType;

  /// No description provided for @asfcFlightFrontSeat.
  ///
  /// In en, this message translates to:
  /// **'Front seat'**
  String get asfcFlightFrontSeat;

  /// No description provided for @asfcFlightBackSeat.
  ///
  /// In en, this message translates to:
  /// **'Back seat'**
  String get asfcFlightBackSeat;

  /// No description provided for @asfcFlightTakeoffMode.
  ///
  /// In en, this message translates to:
  /// **'Takeoff mode'**
  String get asfcFlightTakeoffMode;

  /// No description provided for @asfcFlightSortie.
  ///
  /// In en, this message translates to:
  /// **'Sorties'**
  String get asfcFlightSortie;

  /// No description provided for @asfcFlightAgency.
  ///
  /// In en, this message translates to:
  /// **'Training agency'**
  String get asfcFlightAgency;

  /// No description provided for @asfcFlightCoach.
  ///
  /// In en, this message translates to:
  /// **'Coach'**
  String get asfcFlightCoach;

  /// No description provided for @asfcFlightSignin.
  ///
  /// In en, this message translates to:
  /// **'Coach sign-in note'**
  String get asfcFlightSignin;

  /// No description provided for @asfcFlightSelectAgency.
  ///
  /// In en, this message translates to:
  /// **'Select an agency'**
  String get asfcFlightSelectAgency;

  /// No description provided for @asfcFlightSelectCoach.
  ///
  /// In en, this message translates to:
  /// **'Select a coach'**
  String get asfcFlightSelectCoach;

  /// No description provided for @asfcFlightLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get asfcFlightLoading;

  /// No description provided for @asfcFlightRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get asfcFlightRequired;

  /// No description provided for @asfcFlightSelectionRequired.
  ///
  /// In en, this message translates to:
  /// **'Select an agency, coach and takeoff mode.'**
  String get asfcFlightSelectionRequired;

  /// No description provided for @asfcFlightSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to save the flight record.'**
  String get asfcFlightSaveFailed;

  /// No description provided for @asfcFlightDeleted.
  ///
  /// In en, this message translates to:
  /// **'Flight record deleted.'**
  String get asfcFlightDeleted;

  /// No description provided for @asfcFlightDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to delete the flight record.'**
  String get asfcFlightDeleteFailed;

  /// No description provided for @asfcFlightDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete flight record?'**
  String get asfcFlightDeleteTitle;

  /// No description provided for @asfcFlightDeleteConfirmation.
  ///
  /// In en, this message translates to:
  /// **'This flight record will be permanently deleted.'**
  String get asfcFlightDeleteConfirmation;

  /// No description provided for @certificateApplication.
  ///
  /// In en, this message translates to:
  /// **'ASFC certificate application'**
  String get certificateApplication;

  /// No description provided for @certificateApplicationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Submit a paragliding license application through your ASFC account.'**
  String get certificateApplicationSubtitle;

  /// No description provided for @certificateFullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get certificateFullName;

  /// No description provided for @certificateGender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get certificateGender;

  /// No description provided for @certificateMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get certificateMale;

  /// No description provided for @certificateFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get certificateFemale;

  /// No description provided for @certificateBirthday.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get certificateBirthday;

  /// No description provided for @certificateCountry.
  ///
  /// In en, this message translates to:
  /// **'Nationality'**
  String get certificateCountry;

  /// No description provided for @certificateEthnicity.
  ///
  /// In en, this message translates to:
  /// **'Ethnicity'**
  String get certificateEthnicity;

  /// No description provided for @certificateIdNumber.
  ///
  /// In en, this message translates to:
  /// **'ID card number'**
  String get certificateIdNumber;

  /// No description provided for @certificateMobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get certificateMobile;

  /// No description provided for @certificateEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get certificateEmail;

  /// No description provided for @certificateAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get certificateAddress;

  /// No description provided for @certificateArea.
  ///
  /// In en, this message translates to:
  /// **'Permanent residence'**
  String get certificateArea;

  /// No description provided for @certificateAgency.
  ///
  /// In en, this message translates to:
  /// **'Training agency'**
  String get certificateAgency;

  /// No description provided for @certificateCoachId.
  ///
  /// In en, this message translates to:
  /// **'Coach ID (optional)'**
  String get certificateCoachId;

  /// No description provided for @certificateCoach.
  ///
  /// In en, this message translates to:
  /// **'Coach'**
  String get certificateCoach;

  /// No description provided for @certificateCoachSelect.
  ///
  /// In en, this message translates to:
  /// **'Select a coach (optional)'**
  String get certificateCoachSelect;

  /// No description provided for @certificateCoachesLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading coaches…'**
  String get certificateCoachesLoading;

  /// No description provided for @certificateDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get certificateDocuments;

  /// No description provided for @certificateGroupPhotoWithCoach.
  ///
  /// In en, this message translates to:
  /// **'Students take a group photo with their coach'**
  String get certificateGroupPhotoWithCoach;

  /// No description provided for @certificateImagePreview.
  ///
  /// In en, this message translates to:
  /// **'Preview image'**
  String get certificateImagePreview;

  /// No description provided for @licensePhoto.
  ///
  /// In en, this message translates to:
  /// **'Upload license photo'**
  String get licensePhoto;

  /// No description provided for @groupPhoto.
  ///
  /// In en, this message translates to:
  /// **'Upload training group photo'**
  String get groupPhoto;

  /// No description provided for @licensePhotoUploaded.
  ///
  /// In en, this message translates to:
  /// **'License photo uploaded'**
  String get licensePhotoUploaded;

  /// No description provided for @groupPhotoUploaded.
  ///
  /// In en, this message translates to:
  /// **'Group photo uploaded'**
  String get groupPhotoUploaded;

  /// No description provided for @certificateEmergencyContact.
  ///
  /// In en, this message translates to:
  /// **'Emergency contact'**
  String get certificateEmergencyContact;

  /// No description provided for @certificateContactName.
  ///
  /// In en, this message translates to:
  /// **'Contact name'**
  String get certificateContactName;

  /// No description provided for @certificateContactPhone.
  ///
  /// In en, this message translates to:
  /// **'Contact phone'**
  String get certificateContactPhone;

  /// No description provided for @certificateBloodType.
  ///
  /// In en, this message translates to:
  /// **'Blood type'**
  String get certificateBloodType;

  /// No description provided for @certificateRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get certificateRequired;

  /// No description provided for @certificatePhotoRequired.
  ///
  /// In en, this message translates to:
  /// **'Upload both certificate photos before submitting.'**
  String get certificatePhotoRequired;

  /// No description provided for @certificateNotSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your ASFC account first.'**
  String get certificateNotSignedIn;

  /// No description provided for @certificateImageInvalid.
  ///
  /// In en, this message translates to:
  /// **'Choose an image smaller than 10 MB.'**
  String get certificateImageInvalid;

  /// No description provided for @certificateImageUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to upload the image.'**
  String get certificateImageUploadFailed;

  /// No description provided for @certificateApplicationFailed.
  ///
  /// In en, this message translates to:
  /// **'The certificate application failed.'**
  String get certificateApplicationFailed;

  /// No description provided for @certificateApplicationSuccess.
  ///
  /// In en, this message translates to:
  /// **'Certificate application submitted.'**
  String get certificateApplicationSuccess;

  /// No description provided for @submitApplication.
  ///
  /// In en, this message translates to:
  /// **'Submit application'**
  String get submitApplication;

  /// No description provided for @submitting.
  ///
  /// In en, this message translates to:
  /// **'Submitting…'**
  String get submitting;

  /// No description provided for @asfcLoginFailed.
  ///
  /// In en, this message translates to:
  /// **'Login failed. Check your account details.'**
  String get asfcLoginFailed;

  /// No description provided for @asfcLoginFailedWithReason.
  ///
  /// In en, this message translates to:
  /// **'Login failed: {reason}'**
  String asfcLoginFailedWithReason(String reason);

  /// No description provided for @asfcConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to connect. Check your network and try again.'**
  String get asfcConnectionFailed;

  /// No description provided for @asfcCredentialsRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your username and password.'**
  String get asfcCredentialsRequired;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @varioSoundSettings.
  ///
  /// In en, this message translates to:
  /// **'Vario sound settings'**
  String get varioSoundSettings;

  /// No description provided for @varioSoundSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sound, volume, thresholds, pitch and waveform'**
  String get varioSoundSettingsSubtitle;

  /// No description provided for @gridSize.
  ///
  /// In en, this message translates to:
  /// **'Grid size'**
  String get gridSize;

  /// No description provided for @bluetoothSensor.
  ///
  /// In en, this message translates to:
  /// **'Sensor'**
  String get bluetoothSensor;

  /// No description provided for @bluetoothSensorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Connect an external BLE sensor'**
  String get bluetoothSensorSubtitle;

  /// No description provided for @trackRecording.
  ///
  /// In en, this message translates to:
  /// **'Track recording'**
  String get trackRecording;

  /// No description provided for @trackRecordingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{interval} · {detail}'**
  String trackRecordingSubtitle(String interval, String detail);

  /// No description provided for @recordingIntervalEvery1s.
  ///
  /// In en, this message translates to:
  /// **'Every 1 s'**
  String get recordingIntervalEvery1s;

  /// No description provided for @recordingIntervalSmart.
  ///
  /// In en, this message translates to:
  /// **'Smart'**
  String get recordingIntervalSmart;

  /// No description provided for @recordingDetailFull.
  ///
  /// In en, this message translates to:
  /// **'full data'**
  String get recordingDetailFull;

  /// No description provided for @recordingDetailXcTrack.
  ///
  /// In en, this message translates to:
  /// **'XCTrack style'**
  String get recordingDetailXcTrack;

  /// No description provided for @debug.
  ///
  /// In en, this message translates to:
  /// **'Debug'**
  String get debug;

  /// No description provided for @simulatedFlightData.
  ///
  /// In en, this message translates to:
  /// **'Simulated flight data'**
  String get simulatedFlightData;

  /// No description provided for @simulatedFlightDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Feed fake sensor values when no BLE device is connected'**
  String get simulatedFlightDataSubtitle;

  /// No description provided for @simStartLocation.
  ///
  /// In en, this message translates to:
  /// **'Start location'**
  String get simStartLocation;

  /// No description provided for @simStartLatitude.
  ///
  /// In en, this message translates to:
  /// **'Latitude'**
  String get simStartLatitude;

  /// No description provided for @simStartLongitude.
  ///
  /// In en, this message translates to:
  /// **'Longitude'**
  String get simStartLongitude;

  /// No description provided for @simStartUseCurrentLocation.
  ///
  /// In en, this message translates to:
  /// **'Use current location'**
  String get simStartUseCurrentLocation;

  /// No description provided for @simStartPickOnMap.
  ///
  /// In en, this message translates to:
  /// **'Pick on map'**
  String get simStartPickOnMap;

  /// No description provided for @simStartGpsFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to get the current location'**
  String get simStartGpsFailed;

  /// No description provided for @simFollowTaskRoute.
  ///
  /// In en, this message translates to:
  /// **'Fly competition task route'**
  String get simFollowTaskRoute;

  /// No description provided for @simFollowTaskRouteSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Simulate flying along the active task path (takeoff → turnpoints → goal)'**
  String get simFollowTaskRouteSubtitle;

  /// No description provided for @simFollowTaskRouteNoTask.
  ///
  /// In en, this message translates to:
  /// **'Load a competition task first'**
  String get simFollowTaskRouteNoTask;

  /// No description provided for @trackRecordingSmart.
  ///
  /// In en, this message translates to:
  /// **'Smart (default)'**
  String get trackRecordingSmart;

  /// No description provided for @trackRecordingSmartSubtitle.
  ///
  /// In en, this message translates to:
  /// **'At least 1 s apart, and only when moved ≥ 3 m or altitude changed ≥ 1 m'**
  String get trackRecordingSmartSubtitle;

  /// No description provided for @trackRecordingEverySecond.
  ///
  /// In en, this message translates to:
  /// **'Every 1 second'**
  String get trackRecordingEverySecond;

  /// No description provided for @trackRecordingEverySecondSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Store one point per second regardless of movement'**
  String get trackRecordingEverySecondSubtitle;

  /// No description provided for @trackRecordingChooseHint.
  ///
  /// In en, this message translates to:
  /// **'Choose how often a track point is stored during flight.'**
  String get trackRecordingChooseHint;

  /// No description provided for @recordMoreInformation.
  ///
  /// In en, this message translates to:
  /// **'Record more information'**
  String get recordMoreInformation;

  /// No description provided for @recordMoreInformationFull.
  ///
  /// In en, this message translates to:
  /// **'Full data per point: vario, wind, pressure, temperature, GPS accuracy, satellites, battery, heart rate'**
  String get recordMoreInformationFull;

  /// No description provided for @recordMoreInformationXcTrack.
  ///
  /// In en, this message translates to:
  /// **'XCTrack style: position, baro/GPS altitude, heading, speed and time only'**
  String get recordMoreInformationXcTrack;

  /// No description provided for @autoDeleteShortFlights.
  ///
  /// In en, this message translates to:
  /// **'Automatically delete short flights'**
  String get autoDeleteShortFlights;

  /// No description provided for @autoDeleteShortFlightsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Remove completed flight records shorter than the selected duration'**
  String get autoDeleteShortFlightsSubtitle;

  /// No description provided for @lowBatteryProtection.
  ///
  /// In en, this message translates to:
  /// **'Low-battery protection'**
  String get lowBatteryProtection;

  /// No description provided for @lowBatteryProtectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Warn when the device battery drops below 15% and save the flight automatically below 5%'**
  String get lowBatteryProtectionSubtitle;

  /// No description provided for @shortFlightThreshold.
  ///
  /// In en, this message translates to:
  /// **'Minimum duration to keep'**
  String get shortFlightThreshold;

  /// No description provided for @shortFlightThreshold30Seconds.
  ///
  /// In en, this message translates to:
  /// **'30 seconds'**
  String get shortFlightThreshold30Seconds;

  /// No description provided for @shortFlightThreshold1Minute.
  ///
  /// In en, this message translates to:
  /// **'1 minute'**
  String get shortFlightThreshold1Minute;

  /// No description provided for @shortFlightThreshold2Minutes.
  ///
  /// In en, this message translates to:
  /// **'2 minutes'**
  String get shortFlightThreshold2Minutes;

  /// No description provided for @shortFlightThreshold5Minutes.
  ///
  /// In en, this message translates to:
  /// **'5 minutes'**
  String get shortFlightThreshold5Minutes;

  /// No description provided for @deleteExistingShortFlightsTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete short flights?'**
  String get deleteExistingShortFlightsTitle;

  /// No description provided for @deleteExistingShortFlightsMessage.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 existing flight record is} other{{count} existing flight records are}} shorter than {duration}. Delete {count, plural, =1{it} other{them}} now? This cannot be undone.'**
  String deleteExistingShortFlightsMessage(int count, String duration);

  /// No description provided for @keep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get keep;

  /// No description provided for @clearAllControlsTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear all controls?'**
  String get clearAllControlsTitle;

  /// No description provided for @clearAllControlsMessage.
  ///
  /// In en, this message translates to:
  /// **'This removes every control from the dashboard. This cannot be undone.'**
  String get clearAllControlsMessage;

  /// No description provided for @blankInterfacePrompt.
  ///
  /// In en, this message translates to:
  /// **'This dashboard is blank. Load all three starter pages: Default, Land, and Competition spectator?'**
  String get blankInterfacePrompt;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @defaultDashboardFlight.
  ///
  /// In en, this message translates to:
  /// **'Flight'**
  String get defaultDashboardFlight;

  /// No description provided for @defaultDashboardNavigation.
  ///
  /// In en, this message translates to:
  /// **'Navigation'**
  String get defaultDashboardNavigation;

  /// No description provided for @defaultDashboardConditions.
  ///
  /// In en, this message translates to:
  /// **'Conditions'**
  String get defaultDashboardConditions;

  /// No description provided for @dashboardTemplateFlightDescription.
  ///
  /// In en, this message translates to:
  /// **'Vario, heading, altitude, speed and flight time'**
  String get dashboardTemplateFlightDescription;

  /// No description provided for @dashboardTemplateNavigationDescription.
  ///
  /// In en, this message translates to:
  /// **'Map, nearest landing point and take-off reference'**
  String get dashboardTemplateNavigationDescription;

  /// No description provided for @dashboardTemplateConditionsDescription.
  ///
  /// In en, this message translates to:
  /// **'Wind, weather readings and climb profile'**
  String get dashboardTemplateConditionsDescription;

  /// No description provided for @dashboardTemplateLanding.
  ///
  /// In en, this message translates to:
  /// **'Landing Options'**
  String get dashboardTemplateLanding;

  /// No description provided for @dashboardTemplateLandingDescription.
  ///
  /// In en, this message translates to:
  /// **'Map with nearest, saved and take-off landing references'**
  String get dashboardTemplateLandingDescription;

  /// No description provided for @dashboardTemplateInstrumentConsole.
  ///
  /// In en, this message translates to:
  /// **'Instrument Console'**
  String get dashboardTemplateInstrumentConsole;

  /// No description provided for @dashboardTemplateInstrumentConsoleDescription.
  ///
  /// In en, this message translates to:
  /// **'Flight controls, live sensor monitor and pilot readouts'**
  String get dashboardTemplateInstrumentConsoleDescription;

  /// No description provided for @dashboardTemplateTakeoffCheck.
  ///
  /// In en, this message translates to:
  /// **'Take-off Check'**
  String get dashboardTemplateTakeoffCheck;

  /// No description provided for @dashboardTemplateTakeoffCheckDescription.
  ///
  /// In en, this message translates to:
  /// **'Wind, take-off reference, GPS status and map'**
  String get dashboardTemplateTakeoffCheckDescription;

  /// No description provided for @pageTemplate.
  ///
  /// In en, this message translates to:
  /// **'Page layout template'**
  String get pageTemplate;

  /// No description provided for @pageTemplateSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Replace this page with a ready-to-use layout'**
  String get pageTemplateSubtitle;

  /// No description provided for @pageTemplateChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a template'**
  String get pageTemplateChoose;

  /// No description provided for @pageTemplateReplaceTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace this page layout?'**
  String get pageTemplateReplaceTitle;

  /// No description provided for @pageTemplateReplaceMessage.
  ///
  /// In en, this message translates to:
  /// **'Applying {template} replaces all controls on this page. Other pages, this page’s title and its icon stay unchanged. This cannot be undone.'**
  String pageTemplateReplaceMessage(String template);

  /// No description provided for @pageTemplateReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace layout'**
  String get pageTemplateReplace;

  /// No description provided for @pageTemplateFromLayout.
  ///
  /// In en, this message translates to:
  /// **'Pages from {name}'**
  String pageTemplateFromLayout(String name);

  /// No description provided for @pageTemplateControlCount.
  ///
  /// In en, this message translates to:
  /// **'{count} controls'**
  String pageTemplateControlCount(int count);

  /// No description provided for @editMode.
  ///
  /// In en, this message translates to:
  /// **'Edit Mode'**
  String get editMode;

  /// No description provided for @interfaceLock.
  ///
  /// In en, this message translates to:
  /// **'Lock interface'**
  String get interfaceLock;

  /// No description provided for @interfaceUnlockInstructions.
  ///
  /// In en, this message translates to:
  /// **'Slide to unlock'**
  String get interfaceUnlockInstructions;

  /// No description provided for @pageOfPages.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {total}'**
  String pageOfPages(int current, int total);

  /// No description provided for @addControl.
  ///
  /// In en, this message translates to:
  /// **'Add Control'**
  String get addControl;

  /// No description provided for @addPage.
  ///
  /// In en, this message translates to:
  /// **'Add Page'**
  String get addPage;

  /// No description provided for @deletePage.
  ///
  /// In en, this message translates to:
  /// **'Delete Page'**
  String get deletePage;

  /// No description provided for @clearAllControls.
  ///
  /// In en, this message translates to:
  /// **'Clear all controls'**
  String get clearAllControls;

  /// No description provided for @controlsPlaced.
  ///
  /// In en, this message translates to:
  /// **'{count} placed'**
  String controlsPlaced(int count);

  /// No description provided for @flights.
  ///
  /// In en, this message translates to:
  /// **'Flights'**
  String get flights;

  /// No description provided for @flightsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Recorded flights'**
  String get flightsSubtitle;

  /// No description provided for @tools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get tools;

  /// No description provided for @weather.
  ///
  /// In en, this message translates to:
  /// **'Weather'**
  String get weather;

  /// No description provided for @weatherSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Forecast at your location'**
  String get weatherSubtitle;

  /// No description provided for @weatherRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get weatherRefresh;

  /// No description provided for @weatherNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get weatherNow;

  /// No description provided for @weatherToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get weatherToday;

  /// No description provided for @weatherHourly.
  ///
  /// In en, this message translates to:
  /// **'Next 24 hours'**
  String get weatherHourly;

  /// No description provided for @weatherDaily.
  ///
  /// In en, this message translates to:
  /// **'5-day outlook'**
  String get weatherDaily;

  /// No description provided for @weatherFeelsLike.
  ///
  /// In en, this message translates to:
  /// **'Feels like {temp}°'**
  String weatherFeelsLike(int temp);

  /// No description provided for @weatherWind.
  ///
  /// In en, this message translates to:
  /// **'Wind'**
  String get weatherWind;

  /// No description provided for @weatherSpeedKmh.
  ///
  /// In en, this message translates to:
  /// **'{speed} km/h'**
  String weatherSpeedKmh(int speed);

  /// No description provided for @weatherGustsKmh.
  ///
  /// In en, this message translates to:
  /// **'Gusts {speed} km/h'**
  String weatherGustsKmh(int speed);

  /// No description provided for @weatherGustsShort.
  ///
  /// In en, this message translates to:
  /// **'G {speed}'**
  String weatherGustsShort(int speed);

  /// No description provided for @weatherPrecipProbability.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String weatherPrecipProbability(int percent);

  /// No description provided for @weatherHumidity.
  ///
  /// In en, this message translates to:
  /// **'Humidity'**
  String get weatherHumidity;

  /// No description provided for @weatherCloudCover.
  ///
  /// In en, this message translates to:
  /// **'Cloud cover'**
  String get weatherCloudCover;

  /// No description provided for @weatherPrecipitation.
  ///
  /// In en, this message translates to:
  /// **'Precipitation'**
  String get weatherPrecipitation;

  /// No description provided for @weatherPressure.
  ///
  /// In en, this message translates to:
  /// **'Pressure'**
  String get weatherPressure;

  /// No description provided for @weatherNoGps.
  ///
  /// In en, this message translates to:
  /// **'No GPS fix yet. Enable location services and try again.'**
  String get weatherNoGps;

  /// No description provided for @weatherLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the forecast. Check your connection and try again.'**
  String get weatherLoadFailed;

  /// No description provided for @weatherRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get weatherRetry;

  /// No description provided for @weatherDataBy.
  ///
  /// In en, this message translates to:
  /// **'Data by Open-Meteo'**
  String get weatherDataBy;

  /// No description provided for @weatherConditionClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get weatherConditionClear;

  /// No description provided for @weatherConditionMainlyClear.
  ///
  /// In en, this message translates to:
  /// **'Mainly clear'**
  String get weatherConditionMainlyClear;

  /// No description provided for @weatherConditionPartlyCloudy.
  ///
  /// In en, this message translates to:
  /// **'Partly cloudy'**
  String get weatherConditionPartlyCloudy;

  /// No description provided for @weatherConditionOvercast.
  ///
  /// In en, this message translates to:
  /// **'Overcast'**
  String get weatherConditionOvercast;

  /// No description provided for @weatherConditionFog.
  ///
  /// In en, this message translates to:
  /// **'Fog'**
  String get weatherConditionFog;

  /// No description provided for @weatherConditionDrizzle.
  ///
  /// In en, this message translates to:
  /// **'Drizzle'**
  String get weatherConditionDrizzle;

  /// No description provided for @weatherConditionRain.
  ///
  /// In en, this message translates to:
  /// **'Rain'**
  String get weatherConditionRain;

  /// No description provided for @weatherConditionFreezing.
  ///
  /// In en, this message translates to:
  /// **'Freezing rain'**
  String get weatherConditionFreezing;

  /// No description provided for @weatherConditionSnow.
  ///
  /// In en, this message translates to:
  /// **'Snow'**
  String get weatherConditionSnow;

  /// No description provided for @weatherConditionShowers.
  ///
  /// In en, this message translates to:
  /// **'Showers'**
  String get weatherConditionShowers;

  /// No description provided for @weatherConditionThunder.
  ///
  /// In en, this message translates to:
  /// **'Thunderstorm'**
  String get weatherConditionThunder;

  /// No description provided for @weatherConditionUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get weatherConditionUnknown;

  /// No description provided for @weatherSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search city or place…'**
  String get weatherSearchHint;

  /// No description provided for @weatherSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search failed. Check your connection.'**
  String get weatherSearchFailed;

  /// No description provided for @weatherNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching places'**
  String get weatherNoResults;

  /// No description provided for @weatherTabDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get weatherTabDaily;

  /// No description provided for @weatherRowHours.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get weatherRowHours;

  /// No description provided for @weatherRowTemperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get weatherRowTemperature;

  /// No description provided for @weatherRowRain.
  ///
  /// In en, this message translates to:
  /// **'Rain'**
  String get weatherRowRain;

  /// No description provided for @weatherRowWind.
  ///
  /// In en, this message translates to:
  /// **'Wind'**
  String get weatherRowWind;

  /// No description provided for @weatherRowGusts.
  ///
  /// In en, this message translates to:
  /// **'Wind gusts'**
  String get weatherRowGusts;

  /// No description provided for @weatherRowWindDir.
  ///
  /// In en, this message translates to:
  /// **'Wind dir.'**
  String get weatherRowWindDir;

  /// No description provided for @weatherModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get weatherModel;

  /// No description provided for @weatherPastDays.
  ///
  /// In en, this message translates to:
  /// **'Past days'**
  String get weatherPastDays;

  /// No description provided for @weatherPastDaysOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get weatherPastDaysOff;

  /// No description provided for @weatherPastDaysShort.
  ///
  /// In en, this message translates to:
  /// **'{days} d'**
  String weatherPastDaysShort(int days);

  /// No description provided for @weatherPickOnMap.
  ///
  /// In en, this message translates to:
  /// **'Pick on map'**
  String get weatherPickOnMap;

  /// No description provided for @weatherFavorites.
  ///
  /// In en, this message translates to:
  /// **'Saved locations'**
  String get weatherFavorites;

  /// No description provided for @weatherFavoriteAdd.
  ///
  /// In en, this message translates to:
  /// **'Save this location'**
  String get weatherFavoriteAdd;

  /// No description provided for @weatherFavoriteRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from saved'**
  String get weatherFavoriteRemove;

  /// No description provided for @weatherFavoriteRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get weatherFavoriteRename;

  /// No description provided for @weatherFavoriteName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get weatherFavoriteName;

  /// No description provided for @weatherFavoriteSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved “{name}”'**
  String weatherFavoriteSaved(String name);

  /// No description provided for @weatherFavoriteRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed from saved locations'**
  String get weatherFavoriteRemoved;

  /// No description provided for @weatherFavoritesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No saved locations yet'**
  String get weatherFavoritesEmpty;

  /// No description provided for @weatherFavoritesManage.
  ///
  /// In en, this message translates to:
  /// **'Manage saved locations'**
  String get weatherFavoritesManage;

  /// No description provided for @mapPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick a location'**
  String get mapPickerTitle;

  /// No description provided for @mapPickerHint.
  ///
  /// In en, this message translates to:
  /// **'Drag the map to place the crosshair, then confirm.'**
  String get mapPickerHint;

  /// No description provided for @mapPickerConfirm.
  ///
  /// In en, this message translates to:
  /// **'Use this location'**
  String get mapPickerConfirm;

  /// No description provided for @mapPickerMyLocation.
  ///
  /// In en, this message translates to:
  /// **'My location'**
  String get mapPickerMyLocation;

  /// No description provided for @weatherUnits.
  ///
  /// In en, this message translates to:
  /// **'Units'**
  String get weatherUnits;

  /// No description provided for @weatherUnitTemperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get weatherUnitTemperature;

  /// No description provided for @weatherUnitWindSpeed.
  ///
  /// In en, this message translates to:
  /// **'Wind speed'**
  String get weatherUnitWindSpeed;

  /// No description provided for @weatherUnitPrecipitation.
  ///
  /// In en, this message translates to:
  /// **'Precipitation'**
  String get weatherUnitPrecipitation;

  /// No description provided for @weatherSunrise.
  ///
  /// In en, this message translates to:
  /// **'Sunrise'**
  String get weatherSunrise;

  /// No description provided for @weatherSunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get weatherSunset;

  /// No description provided for @weatherVisibility.
  ///
  /// In en, this message translates to:
  /// **'Visibility'**
  String get weatherVisibility;

  /// No description provided for @weatherSoilTemp.
  ///
  /// In en, this message translates to:
  /// **'Soil temp'**
  String get weatherSoilTemp;

  /// No description provided for @weatherSoilMoisture.
  ///
  /// In en, this message translates to:
  /// **'Soil moisture'**
  String get weatherSoilMoisture;

  /// No description provided for @weatherRadiation.
  ///
  /// In en, this message translates to:
  /// **'Radiation'**
  String get weatherRadiation;

  /// No description provided for @weatherEt0.
  ///
  /// In en, this message translates to:
  /// **'ET₀ evapotranspiration'**
  String get weatherEt0;

  /// No description provided for @weatherCape.
  ///
  /// In en, this message translates to:
  /// **'CAPE'**
  String get weatherCape;

  /// No description provided for @weatherSnowfall.
  ///
  /// In en, this message translates to:
  /// **'Snowfall'**
  String get weatherSnowfall;

  /// No description provided for @weatherRain.
  ///
  /// In en, this message translates to:
  /// **'Rain'**
  String get weatherRain;

  /// No description provided for @weatherCloudLow.
  ///
  /// In en, this message translates to:
  /// **'Low clouds'**
  String get weatherCloudLow;

  /// No description provided for @weatherCloudMid.
  ///
  /// In en, this message translates to:
  /// **'Mid clouds'**
  String get weatherCloudMid;

  /// No description provided for @weatherCloudHigh.
  ///
  /// In en, this message translates to:
  /// **'High clouds'**
  String get weatherCloudHigh;

  /// No description provided for @weatherHourlyDetail.
  ///
  /// In en, this message translates to:
  /// **'Hourly detail'**
  String get weatherHourlyDetail;

  /// No description provided for @weatherForecastDaily.
  ///
  /// In en, this message translates to:
  /// **'Forecast daily'**
  String get weatherForecastDaily;

  /// Title of the wind-vs-altitude list; {time} is the hour every row is read at.
  ///
  /// In en, this message translates to:
  /// **'Wind speed · {time}'**
  String weatherWindSpeedAt(String time);

  /// No description provided for @weatherUpperWinds.
  ///
  /// In en, this message translates to:
  /// **'Upper winds'**
  String get weatherUpperWinds;

  /// No description provided for @weatherWind80m.
  ///
  /// In en, this message translates to:
  /// **'80 m wind'**
  String get weatherWind80m;

  /// No description provided for @weatherWind120m.
  ///
  /// In en, this message translates to:
  /// **'120 m wind'**
  String get weatherWind120m;

  /// No description provided for @weatherAltitudeMeters.
  ///
  /// In en, this message translates to:
  /// **'{meters} m'**
  String weatherAltitudeMeters(int meters);

  /// No description provided for @weatherSourceBy.
  ///
  /// In en, this message translates to:
  /// **'Source: {source}'**
  String weatherSourceBy(String source);

  /// No description provided for @weatherFallbackNotice.
  ///
  /// In en, this message translates to:
  /// **'{source} unavailable — served by fallback'**
  String weatherFallbackNotice(String source);

  /// No description provided for @pageIcon.
  ///
  /// In en, this message translates to:
  /// **'Page icon'**
  String get pageIcon;

  /// No description provided for @gridSizePx.
  ///
  /// In en, this message translates to:
  /// **'{value} px'**
  String gridSizePx(int value);

  /// No description provided for @languageSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystemDefault;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageChineseSimplified.
  ///
  /// In en, this message translates to:
  /// **'简体中文'**
  String get languageChineseSimplified;

  /// No description provided for @languageSystemDescription.
  ///
  /// In en, this message translates to:
  /// **'Follow the device language'**
  String get languageSystemDescription;

  /// No description provided for @languageEnglishDescription.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglishDescription;

  /// No description provided for @languageChineseSimplifiedDescription.
  ///
  /// In en, this message translates to:
  /// **'Simplified Chinese'**
  String get languageChineseSimplifiedDescription;

  /// No description provided for @languageApplyNote.
  ///
  /// In en, this message translates to:
  /// **'Changes apply instantly, no restart needed. Your choice is saved on this device.'**
  String get languageApplyNote;

  /// No description provided for @themeDarkThemes.
  ///
  /// In en, this message translates to:
  /// **'Dark themes'**
  String get themeDarkThemes;

  /// No description provided for @themeLightThemes.
  ///
  /// In en, this message translates to:
  /// **'Light themes'**
  String get themeLightThemes;

  /// No description provided for @themeHighContrast.
  ///
  /// In en, this message translates to:
  /// **'High contrast (WCAG AAA)'**
  String get themeHighContrast;

  /// No description provided for @themeApplyNote.
  ///
  /// In en, this message translates to:
  /// **'Changes apply instantly, no restart needed. Your choice is saved on this device.\nHigh-contrast themes: pure black/white backgrounds with high-saturation accents — ideal for bright sunlight, eye strain, and older users.'**
  String get themeApplyNote;

  /// No description provided for @themeDarkCyan.
  ///
  /// In en, this message translates to:
  /// **'Dark Cyan (default)'**
  String get themeDarkCyan;

  /// No description provided for @themeDarkSlate.
  ///
  /// In en, this message translates to:
  /// **'Dark Slate'**
  String get themeDarkSlate;

  /// No description provided for @themeDarkAmber.
  ///
  /// In en, this message translates to:
  /// **'Dark Amber (night vision)'**
  String get themeDarkAmber;

  /// No description provided for @themeDarkForest.
  ///
  /// In en, this message translates to:
  /// **'Dark Forest'**
  String get themeDarkForest;

  /// No description provided for @themeDarkOcean.
  ///
  /// In en, this message translates to:
  /// **'Dark Ocean'**
  String get themeDarkOcean;

  /// No description provided for @themeLightSky.
  ///
  /// In en, this message translates to:
  /// **'Light Sky'**
  String get themeLightSky;

  /// No description provided for @themeLightSand.
  ///
  /// In en, this message translates to:
  /// **'Light Sand'**
  String get themeLightSand;

  /// No description provided for @themeLightMint.
  ///
  /// In en, this message translates to:
  /// **'Light Mint'**
  String get themeLightMint;

  /// No description provided for @themeLightPaper.
  ///
  /// In en, this message translates to:
  /// **'Light Paper'**
  String get themeLightPaper;

  /// No description provided for @themeLightLavender.
  ///
  /// In en, this message translates to:
  /// **'Light Lavender'**
  String get themeLightLavender;

  /// No description provided for @themeDarkContrast.
  ///
  /// In en, this message translates to:
  /// **'Dark High-Contrast'**
  String get themeDarkContrast;

  /// No description provided for @themeLightContrast.
  ///
  /// In en, this message translates to:
  /// **'Light High-Contrast'**
  String get themeLightContrast;

  /// No description provided for @themeDarkCyanDesc.
  ///
  /// In en, this message translates to:
  /// **'Dark base + cyan accents (classic default)'**
  String get themeDarkCyanDesc;

  /// No description provided for @themeDarkSlateDesc.
  ///
  /// In en, this message translates to:
  /// **'Business dark grey + blue-violet accents'**
  String get themeDarkSlateDesc;

  /// No description provided for @themeDarkAmberDesc.
  ///
  /// In en, this message translates to:
  /// **'Cockpit amber, easy on the eyes for long night flights'**
  String get themeDarkAmberDesc;

  /// No description provided for @themeDarkForestDesc.
  ///
  /// In en, this message translates to:
  /// **'Deep forest green + golden sunlight'**
  String get themeDarkForestDesc;

  /// No description provided for @themeDarkOceanDesc.
  ///
  /// In en, this message translates to:
  /// **'Deep ocean blue-violet + teal coral'**
  String get themeDarkOceanDesc;

  /// No description provided for @themeLightSkyDesc.
  ///
  /// In en, this message translates to:
  /// **'High contrast in sunlight, best for daytime flying'**
  String get themeLightSkyDesc;

  /// No description provided for @themeLightSandDesc.
  ///
  /// In en, this message translates to:
  /// **'Warm sand base, comfortable for extended use'**
  String get themeLightSandDesc;

  /// No description provided for @themeLightMintDesc.
  ///
  /// In en, this message translates to:
  /// **'Fresh mint green, easy on the eyes'**
  String get themeLightMintDesc;

  /// No description provided for @themeLightPaperDesc.
  ///
  /// In en, this message translates to:
  /// **'Aeronautical chart paper style, nostalgic VFR'**
  String get themeLightPaperDesc;

  /// No description provided for @themeLightLavenderDesc.
  ///
  /// In en, this message translates to:
  /// **'Soft lavender + deep purple, gentle on the eyes'**
  String get themeLightLavenderDesc;

  /// No description provided for @themeDarkContrastDesc.
  ///
  /// In en, this message translates to:
  /// **'Pure black + high-saturation yellow (WCAG AAA)'**
  String get themeDarkContrastDesc;

  /// No description provided for @themeLightContrastDesc.
  ///
  /// In en, this message translates to:
  /// **'Pure white + black + deep blue (WCAG AAA)'**
  String get themeLightContrastDesc;

  /// No description provided for @controlKindData.
  ///
  /// In en, this message translates to:
  /// **'Data Control'**
  String get controlKindData;

  /// No description provided for @controlKindWidget.
  ///
  /// In en, this message translates to:
  /// **'Widget Control'**
  String get controlKindWidget;

  /// No description provided for @controlGroupAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get controlGroupAltitude;

  /// No description provided for @controlGroupSpeedAndClimb.
  ///
  /// In en, this message translates to:
  /// **'Speed and Climb'**
  String get controlGroupSpeedAndClimb;

  /// No description provided for @controlGroupNavigation.
  ///
  /// In en, this message translates to:
  /// **'Navigation'**
  String get controlGroupNavigation;

  /// No description provided for @controlGroupWeather.
  ///
  /// In en, this message translates to:
  /// **'Weather'**
  String get controlGroupWeather;

  /// No description provided for @controlGroupTime.
  ///
  /// In en, this message translates to:
  /// **'Time and Timer'**
  String get controlGroupTime;

  /// No description provided for @controlGroupSensors.
  ///
  /// In en, this message translates to:
  /// **'Sensors and Device'**
  String get controlGroupSensors;

  /// No description provided for @controlGroupInstruments.
  ///
  /// In en, this message translates to:
  /// **'Instruments'**
  String get controlGroupInstruments;

  /// No description provided for @controlGroupMap.
  ///
  /// In en, this message translates to:
  /// **'Map and Waypoints'**
  String get controlGroupMap;

  /// No description provided for @controlGroupTasks.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get controlGroupTasks;

  /// No description provided for @controlGroupTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get controlGroupTools;

  /// No description provided for @controlClimbAverage.
  ///
  /// In en, this message translates to:
  /// **'Climb Average'**
  String get controlClimbAverage;

  /// No description provided for @controlTakeoffWaypoint.
  ///
  /// In en, this message translates to:
  /// **'Takeoff Waypoint'**
  String get controlTakeoffWaypoint;

  /// No description provided for @controlDefaultLandingWaypoint.
  ///
  /// In en, this message translates to:
  /// **'Default Landing Point'**
  String get controlDefaultLandingWaypoint;

  /// No description provided for @controlNearestLandingWaypoint.
  ///
  /// In en, this message translates to:
  /// **'Nearest Landing Point'**
  String get controlNearestLandingWaypoint;

  /// No description provided for @takeoffPointLabel.
  ///
  /// In en, this message translates to:
  /// **'HOME'**
  String get takeoffPointLabel;

  /// No description provided for @takeoffDistanceLabel.
  ///
  /// In en, this message translates to:
  /// **'DIST'**
  String get takeoffDistanceLabel;

  /// No description provided for @takeoffAltitudeDifferenceLabel.
  ///
  /// In en, this message translates to:
  /// **'ALT DIFF'**
  String get takeoffAltitudeDifferenceLabel;

  /// No description provided for @landingCurrentAltitudeLabel.
  ///
  /// In en, this message translates to:
  /// **'Current Altitude'**
  String get landingCurrentAltitudeLabel;

  /// No description provided for @landingPointAltitudeLabel.
  ///
  /// In en, this message translates to:
  /// **'Landing Point Altitude'**
  String get landingPointAltitudeLabel;

  /// No description provided for @landingAltitudeDifferenceLabel.
  ///
  /// In en, this message translates to:
  /// **'Altitude Diff'**
  String get landingAltitudeDifferenceLabel;

  /// No description provided for @landingRelativeAhead.
  ///
  /// In en, this message translates to:
  /// **'Ahead'**
  String get landingRelativeAhead;

  /// No description provided for @landingRelativeRightFront.
  ///
  /// In en, this message translates to:
  /// **'Right front'**
  String get landingRelativeRightFront;

  /// No description provided for @landingRelativeRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get landingRelativeRight;

  /// No description provided for @landingRelativeRightBack.
  ///
  /// In en, this message translates to:
  /// **'Right back'**
  String get landingRelativeRightBack;

  /// No description provided for @landingRelativeBehind.
  ///
  /// In en, this message translates to:
  /// **'Behind'**
  String get landingRelativeBehind;

  /// No description provided for @landingRelativeLeftBack.
  ///
  /// In en, this message translates to:
  /// **'Left back'**
  String get landingRelativeLeftBack;

  /// No description provided for @landingRelativeLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get landingRelativeLeft;

  /// No description provided for @landingRelativeLeftFront.
  ///
  /// In en, this message translates to:
  /// **'Left front'**
  String get landingRelativeLeftFront;

  /// No description provided for @waypointBearingLabel.
  ///
  /// In en, this message translates to:
  /// **'BRG'**
  String get waypointBearingLabel;

  /// No description provided for @waypointRequiredGlideRatioLabel.
  ///
  /// In en, this message translates to:
  /// **'REQ GLIDE RATIO'**
  String get waypointRequiredGlideRatioLabel;

  /// No description provided for @waypointEtaLabel.
  ///
  /// In en, this message translates to:
  /// **'ETA'**
  String get waypointEtaLabel;

  /// No description provided for @climbAverageLabel.
  ///
  /// In en, this message translates to:
  /// **'CLIMB AVG'**
  String get climbAverageLabel;

  /// No description provided for @peakLabel.
  ///
  /// In en, this message translates to:
  /// **'PEAK'**
  String get peakLabel;

  /// No description provided for @controlVerticalGraph.
  ///
  /// In en, this message translates to:
  /// **'Vertical Graph'**
  String get controlVerticalGraph;

  /// No description provided for @controlAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get controlAltitude;

  /// No description provided for @controlGpsAltitude.
  ///
  /// In en, this message translates to:
  /// **'GPS Altitude'**
  String get controlGpsAltitude;

  /// No description provided for @controlBaroAltitude.
  ///
  /// In en, this message translates to:
  /// **'Baro Altitude'**
  String get controlBaroAltitude;

  /// No description provided for @controlAltitudeAboveTakeoff.
  ///
  /// In en, this message translates to:
  /// **'Altitude Above Takeoff'**
  String get controlAltitudeAboveTakeoff;

  /// No description provided for @controlMaxAltitude.
  ///
  /// In en, this message translates to:
  /// **'Max Altitude'**
  String get controlMaxAltitude;

  /// No description provided for @controlThermalGain.
  ///
  /// In en, this message translates to:
  /// **'Thermal Gain'**
  String get controlThermalGain;

  /// No description provided for @controlLastThermalGain.
  ///
  /// In en, this message translates to:
  /// **'Last Thermal Gain'**
  String get controlLastThermalGain;

  /// No description provided for @controlVerticalSpeed.
  ///
  /// In en, this message translates to:
  /// **'Vertical Speed'**
  String get controlVerticalSpeed;

  /// No description provided for @controlVarioArcGauge.
  ///
  /// In en, this message translates to:
  /// **'Arc Average Vario'**
  String get controlVarioArcGauge;

  /// No description provided for @controlVarioLinearGauge.
  ///
  /// In en, this message translates to:
  /// **'Linear Vario Scale'**
  String get controlVarioLinearGauge;

  /// No description provided for @controlGroundSpeed.
  ///
  /// In en, this message translates to:
  /// **'Ground Speed'**
  String get controlGroundSpeed;

  /// No description provided for @controlGlide.
  ///
  /// In en, this message translates to:
  /// **'Glide'**
  String get controlGlide;

  /// No description provided for @controlHeading.
  ///
  /// In en, this message translates to:
  /// **'Heading'**
  String get controlHeading;

  /// No description provided for @controlGpsAccuracy.
  ///
  /// In en, this message translates to:
  /// **'GPS Accuracy'**
  String get controlGpsAccuracy;

  /// No description provided for @controlLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get controlLocation;

  /// No description provided for @controlWindSpeed.
  ///
  /// In en, this message translates to:
  /// **'Wind Speed'**
  String get controlWindSpeed;

  /// No description provided for @controlWindDirection.
  ///
  /// In en, this message translates to:
  /// **'Wind Direction'**
  String get controlWindDirection;

  /// No description provided for @controlPressure.
  ///
  /// In en, this message translates to:
  /// **'Pressure'**
  String get controlPressure;

  /// No description provided for @controlTemperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get controlTemperature;

  /// No description provided for @controlClock.
  ///
  /// In en, this message translates to:
  /// **'Clock'**
  String get controlClock;

  /// No description provided for @controlFlightTime.
  ///
  /// In en, this message translates to:
  /// **'Flight Time'**
  String get controlFlightTime;

  /// No description provided for @controlAirTime.
  ///
  /// In en, this message translates to:
  /// **'Air Time'**
  String get controlAirTime;

  /// No description provided for @controlDistanceToTakeoff.
  ///
  /// In en, this message translates to:
  /// **'Distance to Takeoff'**
  String get controlDistanceToTakeoff;

  /// No description provided for @controlDistanceToNearestLanding.
  ///
  /// In en, this message translates to:
  /// **'Distance to Nearest Landing'**
  String get controlDistanceToNearestLanding;

  /// No description provided for @controlDistanceToDefaultLanding.
  ///
  /// In en, this message translates to:
  /// **'Distance to Default Landing'**
  String get controlDistanceToDefaultLanding;

  /// No description provided for @controlBearingToNearestLanding.
  ///
  /// In en, this message translates to:
  /// **'Bearing to Nearest Landing'**
  String get controlBearingToNearestLanding;

  /// No description provided for @controlBearingToDefaultLanding.
  ///
  /// In en, this message translates to:
  /// **'Bearing to Default Landing'**
  String get controlBearingToDefaultLanding;

  /// No description provided for @controlSunrise.
  ///
  /// In en, this message translates to:
  /// **'Sunrise'**
  String get controlSunrise;

  /// No description provided for @controlSunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get controlSunset;

  /// No description provided for @controlStatusLine.
  ///
  /// In en, this message translates to:
  /// **'Status Line'**
  String get controlStatusLine;

  /// No description provided for @controlCompassWind.
  ///
  /// In en, this message translates to:
  /// **'Compass and Wind'**
  String get controlCompassWind;

  /// No description provided for @controlCompetitionTask.
  ///
  /// In en, this message translates to:
  /// **'Competition Task'**
  String get controlCompetitionTask;

  /// No description provided for @controlTaskOptimalNav.
  ///
  /// In en, this message translates to:
  /// **'Task Optimal Route'**
  String get controlTaskOptimalNav;

  /// No description provided for @taskNextPointLabel.
  ///
  /// In en, this message translates to:
  /// **'Next point'**
  String get taskNextPointLabel;

  /// No description provided for @competitionTaskTitle.
  ///
  /// In en, this message translates to:
  /// **'Competition task'**
  String get competitionTaskTitle;

  /// No description provided for @competitionTaskSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Build or import a turnpoint task'**
  String get competitionTaskSubtitle;

  /// No description provided for @competitionServerTasks.
  ///
  /// In en, this message translates to:
  /// **'Server tasks'**
  String get competitionServerTasks;

  /// No description provided for @competitionServerBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse server tasks'**
  String get competitionServerBrowse;

  /// No description provided for @competitionServerUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload / replace my task'**
  String get competitionServerUpload;

  /// No description provided for @competitionServerSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to a ParaBeacon account to upload a task.'**
  String get competitionServerSignInRequired;

  /// No description provided for @competitionServerUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading task…'**
  String get competitionServerUploading;

  /// No description provided for @competitionServerUploadSuccess.
  ///
  /// In en, this message translates to:
  /// **'Task uploaded. Your previous server task was replaced.'**
  String get competitionServerUploadSuccess;

  /// No description provided for @competitionServerRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to contact the ParaBeacon server.'**
  String get competitionServerRequestFailed;

  /// No description provided for @competitionServerEmpty.
  ///
  /// In en, this message translates to:
  /// **'No tasks have been shared yet.'**
  String get competitionServerEmpty;

  /// No description provided for @competitionServerLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load server tasks.'**
  String get competitionServerLoadFailed;

  /// No description provided for @competitionServerTaskLoaded.
  ///
  /// In en, this message translates to:
  /// **'Server task selected as the current task.'**
  String get competitionServerTaskLoaded;

  /// No description provided for @competitionServerTaskReadOnly.
  ///
  /// In en, this message translates to:
  /// **'This task is from the server and is read-only. Copy it to a local task to make changes.'**
  String get competitionServerTaskReadOnly;

  /// No description provided for @competitionCopyToLocalTask.
  ///
  /// In en, this message translates to:
  /// **'Copy to current local task'**
  String get competitionCopyToLocalTask;

  /// No description provided for @competitionTaskCopiedToLocal.
  ///
  /// In en, this message translates to:
  /// **'Server task copied to the current local task. You can now edit it.'**
  String get competitionTaskCopiedToLocal;

  /// No description provided for @competitionServerTaskUnselected.
  ///
  /// In en, this message translates to:
  /// **'Current task unselected.'**
  String get competitionServerTaskUnselected;

  /// No description provided for @competitionServerDeleteOwnTask.
  ///
  /// In en, this message translates to:
  /// **'Delete my server task'**
  String get competitionServerDeleteOwnTask;

  /// No description provided for @competitionServerDeleteTaskConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete your shared task from the server? Pilots using it will no longer be matched to that task.'**
  String get competitionServerDeleteTaskConfirm;

  /// No description provided for @competitionServerTaskDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your server task was deleted.'**
  String get competitionServerTaskDeleted;

  /// No description provided for @competitionServerUnselectCurrentTask.
  ///
  /// In en, this message translates to:
  /// **'Unselect current task'**
  String get competitionServerUnselectCurrentTask;

  /// No description provided for @competitionServerCurrentTask.
  ///
  /// In en, this message translates to:
  /// **'Current task'**
  String get competitionServerCurrentTask;

  /// No description provided for @competitionMapTaskFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter pilots by current competition task'**
  String get competitionMapTaskFilter;

  /// No description provided for @competitionMapLocalTask.
  ///
  /// In en, this message translates to:
  /// **'Local task'**
  String get competitionMapLocalTask;

  /// No description provided for @competitionMapAllPilots.
  ///
  /// In en, this message translates to:
  /// **'All pilots'**
  String get competitionMapAllPilots;

  /// No description provided for @competitionMapSignInToLoad.
  ///
  /// In en, this message translates to:
  /// **'Sign in to browse server tasks.'**
  String get competitionMapSignInToLoad;

  /// No description provided for @competitionMapTaskLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load server tasks.'**
  String get competitionMapTaskLoadFailed;

  /// No description provided for @competitionServerPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview task'**
  String get competitionServerPreview;

  /// No description provided for @competitionServerUseTask.
  ///
  /// In en, this message translates to:
  /// **'Use this task'**
  String get competitionServerUseTask;

  /// No description provided for @competitionTaskSummarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count} turnpoints'**
  String competitionTaskSummarySubtitle(int count);

  /// No description provided for @competitionTurnpointShort.
  ///
  /// In en, this message translates to:
  /// **'TP {number}'**
  String competitionTurnpointShort(int number);

  /// No description provided for @competitionNoTask.
  ///
  /// In en, this message translates to:
  /// **'No competition task yet. Add turnpoints or import an .xctsk file.'**
  String get competitionNoTask;

  /// No description provided for @competitionTaskComplete.
  ///
  /// In en, this message translates to:
  /// **'Task complete'**
  String get competitionTaskComplete;

  /// No description provided for @competitionPrevTargetTooltip.
  ///
  /// In en, this message translates to:
  /// **'Previous target'**
  String get competitionPrevTargetTooltip;

  /// No description provided for @competitionNextTargetTooltip.
  ///
  /// In en, this message translates to:
  /// **'Next target'**
  String get competitionNextTargetTooltip;

  /// No description provided for @competitionNextTurnpointLabel.
  ///
  /// In en, this message translates to:
  /// **'Next TP'**
  String get competitionNextTurnpointLabel;

  /// No description provided for @competitionGoalDistanceLabel.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get competitionGoalDistanceLabel;

  /// No description provided for @competitionAddTurnpoint.
  ///
  /// In en, this message translates to:
  /// **'Add turnpoint'**
  String get competitionAddTurnpoint;

  /// No description provided for @competitionUnnamedTask.
  ///
  /// In en, this message translates to:
  /// **'Unnamed task'**
  String get competitionUnnamedTask;

  /// No description provided for @competitionRenameTask.
  ///
  /// In en, this message translates to:
  /// **'Rename task'**
  String get competitionRenameTask;

  /// No description provided for @competitionTotalDistance.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get competitionTotalDistance;

  /// No description provided for @competitionSpeedSection.
  ///
  /// In en, this message translates to:
  /// **'Speed section'**
  String get competitionSpeedSection;

  /// No description provided for @competitionTurnpointsCount.
  ///
  /// In en, this message translates to:
  /// **'Turnpoints'**
  String get competitionTurnpointsCount;

  /// No description provided for @competitionTurnpoints.
  ///
  /// In en, this message translates to:
  /// **'Turnpoints'**
  String get competitionTurnpoints;

  /// No description provided for @competitionObjectiveHint.
  ///
  /// In en, this message translates to:
  /// **'Tap any turnpoint to select the next objective. The highlighted turnpoint is active.'**
  String get competitionObjectiveHint;

  /// No description provided for @competitionNextObjective.
  ///
  /// In en, this message translates to:
  /// **'Next objective'**
  String get competitionNextObjective;

  /// No description provided for @competitionRunStarted.
  ///
  /// In en, this message translates to:
  /// **'Competition timer running'**
  String get competitionRunStarted;

  /// No description provided for @competitionRunFinished.
  ///
  /// In en, this message translates to:
  /// **'Competition finished'**
  String get competitionRunFinished;

  /// No description provided for @competitionStartedAt.
  ///
  /// In en, this message translates to:
  /// **'Start: {time}'**
  String competitionStartedAt(String time);

  /// No description provided for @competitionFinishedAt.
  ///
  /// In en, this message translates to:
  /// **'End: {time}'**
  String competitionFinishedAt(String time);

  /// No description provided for @competitionElapsed.
  ///
  /// In en, this message translates to:
  /// **'Elapsed: {duration}'**
  String competitionElapsed(String duration);

  /// No description provided for @competitionElapsedUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No Start objective was reached; elapsed time is unavailable.'**
  String get competitionElapsedUnavailable;

  /// No description provided for @competitionSaveResult.
  ///
  /// In en, this message translates to:
  /// **'Save result'**
  String get competitionSaveResult;

  /// No description provided for @competitionSavedResults.
  ///
  /// In en, this message translates to:
  /// **'Saved results'**
  String get competitionSavedResults;

  /// No description provided for @competitionStartSection.
  ///
  /// In en, this message translates to:
  /// **'Start of speed section'**
  String get competitionStartSection;

  /// No description provided for @competitionStartHint.
  ///
  /// In en, this message translates to:
  /// **'Mark a turnpoint as SSS to configure the start.'**
  String get competitionStartHint;

  /// No description provided for @competitionStartType.
  ///
  /// In en, this message translates to:
  /// **'Start type'**
  String get competitionStartType;

  /// No description provided for @competitionStartTypeRace.
  ///
  /// In en, this message translates to:
  /// **'Race to goal'**
  String get competitionStartTypeRace;

  /// No description provided for @competitionStartTypeElapsed.
  ///
  /// In en, this message translates to:
  /// **'Elapsed time'**
  String get competitionStartTypeElapsed;

  /// No description provided for @competitionStartDirection.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get competitionStartDirection;

  /// No description provided for @competitionStartExit.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get competitionStartExit;

  /// No description provided for @competitionStartEnter.
  ///
  /// In en, this message translates to:
  /// **'Enter'**
  String get competitionStartEnter;

  /// No description provided for @competitionTimeGates.
  ///
  /// In en, this message translates to:
  /// **'Time gates'**
  String get competitionTimeGates;

  /// No description provided for @competitionAddGate.
  ///
  /// In en, this message translates to:
  /// **'Add gate'**
  String get competitionAddGate;

  /// No description provided for @competitionNoGates.
  ///
  /// In en, this message translates to:
  /// **'No time gates set.'**
  String get competitionNoGates;

  /// No description provided for @competitionGoalSection.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get competitionGoalSection;

  /// No description provided for @competitionGoalType.
  ///
  /// In en, this message translates to:
  /// **'Goal type'**
  String get competitionGoalType;

  /// No description provided for @competitionGoalCylinder.
  ///
  /// In en, this message translates to:
  /// **'Cylinder'**
  String get competitionGoalCylinder;

  /// No description provided for @competitionGoalLine.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get competitionGoalLine;

  /// No description provided for @competitionDeadline.
  ///
  /// In en, this message translates to:
  /// **'Deadline'**
  String get competitionDeadline;

  /// No description provided for @competitionNoDeadline.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get competitionNoDeadline;

  /// No description provided for @competitionEditLocation.
  ///
  /// In en, this message translates to:
  /// **'Edit location'**
  String get competitionEditLocation;

  /// No description provided for @competitionEditRadius.
  ///
  /// In en, this message translates to:
  /// **'Edit radius'**
  String get competitionEditRadius;

  /// No description provided for @competitionEditName.
  ///
  /// In en, this message translates to:
  /// **'Edit name'**
  String get competitionEditName;

  /// No description provided for @competitionPickOnMap.
  ///
  /// In en, this message translates to:
  /// **'Pick on map'**
  String get competitionPickOnMap;

  /// No description provided for @competitionPickLanding.
  ///
  /// In en, this message translates to:
  /// **'From landing points'**
  String get competitionPickLanding;

  /// No description provided for @competitionPickManual.
  ///
  /// In en, this message translates to:
  /// **'Enter coordinates'**
  String get competitionPickManual;

  /// No description provided for @competitionWaypointName.
  ///
  /// In en, this message translates to:
  /// **'Waypoint name'**
  String get competitionWaypointName;

  /// No description provided for @competitionWaypointAltitude.
  ///
  /// In en, this message translates to:
  /// **'Ground altitude'**
  String get competitionWaypointAltitude;

  /// No description provided for @competitionNoLandingPoints.
  ///
  /// In en, this message translates to:
  /// **'No saved landing points.'**
  String get competitionNoLandingPoints;

  /// No description provided for @competitionInvalidCoordinates.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid latitude and longitude.'**
  String get competitionInvalidCoordinates;

  /// No description provided for @competitionRadius.
  ///
  /// In en, this message translates to:
  /// **'Radius'**
  String get competitionRadius;

  /// No description provided for @competitionInvalidRadius.
  ///
  /// In en, this message translates to:
  /// **'Enter a radius between 1 and 200000 m.'**
  String get competitionInvalidRadius;

  /// No description provided for @competitionSetRole.
  ///
  /// In en, this message translates to:
  /// **'Set role'**
  String get competitionSetRole;

  /// No description provided for @competitionRoleTakeoff.
  ///
  /// In en, this message translates to:
  /// **'Takeoff'**
  String get competitionRoleTakeoff;

  /// No description provided for @competitionRoleSss.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get competitionRoleSss;

  /// No description provided for @competitionRoleEss.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get competitionRoleEss;

  /// No description provided for @competitionRoleTurnpoint.
  ///
  /// In en, this message translates to:
  /// **'TP'**
  String get competitionRoleTurnpoint;

  /// No description provided for @competitionImportFile.
  ///
  /// In en, this message translates to:
  /// **'Import .xctsk file'**
  String get competitionImportFile;

  /// No description provided for @competitionScanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get competitionScanQr;

  /// No description provided for @competitionScanQrHint.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at an XCTrack task QR code.'**
  String get competitionScanQrHint;

  /// No description provided for @competitionScanImage.
  ///
  /// In en, this message translates to:
  /// **'Scan QR from image'**
  String get competitionScanImage;

  /// No description provided for @competitionScanFailed.
  ///
  /// In en, this message translates to:
  /// **'QR scan failed.'**
  String get competitionScanFailed;

  /// No description provided for @competitionNoQrFound.
  ///
  /// In en, this message translates to:
  /// **'No QR code found in that image.'**
  String get competitionNoQrFound;

  /// No description provided for @competitionToggleTorch.
  ///
  /// In en, this message translates to:
  /// **'Toggle torch'**
  String get competitionToggleTorch;

  /// No description provided for @competitionSwitchCamera.
  ///
  /// In en, this message translates to:
  /// **'Switch camera'**
  String get competitionSwitchCamera;

  /// No description provided for @competitionDownloadUrl.
  ///
  /// In en, this message translates to:
  /// **'Download from URL'**
  String get competitionDownloadUrl;

  /// No description provided for @competitionDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get competitionDownload;

  /// No description provided for @competitionDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading task…'**
  String get competitionDownloading;

  /// No description provided for @competitionDownloadUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://… or task code'**
  String get competitionDownloadUrlHint;

  /// No description provided for @competitionDownloadUrlHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter a link to an .xctsk file, an xctrack.org planner link, or an XContest task code.'**
  String get competitionDownloadUrlHelp;

  /// No description provided for @competitionDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed.'**
  String get competitionDownloadFailed;

  /// No description provided for @competitionDownloadInvalidUrl.
  ///
  /// In en, this message translates to:
  /// **'That link is not valid.'**
  String get competitionDownloadInvalidUrl;

  /// No description provided for @competitionDownloadBlocked.
  ///
  /// In en, this message translates to:
  /// **'That address is not allowed.'**
  String get competitionDownloadBlocked;

  /// No description provided for @competitionDownloadTooLarge.
  ///
  /// In en, this message translates to:
  /// **'That task file is too large.'**
  String get competitionDownloadTooLarge;

  /// No description provided for @competitionShowQr.
  ///
  /// In en, this message translates to:
  /// **'Show QR code'**
  String get competitionShowQr;

  /// No description provided for @competitionShowQrHint.
  ///
  /// In en, this message translates to:
  /// **'Scan this with XCTrack or another XCTSK app to load the task.'**
  String get competitionShowQrHint;

  /// No description provided for @competitionQrTooBig.
  ///
  /// In en, this message translates to:
  /// **'Task too large for a QR code. Share the file instead.'**
  String get competitionQrTooBig;

  /// No description provided for @competitionImportCode.
  ///
  /// In en, this message translates to:
  /// **'Import task code'**
  String get competitionImportCode;

  /// No description provided for @competitionImportCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Paste an XCTSK: task code or task JSON'**
  String get competitionImportCodeHint;

  /// No description provided for @competitionImport.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get competitionImport;

  /// No description provided for @competitionImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read that task.'**
  String get competitionImportFailed;

  /// No description provided for @competitionImported.
  ///
  /// In en, this message translates to:
  /// **'Task imported.'**
  String get competitionImported;

  /// No description provided for @competitionExportFile.
  ///
  /// In en, this message translates to:
  /// **'Export .xctsk file'**
  String get competitionExportFile;

  /// No description provided for @competitionExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed.'**
  String get competitionExportFailed;

  /// No description provided for @competitionCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy task code'**
  String get competitionCopyCode;

  /// No description provided for @competitionCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Task code copied.'**
  String get competitionCodeCopied;

  /// No description provided for @competitionClearTask.
  ///
  /// In en, this message translates to:
  /// **'Clear task'**
  String get competitionClearTask;

  /// No description provided for @competitionClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove the current competition task?'**
  String get competitionClearConfirm;

  /// No description provided for @controlSensorBattery.
  ///
  /// In en, this message translates to:
  /// **'Sensor Battery'**
  String get controlSensorBattery;

  /// No description provided for @controlPhoneBattery.
  ///
  /// In en, this message translates to:
  /// **'Phone Battery'**
  String get controlPhoneBattery;

  /// No description provided for @controlHeartRate.
  ///
  /// In en, this message translates to:
  /// **'Heart Rate'**
  String get controlHeartRate;

  /// No description provided for @controlVario.
  ///
  /// In en, this message translates to:
  /// **'Vario bar'**
  String get controlVario;

  /// No description provided for @controlGroundSpeedGauge.
  ///
  /// In en, this message translates to:
  /// **'Ground Speed Gauge'**
  String get controlGroundSpeedGauge;

  /// No description provided for @controlVerticalSpeedGauge.
  ///
  /// In en, this message translates to:
  /// **'Vertical Speed Gauge'**
  String get controlVerticalSpeedGauge;

  /// No description provided for @controlAltitudeGauge.
  ///
  /// In en, this message translates to:
  /// **'Altitude Gauge'**
  String get controlAltitudeGauge;

  /// No description provided for @controlDebugSensor.
  ///
  /// In en, this message translates to:
  /// **'Debug Sensor'**
  String get controlDebugSensor;

  /// No description provided for @controlDataMonitor.
  ///
  /// In en, this message translates to:
  /// **'Data Monitor'**
  String get controlDataMonitor;

  /// No description provided for @controlMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get controlMap;

  /// No description provided for @controlFlightButton.
  ///
  /// In en, this message translates to:
  /// **'Flight Button'**
  String get controlFlightButton;

  /// No description provided for @controlUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get controlUnknown;

  /// No description provided for @controlSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'{control} settings'**
  String controlSettingsTitle(String control);

  /// No description provided for @searchControls.
  ///
  /// In en, this message translates to:
  /// **'Search controls'**
  String get searchControls;

  /// No description provided for @noControlsAvailable.
  ///
  /// In en, this message translates to:
  /// **'No controls available yet'**
  String get noControlsAvailable;

  /// No description provided for @noControlsMatch.
  ///
  /// In en, this message translates to:
  /// **'No controls match \"{query}\"'**
  String noControlsMatch(String query);

  /// No description provided for @noControlsInDirectory.
  ///
  /// In en, this message translates to:
  /// **'No controls in this directory yet'**
  String get noControlsInDirectory;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @bringToFront.
  ///
  /// In en, this message translates to:
  /// **'Bring to Front'**
  String get bringToFront;

  /// No description provided for @sendToBack.
  ///
  /// In en, this message translates to:
  /// **'Send to Back'**
  String get sendToBack;

  /// No description provided for @controlNoSettings.
  ///
  /// In en, this message translates to:
  /// **'This control has no settings.'**
  String get controlNoSettings;

  /// No description provided for @controlSettingsTabAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get controlSettingsTabAppearance;

  /// No description provided for @controlSettingsTabMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get controlSettingsTabMap;

  /// No description provided for @controlSettingsTabLayers.
  ///
  /// In en, this message translates to:
  /// **'Layers'**
  String get controlSettingsTabLayers;

  /// No description provided for @controlSettingsTabPilots.
  ///
  /// In en, this message translates to:
  /// **'Pilots'**
  String get controlSettingsTabPilots;

  /// No description provided for @controlSettingsTabMarkers.
  ///
  /// In en, this message translates to:
  /// **'Markers'**
  String get controlSettingsTabMarkers;

  /// No description provided for @controlSettingsTabPrecision.
  ///
  /// In en, this message translates to:
  /// **'Precision'**
  String get controlSettingsTabPrecision;

  /// No description provided for @controlSettingsTabThermal.
  ///
  /// In en, this message translates to:
  /// **'Thermal assistant'**
  String get controlSettingsTabThermal;

  /// No description provided for @controlWindDir.
  ///
  /// In en, this message translates to:
  /// **'Wind Dir'**
  String get controlWindDir;

  /// No description provided for @locationNoFix.
  ///
  /// In en, this message translates to:
  /// **'No GPS fix'**
  String get locationNoFix;

  /// No description provided for @mapNoBasemap.
  ///
  /// In en, this message translates to:
  /// **'No basemap'**
  String get mapNoBasemap;

  /// No description provided for @mapOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline · {filename}'**
  String mapOffline(String filename);

  /// No description provided for @mapOfflineNoFilename.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get mapOfflineNoFilename;

  /// No description provided for @mapRecenterTooltip.
  ///
  /// In en, this message translates to:
  /// **'Re-center'**
  String get mapRecenterTooltip;

  /// No description provided for @mapZoomInTooltip.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get mapZoomInTooltip;

  /// No description provided for @mapZoomOutTooltip.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get mapZoomOutTooltip;

  /// No description provided for @mapCacheTitle.
  ///
  /// In en, this message translates to:
  /// **'Map cache data'**
  String get mapCacheTitle;

  /// No description provided for @mapCacheSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Cached map blocks by source, with a combined summary.'**
  String get mapCacheSubtitle;

  /// No description provided for @mapCacheSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get mapCacheSummary;

  /// No description provided for @mapCacheLegacySource.
  ///
  /// In en, this message translates to:
  /// **'Uncategorized older cache'**
  String get mapCacheLegacySource;

  /// No description provided for @mapCacheClearTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear map cache?'**
  String get mapCacheClearTitle;

  /// No description provided for @mapCacheClearConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Downloaded online map tiles will be removed; offline .mbtiles maps are not affected.'**
  String get mapCacheClearConfirmation;

  /// No description provided for @mapCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Map cache cleared.'**
  String get mapCacheCleared;

  /// No description provided for @mapCacheClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to clear the map cache.'**
  String get mapCacheClearFailed;

  /// No description provided for @mapCacheSizeLoading.
  ///
  /// In en, this message translates to:
  /// **'Calculating map cache data…'**
  String get mapCacheSizeLoading;

  /// No description provided for @mapCacheSizeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Map cache data unavailable'**
  String get mapCacheSizeUnavailable;

  /// No description provided for @mapCacheSizeDetails.
  ///
  /// In en, this message translates to:
  /// **'{size} · {tiles} blocks'**
  String mapCacheSizeDetails(String size, int tiles);

  /// No description provided for @mapHeading.
  ///
  /// In en, this message translates to:
  /// **'HDG'**
  String get mapHeading;

  /// No description provided for @mapAltitude.
  ///
  /// In en, this message translates to:
  /// **'ALT'**
  String get mapAltitude;

  /// No description provided for @flightLibraryStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'Flight library storage'**
  String get flightLibraryStorageTitle;

  /// No description provided for @flightLibraryStorageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Space used by saved flight records.'**
  String get flightLibraryStorageSubtitle;

  /// No description provided for @flightLibraryStorageLoading.
  ///
  /// In en, this message translates to:
  /// **'Calculating flight library size…'**
  String get flightLibraryStorageLoading;

  /// No description provided for @flightLibraryStorageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Flight library size unavailable'**
  String get flightLibraryStorageUnavailable;

  /// No description provided for @flightLibraryStorageDetails.
  ///
  /// In en, this message translates to:
  /// **'{size} · {flights} flights'**
  String flightLibraryStorageDetails(String size, int flights);

  /// No description provided for @mapRequiredGlideRatio.
  ///
  /// In en, this message translates to:
  /// **'L/D REQ'**
  String get mapRequiredGlideRatio;

  /// No description provided for @varioLegendSink.
  ///
  /// In en, this message translates to:
  /// **'SINK'**
  String get varioLegendSink;

  /// No description provided for @varioLegendNeutral.
  ///
  /// In en, this message translates to:
  /// **'NEUTRAL'**
  String get varioLegendNeutral;

  /// No description provided for @varioLegendLift.
  ///
  /// In en, this message translates to:
  /// **'LIFT'**
  String get varioLegendLift;

  /// No description provided for @gpsNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'ParaBeacon — recording flight'**
  String get gpsNotificationTitle;

  /// No description provided for @gpsNotificationText.
  ///
  /// In en, this message translates to:
  /// **'Logging your track with the screen off. Tap to return.'**
  String get gpsNotificationText;

  /// No description provided for @gpsNotificationChannel.
  ///
  /// In en, this message translates to:
  /// **'Flight recording'**
  String get gpsNotificationChannel;

  /// No description provided for @debugSensorTitle.
  ///
  /// In en, this message translates to:
  /// **'Debug Sensor'**
  String get debugSensorTitle;

  /// No description provided for @debugSensorReset.
  ///
  /// In en, this message translates to:
  /// **'RESET'**
  String get debugSensorReset;

  /// No description provided for @debugSensorVerticalSpeed.
  ///
  /// In en, this message translates to:
  /// **'Vertical speed'**
  String get debugSensorVerticalSpeed;

  /// No description provided for @debugSensorAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get debugSensorAltitude;

  /// No description provided for @debugSensorGroundSpeed.
  ///
  /// In en, this message translates to:
  /// **'Ground speed'**
  String get debugSensorGroundSpeed;

  /// No description provided for @debugSensorHeading.
  ///
  /// In en, this message translates to:
  /// **'Heading'**
  String get debugSensorHeading;

  /// No description provided for @debugSensorWindSpeed.
  ///
  /// In en, this message translates to:
  /// **'Wind speed'**
  String get debugSensorWindSpeed;

  /// No description provided for @debugSensorWindDirection.
  ///
  /// In en, this message translates to:
  /// **'Wind direction'**
  String get debugSensorWindDirection;

  /// No description provided for @androidFlightPermissionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Background flight recording'**
  String get androidFlightPermissionsTitle;

  /// No description provided for @androidFlightPermissionsBatteryWarning.
  ///
  /// In en, this message translates to:
  /// **'Battery management: If battery use is restricted, Android may stop ParaBeacon in the background and interrupt flight recording. Allow unrestricted battery use to reduce this risk.'**
  String get androidFlightPermissionsBatteryWarning;

  /// No description provided for @androidFlightPermissionsLocationWarning.
  ///
  /// In en, this message translates to:
  /// **'Background location: Without “Allow all the time” access, Android may pause or stop GPS updates when ParaBeacon is in the background or the screen is off, preventing continuous flight-data recording.'**
  String get androidFlightPermissionsLocationWarning;

  /// No description provided for @androidFlightPermissionBatteryTitle.
  ///
  /// In en, this message translates to:
  /// **'Battery use'**
  String get androidFlightPermissionBatteryTitle;

  /// No description provided for @androidFlightPermissionBatteryUnrestricted.
  ///
  /// In en, this message translates to:
  /// **'Unrestricted'**
  String get androidFlightPermissionBatteryUnrestricted;

  /// No description provided for @androidFlightPermissionBatteryNotUnrestricted.
  ///
  /// In en, this message translates to:
  /// **'Not unrestricted'**
  String get androidFlightPermissionBatteryNotUnrestricted;

  /// No description provided for @androidFlightPermissionLocationTitle.
  ///
  /// In en, this message translates to:
  /// **'Background location · Allow all the time'**
  String get androidFlightPermissionLocationTitle;

  /// No description provided for @androidFlightPermissionGranted.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get androidFlightPermissionGranted;

  /// No description provided for @androidFlightPermissionMissing.
  ///
  /// In en, this message translates to:
  /// **'Not allowed'**
  String get androidFlightPermissionMissing;

  /// No description provided for @androidFlightPermissionOpenBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery settings'**
  String get androidFlightPermissionOpenBattery;

  /// No description provided for @androidFlightPermissionOpenLocation.
  ///
  /// In en, this message translates to:
  /// **'Location settings'**
  String get androidFlightPermissionOpenLocation;

  /// No description provided for @androidFlightPermissionsOemNote.
  ///
  /// In en, this message translates to:
  /// **'“Unrestricted” is confirmed by Android’s battery-optimization exemption status. Some manufacturers apply additional background restrictions in their own settings.'**
  String get androidFlightPermissionsOemNote;

  /// No description provided for @androidFlightPermissionsDisablePrompt.
  ///
  /// In en, this message translates to:
  /// **'Stop checking and hide this prompt'**
  String get androidFlightPermissionsDisablePrompt;

  /// No description provided for @androidFlightPermissionRecheck.
  ///
  /// In en, this message translates to:
  /// **'Re-check'**
  String get androidFlightPermissionRecheck;

  /// No description provided for @flightButtonStart.
  ///
  /// In en, this message translates to:
  /// **'START'**
  String get flightButtonStart;

  /// No description provided for @flightButtonStop.
  ///
  /// In en, this message translates to:
  /// **'STOP'**
  String get flightButtonStop;

  /// No description provided for @flightButtonAuto.
  ///
  /// In en, this message translates to:
  /// **'AUTO'**
  String get flightButtonAuto;

  /// No description provided for @flightButtonAutoTooltip.
  ///
  /// In en, this message translates to:
  /// **'Tap to toggle auto-detection; long-press for settings'**
  String get flightButtonAutoTooltip;

  /// No description provided for @flightAutoSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto take-off / landing'**
  String get flightAutoSettingsTitle;

  /// No description provided for @flightAutoSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Adjust shared take-off and landing detection settings'**
  String get flightAutoSettingsSubtitle;

  /// No description provided for @resetToDefaults.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetToDefaults;

  /// No description provided for @flightAutoTakeoffSpeed.
  ///
  /// In en, this message translates to:
  /// **'Take-off speed threshold'**
  String get flightAutoTakeoffSpeed;

  /// No description provided for @flightAutoLandingMinimumFlight.
  ///
  /// In en, this message translates to:
  /// **'Minimum flight before landing detection'**
  String get flightAutoLandingMinimumFlight;

  /// No description provided for @flightAutoLandingSpeedSensitivity.
  ///
  /// In en, this message translates to:
  /// **'Landing speed threshold'**
  String get flightAutoLandingSpeedSensitivity;

  /// No description provided for @flightLandingAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic landing'**
  String get flightLandingAutomatic;

  /// No description provided for @flightLandingAutomaticDescription.
  ///
  /// In en, this message translates to:
  /// **'End the flight automatically when landing is detected'**
  String get flightLandingAutomaticDescription;

  /// No description provided for @flightLandingManual.
  ///
  /// In en, this message translates to:
  /// **'Manual confirmation'**
  String get flightLandingManual;

  /// No description provided for @flightLandingManualDescription.
  ///
  /// In en, this message translates to:
  /// **'Ask before ending the flight after landing is detected'**
  String get flightLandingManualDescription;

  /// No description provided for @flightLandingNoDetection.
  ///
  /// In en, this message translates to:
  /// **'Do not detect landing'**
  String get flightLandingNoDetection;

  /// No description provided for @flightLandingNoDetectionDescription.
  ///
  /// In en, this message translates to:
  /// **'Take-off detection stays on; stop the flight manually'**
  String get flightLandingNoDetectionDescription;

  /// No description provided for @flightLandingDetectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Landing detected'**
  String get flightLandingDetectedTitle;

  /// No description provided for @flightLandingDetectedBody.
  ///
  /// In en, this message translates to:
  /// **'Confirm landing and finish this flight recording?'**
  String get flightLandingDetectedBody;

  /// No description provided for @flightLandingConfirm.
  ///
  /// In en, this message translates to:
  /// **'Just landed'**
  String get flightLandingConfirm;

  /// No description provided for @flightLandingStillFlying.
  ///
  /// In en, this message translates to:
  /// **'Still flying'**
  String get flightLandingStillFlying;

  /// No description provided for @flightRecordingReadout.
  ///
  /// In en, this message translates to:
  /// **'REC · {points} pts · {km} km'**
  String flightRecordingReadout(int points, String km);

  /// No description provided for @settingShowTitle.
  ///
  /// In en, this message translates to:
  /// **'Show title'**
  String get settingShowTitle;

  /// No description provided for @settingShowBorder.
  ///
  /// In en, this message translates to:
  /// **'Show border'**
  String get settingShowBorder;

  /// No description provided for @settingBorderColor.
  ///
  /// In en, this message translates to:
  /// **'Border color'**
  String get settingBorderColor;

  /// No description provided for @settingBorderWidth.
  ///
  /// In en, this message translates to:
  /// **'Border width'**
  String get settingBorderWidth;

  /// No description provided for @settingCornerRadius.
  ///
  /// In en, this message translates to:
  /// **'Corner radius'**
  String get settingCornerRadius;

  /// No description provided for @settingControlOpacity.
  ///
  /// In en, this message translates to:
  /// **'Control opacity'**
  String get settingControlOpacity;

  /// No description provided for @settingBackgroundColor.
  ///
  /// In en, this message translates to:
  /// **'Background color'**
  String get settingBackgroundColor;

  /// No description provided for @settingBackgroundOpacity.
  ///
  /// In en, this message translates to:
  /// **'Background opacity'**
  String get settingBackgroundOpacity;

  /// No description provided for @settingShowVerticalAcceleration.
  ///
  /// In en, this message translates to:
  /// **'Show vertical acceleration'**
  String get settingShowVerticalAcceleration;

  /// No description provided for @settingVerticalAccelerationFillOpacity.
  ///
  /// In en, this message translates to:
  /// **'Acceleration fill opacity'**
  String get settingVerticalAccelerationFillOpacity;

  /// No description provided for @settingVerticalGraphInterval.
  ///
  /// In en, this message translates to:
  /// **'Shown interval'**
  String get settingVerticalGraphInterval;

  /// No description provided for @settingVerticalGraphStep.
  ///
  /// In en, this message translates to:
  /// **'Vertical step'**
  String get settingVerticalGraphStep;

  /// No description provided for @settingVerticalGraphDotSize.
  ///
  /// In en, this message translates to:
  /// **'Dot size'**
  String get settingVerticalGraphDotSize;

  /// No description provided for @settingVarioShowReadout.
  ///
  /// In en, this message translates to:
  /// **'Show reading badge'**
  String get settingVarioShowReadout;

  /// No description provided for @settingVarioShowScale.
  ///
  /// In en, this message translates to:
  /// **'Show scale'**
  String get settingVarioShowScale;

  /// No description provided for @settingTextColor.
  ///
  /// In en, this message translates to:
  /// **'Text color'**
  String get settingTextColor;

  /// No description provided for @settingTextOpacity.
  ///
  /// In en, this message translates to:
  /// **'Text opacity'**
  String get settingTextOpacity;

  /// No description provided for @settingReceiveTouch.
  ///
  /// In en, this message translates to:
  /// **'Receive touch events'**
  String get settingReceiveTouch;

  /// No description provided for @settingScaleMax.
  ///
  /// In en, this message translates to:
  /// **'Scale (max)'**
  String get settingScaleMax;

  /// No description provided for @settingVarioColorMinus10.
  ///
  /// In en, this message translates to:
  /// **'Color at −10 m/s'**
  String get settingVarioColorMinus10;

  /// No description provided for @settingVarioColorMinus7.
  ///
  /// In en, this message translates to:
  /// **'Color at −7 m/s'**
  String get settingVarioColorMinus7;

  /// No description provided for @settingVarioColorMinus3.
  ///
  /// In en, this message translates to:
  /// **'Color at −3 m/s'**
  String get settingVarioColorMinus3;

  /// No description provided for @settingVarioColorZero.
  ///
  /// In en, this message translates to:
  /// **'Color at 0 m/s'**
  String get settingVarioColorZero;

  /// No description provided for @settingVarioColorPlus3.
  ///
  /// In en, this message translates to:
  /// **'Color at +3 m/s'**
  String get settingVarioColorPlus3;

  /// No description provided for @settingVarioColorPlus7.
  ///
  /// In en, this message translates to:
  /// **'Color at +7 m/s'**
  String get settingVarioColorPlus7;

  /// No description provided for @settingVarioColorPlus10.
  ///
  /// In en, this message translates to:
  /// **'Color at +10 m/s'**
  String get settingVarioColorPlus10;

  /// No description provided for @settingVarioColorsGlobalNote.
  ///
  /// In en, this message translates to:
  /// **'Shared by all Vario bars and the map flight path.'**
  String get settingVarioColorsGlobalNote;

  /// No description provided for @settingAveragingInterval.
  ///
  /// In en, this message translates to:
  /// **'Averaging interval'**
  String get settingAveragingInterval;

  /// No description provided for @settingCoordinateFormat.
  ///
  /// In en, this message translates to:
  /// **'Coordinate format'**
  String get settingCoordinateFormat;

  /// No description provided for @settingCoordinateDecimal.
  ///
  /// In en, this message translates to:
  /// **'Decimal degrees'**
  String get settingCoordinateDecimal;

  /// No description provided for @settingCoordinateDms.
  ///
  /// In en, this message translates to:
  /// **'Deg / min / sec'**
  String get settingCoordinateDms;

  /// No description provided for @settingDecimalPlaces.
  ///
  /// In en, this message translates to:
  /// **'Decimal places'**
  String get settingDecimalPlaces;

  /// No description provided for @settingDecimalPlacesAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get settingDecimalPlacesAuto;

  /// No description provided for @settingDecimalPlacesDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get settingDecimalPlacesDefault;

  /// No description provided for @settingLatitudeDecimals.
  ///
  /// In en, this message translates to:
  /// **'Latitude decimal places'**
  String get settingLatitudeDecimals;

  /// No description provided for @settingLongitudeDecimals.
  ///
  /// In en, this message translates to:
  /// **'Longitude decimal places'**
  String get settingLongitudeDecimals;

  /// No description provided for @settingDmsSecondsDecimals.
  ///
  /// In en, this message translates to:
  /// **'DMS seconds decimal places'**
  String get settingDmsSecondsDecimals;

  /// No description provided for @settingAverageDecimals.
  ///
  /// In en, this message translates to:
  /// **'Average decimal places'**
  String get settingAverageDecimals;

  /// No description provided for @settingPeakDecimals.
  ///
  /// In en, this message translates to:
  /// **'Peak decimal places'**
  String get settingPeakDecimals;

  /// No description provided for @settingRatioDecimals.
  ///
  /// In en, this message translates to:
  /// **'Glide ratio decimal places'**
  String get settingRatioDecimals;

  /// No description provided for @settingVarioDecimals.
  ///
  /// In en, this message translates to:
  /// **'Vario decimal places'**
  String get settingVarioDecimals;

  /// No description provided for @settingHeadingDecimals.
  ///
  /// In en, this message translates to:
  /// **'Heading decimal places'**
  String get settingHeadingDecimals;

  /// No description provided for @settingWindSpeedDecimals.
  ///
  /// In en, this message translates to:
  /// **'Wind speed decimal places'**
  String get settingWindSpeedDecimals;

  /// No description provided for @settingGroundSpeedDecimals.
  ///
  /// In en, this message translates to:
  /// **'Ground speed decimal places'**
  String get settingGroundSpeedDecimals;

  /// No description provided for @settingWindDirectionDecimals.
  ///
  /// In en, this message translates to:
  /// **'Wind direction decimal places'**
  String get settingWindDirectionDecimals;

  /// No description provided for @settingZoomLevelDecimals.
  ///
  /// In en, this message translates to:
  /// **'Zoom level decimal places'**
  String get settingZoomLevelDecimals;

  /// No description provided for @settingGridDistanceDecimals.
  ///
  /// In en, this message translates to:
  /// **'Grid distance decimal places'**
  String get settingGridDistanceDecimals;

  /// No description provided for @settingMapScaleDistanceDecimals.
  ///
  /// In en, this message translates to:
  /// **'Map scale distance decimal places'**
  String get settingMapScaleDistanceDecimals;

  /// No description provided for @settingVarioMinimumDecimals.
  ///
  /// In en, this message translates to:
  /// **'Vario scale minimum decimal places'**
  String get settingVarioMinimumDecimals;

  /// No description provided for @settingSinkThresholdDecimals.
  ///
  /// In en, this message translates to:
  /// **'Sink threshold decimal places'**
  String get settingSinkThresholdDecimals;

  /// No description provided for @settingLiftThresholdDecimals.
  ///
  /// In en, this message translates to:
  /// **'Lift threshold decimal places'**
  String get settingLiftThresholdDecimals;

  /// No description provided for @settingVarioMaximumDecimals.
  ///
  /// In en, this message translates to:
  /// **'Vario scale maximum decimal places'**
  String get settingVarioMaximumDecimals;

  /// No description provided for @settingAltitudeDecimals.
  ///
  /// In en, this message translates to:
  /// **'Altitude decimal places'**
  String get settingAltitudeDecimals;

  /// No description provided for @settingAccelerationDecimals.
  ///
  /// In en, this message translates to:
  /// **'Acceleration decimal places'**
  String get settingAccelerationDecimals;

  /// No description provided for @settingDistanceDecimals.
  ///
  /// In en, this message translates to:
  /// **'Distance decimal places'**
  String get settingDistanceDecimals;

  /// No description provided for @settingAltitudeDifferenceDecimals.
  ///
  /// In en, this message translates to:
  /// **'Altitude difference decimal places'**
  String get settingAltitudeDifferenceDecimals;

  /// No description provided for @settingBearingDecimals.
  ///
  /// In en, this message translates to:
  /// **'Bearing decimal places'**
  String get settingBearingDecimals;

  /// No description provided for @settingAccuracyDecimals.
  ///
  /// In en, this message translates to:
  /// **'Accuracy decimal places'**
  String get settingAccuracyDecimals;

  /// No description provided for @settingAltitudeSource.
  ///
  /// In en, this message translates to:
  /// **'Altitude source'**
  String get settingAltitudeSource;

  /// No description provided for @settingAltitudeSourceAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto (baro if available)'**
  String get settingAltitudeSourceAuto;

  /// No description provided for @settingAltitudeSourceGps.
  ///
  /// In en, this message translates to:
  /// **'GPS altitude'**
  String get settingAltitudeSourceGps;

  /// No description provided for @settingAltitudeSourceBaro.
  ///
  /// In en, this message translates to:
  /// **'Barometric altitude'**
  String get settingAltitudeSourceBaro;

  /// No description provided for @settingShowSourceIcon.
  ///
  /// In en, this message translates to:
  /// **'Show source icon'**
  String get settingShowSourceIcon;

  /// No description provided for @settingFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get settingFormat;

  /// No description provided for @settingFormatDegrees.
  ///
  /// In en, this message translates to:
  /// **'Degrees (0-360°)'**
  String get settingFormatDegrees;

  /// No description provided for @settingFormatBearing.
  ///
  /// In en, this message translates to:
  /// **'Bearing'**
  String get settingFormatBearing;

  /// No description provided for @settingFormatCardinal.
  ///
  /// In en, this message translates to:
  /// **'Cardinal'**
  String get settingFormatCardinal;

  /// No description provided for @settingFormatNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get settingFormatNone;

  /// No description provided for @settingBearingReference.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get settingBearingReference;

  /// No description provided for @settingBearingAbsolute.
  ///
  /// In en, this message translates to:
  /// **'Absolute (compass)'**
  String get settingBearingAbsolute;

  /// No description provided for @settingBearingRelative.
  ///
  /// In en, this message translates to:
  /// **'Relative (to heading)'**
  String get settingBearingRelative;

  /// No description provided for @settingShowSeconds.
  ///
  /// In en, this message translates to:
  /// **'Show seconds'**
  String get settingShowSeconds;

  /// No description provided for @settingShowAutoDetect.
  ///
  /// In en, this message translates to:
  /// **'Show auto-detect checkbox'**
  String get settingShowAutoDetect;

  /// No description provided for @settingShowFlightTime.
  ///
  /// In en, this message translates to:
  /// **'Show flight time'**
  String get settingShowFlightTime;

  /// No description provided for @settingShowRecordingStats.
  ///
  /// In en, this message translates to:
  /// **'Show recording points and distance'**
  String get settingShowRecordingStats;

  /// No description provided for @settingShowDistance.
  ///
  /// In en, this message translates to:
  /// **'Show distance'**
  String get settingShowDistance;

  /// No description provided for @settingShowBearingMetric.
  ///
  /// In en, this message translates to:
  /// **'Show bearing'**
  String get settingShowBearingMetric;

  /// No description provided for @settingShowElevation.
  ///
  /// In en, this message translates to:
  /// **'Show elevation change'**
  String get settingShowElevation;

  /// No description provided for @settingShowGlide.
  ///
  /// In en, this message translates to:
  /// **'Show glide ratio'**
  String get settingShowGlide;

  /// No description provided for @settingShowEta.
  ///
  /// In en, this message translates to:
  /// **'Show ETA'**
  String get settingShowEta;

  /// No description provided for @settingShowGps.
  ///
  /// In en, this message translates to:
  /// **'Show GPS status'**
  String get settingShowGps;

  /// No description provided for @settingGpsDetailed.
  ///
  /// In en, this message translates to:
  /// **'Detailed GPS status'**
  String get settingGpsDetailed;

  /// No description provided for @settingShowBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Show Bluetooth sensor'**
  String get settingShowBluetooth;

  /// No description provided for @settingShowSensorBattery.
  ///
  /// In en, this message translates to:
  /// **'Show sensor battery'**
  String get settingShowSensorBattery;

  /// No description provided for @settingShowDeviceBattery.
  ///
  /// In en, this message translates to:
  /// **'Show device battery'**
  String get settingShowDeviceBattery;

  /// No description provided for @settingShowFlightTimer.
  ///
  /// In en, this message translates to:
  /// **'Show flight timer'**
  String get settingShowFlightTimer;

  /// No description provided for @settingShowClock.
  ///
  /// In en, this message translates to:
  /// **'Show clock'**
  String get settingShowClock;

  /// No description provided for @settingTimeFormat.
  ///
  /// In en, this message translates to:
  /// **'Time format'**
  String get settingTimeFormat;

  /// No description provided for @settingTimeFormat24h.
  ///
  /// In en, this message translates to:
  /// **'24-hour'**
  String get settingTimeFormat24h;

  /// No description provided for @settingTimeFormat12h.
  ///
  /// In en, this message translates to:
  /// **'12-hour (AM/PM)'**
  String get settingTimeFormat12h;

  /// No description provided for @settingGlideAvg.
  ///
  /// In en, this message translates to:
  /// **'Glide averaging'**
  String get settingGlideAvg;

  /// No description provided for @settingGlideAvgInstant.
  ///
  /// In en, this message translates to:
  /// **'Instant'**
  String get settingGlideAvgInstant;

  /// No description provided for @settingGlideAvgSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String settingGlideAvgSeconds(String seconds);

  /// No description provided for @settingGlideLeadingOne.
  ///
  /// In en, this message translates to:
  /// **'Show leading \"1:\"'**
  String get settingGlideLeadingOne;

  /// No description provided for @settingGlideShowVario.
  ///
  /// In en, this message translates to:
  /// **'Show vario in lift'**
  String get settingGlideShowVario;

  /// No description provided for @settingFollowPosition.
  ///
  /// In en, this message translates to:
  /// **'Follow position'**
  String get settingFollowPosition;

  /// No description provided for @settingZoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get settingZoom;

  /// No description provided for @settingMapSource.
  ///
  /// In en, this message translates to:
  /// **'Map source'**
  String get settingMapSource;

  /// No description provided for @settingMapSourceNone.
  ///
  /// In en, this message translates to:
  /// **'None (no basemap)'**
  String get settingMapSourceNone;

  /// No description provided for @settingMapSourceOsm.
  ///
  /// In en, this message translates to:
  /// **'OpenStreetMap'**
  String get settingMapSourceOsm;

  /// No description provided for @settingMapSourceOsmFr.
  ///
  /// In en, this message translates to:
  /// **'OSM France'**
  String get settingMapSourceOsmFr;

  /// No description provided for @settingMapSourceCartoDark.
  ///
  /// In en, this message translates to:
  /// **'Carto Dark'**
  String get settingMapSourceCartoDark;

  /// No description provided for @settingMapSourceCartoVoyager.
  ///
  /// In en, this message translates to:
  /// **'Carto Voyager'**
  String get settingMapSourceCartoVoyager;

  /// No description provided for @settingMapSourceGoogle.
  ///
  /// In en, this message translates to:
  /// **'Google Maps'**
  String get settingMapSourceGoogle;

  /// No description provided for @settingMapSourceGoogleSat.
  ///
  /// In en, this message translates to:
  /// **'Google Satellite'**
  String get settingMapSourceGoogleSat;

  /// No description provided for @settingMapSourceAmap.
  ///
  /// In en, this message translates to:
  /// **'AMap (AutoNavi)'**
  String get settingMapSourceAmap;

  /// No description provided for @settingMapSourceAmapSat.
  ///
  /// In en, this message translates to:
  /// **'AMap Satellite'**
  String get settingMapSourceAmapSat;

  /// No description provided for @settingMapSourceOpenTopoMap.
  ///
  /// In en, this message translates to:
  /// **'OpenTopoMap'**
  String get settingMapSourceOpenTopoMap;

  /// No description provided for @settingMapSourceEsriImagery.
  ///
  /// In en, this message translates to:
  /// **'Esri World Imagery'**
  String get settingMapSourceEsriImagery;

  /// No description provided for @settingRotation.
  ///
  /// In en, this message translates to:
  /// **'Rotation'**
  String get settingRotation;

  /// No description provided for @settingRotationNorth.
  ///
  /// In en, this message translates to:
  /// **'North at the top'**
  String get settingRotationNorth;

  /// No description provided for @settingRotationTrack.
  ///
  /// In en, this message translates to:
  /// **'Track up (heading)'**
  String get settingRotationTrack;

  /// No description provided for @settingShowNorth.
  ///
  /// In en, this message translates to:
  /// **'Display North direction'**
  String get settingShowNorth;

  /// No description provided for @settingShowPublicPilots.
  ///
  /// In en, this message translates to:
  /// **'Show public pilot locations'**
  String get settingShowPublicPilots;

  /// No description provided for @settingShowPublicPilotsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shows available public pilot locations from ParaBeacon and XContest LiveTrack.'**
  String get settingShowPublicPilotsSubtitle;

  /// No description provided for @settingShowOfflinePilots.
  ///
  /// In en, this message translates to:
  /// **'Show offline pilots'**
  String get settingShowOfflinePilots;

  /// No description provided for @settingShowPilotName.
  ///
  /// In en, this message translates to:
  /// **'Show pilot name'**
  String get settingShowPilotName;

  /// No description provided for @settingShowPilotAltitude.
  ///
  /// In en, this message translates to:
  /// **'Show pilot altitude'**
  String get settingShowPilotAltitude;

  /// No description provided for @settingShowPilotSpeed.
  ///
  /// In en, this message translates to:
  /// **'Show pilot speed'**
  String get settingShowPilotSpeed;

  /// No description provided for @settingPilotTrailOpacity.
  ///
  /// In en, this message translates to:
  /// **'Pilot flight path opacity'**
  String get settingPilotTrailOpacity;

  /// No description provided for @appUpdateAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get appUpdateAvailableTitle;

  /// No description provided for @appUpdateWifiRequired.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is available. Connect to Wi-Fi to download the APK.'**
  String appUpdateWifiRequired(String version);

  /// No description provided for @appUpdateMobileDataPrompt.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is available. Download it now using mobile data? This may use your mobile data allowance.'**
  String appUpdateMobileDataPrompt(String version);

  /// No description provided for @appUpdateDownloadedBody.
  ///
  /// In en, this message translates to:
  /// **'Version {version} has been downloaded. Android will ask you to confirm installation.'**
  String appUpdateDownloadedBody(String version);

  /// No description provided for @appUpdateInstallPermissionBody.
  ///
  /// In en, this message translates to:
  /// **'Allow ParaBeacon to install APK updates in Android settings, then return and tap Install.'**
  String get appUpdateInstallPermissionBody;

  /// No description provided for @appUpdateDownloadOverWifi.
  ///
  /// In en, this message translates to:
  /// **'Download over Wi-Fi'**
  String get appUpdateDownloadOverWifi;

  /// No description provided for @appUpdateDownloadOverMobileData.
  ///
  /// In en, this message translates to:
  /// **'Download over mobile data'**
  String get appUpdateDownloadOverMobileData;

  /// No description provided for @appUpdateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading version {version}'**
  String appUpdateDownloading(String version);

  /// No description provided for @appUpdateInstall.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get appUpdateInstall;

  /// No description provided for @appUpdateLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get appUpdateLater;

  /// No description provided for @settingPilotArrowSize.
  ///
  /// In en, this message translates to:
  /// **'Pilot arrow size'**
  String get settingPilotArrowSize;

  /// No description provided for @settingLineThickness.
  ///
  /// In en, this message translates to:
  /// **'Thickness of lines'**
  String get settingLineThickness;

  /// No description provided for @settingTracklogLength.
  ///
  /// In en, this message translates to:
  /// **'Tracklog length (0 = all)'**
  String get settingTracklogLength;

  /// No description provided for @settingLatestThermals.
  ///
  /// In en, this message translates to:
  /// **'Show N latest thermals'**
  String get settingLatestThermals;

  /// No description provided for @settingBubbleGrowDuration.
  ///
  /// In en, this message translates to:
  /// **'Bubble growth duration (0 = instant)'**
  String get settingBubbleGrowDuration;

  /// No description provided for @settingShowTrack.
  ///
  /// In en, this message translates to:
  /// **'Show flight track'**
  String get settingShowTrack;

  /// No description provided for @settingThermalZoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get settingThermalZoom;

  /// No description provided for @settingThermalBubbles.
  ///
  /// In en, this message translates to:
  /// **'Bubbles'**
  String get settingThermalBubbles;

  /// No description provided for @settingThermalDetect.
  ///
  /// In en, this message translates to:
  /// **'Thermal detection'**
  String get settingThermalDetect;

  /// No description provided for @settingThermalActionSound.
  ///
  /// In en, this message translates to:
  /// **'Thermal action sound'**
  String get settingThermalActionSound;

  /// No description provided for @mapThermalStrongLift.
  ///
  /// In en, this message translates to:
  /// **'Strong lift'**
  String get mapThermalStrongLift;

  /// No description provided for @mapThermalTighten.
  ///
  /// In en, this message translates to:
  /// **'Tighten the turn'**
  String get mapThermalTighten;

  /// No description provided for @mapThermalFlatten.
  ///
  /// In en, this message translates to:
  /// **'Flatten the turn'**
  String get mapThermalFlatten;

  /// No description provided for @mapThermalZoom.
  ///
  /// In en, this message translates to:
  /// **'{zoom}× · thermal'**
  String mapThermalZoom(String zoom);

  /// No description provided for @settingWindAlgorithm.
  ///
  /// In en, this message translates to:
  /// **'Include wind in computation'**
  String get settingWindAlgorithm;

  /// No description provided for @settingWindAlgorithmNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get settingWindAlgorithmNone;

  /// No description provided for @settingWindAlgorithmClassic.
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get settingWindAlgorithmClassic;

  /// No description provided for @settingWindAlgorithmParticle.
  ///
  /// In en, this message translates to:
  /// **'Particle drift'**
  String get settingWindAlgorithmParticle;

  /// No description provided for @settingShowWind.
  ///
  /// In en, this message translates to:
  /// **'Show wind'**
  String get settingShowWind;

  /// No description provided for @settingShowSun.
  ///
  /// In en, this message translates to:
  /// **'Show sun position'**
  String get settingShowSun;

  /// No description provided for @settingShowBearing.
  ///
  /// In en, this message translates to:
  /// **'Show bearing (course) line'**
  String get settingShowBearing;

  /// No description provided for @settingShowCompetitionTask.
  ///
  /// In en, this message translates to:
  /// **'Show competition task'**
  String get settingShowCompetitionTask;

  /// No description provided for @settingShowTakeoffLine.
  ///
  /// In en, this message translates to:
  /// **'Show line to take-off'**
  String get settingShowTakeoffLine;

  /// No description provided for @settingShowScale.
  ///
  /// In en, this message translates to:
  /// **'Display map scale'**
  String get settingShowScale;

  /// No description provided for @settingShowAirspace.
  ///
  /// In en, this message translates to:
  /// **'Show airspace'**
  String get settingShowAirspace;

  /// No description provided for @settingAirspaceCount.
  ///
  /// In en, this message translates to:
  /// **'Nearest airspaces to plot'**
  String get settingAirspaceCount;

  /// No description provided for @settingShowLegend.
  ///
  /// In en, this message translates to:
  /// **'Show vario legend'**
  String get settingShowLegend;

  /// No description provided for @settingShowZoomLevel.
  ///
  /// In en, this message translates to:
  /// **'Show zoom level'**
  String get settingShowZoomLevel;

  /// No description provided for @settingShowAttribution.
  ///
  /// In en, this message translates to:
  /// **'Show map attribution'**
  String get settingShowAttribution;

  /// No description provided for @settingShowStatus.
  ///
  /// In en, this message translates to:
  /// **'Show HDG/ALT & GPS status'**
  String get settingShowStatus;

  /// No description provided for @settingShowTakeoffPoint.
  ///
  /// In en, this message translates to:
  /// **'Show take-off point'**
  String get settingShowTakeoffPoint;

  /// No description provided for @settingShowDefaultLandingPoint.
  ///
  /// In en, this message translates to:
  /// **'Show default landing point'**
  String get settingShowDefaultLandingPoint;

  /// No description provided for @settingShowNearestLandingPoint.
  ///
  /// In en, this message translates to:
  /// **'Show nearest landing point'**
  String get settingShowNearestLandingPoint;

  /// No description provided for @settingShowDefaultLandingLine.
  ///
  /// In en, this message translates to:
  /// **'Show line to default landing point'**
  String get settingShowDefaultLandingLine;

  /// No description provided for @settingShowNearestLandingLine.
  ///
  /// In en, this message translates to:
  /// **'Show line to nearest landing point'**
  String get settingShowNearestLandingLine;

  /// No description provided for @settingTakeoffPointColor.
  ///
  /// In en, this message translates to:
  /// **'Take-off marker color'**
  String get settingTakeoffPointColor;

  /// No description provided for @settingDefaultLandingPointColor.
  ///
  /// In en, this message translates to:
  /// **'Default landing marker color'**
  String get settingDefaultLandingPointColor;

  /// No description provided for @settingNearestLandingPointColor.
  ///
  /// In en, this message translates to:
  /// **'Nearest landing marker color'**
  String get settingNearestLandingPointColor;

  /// No description provided for @settingTakeoffLineColor.
  ///
  /// In en, this message translates to:
  /// **'Take-off line color'**
  String get settingTakeoffLineColor;

  /// No description provided for @settingDefaultLandingLineColor.
  ///
  /// In en, this message translates to:
  /// **'Default landing line color'**
  String get settingDefaultLandingLineColor;

  /// No description provided for @settingNearestLandingLineColor.
  ///
  /// In en, this message translates to:
  /// **'Nearest landing line color'**
  String get settingNearestLandingLineColor;

  /// No description provided for @settingLandingDirectionArrowColor.
  ///
  /// In en, this message translates to:
  /// **'Landing direction arrow color'**
  String get settingLandingDirectionArrowColor;

  /// No description provided for @colorPalettePreferencesTitle.
  ///
  /// In en, this message translates to:
  /// **'Color picker palette'**
  String get colorPalettePreferencesTitle;

  /// No description provided for @colorPalettePreferencesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count} preset colors in every picker'**
  String colorPalettePreferencesSubtitle(int count);

  /// No description provided for @colorPaletteSettingsDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose up to 20 preset colors. High Saturation adds dark and bright high-saturation colors; when enabled, black, white and gray are appended at the end.'**
  String get colorPaletteSettingsDescription;

  /// No description provided for @colorPaletteIncludeNeutralColors.
  ///
  /// In en, this message translates to:
  /// **'Include black, white and gray'**
  String get colorPaletteIncludeNeutralColors;

  /// No description provided for @colorPaletteIncludeNeutralColorsDescription.
  ///
  /// In en, this message translates to:
  /// **'Append black, white and gray to the end of each palette.'**
  String get colorPaletteIncludeNeutralColorsDescription;

  /// No description provided for @colorPaletteSchemeLabel.
  ///
  /// In en, this message translates to:
  /// **'Color scheme'**
  String get colorPaletteSchemeLabel;

  /// No description provided for @colorPaletteSchemeHighSaturation.
  ///
  /// In en, this message translates to:
  /// **'High Saturation'**
  String get colorPaletteSchemeHighSaturation;

  /// No description provided for @colorPaletteSchemeMacaron.
  ///
  /// In en, this message translates to:
  /// **'Macaron'**
  String get colorPaletteSchemeMacaron;

  /// No description provided for @colorPaletteSchemeMorandi.
  ///
  /// In en, this message translates to:
  /// **'Morandi'**
  String get colorPaletteSchemeMorandi;

  /// No description provided for @colorPaletteSchemeEarth.
  ///
  /// In en, this message translates to:
  /// **'Earth'**
  String get colorPaletteSchemeEarth;

  /// No description provided for @colorPaletteSchemeDarkTech.
  ///
  /// In en, this message translates to:
  /// **'Dark Tech'**
  String get colorPaletteSchemeDarkTech;

  /// No description provided for @colorPaletteSchemeMaldivesOcean.
  ///
  /// In en, this message translates to:
  /// **'Maldives Ocean'**
  String get colorPaletteSchemeMaldivesOcean;

  /// No description provided for @colorPaletteSchemeForest.
  ///
  /// In en, this message translates to:
  /// **'Forest'**
  String get colorPaletteSchemeForest;

  /// No description provided for @colorPaletteSchemeSunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get colorPaletteSchemeSunset;

  /// No description provided for @colorPaletteSchemeLavender.
  ///
  /// In en, this message translates to:
  /// **'Lavender'**
  String get colorPaletteSchemeLavender;

  /// No description provided for @colorPaletteSchemeNordic.
  ///
  /// In en, this message translates to:
  /// **'Nordic'**
  String get colorPaletteSchemeNordic;

  /// No description provided for @colorPaletteSchemeDesert.
  ///
  /// In en, this message translates to:
  /// **'Desert'**
  String get colorPaletteSchemeDesert;

  /// No description provided for @colorPaletteSchemeSakura.
  ///
  /// In en, this message translates to:
  /// **'Sakura'**
  String get colorPaletteSchemeSakura;

  /// No description provided for @colorPaletteSchemeGlacier.
  ///
  /// In en, this message translates to:
  /// **'Glacier'**
  String get colorPaletteSchemeGlacier;

  /// No description provided for @colorPaletteCountLabel.
  ///
  /// In en, this message translates to:
  /// **'Number of preset colors'**
  String get colorPaletteCountLabel;

  /// No description provided for @colorPaletteSettingsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} colors'**
  String colorPaletteSettingsCount(int count);

  /// No description provided for @landingPointsTitle.
  ///
  /// In en, this message translates to:
  /// **'Landing points'**
  String get landingPointsTitle;

  /// No description provided for @landingPointsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage saved landing destinations and the default target.'**
  String get landingPointsSubtitle;

  /// No description provided for @landingPointsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No landing points saved yet. Add your current location or pick a point on the map.'**
  String get landingPointsEmpty;

  /// No description provided for @landingPointAddCurrent.
  ///
  /// In en, this message translates to:
  /// **'Add current location'**
  String get landingPointAddCurrent;

  /// No description provided for @landingPointNoGpsFix.
  ///
  /// In en, this message translates to:
  /// **'A valid GPS fix is required to save the current location.'**
  String get landingPointNoGpsFix;

  /// No description provided for @landingPointAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add landing point'**
  String get landingPointAddTitle;

  /// No description provided for @landingPointEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit landing point'**
  String get landingPointEditTitle;

  /// No description provided for @landingPointName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get landingPointName;

  /// No description provided for @landingPointCoordinates.
  ///
  /// In en, this message translates to:
  /// **'GPS coordinates'**
  String get landingPointCoordinates;

  /// No description provided for @landingPointChangeLocation.
  ///
  /// In en, this message translates to:
  /// **'Change location on map'**
  String get landingPointChangeLocation;

  /// No description provided for @landingPointAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get landingPointAltitude;

  /// No description provided for @landingPointNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name for this landing point.'**
  String get landingPointNameRequired;

  /// No description provided for @landingPointAltitudeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid altitude between -12,000 and 100,000 m.'**
  String get landingPointAltitudeInvalid;

  /// No description provided for @landingPointCapturedAt.
  ///
  /// In en, this message translates to:
  /// **'Location captured'**
  String get landingPointCapturedAt;

  /// No description provided for @landingPointNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get landingPointNotes;

  /// No description provided for @landingPointSave.
  ///
  /// In en, this message translates to:
  /// **'Save landing point'**
  String get landingPointSave;

  /// No description provided for @landingPointDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get landingPointDefault;

  /// No description provided for @landingPointLast.
  ///
  /// In en, this message translates to:
  /// **'Nearest'**
  String get landingPointLast;

  /// No description provided for @landingPointActions.
  ///
  /// In en, this message translates to:
  /// **'Landing point actions'**
  String get landingPointActions;

  /// No description provided for @landingPointClearDefault.
  ///
  /// In en, this message translates to:
  /// **'Clear default landing point'**
  String get landingPointClearDefault;

  /// No description provided for @landingPointSetDefault.
  ///
  /// In en, this message translates to:
  /// **'Set as default landing point'**
  String get landingPointSetDefault;

  /// No description provided for @landingPointDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete landing point'**
  String get landingPointDelete;

  /// No description provided for @landingPointPickMapTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose location on map'**
  String get landingPointPickMapTitle;

  /// No description provided for @landingPointPickPrompt.
  ///
  /// In en, this message translates to:
  /// **'Tap the map to place the marker, then apply the selected location.'**
  String get landingPointPickPrompt;

  /// No description provided for @landingPointApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get landingPointApply;

  /// No description provided for @landingPointSaved.
  ///
  /// In en, this message translates to:
  /// **'Landing point saved'**
  String get landingPointSaved;

  /// No description provided for @landingPointUpdated.
  ///
  /// In en, this message translates to:
  /// **'Landing point updated'**
  String get landingPointUpdated;

  /// No description provided for @landingPointUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'This landing point could not be updated.'**
  String get landingPointUpdateFailed;

  /// No description provided for @landingPointImportFromFlight.
  ///
  /// In en, this message translates to:
  /// **'Import landing location from flight'**
  String get landingPointImportFromFlight;

  /// No description provided for @landingPointSelectFlight.
  ///
  /// In en, this message translates to:
  /// **'Select a flight record'**
  String get landingPointSelectFlight;

  /// No description provided for @landingPointFlightNoLocation.
  ///
  /// In en, this message translates to:
  /// **'No recorded landing location'**
  String get landingPointFlightNoLocation;

  /// No description provided for @landingPointsImport.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get landingPointsImport;

  /// No description provided for @landingPointsExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get landingPointsExport;

  /// No description provided for @landingPointsImportFile.
  ///
  /// In en, this message translates to:
  /// **'Import from file'**
  String get landingPointsImportFile;

  /// No description provided for @landingPointsExportFile.
  ///
  /// In en, this message translates to:
  /// **'Export to file'**
  String get landingPointsExportFile;

  /// No description provided for @landingPointsImportServer.
  ///
  /// In en, this message translates to:
  /// **'Import from ParaBeacon Server'**
  String get landingPointsImportServer;

  /// No description provided for @landingPointsExportServer.
  ///
  /// In en, this message translates to:
  /// **'Export to ParaBeacon Server'**
  String get landingPointsExportServer;

  /// No description provided for @landingPointsImportingServer.
  ///
  /// In en, this message translates to:
  /// **'Importing landing points from ParaBeacon Server…'**
  String get landingPointsImportingServer;

  /// No description provided for @landingPointsExportingServer.
  ///
  /// In en, this message translates to:
  /// **'Uploading landing points to ParaBeacon Server…'**
  String get landingPointsExportingServer;

  /// No description provided for @landingPointsExportedServer.
  ///
  /// In en, this message translates to:
  /// **'Uploaded {count} landing points to ParaBeacon Server.'**
  String landingPointsExportedServer(int count);

  /// No description provided for @landingPointsServerNoPoints.
  ///
  /// In en, this message translates to:
  /// **'No landing points are stored on ParaBeacon Server.'**
  String get landingPointsServerNoPoints;

  /// No description provided for @landingPointsServerTransferFailed.
  ///
  /// In en, this message translates to:
  /// **'ParaBeacon Server transfer failed: {error}'**
  String landingPointsServerTransferFailed(String error);

  /// No description provided for @landingPointsImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import landing points?'**
  String get landingPointsImportTitle;

  /// No description provided for @landingPointsImportConfirmation.
  ///
  /// In en, this message translates to:
  /// **'New points will be added and saved points will remain. For matching names, choose one point to keep.'**
  String get landingPointsImportConfirmation;

  /// No description provided for @landingPointsImportConflictPrompt.
  ///
  /// In en, this message translates to:
  /// **'Choose one point to keep for each matching name:'**
  String get landingPointsImportConflictPrompt;

  /// No description provided for @landingPointsImportSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved point'**
  String get landingPointsImportSaved;

  /// No description provided for @landingPointsImportFromFile.
  ///
  /// In en, this message translates to:
  /// **'Imported point'**
  String get landingPointsImportFromFile;

  /// No description provided for @landingPointsImportLimit.
  ///
  /// In en, this message translates to:
  /// **'The import would exceed the 100-point limit. Remove some saved points before importing.'**
  String get landingPointsImportLimit;

  /// No description provided for @landingPointsImported.
  ///
  /// In en, this message translates to:
  /// **'Landing points imported.'**
  String get landingPointsImported;

  /// No description provided for @landingPointsImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to import these landing points. Check that the file is valid and compatible.'**
  String get landingPointsImportFailed;

  /// No description provided for @landingPointsExported.
  ///
  /// In en, this message translates to:
  /// **'Landing points are ready to share.'**
  String get landingPointsExported;

  /// No description provided for @landingPointsExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to export landing points.'**
  String get landingPointsExportFailed;

  /// No description provided for @mapTakeoffLabel.
  ///
  /// In en, this message translates to:
  /// **'Take-off'**
  String get mapTakeoffLabel;

  /// No description provided for @dataMonitorTitle.
  ///
  /// In en, this message translates to:
  /// **'Data Monitor'**
  String get dataMonitorTitle;

  /// No description provided for @dataMonitorMinimize.
  ///
  /// In en, this message translates to:
  /// **'Minimize data monitor'**
  String get dataMonitorMinimize;

  /// No description provided for @dataMonitorRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore data monitor'**
  String get dataMonitorRestore;

  /// No description provided for @dataMonitorResize.
  ///
  /// In en, this message translates to:
  /// **'Resize data monitor'**
  String get dataMonitorResize;

  /// No description provided for @dataMonitorLive.
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get dataMonitorLive;

  /// No description provided for @dataMonitorFix.
  ///
  /// In en, this message translates to:
  /// **'Fix'**
  String get dataMonitorFix;

  /// No description provided for @dataMonitorYes.
  ///
  /// In en, this message translates to:
  /// **'YES'**
  String get dataMonitorYes;

  /// No description provided for @dataMonitorNo.
  ///
  /// In en, this message translates to:
  /// **'NO'**
  String get dataMonitorNo;

  /// No description provided for @dataMonitorVerticalSpeed.
  ///
  /// In en, this message translates to:
  /// **'Vertical speed'**
  String get dataMonitorVerticalSpeed;

  /// No description provided for @dataMonitorGroundSpeed.
  ///
  /// In en, this message translates to:
  /// **'Ground speed'**
  String get dataMonitorGroundSpeed;

  /// No description provided for @dataMonitorAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get dataMonitorAltitude;

  /// No description provided for @dataMonitorBaroAltitude.
  ///
  /// In en, this message translates to:
  /// **'Baro altitude'**
  String get dataMonitorBaroAltitude;

  /// No description provided for @dataMonitorGpsAltitude.
  ///
  /// In en, this message translates to:
  /// **'GPS altitude'**
  String get dataMonitorGpsAltitude;

  /// No description provided for @dataMonitorLatitude.
  ///
  /// In en, this message translates to:
  /// **'Latitude'**
  String get dataMonitorLatitude;

  /// No description provided for @dataMonitorLongitude.
  ///
  /// In en, this message translates to:
  /// **'Longitude'**
  String get dataMonitorLongitude;

  /// No description provided for @dataMonitorHeading.
  ///
  /// In en, this message translates to:
  /// **'Heading'**
  String get dataMonitorHeading;

  /// No description provided for @dataMonitorGpsAccuracy.
  ///
  /// In en, this message translates to:
  /// **'GPS accuracy'**
  String get dataMonitorGpsAccuracy;

  /// No description provided for @dataMonitorSatellites.
  ///
  /// In en, this message translates to:
  /// **'Satellites'**
  String get dataMonitorSatellites;

  /// No description provided for @dataMonitorWindSpeed.
  ///
  /// In en, this message translates to:
  /// **'Wind speed'**
  String get dataMonitorWindSpeed;

  /// No description provided for @dataMonitorWindDirection.
  ///
  /// In en, this message translates to:
  /// **'Wind direction'**
  String get dataMonitorWindDirection;

  /// No description provided for @dataMonitorPressure.
  ///
  /// In en, this message translates to:
  /// **'Pressure'**
  String get dataMonitorPressure;

  /// No description provided for @dataMonitorTemperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get dataMonitorTemperature;

  /// No description provided for @dataMonitorBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get dataMonitorBattery;

  /// No description provided for @dataMonitorHeartRate.
  ///
  /// In en, this message translates to:
  /// **'Heart rate'**
  String get dataMonitorHeartRate;

  /// No description provided for @dataMonitorTimestamp.
  ///
  /// In en, this message translates to:
  /// **'Timestamp'**
  String get dataMonitorTimestamp;

  /// No description provided for @dataMonitorDerived.
  ///
  /// In en, this message translates to:
  /// **'Derived'**
  String get dataMonitorDerived;

  /// No description provided for @dataMonitorGlideRatio.
  ///
  /// In en, this message translates to:
  /// **'Glide ratio'**
  String get dataMonitorGlideRatio;

  /// No description provided for @dataMonitorWindDir.
  ///
  /// In en, this message translates to:
  /// **'Wind dir'**
  String get dataMonitorWindDir;

  /// No description provided for @dataMonitorBaroGpsDelta.
  ///
  /// In en, this message translates to:
  /// **'Baro−GPS Δ'**
  String get dataMonitorBaroGpsDelta;

  /// No description provided for @dataMonitorTotalEnergy.
  ///
  /// In en, this message translates to:
  /// **'Total energy'**
  String get dataMonitorTotalEnergy;

  /// No description provided for @flightsAddRandomDebug.
  ///
  /// In en, this message translates to:
  /// **'Add random flight (debug)'**
  String get flightsAddRandomDebug;

  /// No description provided for @flightsImport.
  ///
  /// In en, this message translates to:
  /// **'Import flights'**
  String get flightsImport;

  /// No description provided for @flightsImportLibrary.
  ///
  /// In en, this message translates to:
  /// **'Import library (.pbflights.zip)'**
  String get flightsImportLibrary;

  /// No description provided for @flightRecoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Interrupted flight found'**
  String get flightRecoveryTitle;

  /// No description provided for @flightRecoveryBody.
  ///
  /// In en, this message translates to:
  /// **'Recording stopped without a landing, so this flight never reached the flight log. Restore it?'**
  String get flightRecoveryBody;

  /// No description provided for @flightRecoveryRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get flightRecoveryRestore;

  /// No description provided for @flightRecoveryDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get flightRecoveryDiscard;

  /// No description provided for @flightRecoveryFromServer.
  ///
  /// In en, this message translates to:
  /// **'Restore from server'**
  String get flightRecoveryFromServer;

  /// No description provided for @flightRecoveryRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored {count} interrupted flights.'**
  String flightRecoveryRestored(int count);

  /// No description provided for @flightRecoveryDiscarded.
  ///
  /// In en, this message translates to:
  /// **'Interrupted flight discarded.'**
  String get flightRecoveryDiscarded;

  /// No description provided for @flightRecoveryMulti.
  ///
  /// In en, this message translates to:
  /// **'{count} interrupted flights'**
  String flightRecoveryMulti(int count);

  /// No description provided for @flightBatteryWarning.
  ///
  /// In en, this message translates to:
  /// **'Device battery at {level}%. Connect a charger to keep recording.'**
  String flightBatteryWarning(int level);

  /// No description provided for @flightBatteryCriticalTitle.
  ///
  /// In en, this message translates to:
  /// **'Battery critically low'**
  String get flightBatteryCriticalTitle;

  /// No description provided for @flightBatteryCriticalBody.
  ///
  /// In en, this message translates to:
  /// **'Device battery at {level}%. Recording was stopped and the flight saved.'**
  String flightBatteryCriticalBody(int level);

  /// No description provided for @flightBatteryCriticalBackup.
  ///
  /// In en, this message translates to:
  /// **'A safety copy was written to:\n{path}'**
  String flightBatteryCriticalBackup(String path);

  /// No description provided for @flightsImportParaBeaconServer.
  ///
  /// In en, this message translates to:
  /// **'Sync From ParaBeacon Server'**
  String get flightsImportParaBeaconServer;

  /// No description provided for @flightsImportingParaBeaconServer.
  ///
  /// In en, this message translates to:
  /// **'Importing flights from ParaBeacon Server…'**
  String get flightsImportingParaBeaconServer;

  /// No description provided for @flightsImportParaBeaconServerResult.
  ///
  /// In en, this message translates to:
  /// **'Imported {added} · skipped {skipped} · failed {failed}'**
  String flightsImportParaBeaconServerResult(
    int added,
    int skipped,
    int failed,
  );

  /// No description provided for @flightsSyncParaBeaconServer.
  ///
  /// In en, this message translates to:
  /// **'Sync to ParaBeacon Server'**
  String get flightsSyncParaBeaconServer;

  /// No description provided for @flightsSyncingParaBeaconServer.
  ///
  /// In en, this message translates to:
  /// **'Synchronizing flight records with ParaBeacon Server…'**
  String get flightsSyncingParaBeaconServer;

  /// No description provided for @flightsSyncParaBeaconServerResult.
  ///
  /// In en, this message translates to:
  /// **'Uploaded {uploaded} new flight records · {upToDate} already on the server · removed {removed} stale server records.'**
  String flightsSyncParaBeaconServerResult(
    int uploaded,
    int upToDate,
    int removed,
  );

  /// No description provided for @flightsSyncConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync flight records to ParaBeacon Server?'**
  String get flightsSyncConfirmTitle;

  /// No description provided for @flightsSyncConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Only flight records the server does not have yet are uploaded, so already synchronized flights are not sent again. Server records that no longer exist on this device are removed.'**
  String get flightsSyncConfirmMessage;

  /// No description provided for @flightsSyncConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get flightsSyncConfirmAction;

  /// No description provided for @paraBeaconSyncStatusNotSynced.
  ///
  /// In en, this message translates to:
  /// **'Not synced'**
  String get paraBeaconSyncStatusNotSynced;

  /// No description provided for @paraBeaconSyncStatusUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get paraBeaconSyncStatusUnknown;

  /// No description provided for @paraBeaconSyncStatusSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing'**
  String get paraBeaconSyncStatusSyncing;

  /// No description provided for @paraBeaconSyncStatusSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get paraBeaconSyncStatusSynced;

  /// No description provided for @paraBeaconSyncStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed'**
  String get paraBeaconSyncStatusFailed;

  /// No description provided for @flightsParaBeaconServerFailed.
  ///
  /// In en, this message translates to:
  /// **'ParaBeacon Server transfer failed: {error}'**
  String flightsParaBeaconServerFailed(String error);

  /// No description provided for @flightsParaBeaconServerSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to a ParaBeacon account to sync flight records.'**
  String get flightsParaBeaconServerSignInRequired;

  /// No description provided for @flightsImportXcTrack.
  ///
  /// In en, this message translates to:
  /// **'Import XCTrack flights (.igc)'**
  String get flightsImportXcTrack;

  /// No description provided for @flightsImportFileUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Unable to read the selected file.'**
  String get flightsImportFileUnreadable;

  /// No description provided for @flightsExportDestinationTitle.
  ///
  /// In en, this message translates to:
  /// **'Where should the export go?'**
  String get flightsExportDestinationTitle;

  /// No description provided for @flightsExportDestinationDownloads.
  ///
  /// In en, this message translates to:
  /// **'Save to Downloads'**
  String get flightsExportDestinationDownloads;

  /// No description provided for @flightsExportDestinationShare.
  ///
  /// In en, this message translates to:
  /// **'Share directly'**
  String get flightsExportDestinationShare;

  /// No description provided for @flightsExportSavedToDownloads.
  ///
  /// In en, this message translates to:
  /// **'Export saved to Downloads/ParaBeacon.'**
  String get flightsExportSavedToDownloads;

  /// No description provided for @flightsImportXcTrackPickMode.
  ///
  /// In en, this message translates to:
  /// **'How do you want to select the tracklogs?'**
  String get flightsImportXcTrackPickMode;

  /// No description provided for @flightsImportModeFolder.
  ///
  /// In en, this message translates to:
  /// **'Select a folder'**
  String get flightsImportModeFolder;

  /// No description provided for @flightsImportModeFolderNote.
  ///
  /// In en, this message translates to:
  /// **'Import every .igc in a folder — no file limit'**
  String get flightsImportModeFolderNote;

  /// No description provided for @flightsImportModeFiles.
  ///
  /// In en, this message translates to:
  /// **'Select files'**
  String get flightsImportModeFiles;

  /// No description provided for @flightsImportModeFilesNote.
  ///
  /// In en, this message translates to:
  /// **'Pick individual .igc files (up to 100)'**
  String get flightsImportModeFilesNote;

  /// No description provided for @flightsImportXcTrackNote.
  ///
  /// In en, this message translates to:
  /// **'XCTrack stores tracklogs at:\n/storage/emulated/0/Android/data/org.xcontest.XCTrack/files/Tracklogs\n\nThat folder can\'t be opened directly on most phones. Copy it (or its .igc files) to Download first, then import from there.'**
  String get flightsImportXcTrackNote;

  /// No description provided for @flightsImportingXcTrack.
  ///
  /// In en, this message translates to:
  /// **'Importing XCTrack flights…'**
  String get flightsImportingXcTrack;

  /// No description provided for @flightsImportNoIgc.
  ///
  /// In en, this message translates to:
  /// **'No .igc files were found in that folder.'**
  String get flightsImportNoIgc;

  /// No description provided for @flightsExportLibrary.
  ///
  /// In en, this message translates to:
  /// **'Export flight records'**
  String get flightsExportLibrary;

  /// No description provided for @flightsExportToFile.
  ///
  /// In en, this message translates to:
  /// **'Export to file'**
  String get flightsExportToFile;

  /// No description provided for @flightsSelectRecords.
  ///
  /// In en, this message translates to:
  /// **'Select flights to export'**
  String get flightsSelectRecords;

  /// No description provided for @flightsExportSelected.
  ///
  /// In en, this message translates to:
  /// **'Export selected flight records'**
  String get flightsExportSelected;

  /// No description provided for @flightsClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get flightsClearAll;

  /// No description provided for @flightsPlaceNameSettings.
  ///
  /// In en, this message translates to:
  /// **'Place-name lookup settings'**
  String get flightsPlaceNameSettings;

  /// No description provided for @flightsNoneRecorded.
  ///
  /// In en, this message translates to:
  /// **'No flights recorded yet'**
  String get flightsNoneRecorded;

  /// No description provided for @flightsStartToRecord.
  ///
  /// In en, this message translates to:
  /// **'Start a flight to record a track.'**
  String get flightsStartToRecord;

  /// No description provided for @flightsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading flights…'**
  String get flightsLoading;

  /// No description provided for @flightsListSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{duration} · {km} km · {points} pts'**
  String flightsListSubtitle(String duration, String km, int points);

  /// No description provided for @flightsReplay.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get flightsReplay;

  /// No description provided for @flightsNoPointsToReplay.
  ///
  /// In en, this message translates to:
  /// **'No track points to replay'**
  String get flightsNoPointsToReplay;

  /// No description provided for @flights3dReplay.
  ///
  /// In en, this message translates to:
  /// **'3D replay'**
  String get flights3dReplay;

  /// No description provided for @flightsShareCardSaved.
  ///
  /// In en, this message translates to:
  /// **'Share card saved to gallery'**
  String get flightsShareCardSaved;

  /// No description provided for @flightsShareCardSharedFile.
  ///
  /// In en, this message translates to:
  /// **'Saved to a file and opened the share sheet'**
  String get flightsShareCardSharedFile;

  /// No description provided for @flightsShareCardFailed.
  ///
  /// In en, this message translates to:
  /// **'Share card failed: {error}'**
  String flightsShareCardFailed(String error);

  /// No description provided for @flightsSetAmapKeyFirst.
  ///
  /// In en, this message translates to:
  /// **'Set an AMap key in place-name settings first.'**
  String get flightsSetAmapKeyFirst;

  /// No description provided for @flightsNoPointsToLocate.
  ///
  /// In en, this message translates to:
  /// **'This flight has no track points to locate.'**
  String get flightsNoPointsToLocate;

  /// No description provided for @flightsLookingUpSites.
  ///
  /// In en, this message translates to:
  /// **'Looking up site names…'**
  String get flightsLookingUpSites;

  /// No description provided for @flightsNoPlaceNames.
  ///
  /// In en, this message translates to:
  /// **'No place names found for these coordinates.'**
  String get flightsNoPlaceNames;

  /// No description provided for @flightsSiteNamesUpdated.
  ///
  /// In en, this message translates to:
  /// **'Site names updated.'**
  String get flightsSiteNamesUpdated;

  /// No description provided for @flightsSiteNamesKept.
  ///
  /// In en, this message translates to:
  /// **'Existing site names were kept.'**
  String get flightsSiteNamesKept;

  /// No description provided for @flightsLookupFailed.
  ///
  /// In en, this message translates to:
  /// **'Lookup failed: {error}'**
  String flightsLookupFailed(String error);

  /// No description provided for @placeNameLookup.
  ///
  /// In en, this message translates to:
  /// **'Place-name lookup'**
  String get placeNameLookup;

  /// No description provided for @placeNameLookupDescription.
  ///
  /// In en, this message translates to:
  /// **'Reverse-geocode takeoff/landing coordinates to place names using the AMap (AutoNavi) web service. Requests only ever go to restapi.amap.com.'**
  String get placeNameLookupDescription;

  /// No description provided for @placeNameAmapKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'AMap web-service key'**
  String get placeNameAmapKeyLabel;

  /// No description provided for @placeNameAutoLookup.
  ///
  /// In en, this message translates to:
  /// **'Auto-lookup after each flight'**
  String get placeNameAutoLookup;

  /// No description provided for @placeNameSettingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Place-name settings saved.'**
  String get placeNameSettingsSaved;

  /// No description provided for @flightsExportFailed.
  ///
  /// In en, this message translates to:
  /// **'{label} export failed: {error}'**
  String flightsExportFailed(String label, String error);

  /// No description provided for @flightsLibraryExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Library export failed: {error}'**
  String flightsLibraryExportFailed(String error);

  /// No description provided for @flightsLibraryExportSaved.
  ///
  /// In en, this message translates to:
  /// **'Flight bundle saved on the device.'**
  String get flightsLibraryExportSaved;

  /// No description provided for @flightsExportDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Export complete'**
  String get flightsExportDoneTitle;

  /// No description provided for @flightsExportDoneSaved.
  ///
  /// In en, this message translates to:
  /// **'The flight bundle was saved to your device.'**
  String get flightsExportDoneSaved;

  /// No description provided for @flightsExportDoneShared.
  ///
  /// In en, this message translates to:
  /// **'The flight bundle is ready to share.'**
  String get flightsExportDoneShared;

  /// No description provided for @flightsExportDetailFlights.
  ///
  /// In en, this message translates to:
  /// **'Flights'**
  String get flightsExportDetailFlights;

  /// No description provided for @flightsExportDetailFileName.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get flightsExportDetailFileName;

  /// No description provided for @flightsExportDetailSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get flightsExportDetailSize;

  /// No description provided for @flightsExportDetailLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get flightsExportDetailLocation;

  /// No description provided for @flightsImportResult.
  ///
  /// In en, this message translates to:
  /// **'Imported {added} · skipped {skipped}'**
  String flightsImportResult(int added, int skipped);

  /// No description provided for @flightsImportResultFailed.
  ///
  /// In en, this message translates to:
  /// **'Imported {added} · skipped {skipped} · failed {failed}'**
  String flightsImportResultFailed(int added, int skipped, int failed);

  /// No description provided for @flightsImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String flightsImportFailed(String error);

  /// No description provided for @flightDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Flight details'**
  String get flightDetailsTitle;

  /// No description provided for @flightDetailDeleteSamples.
  ///
  /// In en, this message translates to:
  /// **'Delete samples'**
  String get flightDetailDeleteSamples;

  /// No description provided for @flightDetailTrimLog.
  ///
  /// In en, this message translates to:
  /// **'Trim flight log'**
  String get flightDetailTrimLog;

  /// No description provided for @flightDetailTrimDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose the first and last samples to keep. Keep at least two points; removed samples cannot be restored.'**
  String get flightDetailTrimDescription;

  /// No description provided for @flightDetailTrimFrom.
  ///
  /// In en, this message translates to:
  /// **'Keep from {time}'**
  String flightDetailTrimFrom(String time);

  /// No description provided for @flightDetailTrimThrough.
  ///
  /// In en, this message translates to:
  /// **'Keep through {time}'**
  String flightDetailTrimThrough(String time);

  /// No description provided for @flightDetailTrimCounts.
  ///
  /// In en, this message translates to:
  /// **'Keep {kept} samples · remove {removed}'**
  String flightDetailTrimCounts(int kept, int removed);

  /// No description provided for @flightDetailTrimApply.
  ///
  /// In en, this message translates to:
  /// **'Trim'**
  String get flightDetailTrimApply;

  /// No description provided for @flightDetailTrimApplied.
  ///
  /// In en, this message translates to:
  /// **'Flight log trimmed.'**
  String get flightDetailTrimApplied;

  /// No description provided for @replayTrimUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This flight log changed or is no longer available. Close and reopen replay before trimming.'**
  String get replayTrimUnavailable;

  /// No description provided for @flightDetailFlight.
  ///
  /// In en, this message translates to:
  /// **'Flight'**
  String get flightDetailFlight;

  /// No description provided for @flightDetailRoute.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get flightDetailRoute;

  /// No description provided for @flightDetailAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get flightDetailAltitude;

  /// No description provided for @flightDetailRouteMetrics.
  ///
  /// In en, this message translates to:
  /// **'Route metrics'**
  String get flightDetailRouteMetrics;

  /// No description provided for @flightDetailSpeedGlide.
  ///
  /// In en, this message translates to:
  /// **'Speed & glide'**
  String get flightDetailSpeedGlide;

  /// No description provided for @flightDetailClimbAltitude.
  ///
  /// In en, this message translates to:
  /// **'Climb & altitude'**
  String get flightDetailClimbAltitude;

  /// No description provided for @flightDetailTimeBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Time breakdown'**
  String get flightDetailTimeBreakdown;

  /// No description provided for @flightDetailStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get flightDetailStart;

  /// No description provided for @flightDetailEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get flightDetailEnd;

  /// No description provided for @flightDetailDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get flightDetailDuration;

  /// No description provided for @flightDetailDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get flightDetailDistance;

  /// No description provided for @flightDetailMaxAltitude.
  ///
  /// In en, this message translates to:
  /// **'Max altitude'**
  String get flightDetailMaxAltitude;

  /// No description provided for @flightDetailMinAltitude.
  ///
  /// In en, this message translates to:
  /// **'Min altitude'**
  String get flightDetailMinAltitude;

  /// No description provided for @flightDetailGpsAltitude.
  ///
  /// In en, this message translates to:
  /// **'Use GPS altitude'**
  String get flightDetailGpsAltitude;

  /// No description provided for @flightDetailGpsAltitudeHint.
  ///
  /// In en, this message translates to:
  /// **'Read this flight\'s altitudes from the GPS fix instead of the pressure sensor'**
  String get flightDetailGpsAltitudeHint;

  /// No description provided for @flightDetailMaxClimb.
  ///
  /// In en, this message translates to:
  /// **'Max climb'**
  String get flightDetailMaxClimb;

  /// No description provided for @flightDetailMaxSink.
  ///
  /// In en, this message translates to:
  /// **'Max sink'**
  String get flightDetailMaxSink;

  /// No description provided for @flightDetailSamples.
  ///
  /// In en, this message translates to:
  /// **'Samples'**
  String get flightDetailSamples;

  /// No description provided for @flightDetailTakeoff.
  ///
  /// In en, this message translates to:
  /// **'Takeoff'**
  String get flightDetailTakeoff;

  /// No description provided for @flightDetailTakeoffAltitude.
  ///
  /// In en, this message translates to:
  /// **'Takeoff altitude'**
  String get flightDetailTakeoffAltitude;

  /// No description provided for @flightDetailLanding.
  ///
  /// In en, this message translates to:
  /// **'Landing'**
  String get flightDetailLanding;

  /// No description provided for @flightDetailLandingAltitude.
  ///
  /// In en, this message translates to:
  /// **'Landing altitude'**
  String get flightDetailLandingAltitude;

  /// No description provided for @flightDetailPilot.
  ///
  /// In en, this message translates to:
  /// **'Pilot'**
  String get flightDetailPilot;

  /// No description provided for @flightDetailEditNames.
  ///
  /// In en, this message translates to:
  /// **'Edit names'**
  String get flightDetailEditNames;

  /// No description provided for @flightNamesDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit flight names'**
  String get flightNamesDialogTitle;

  /// No description provided for @flightNamesFillFromSources.
  ///
  /// In en, this message translates to:
  /// **'Fill from account and landing points'**
  String get flightNamesFillFromSources;

  /// No description provided for @flightNamesFillNothingFound.
  ///
  /// In en, this message translates to:
  /// **'No account name or nearby landing point was found for this flight.'**
  String get flightNamesFillNothingFound;

  /// No description provided for @flightDetailTakeoffSite.
  ///
  /// In en, this message translates to:
  /// **'Takeoff site'**
  String get flightDetailTakeoffSite;

  /// No description provided for @flightDetailLandingSite.
  ///
  /// In en, this message translates to:
  /// **'Landing site'**
  String get flightDetailLandingSite;

  /// No description provided for @flightDetailShowOnMap.
  ///
  /// In en, this message translates to:
  /// **'Show on map'**
  String get flightDetailShowOnMap;

  /// No description provided for @flightDetailPerformance.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get flightDetailPerformance;

  /// No description provided for @flightDetailStraightDistance.
  ///
  /// In en, this message translates to:
  /// **'Straight distance'**
  String get flightDetailStraightDistance;

  /// No description provided for @flightDetailXcDistance.
  ///
  /// In en, this message translates to:
  /// **'XC distance'**
  String get flightDetailXcDistance;

  /// No description provided for @flightDetailFaiTriangle.
  ///
  /// In en, this message translates to:
  /// **'FAI triangle'**
  String get flightDetailFaiTriangle;

  /// No description provided for @flightDetailFaiClosed.
  ///
  /// In en, this message translates to:
  /// **'closed'**
  String get flightDetailFaiClosed;

  /// No description provided for @flightDetailFlatTriangle.
  ///
  /// In en, this message translates to:
  /// **'Flat triangle'**
  String get flightDetailFlatTriangle;

  /// No description provided for @flightDetailThreeTurnpoints.
  ///
  /// In en, this message translates to:
  /// **'3-turnpoint distance'**
  String get flightDetailThreeTurnpoints;

  /// No description provided for @flightDetailClosing.
  ///
  /// In en, this message translates to:
  /// **'closing'**
  String get flightDetailClosing;

  /// No description provided for @flightDetailMaxAltGain.
  ///
  /// In en, this message translates to:
  /// **'Max. alt. gain'**
  String get flightDetailMaxAltGain;

  /// No description provided for @flightDetailElevationDrop.
  ///
  /// In en, this message translates to:
  /// **'Elevation drop'**
  String get flightDetailElevationDrop;

  /// No description provided for @flightDetailMaxFromStart.
  ///
  /// In en, this message translates to:
  /// **'Max from start'**
  String get flightDetailMaxFromStart;

  /// No description provided for @flightDetailAvgGroundSpeed.
  ///
  /// In en, this message translates to:
  /// **'Avg ground speed'**
  String get flightDetailAvgGroundSpeed;

  /// No description provided for @flightDetailAvgCruiseSpeed.
  ///
  /// In en, this message translates to:
  /// **'Avg cruise speed'**
  String get flightDetailAvgCruiseSpeed;

  /// No description provided for @flightDetailMaxSpeed.
  ///
  /// In en, this message translates to:
  /// **'Max speed'**
  String get flightDetailMaxSpeed;

  /// No description provided for @flightDetailAvgClimb.
  ///
  /// In en, this message translates to:
  /// **'Avg climb'**
  String get flightDetailAvgClimb;

  /// No description provided for @flightDetailAvgSink.
  ///
  /// In en, this message translates to:
  /// **'Avg sink'**
  String get flightDetailAvgSink;

  /// No description provided for @flightDetailAvgGlideRatio.
  ///
  /// In en, this message translates to:
  /// **'Avg glide ratio'**
  String get flightDetailAvgGlideRatio;

  /// No description provided for @flightDetailTrackEfficiency.
  ///
  /// In en, this message translates to:
  /// **'Track efficiency'**
  String get flightDetailTrackEfficiency;

  /// No description provided for @flightDetailThermals.
  ///
  /// In en, this message translates to:
  /// **'Thermals'**
  String get flightDetailThermals;

  /// No description provided for @flightDetailAltGained.
  ///
  /// In en, this message translates to:
  /// **'Alt gained'**
  String get flightDetailAltGained;

  /// No description provided for @flightDetailAltLost.
  ///
  /// In en, this message translates to:
  /// **'Alt lost'**
  String get flightDetailAltLost;

  /// No description provided for @flightDetailClimbTime.
  ///
  /// In en, this message translates to:
  /// **'Climb time'**
  String get flightDetailClimbTime;

  /// No description provided for @flightDetailGlideTime.
  ///
  /// In en, this message translates to:
  /// **'Glide time'**
  String get flightDetailGlideTime;

  /// No description provided for @flightDetailSinkTime.
  ///
  /// In en, this message translates to:
  /// **'Sink time'**
  String get flightDetailSinkTime;

  /// No description provided for @flightDetailMovingTime.
  ///
  /// In en, this message translates to:
  /// **'Moving time'**
  String get flightDetailMovingTime;

  /// No description provided for @flightDetailExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get flightDetailExport;

  /// No description provided for @flightDetailSiteNames.
  ///
  /// In en, this message translates to:
  /// **'Site names'**
  String get flightDetailSiteNames;

  /// No description provided for @flightDetailRouteXcScoring.
  ///
  /// In en, this message translates to:
  /// **'Route & XC Scoring'**
  String get flightDetailRouteXcScoring;

  /// No description provided for @flightDetailXcScoreOptimal.
  ///
  /// In en, this message translates to:
  /// **'XContest Score (Optimal)'**
  String get flightDetailXcScoreOptimal;

  /// No description provided for @flightDetailBestScore.
  ///
  /// In en, this message translates to:
  /// **'Best: {points} pts'**
  String flightDetailBestScore(String points);

  /// No description provided for @flightDetailRouteValue.
  ///
  /// In en, this message translates to:
  /// **'Route: {route}'**
  String flightDetailRouteValue(String route);

  /// No description provided for @flightDetailRouteThreeTurnpoint.
  ///
  /// In en, this message translates to:
  /// **'3-Turnpoint Free'**
  String get flightDetailRouteThreeTurnpoint;

  /// No description provided for @flightDetailRouteFlatTriangle.
  ///
  /// In en, this message translates to:
  /// **'Flat Triangle'**
  String get flightDetailRouteFlatTriangle;

  /// No description provided for @flightDetailRouteFaiTriangle.
  ///
  /// In en, this message translates to:
  /// **'FAI Triangle'**
  String get flightDetailRouteFaiTriangle;

  /// No description provided for @flightDetailScoreEquation.
  ///
  /// In en, this message translates to:
  /// **'{distance} km × {multiplier}×'**
  String flightDetailScoreEquation(String distance, String multiplier);

  /// No description provided for @flightDetailTrackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'(Track {distance} km)'**
  String flightDetailTrackSubtitle(String distance);

  /// No description provided for @flightDetailLegsPrefix.
  ///
  /// In en, this message translates to:
  /// **'Legs'**
  String get flightDetailLegsPrefix;

  /// No description provided for @flightDetailTriangleLegsPrefix.
  ///
  /// In en, this message translates to:
  /// **'Legs'**
  String get flightDetailTriangleLegsPrefix;

  /// No description provided for @flightDetailMinLegBelow.
  ///
  /// In en, this message translates to:
  /// **'Min {ratio}% < {threshold}%'**
  String flightDetailMinLegBelow(String ratio, String threshold);

  /// No description provided for @flightDetailMinLegOk.
  ///
  /// In en, this message translates to:
  /// **'Min {ratio}% ≥ {threshold}%'**
  String flightDetailMinLegOk(String ratio, String threshold);

  /// No description provided for @flightDetailClosingGapOver.
  ///
  /// In en, this message translates to:
  /// **'Gap {ratio}% > {threshold}%'**
  String flightDetailClosingGapOver(String ratio, String threshold);

  /// No description provided for @flightDetailClosingGapOk.
  ///
  /// In en, this message translates to:
  /// **'Gap {ratio}% ≤ {threshold}%'**
  String flightDetailClosingGapOk(String ratio, String threshold);

  /// No description provided for @flightDetailClosingValue.
  ///
  /// In en, this message translates to:
  /// **'closing {distance}'**
  String flightDetailClosingValue(String distance);

  /// No description provided for @flightDetailTrackEfficiencyValue.
  ///
  /// In en, this message translates to:
  /// **'{percent}% ({exact}%)'**
  String flightDetailTrackEfficiencyValue(String percent, String exact);

  /// No description provided for @flightDetailRouteMetricsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Route metrics unavailable for this flight.'**
  String get flightDetailRouteMetricsUnavailable;

  /// No description provided for @flightExportShareCard.
  ///
  /// In en, this message translates to:
  /// **'Share card'**
  String get flightExportShareCard;

  /// No description provided for @flightDetailServerUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload to ParaBeacon Server'**
  String get flightDetailServerUpload;

  /// No description provided for @flightDetailServerUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading…'**
  String get flightDetailServerUploading;

  /// No description provided for @flightDetailServerUploaded.
  ///
  /// In en, this message translates to:
  /// **'On ParaBeacon Server'**
  String get flightDetailServerUploaded;

  /// No description provided for @flightDetailServerUploadDone.
  ///
  /// In en, this message translates to:
  /// **'Flight record uploaded to ParaBeacon Server.'**
  String get flightDetailServerUploadDone;

  /// No description provided for @flightDetailServerUploadUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This ParaBeacon Server does not accept single-flight uploads.'**
  String get flightDetailServerUploadUnsupported;

  /// No description provided for @flightShareCardNoTrack.
  ///
  /// In en, this message translates to:
  /// **'No track'**
  String get flightShareCardNoTrack;

  /// No description provided for @flightShareCardNoAltitude.
  ///
  /// In en, this message translates to:
  /// **'No altitude data'**
  String get flightShareCardNoAltitude;

  /// No description provided for @shareCardPilotLine.
  ///
  /// In en, this message translates to:
  /// **'Pilot: {details}'**
  String shareCardPilotLine(String details);

  /// No description provided for @shareCardMaxMinAlt.
  ///
  /// In en, this message translates to:
  /// **'Max {max} · Min {min}'**
  String shareCardMaxMinAlt(String max, String min);

  /// No description provided for @shareCardRouteClosing.
  ///
  /// In en, this message translates to:
  /// **'Route metrics & closing'**
  String get shareCardRouteClosing;

  /// No description provided for @shareCardThreeTurnpointLegs.
  ///
  /// In en, this message translates to:
  /// **'3-turnpoint legs'**
  String get shareCardThreeTurnpointLegs;

  /// No description provided for @shareCardSegments.
  ///
  /// In en, this message translates to:
  /// **'{count} segments'**
  String shareCardSegments(int count);

  /// No description provided for @shareCardMaxFromStartEff.
  ///
  /// In en, this message translates to:
  /// **'Max from start: {distance} · Eff: {percent}'**
  String shareCardMaxFromStartEff(String distance, String percent);

  /// No description provided for @shareCardSpeedGlideClimb.
  ///
  /// In en, this message translates to:
  /// **'Speed, glide & climb'**
  String get shareCardSpeedGlideClimb;

  /// No description provided for @shareCardAvgGround.
  ///
  /// In en, this message translates to:
  /// **'Avg ground'**
  String get shareCardAvgGround;

  /// No description provided for @shareCardAvgCruise.
  ///
  /// In en, this message translates to:
  /// **'Avg cruise'**
  String get shareCardAvgCruise;

  /// No description provided for @shareCardAvgGlide.
  ///
  /// In en, this message translates to:
  /// **'Avg glide'**
  String get shareCardAvgGlide;

  /// No description provided for @shareCardMaxClimbSink.
  ///
  /// In en, this message translates to:
  /// **'Max climb / sink'**
  String get shareCardMaxClimbSink;

  /// No description provided for @shareCardClimb.
  ///
  /// In en, this message translates to:
  /// **'Climb'**
  String get shareCardClimb;

  /// No description provided for @shareCardGlide.
  ///
  /// In en, this message translates to:
  /// **'Glide'**
  String get shareCardGlide;

  /// No description provided for @shareCardSink.
  ///
  /// In en, this message translates to:
  /// **'Sink'**
  String get shareCardSink;

  /// No description provided for @shareCardFlightSummary.
  ///
  /// In en, this message translates to:
  /// **'Flight summary'**
  String get shareCardFlightSummary;

  /// No description provided for @flightShareCardFooter.
  ///
  /// In en, this message translates to:
  /// **'Recorded with ParaBeacon · {points} points'**
  String flightShareCardFooter(int points);

  /// No description provided for @flightReportTitle.
  ///
  /// In en, this message translates to:
  /// **'ParaBeacon Flight Report'**
  String get flightReportTitle;

  /// No description provided for @flightReportDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get flightReportDate;

  /// No description provided for @flightReportTrackMap.
  ///
  /// In en, this message translates to:
  /// **'Track'**
  String get flightReportTrackMap;

  /// No description provided for @flightReportAltitudeProfile.
  ///
  /// In en, this message translates to:
  /// **'Altitude profile'**
  String get flightReportAltitudeProfile;

  /// No description provided for @flightReportSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get flightReportSummary;

  /// No description provided for @flightReportDistanceAltitude.
  ///
  /// In en, this message translates to:
  /// **'Distance & altitude'**
  String get flightReportDistanceAltitude;

  /// No description provided for @flightReportGeneratedBy.
  ///
  /// In en, this message translates to:
  /// **'Generated by ParaBeacon'**
  String get flightReportGeneratedBy;

  /// No description provided for @flightReportPage.
  ///
  /// In en, this message translates to:
  /// **'Page {current} / {total}'**
  String flightReportPage(int current, int total);

  /// No description provided for @flightsStatistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get flightsStatistics;

  /// No description provided for @flightsStatisticsAll.
  ///
  /// In en, this message translates to:
  /// **'Statistics (all flights)'**
  String get flightsStatisticsAll;

  /// No description provided for @flightsStatisticsSelected.
  ///
  /// In en, this message translates to:
  /// **'Statistics (selected flights)'**
  String get flightsStatisticsSelected;

  /// No description provided for @statsTitle.
  ///
  /// In en, this message translates to:
  /// **'Flight statistics'**
  String get statsTitle;

  /// No description provided for @statsScopeAll.
  ///
  /// In en, this message translates to:
  /// **'All flights · {count}'**
  String statsScopeAll(int count);

  /// No description provided for @statsScopeSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected · {count}'**
  String statsScopeSelected(int count);

  /// No description provided for @statsNoData.
  ///
  /// In en, this message translates to:
  /// **'No flights to analyze'**
  String get statsNoData;

  /// No description provided for @statsNoDataHint.
  ///
  /// In en, this message translates to:
  /// **'Record or select flights to see statistics.'**
  String get statsNoDataHint;

  /// No description provided for @statsPrioritySummary.
  ///
  /// In en, this message translates to:
  /// **'Summary first'**
  String get statsPrioritySummary;

  /// No description provided for @statsPriorityDetailed.
  ///
  /// In en, this message translates to:
  /// **'Detailed stats'**
  String get statsPriorityDetailed;

  /// No description provided for @statsComputingDetailed.
  ///
  /// In en, this message translates to:
  /// **'Calculating detailed stats · {completed} / {total} flights'**
  String statsComputingDetailed(int completed, int total);

  /// No description provided for @statsNoDetailedTracks.
  ///
  /// In en, this message translates to:
  /// **'No recorded track details are available.'**
  String get statsNoDetailedTracks;

  /// No description provided for @statsCalculationFailed.
  ///
  /// In en, this message translates to:
  /// **'Detailed statistics could not be calculated. Your summary is still available.'**
  String get statsCalculationFailed;

  /// No description provided for @statsNotEnoughData.
  ///
  /// In en, this message translates to:
  /// **'Not enough data'**
  String get statsNotEnoughData;

  /// No description provided for @statsRecordOn.
  ///
  /// In en, this message translates to:
  /// **'on {date}'**
  String statsRecordOn(String date);

  /// No description provided for @statsFlightsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No flights} =1{1 flight} other{{count} flights}}'**
  String statsFlightsCount(int count);

  /// No description provided for @statsSectionOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get statsSectionOverview;

  /// No description provided for @statsSectionRecords.
  ///
  /// In en, this message translates to:
  /// **'Personal records'**
  String get statsSectionRecords;

  /// No description provided for @statsSectionAverages.
  ///
  /// In en, this message translates to:
  /// **'Averages'**
  String get statsSectionAverages;

  /// No description provided for @statsSectionTotals.
  ///
  /// In en, this message translates to:
  /// **'Totals'**
  String get statsSectionTotals;

  /// No description provided for @statsSectionByYear.
  ///
  /// In en, this message translates to:
  /// **'Flights by year'**
  String get statsSectionByYear;

  /// No description provided for @statsSectionByMonth.
  ///
  /// In en, this message translates to:
  /// **'Seasonality (by month)'**
  String get statsSectionByMonth;

  /// No description provided for @statsSectionByAircraft.
  ///
  /// In en, this message translates to:
  /// **'By glider / aircraft'**
  String get statsSectionByAircraft;

  /// No description provided for @statsUnknownType.
  ///
  /// In en, this message translates to:
  /// **'Unknown type'**
  String get statsUnknownType;

  /// No description provided for @statsSectionBySite.
  ///
  /// In en, this message translates to:
  /// **'By takeoff site'**
  String get statsSectionBySite;

  /// No description provided for @statsFlights.
  ///
  /// In en, this message translates to:
  /// **'Flights'**
  String get statsFlights;

  /// No description provided for @statsTotalAirtime.
  ///
  /// In en, this message translates to:
  /// **'Total airtime'**
  String get statsTotalAirtime;

  /// No description provided for @statsTotalDistance.
  ///
  /// In en, this message translates to:
  /// **'Total distance'**
  String get statsTotalDistance;

  /// No description provided for @statsTotalXcDistance.
  ///
  /// In en, this message translates to:
  /// **'Total XC distance'**
  String get statsTotalXcDistance;

  /// No description provided for @statsDateRange.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get statsDateRange;

  /// No description provided for @statsActiveDays.
  ///
  /// In en, this message translates to:
  /// **'Active days'**
  String get statsActiveDays;

  /// No description provided for @statsFlightsPerDay.
  ///
  /// In en, this message translates to:
  /// **'Flights / active day'**
  String get statsFlightsPerDay;

  /// No description provided for @statsFirstFlight.
  ///
  /// In en, this message translates to:
  /// **'First flight'**
  String get statsFirstFlight;

  /// No description provided for @statsLastFlight.
  ///
  /// In en, this message translates to:
  /// **'Last flight'**
  String get statsLastFlight;

  /// No description provided for @statsSampledFlights.
  ///
  /// In en, this message translates to:
  /// **'Flights with track data'**
  String get statsSampledFlights;

  /// No description provided for @statsLongestFlight.
  ///
  /// In en, this message translates to:
  /// **'Longest flight'**
  String get statsLongestFlight;

  /// No description provided for @statsLongestDistance.
  ///
  /// In en, this message translates to:
  /// **'Longest track distance'**
  String get statsLongestDistance;

  /// No description provided for @statsLongestXc.
  ///
  /// In en, this message translates to:
  /// **'Longest straight distance'**
  String get statsLongestXc;

  /// No description provided for @statsMaxDistanceFromStart.
  ///
  /// In en, this message translates to:
  /// **'Farthest from launch'**
  String get statsMaxDistanceFromStart;

  /// No description provided for @statsHighestAltitude.
  ///
  /// In en, this message translates to:
  /// **'Highest altitude'**
  String get statsHighestAltitude;

  /// No description provided for @statsLowestAltitude.
  ///
  /// In en, this message translates to:
  /// **'Lowest altitude'**
  String get statsLowestAltitude;

  /// No description provided for @statsMaxClimb.
  ///
  /// In en, this message translates to:
  /// **'Strongest climb'**
  String get statsMaxClimb;

  /// No description provided for @statsMaxSink.
  ///
  /// In en, this message translates to:
  /// **'Strongest sink'**
  String get statsMaxSink;

  /// No description provided for @statsMaxSpeed.
  ///
  /// In en, this message translates to:
  /// **'Top speed'**
  String get statsMaxSpeed;

  /// No description provided for @statsBestGlide.
  ///
  /// In en, this message translates to:
  /// **'Best glide ratio'**
  String get statsBestGlide;

  /// No description provided for @statsBestFaiTriangle.
  ///
  /// In en, this message translates to:
  /// **'Best FAI triangle'**
  String get statsBestFaiTriangle;

  /// No description provided for @statsAvgDuration.
  ///
  /// In en, this message translates to:
  /// **'Avg flight time'**
  String get statsAvgDuration;

  /// No description provided for @statsAvgDistance.
  ///
  /// In en, this message translates to:
  /// **'Avg track distance'**
  String get statsAvgDistance;

  /// No description provided for @statsAvgXcDistance.
  ///
  /// In en, this message translates to:
  /// **'Avg straight distance'**
  String get statsAvgXcDistance;

  /// No description provided for @statsAvgMaxAltitude.
  ///
  /// In en, this message translates to:
  /// **'Avg max altitude'**
  String get statsAvgMaxAltitude;

  /// No description provided for @statsAvgSpeed.
  ///
  /// In en, this message translates to:
  /// **'Avg ground speed'**
  String get statsAvgSpeed;

  /// No description provided for @statsAvgGlide.
  ///
  /// In en, this message translates to:
  /// **'Avg glide ratio'**
  String get statsAvgGlide;

  /// No description provided for @statsTotalAltGained.
  ///
  /// In en, this message translates to:
  /// **'Total altitude gained'**
  String get statsTotalAltGained;

  /// No description provided for @statsTotalAltLost.
  ///
  /// In en, this message translates to:
  /// **'Total altitude lost'**
  String get statsTotalAltLost;

  /// No description provided for @statsTotalThermals.
  ///
  /// In en, this message translates to:
  /// **'Thermals climbed'**
  String get statsTotalThermals;

  /// No description provided for @statsTotalMovingTime.
  ///
  /// In en, this message translates to:
  /// **'Total moving time'**
  String get statsTotalMovingTime;

  /// No description provided for @statsTotalSamples.
  ///
  /// In en, this message translates to:
  /// **'Track points'**
  String get statsTotalSamples;

  /// No description provided for @flightsDeleteSamplesTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete sample data?'**
  String get flightsDeleteSamplesTitle;

  /// No description provided for @flightsDeleteSamplesMessage.
  ///
  /// In en, this message translates to:
  /// **'This removes the per-point track data (position/altitude/vario) for this flight. The flight and its summary stay in the log, but it can no longer be replayed. This cannot be undone.'**
  String get flightsDeleteSamplesMessage;

  /// No description provided for @flightsClearAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear all flights?'**
  String get flightsClearAllTitle;

  /// No description provided for @flightsClearAllMessage.
  ///
  /// In en, this message translates to:
  /// **'This removes every recorded flight.'**
  String get flightsClearAllMessage;

  /// No description provided for @flightsDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete flight?'**
  String get flightsDeleteTitle;

  /// No description provided for @flightsDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'This flight record will be permanently deleted. This cannot be undone.'**
  String get flightsDeleteMessage;

  /// Confirmation title for deleting selected flight records.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} selected flight records?'**
  String flightsDeleteSelectedTitle(int count);

  /// No description provided for @flightsDeleteSelectedMessage.
  ///
  /// In en, this message translates to:
  /// **'The selected flight records will be permanently deleted. This cannot be undone.'**
  String get flightsDeleteSelectedMessage;

  /// No description provided for @flightsMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge flights'**
  String get flightsMerge;

  /// No description provided for @flightsMergeTitle.
  ///
  /// In en, this message translates to:
  /// **'Merge {count} flights?'**
  String flightsMergeTitle(int count);

  /// No description provided for @flightsMergeMessage.
  ///
  /// In en, this message translates to:
  /// **'The selected flights will be combined into one record from {start} to {end}. The time between flights is kept as missing data and is marked in replay and 3D replay. The original records will be replaced. This cannot be undone.'**
  String flightsMergeMessage(String start, String end);

  /// No description provided for @flightsMergeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get flightsMergeConfirm;

  /// No description provided for @flightsMergeDone.
  ///
  /// In en, this message translates to:
  /// **'Flights merged into one record.'**
  String get flightsMergeDone;

  /// No description provided for @flightsMergeNotPossibleTitle.
  ///
  /// In en, this message translates to:
  /// **'These flights can\'t be merged'**
  String get flightsMergeNotPossibleTitle;

  /// No description provided for @flightsMergeConditions.
  ///
  /// In en, this message translates to:
  /// **'Requirements: consecutive flights, at most {minutes} min and {km} km from landing to the next takeoff, the same wing and the same pilot.'**
  String flightsMergeConditions(int minutes, String km);

  /// No description provided for @flightsMergeIssueTooFew.
  ///
  /// In en, this message translates to:
  /// **'Select at least 2 flights to merge.'**
  String get flightsMergeIssueTooFew;

  /// No description provided for @flightsMergeIssueRecording.
  ///
  /// In en, this message translates to:
  /// **'Flight {flight} is still being recorded.'**
  String flightsMergeIssueRecording(String flight);

  /// No description provided for @flightsMergeIssueNotInLog.
  ///
  /// In en, this message translates to:
  /// **'Flight {flight} is no longer in the flight log.'**
  String flightsMergeIssueNotInLog(String flight);

  /// No description provided for @flightsMergeIssueNoSamples.
  ///
  /// In en, this message translates to:
  /// **'Flight {flight} has no GPS track data.'**
  String flightsMergeIssueNoSamples(String flight);

  /// No description provided for @flightsMergeIssueNoFix.
  ///
  /// In en, this message translates to:
  /// **'Flight {flight} has no valid GPS fix.'**
  String flightsMergeIssueNoFix(String flight);

  /// No description provided for @flightsMergeIssueOverlap.
  ///
  /// In en, this message translates to:
  /// **'{first} → {second}: the flights overlap by {duration}.'**
  String flightsMergeIssueOverlap(String first, String second, String duration);

  /// No description provided for @flightsMergeIssueGap.
  ///
  /// In en, this message translates to:
  /// **'{first} → {second}: {duration} between landing and the next takeoff (max {max}).'**
  String flightsMergeIssueGap(
    String first,
    String second,
    String duration,
    String max,
  );

  /// No description provided for @flightsMergeIssueDistance.
  ///
  /// In en, this message translates to:
  /// **'{first} → {second}: the landing point is {distance} km from the next takeoff (max {max} km).'**
  String flightsMergeIssueDistance(
    String first,
    String second,
    String distance,
    String max,
  );

  /// No description provided for @flightsMergeIssueAircraft.
  ///
  /// In en, this message translates to:
  /// **'{first} → {second}: different wings ({previous} / {next}).'**
  String flightsMergeIssueAircraft(
    String first,
    String second,
    String previous,
    String next,
  );

  /// No description provided for @flightsMergeIssuePilot.
  ///
  /// In en, this message translates to:
  /// **'{first} → {second}: different pilots ({previous} / {next}).'**
  String flightsMergeIssuePilot(
    String first,
    String second,
    String previous,
    String next,
  );

  /// No description provided for @replayDataGapBanner.
  ///
  /// In en, this message translates to:
  /// **'No data {start} – {end} ({duration})'**
  String replayDataGapBanner(String start, String end, String duration);

  /// No description provided for @replayDataGapSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 missing-data period} other{{count} missing-data periods}} · {total}'**
  String replayDataGapSummary(int count, String total);

  /// No description provided for @replayDataGapNoData.
  ///
  /// In en, this message translates to:
  /// **'No data'**
  String get replayDataGapNoData;

  /// No description provided for @replayTitle.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get replayTitle;

  /// No description provided for @replayDualView.
  ///
  /// In en, this message translates to:
  /// **'Dual view (3D + 2D)'**
  String get replayDualView;

  /// No description provided for @replayBasicData.
  ///
  /// In en, this message translates to:
  /// **'Basic flight data'**
  String get replayBasicData;

  /// No description provided for @replayColorBy.
  ///
  /// In en, this message translates to:
  /// **'Color by'**
  String get replayColorBy;

  /// No description provided for @replayColorVario.
  ///
  /// In en, this message translates to:
  /// **'Color: Vario'**
  String get replayColorVario;

  /// No description provided for @replayColorSpeed.
  ///
  /// In en, this message translates to:
  /// **'Color: Speed'**
  String get replayColorSpeed;

  /// No description provided for @replayColorAltitude.
  ///
  /// In en, this message translates to:
  /// **'Color: Altitude'**
  String get replayColorAltitude;

  /// No description provided for @replayNoPointsMessage.
  ///
  /// In en, this message translates to:
  /// **'This flight has no recorded track points to replay.'**
  String get replayNoPointsMessage;

  /// No description provided for @replayRestart.
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get replayRestart;

  /// No description provided for @replayPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get replayPause;

  /// No description provided for @replayPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get replayPlay;

  /// No description provided for @replayVarioSoundOn.
  ///
  /// In en, this message translates to:
  /// **'Vario sound on'**
  String get replayVarioSoundOn;

  /// No description provided for @replayVarioSoundOff.
  ///
  /// In en, this message translates to:
  /// **'Vario sound off'**
  String get replayVarioSoundOff;

  /// No description provided for @replayReadout.
  ///
  /// In en, this message translates to:
  /// **'HDG {heading}°  ·  ALT {altitude}m  ·  {vario} m/s'**
  String replayReadout(String heading, String altitude, String vario);

  /// No description provided for @replay3dTitle.
  ///
  /// In en, this message translates to:
  /// **'3D Replay'**
  String get replay3dTitle;

  /// No description provided for @replay3dMapSource.
  ///
  /// In en, this message translates to:
  /// **'3D replay map source'**
  String get replay3dMapSource;

  /// No description provided for @replay3dResetView.
  ///
  /// In en, this message translates to:
  /// **'Reset view'**
  String get replay3dResetView;

  /// No description provided for @replay3dFollowCursor.
  ///
  /// In en, this message translates to:
  /// **'Keep current position centered'**
  String get replay3dFollowCursor;

  /// No description provided for @replay3dStatAlt.
  ///
  /// In en, this message translates to:
  /// **'ALT'**
  String get replay3dStatAlt;

  /// No description provided for @replay3dStatSpd.
  ///
  /// In en, this message translates to:
  /// **'SPD'**
  String get replay3dStatSpd;

  /// No description provided for @replay3dStatVario.
  ///
  /// In en, this message translates to:
  /// **'VARIO'**
  String get replay3dStatVario;

  /// No description provided for @altimeterQnhSettings.
  ///
  /// In en, this message translates to:
  /// **'Altimeter/QNH settings'**
  String get altimeterQnhSettings;

  /// No description provided for @altimeterQnhSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'QNH {qnh} hPa'**
  String altimeterQnhSettingsSubtitle(Object qnh);

  /// No description provided for @altimeterQnhCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current readings'**
  String get altimeterQnhCurrent;

  /// No description provided for @altimeterQnhCalibration.
  ///
  /// In en, this message translates to:
  /// **'QNH calibration'**
  String get altimeterQnhCalibration;

  /// No description provided for @altimeterQnhManual.
  ///
  /// In en, this message translates to:
  /// **'Manual QNH'**
  String get altimeterQnhManual;

  /// No description provided for @altimeterQnhManualDescription.
  ///
  /// In en, this message translates to:
  /// **'Set the sea-level reference pressure directly'**
  String get altimeterQnhManualDescription;

  /// No description provided for @altimeterQnhManualTitle.
  ///
  /// In en, this message translates to:
  /// **'Adjust QNH manually'**
  String get altimeterQnhManualTitle;

  /// No description provided for @altimeterQnhManualLabel.
  ///
  /// In en, this message translates to:
  /// **'QNH pressure'**
  String get altimeterQnhManualLabel;

  /// No description provided for @altimeterQnhManualInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a QNH between 870 and 1085 hPa'**
  String get altimeterQnhManualInvalid;

  /// No description provided for @altimeterQnhRange.
  ///
  /// In en, this message translates to:
  /// **'Supported manual range: 870–1085 hPa'**
  String get altimeterQnhRange;

  /// No description provided for @altimeterQnhReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to standard QNH'**
  String get altimeterQnhReset;

  /// No description provided for @altimeterQnhSensorUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No barometer detected'**
  String get altimeterQnhSensorUnavailable;

  /// No description provided for @altimeterQnhSensorDisabled.
  ///
  /// In en, this message translates to:
  /// **'Device barometer is off'**
  String get altimeterQnhSensorDisabled;

  /// No description provided for @altimeterQnhNoReading.
  ///
  /// In en, this message translates to:
  /// **'No reading'**
  String get altimeterQnhNoReading;

  /// No description provided for @altimeterQnhSourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Barometer source'**
  String get altimeterQnhSourceLabel;

  /// No description provided for @altimeterQnhSourceInternal.
  ///
  /// In en, this message translates to:
  /// **'Device barometer'**
  String get altimeterQnhSourceInternal;

  /// No description provided for @altimeterQnhSourceBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth sensor'**
  String get altimeterQnhSourceBluetooth;

  /// No description provided for @altimeterQnhSourceLive.
  ///
  /// In en, this message translates to:
  /// **'Reading live pressure'**
  String get altimeterQnhSourceLive;

  /// No description provided for @altimeterQnhSourceBluetoothLive.
  ///
  /// In en, this message translates to:
  /// **'Reading pressure from Bluetooth sensor'**
  String get altimeterQnhSourceBluetoothLive;

  /// No description provided for @altimeterQnhSourceWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for sensor pressure…'**
  String get altimeterQnhSourceWaiting;

  /// No description provided for @altimeterQnhUseDeviceBarometer.
  ///
  /// In en, this message translates to:
  /// **'Use device barometer'**
  String get altimeterQnhUseDeviceBarometer;

  /// No description provided for @altimeterQnhUseDeviceBarometerDescription.
  ///
  /// In en, this message translates to:
  /// **'When off, pressure comes from a connected Bluetooth sensor'**
  String get altimeterQnhUseDeviceBarometerDescription;

  /// No description provided for @altimeterQnhFetchOnline.
  ///
  /// In en, this message translates to:
  /// **'Fetch online QNH'**
  String get altimeterQnhFetchOnline;

  /// No description provided for @altimeterQnhFetching.
  ///
  /// In en, this message translates to:
  /// **'Fetching QNH…'**
  String get altimeterQnhFetching;

  /// No description provided for @altimeterQnhAutoCalibrate.
  ///
  /// In en, this message translates to:
  /// **'Auto-calibrate'**
  String get altimeterQnhAutoCalibrate;

  /// No description provided for @altimeterQnhAutoCalibrateDescription.
  ///
  /// In en, this message translates to:
  /// **'Use the nearest weather station\'s QNH automatically (hourly, retrying every 2 minutes while offline)'**
  String get altimeterQnhAutoCalibrateDescription;

  /// No description provided for @altimeterQnhNeverSynced.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get altimeterQnhNeverSynced;

  /// No description provided for @altimeterQnhLastSync.
  ///
  /// In en, this message translates to:
  /// **'last sync {time}'**
  String altimeterQnhLastSync(Object time);

  /// No description provided for @altimeterQnhFetchFailedNetwork.
  ///
  /// In en, this message translates to:
  /// **'QNH lookup failed — check your connection'**
  String get altimeterQnhFetchFailedNetwork;

  /// No description provided for @altimeterQnhFetchFailedNoFix.
  ///
  /// In en, this message translates to:
  /// **'No GPS fix — cannot locate the nearest station'**
  String get altimeterQnhFetchFailedNoFix;

  /// No description provided for @altimeterQnhFetchFailedBadResponse.
  ///
  /// In en, this message translates to:
  /// **'The QNH service returned an unusable value'**
  String get altimeterQnhFetchFailedBadResponse;

  /// No description provided for @altimeterQnhFetchFailedNoStation.
  ///
  /// In en, this message translates to:
  /// **'No QNH station found near this position'**
  String get altimeterQnhFetchFailedNoStation;

  /// No description provided for @altimeterQnhFetchedHint.
  ///
  /// In en, this message translates to:
  /// **'Fetched — tap Apply to use this value'**
  String get altimeterQnhFetchedHint;

  /// No description provided for @altimeterQnhPendingInFlight.
  ///
  /// In en, this message translates to:
  /// **'Fetched {qnh} hPa — not applied because the change is large for an active flight'**
  String altimeterQnhPendingInFlight(Object qnh);

  /// No description provided for @altimeterQnhApplied.
  ///
  /// In en, this message translates to:
  /// **'Applied {qnh} hPa from {station}'**
  String altimeterQnhApplied(Object qnh, Object station);

  /// No description provided for @altimeterQnhApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get altimeterQnhApply;

  /// No description provided for @sensorTitle.
  ///
  /// In en, this message translates to:
  /// **'Sensor'**
  String get sensorTitle;

  /// No description provided for @sensorOptions.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get sensorOptions;

  /// No description provided for @sensorEnableBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Enable Bluetooth sensor'**
  String get sensorEnableBluetooth;

  /// No description provided for @sensorEnableBluetoothSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Scan and connect to external sensors'**
  String get sensorEnableBluetoothSubtitle;

  /// No description provided for @sensorPreferInternal.
  ///
  /// In en, this message translates to:
  /// **'Prefer internal sensor'**
  String get sensorPreferInternal;

  /// No description provided for @sensorPreferInternalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enable the built-in barometer when you want to use it. iOS may request Motion access; no Health data is read.'**
  String get sensorPreferInternalSubtitle;

  /// No description provided for @sensorNoInternalBarometer.
  ///
  /// In en, this message translates to:
  /// **'No built-in barometer detected on this device'**
  String get sensorNoInternalBarometer;

  /// No description provided for @sensorInternalSection.
  ///
  /// In en, this message translates to:
  /// **'Internal sensor'**
  String get sensorInternalSection;

  /// No description provided for @sensorStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get sensorStatus;

  /// No description provided for @sensorBarometerNotDetected.
  ///
  /// In en, this message translates to:
  /// **'No barometer detected'**
  String get sensorBarometerNotDetected;

  /// No description provided for @sensorBarometerConnected.
  ///
  /// In en, this message translates to:
  /// **'Barometer connected'**
  String get sensorBarometerConnected;

  /// No description provided for @sensorBarometerNotPreferred.
  ///
  /// In en, this message translates to:
  /// **'Barometer detected (not preferred)'**
  String get sensorBarometerNotPreferred;

  /// No description provided for @sensorConnection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get sensorConnection;

  /// No description provided for @sensorBluetoothState.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth: {state}'**
  String sensorBluetoothState(String state);

  /// No description provided for @sensorLiveDataFields.
  ///
  /// In en, this message translates to:
  /// **'Live data fields'**
  String get sensorLiveDataFields;

  /// No description provided for @sensorNearbyDevices.
  ///
  /// In en, this message translates to:
  /// **'Nearby devices'**
  String get sensorNearbyDevices;

  /// No description provided for @sensorFieldAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get sensorFieldAltitude;

  /// No description provided for @sensorFieldVerticalSpeed.
  ///
  /// In en, this message translates to:
  /// **'Vertical speed'**
  String get sensorFieldVerticalSpeed;

  /// No description provided for @sensorFieldPressure.
  ///
  /// In en, this message translates to:
  /// **'Pressure'**
  String get sensorFieldPressure;

  /// No description provided for @sensorFieldTemperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get sensorFieldTemperature;

  /// No description provided for @sensorFieldHeartRate.
  ///
  /// In en, this message translates to:
  /// **'Heart rate'**
  String get sensorFieldHeartRate;

  /// No description provided for @sensorFieldBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get sensorFieldBattery;

  /// No description provided for @sensorFieldQnh.
  ///
  /// In en, this message translates to:
  /// **'QNH (reference)'**
  String get sensorFieldQnh;

  /// No description provided for @sensorCalibrate.
  ///
  /// In en, this message translates to:
  /// **'Calibrate'**
  String get sensorCalibrate;

  /// No description provided for @sensorCalibrationReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get sensorCalibrationReset;

  /// No description provided for @sensorCalibrationStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard reference (1013.25 hPa)'**
  String get sensorCalibrationStandard;

  /// No description provided for @sensorCalibrationCalibrated.
  ///
  /// In en, this message translates to:
  /// **'Calibrated to a known altitude'**
  String get sensorCalibrationCalibrated;

  /// No description provided for @sensorCalibrateTitle.
  ///
  /// In en, this message translates to:
  /// **'Calibrate altitude'**
  String get sensorCalibrateTitle;

  /// No description provided for @sensorCalibrateDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter the sea-level pressure (QNH) or the current altitude — the other value is calculated from the live pressure.'**
  String get sensorCalibrateDescription;

  /// No description provided for @sensorCalibrateLivePressure.
  ///
  /// In en, this message translates to:
  /// **'Live pressure {pressure} hPa'**
  String sensorCalibrateLivePressure(String pressure);

  /// No description provided for @sensorCalibrateAltitudeLabel.
  ///
  /// In en, this message translates to:
  /// **'Current altitude'**
  String get sensorCalibrateAltitudeLabel;

  /// No description provided for @sensorCalibrateInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid altitude'**
  String get sensorCalibrateInvalid;

  /// No description provided for @sensorCalibrateFailed.
  ///
  /// In en, this message translates to:
  /// **'Calibration failed — no barometer reading or value out of range'**
  String get sensorCalibrateFailed;

  /// No description provided for @sensorExtCalibrationSection.
  ///
  /// In en, this message translates to:
  /// **'External sensor altitude'**
  String get sensorExtCalibrationSection;

  /// No description provided for @sensorExtCalibrationCurrent.
  ///
  /// In en, this message translates to:
  /// **'Calibrated altitude'**
  String get sensorExtCalibrationCurrent;

  /// No description provided for @sensorFieldAltitudeOffset.
  ///
  /// In en, this message translates to:
  /// **'Altitude offset'**
  String get sensorFieldAltitudeOffset;

  /// No description provided for @sensorExtCalibrationNone.
  ///
  /// In en, this message translates to:
  /// **'No offset applied (raw sensor altitude)'**
  String get sensorExtCalibrationNone;

  /// No description provided for @sensorExtCalibrationApplied.
  ///
  /// In en, this message translates to:
  /// **'Calibrated to a known altitude'**
  String get sensorExtCalibrationApplied;

  /// No description provided for @sensorNoDeviceSelected.
  ///
  /// In en, this message translates to:
  /// **'No device selected'**
  String get sensorNoDeviceSelected;

  /// No description provided for @sensorDevice.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get sensorDevice;

  /// No description provided for @sensorConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get sensorConnected;

  /// No description provided for @sensorConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get sensorConnecting;

  /// No description provided for @sensorDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get sensorDisconnected;

  /// No description provided for @sensorConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get sensorConnect;

  /// No description provided for @sensorDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get sensorDisconnect;

  /// No description provided for @sensorForget.
  ///
  /// In en, this message translates to:
  /// **'Forget'**
  String get sensorForget;

  /// No description provided for @sensorScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get sensorScan;

  /// No description provided for @sensorStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get sensorStop;

  /// No description provided for @sensorDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get sensorDevices;

  /// No description provided for @sensorTapScan.
  ///
  /// In en, this message translates to:
  /// **'Tap Scan'**
  String get sensorTapScan;

  /// No description provided for @sensorEnableFirst.
  ///
  /// In en, this message translates to:
  /// **'Enable first'**
  String get sensorEnableFirst;

  /// No description provided for @sensorUnknownDevice.
  ///
  /// In en, this message translates to:
  /// **'(unknown)'**
  String get sensorUnknownDevice;

  /// No description provided for @sensorRssiDbm.
  ///
  /// In en, this message translates to:
  /// **'{rssi} dBm'**
  String sensorRssiDbm(int rssi);

  /// No description provided for @sensorUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth sensors are only available on iOS and Android.'**
  String get sensorUnsupported;

  /// No description provided for @altitudeAnnouncementTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice announcements'**
  String get altitudeAnnouncementTitle;

  /// No description provided for @altitudeAnnouncementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Safety, navigation, task, timed and chat alerts'**
  String get altitudeAnnouncementSubtitle;

  /// No description provided for @altitudeAnnouncementDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose which flight events are spoken. Every announcement text can be customized and previewed.'**
  String get altitudeAnnouncementDescription;

  /// No description provided for @altitudeAnnouncementVoiceEnabled.
  ///
  /// In en, this message translates to:
  /// **'Voice announcements'**
  String get altitudeAnnouncementVoiceEnabled;

  /// No description provided for @altitudeAnnouncementVoiceEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Turn all automatic voice announcements on or off.'**
  String get altitudeAnnouncementVoiceEnabledDescription;

  /// No description provided for @bleSensorAnnouncementEnabled.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth sensor connection announcements'**
  String get bleSensorAnnouncementEnabled;

  /// No description provided for @bleSensorAnnouncementEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Speak when a Bluetooth sensor connects or disconnects.'**
  String get bleSensorAnnouncementEnabledDescription;

  /// No description provided for @bleSensorAnnouncementTextDescription.
  ///
  /// In en, this message translates to:
  /// **'Customize the spoken phrase in the currently selected language.'**
  String get bleSensorAnnouncementTextDescription;

  /// No description provided for @altitudeAnnouncementSectionVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get altitudeAnnouncementSectionVoice;

  /// No description provided for @altitudeAnnouncementSectionEvent.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get altitudeAnnouncementSectionEvent;

  /// No description provided for @altitudeAnnouncementSectionGlide.
  ///
  /// In en, this message translates to:
  /// **'Glide dead zone'**
  String get altitudeAnnouncementSectionGlide;

  /// No description provided for @altitudeAnnouncementSectionRecord.
  ///
  /// In en, this message translates to:
  /// **'Altitude record'**
  String get altitudeAnnouncementSectionRecord;

  /// No description provided for @altitudeAnnouncementSectionCustomRules.
  ///
  /// In en, this message translates to:
  /// **'Data-triggered announcements'**
  String get altitudeAnnouncementSectionCustomRules;

  /// No description provided for @altitudeAnnouncementCustomRulesDescription.
  ///
  /// In en, this message translates to:
  /// **'During flight, speak custom text when a live value crosses a threshold or enters a range. Each rule can repeat at its own interval.'**
  String get altitudeAnnouncementCustomRulesDescription;

  /// No description provided for @altitudeAnnouncementCustomRuleAdd.
  ///
  /// In en, this message translates to:
  /// **'Add condition'**
  String get altitudeAnnouncementCustomRuleAdd;

  /// No description provided for @altitudeAnnouncementCustomRuleLimit.
  ///
  /// In en, this message translates to:
  /// **'You can configure up to 20 conditions.'**
  String get altitudeAnnouncementCustomRuleLimit;

  /// No description provided for @altitudeAnnouncementCustomRuleEmpty.
  ///
  /// In en, this message translates to:
  /// **'No custom conditions yet.'**
  String get altitudeAnnouncementCustomRuleEmpty;

  /// No description provided for @altitudeAnnouncementCustomRuleTitle.
  ///
  /// In en, this message translates to:
  /// **'Announcement condition'**
  String get altitudeAnnouncementCustomRuleTitle;

  /// No description provided for @altitudeAnnouncementCustomMetric.
  ///
  /// In en, this message translates to:
  /// **'Data value'**
  String get altitudeAnnouncementCustomMetric;

  /// No description provided for @altitudeAnnouncementCustomCondition.
  ///
  /// In en, this message translates to:
  /// **'Judgment'**
  String get altitudeAnnouncementCustomCondition;

  /// No description provided for @altitudeAnnouncementConditionGreater.
  ///
  /// In en, this message translates to:
  /// **'Greater than (>)'**
  String get altitudeAnnouncementConditionGreater;

  /// No description provided for @altitudeAnnouncementConditionLess.
  ///
  /// In en, this message translates to:
  /// **'Less than (<)'**
  String get altitudeAnnouncementConditionLess;

  /// No description provided for @altitudeAnnouncementConditionRange.
  ///
  /// In en, this message translates to:
  /// **'Within range'**
  String get altitudeAnnouncementConditionRange;

  /// No description provided for @altitudeAnnouncementCustomThreshold.
  ///
  /// In en, this message translates to:
  /// **'Threshold'**
  String get altitudeAnnouncementCustomThreshold;

  /// No description provided for @altitudeAnnouncementCustomLower.
  ///
  /// In en, this message translates to:
  /// **'Minimum'**
  String get altitudeAnnouncementCustomLower;

  /// No description provided for @altitudeAnnouncementCustomUpper.
  ///
  /// In en, this message translates to:
  /// **'Maximum'**
  String get altitudeAnnouncementCustomUpper;

  /// No description provided for @altitudeAnnouncementCustomRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat while condition remains true'**
  String get altitudeAnnouncementCustomRepeat;

  /// No description provided for @altitudeAnnouncementCustomRepeatInterval.
  ///
  /// In en, this message translates to:
  /// **'Repeat every {seconds} s'**
  String altitudeAnnouncementCustomRepeatInterval(String seconds);

  /// No description provided for @altitudeAnnouncementCustomContent.
  ///
  /// In en, this message translates to:
  /// **'Spoken content template'**
  String get altitudeAnnouncementCustomContent;

  /// No description provided for @altitudeAnnouncementCustomContentRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the text to speak.'**
  String get altitudeAnnouncementCustomContentRequired;

  /// No description provided for @altitudeAnnouncementCustomTemplateDescription.
  ///
  /// In en, this message translates to:
  /// **'Type the announcement and add live flight values using the tokens below. The preview uses sample values.'**
  String get altitudeAnnouncementCustomTemplateDescription;

  /// No description provided for @altitudeAnnouncementCustomDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete condition'**
  String get altitudeAnnouncementCustomDelete;

  /// No description provided for @altitudeAnnouncementMetricAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get altitudeAnnouncementMetricAltitude;

  /// No description provided for @altitudeAnnouncementMetricVerticalSpeed.
  ///
  /// In en, this message translates to:
  /// **'Vertical speed'**
  String get altitudeAnnouncementMetricVerticalSpeed;

  /// No description provided for @altitudeAnnouncementMetricGroundSpeed.
  ///
  /// In en, this message translates to:
  /// **'Ground speed'**
  String get altitudeAnnouncementMetricGroundSpeed;

  /// No description provided for @altitudeAnnouncementMetricWindSpeed.
  ///
  /// In en, this message translates to:
  /// **'Wind speed'**
  String get altitudeAnnouncementMetricWindSpeed;

  /// No description provided for @altitudeAnnouncementMetricTemperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get altitudeAnnouncementMetricTemperature;

  /// No description provided for @altitudeAnnouncementMetricPressure.
  ///
  /// In en, this message translates to:
  /// **'Pressure'**
  String get altitudeAnnouncementMetricPressure;

  /// No description provided for @altitudeAnnouncementMetricBattery.
  ///
  /// In en, this message translates to:
  /// **'Sensor battery'**
  String get altitudeAnnouncementMetricBattery;

  /// No description provided for @altitudeAnnouncementMetricHeartRate.
  ///
  /// In en, this message translates to:
  /// **'Heart rate'**
  String get altitudeAnnouncementMetricHeartRate;

  /// No description provided for @altitudeAnnouncementMetricHeading.
  ///
  /// In en, this message translates to:
  /// **'Heading'**
  String get altitudeAnnouncementMetricHeading;

  /// No description provided for @altitudeAnnouncementTakeoffLandingEnabled.
  ///
  /// In en, this message translates to:
  /// **'Takeoff & landing announcements'**
  String get altitudeAnnouncementTakeoffLandingEnabled;

  /// No description provided for @altitudeAnnouncementTakeoffLandingDescription.
  ///
  /// In en, this message translates to:
  /// **'Plays a notification ding, then speaks when a flight starts or ends. With automatic takeoff/landing detection on, a takeoff that merges into the previous flight record announces \"continue flight\" instead.'**
  String get altitudeAnnouncementTakeoffLandingDescription;

  /// No description provided for @altitudeAnnouncementAutoDetectOff.
  ///
  /// In en, this message translates to:
  /// **'Automatic takeoff/landing detection is off, so \"continue flight\" is never announced.'**
  String get altitudeAnnouncementAutoDetectOff;

  /// No description provided for @altitudeAnnouncementEventTakeoff.
  ///
  /// In en, this message translates to:
  /// **'Takeoff'**
  String get altitudeAnnouncementEventTakeoff;

  /// No description provided for @altitudeAnnouncementEventContinueFlight.
  ///
  /// In en, this message translates to:
  /// **'Continue flight'**
  String get altitudeAnnouncementEventContinueFlight;

  /// No description provided for @altitudeAnnouncementEventLanding.
  ///
  /// In en, this message translates to:
  /// **'Landing'**
  String get altitudeAnnouncementEventLanding;

  /// No description provided for @altitudeAnnouncementEventGlide.
  ///
  /// In en, this message translates to:
  /// **'Dead zone'**
  String get altitudeAnnouncementEventGlide;

  /// No description provided for @altitudeAnnouncementEventAltitudeRecord.
  ///
  /// In en, this message translates to:
  /// **'New altitude record'**
  String get altitudeAnnouncementEventAltitudeRecord;

  /// No description provided for @altitudeAnnouncementGlideEnabled.
  ///
  /// In en, this message translates to:
  /// **'Dead-zone announcement'**
  String get altitudeAnnouncementGlideEnabled;

  /// No description provided for @altitudeAnnouncementGlideDescription.
  ///
  /// In en, this message translates to:
  /// **'The vario stays silent while the vertical speed is in the dead zone. During a flight this speaks after the vertical speed has stayed in the zone for the set delay, then at most once per interval while it stays there.'**
  String get altitudeAnnouncementGlideDescription;

  /// No description provided for @altitudeAnnouncementGlideRange.
  ///
  /// In en, this message translates to:
  /// **'Dead zone: {minimum} to {maximum} m/s'**
  String altitudeAnnouncementGlideRange(String minimum, String maximum);

  /// No description provided for @altitudeAnnouncementGlideUseVarioThresholds.
  ///
  /// In en, this message translates to:
  /// **'Use vario sound thresholds'**
  String get altitudeAnnouncementGlideUseVarioThresholds;

  /// No description provided for @altitudeAnnouncementGlideVarioThresholds.
  ///
  /// In en, this message translates to:
  /// **'Vario deadband: sink {sink} to lift {lift} m/s'**
  String altitudeAnnouncementGlideVarioThresholds(String sink, String lift);

  /// No description provided for @altitudeAnnouncementGlideDelay.
  ///
  /// In en, this message translates to:
  /// **'Announce after {seconds} s in the zone'**
  String altitudeAnnouncementGlideDelay(String seconds);

  /// No description provided for @altitudeAnnouncementGlideRepeat.
  ///
  /// In en, this message translates to:
  /// **'At most one announcement every {seconds} s'**
  String altitudeAnnouncementGlideRepeat(String seconds);

  /// No description provided for @altitudeAnnouncementRecordEnabled.
  ///
  /// In en, this message translates to:
  /// **'New altitude record announcement'**
  String get altitudeAnnouncementRecordEnabled;

  /// No description provided for @altitudeAnnouncementRecordDescription.
  ///
  /// In en, this message translates to:
  /// **'During a flight this speaks immediately when the altitude exceeds the highest altitude recorded so far. While records keep being broken, announcements are spaced by at least the interval below.'**
  String get altitudeAnnouncementRecordDescription;

  /// No description provided for @altitudeAnnouncementRecordInterval.
  ///
  /// In en, this message translates to:
  /// **'Minimum interval between announcements: {seconds} s'**
  String altitudeAnnouncementRecordInterval(String seconds);

  /// No description provided for @altitudeAnnouncementRecordScopeFlight.
  ///
  /// In en, this message translates to:
  /// **'This flight'**
  String get altitudeAnnouncementRecordScopeFlight;

  /// No description provided for @altitudeAnnouncementRecordScopeAll.
  ///
  /// In en, this message translates to:
  /// **'All flights'**
  String get altitudeAnnouncementRecordScopeAll;

  /// No description provided for @altitudeAnnouncementCustomize.
  ///
  /// In en, this message translates to:
  /// **'Customize text'**
  String get altitudeAnnouncementCustomize;

  /// No description provided for @altitudeAnnouncementPlaceholderAgl.
  ///
  /// In en, this message translates to:
  /// **'Height above ground'**
  String get altitudeAnnouncementPlaceholderAgl;

  /// No description provided for @altitudeAnnouncementPlaceholderTakeoffHeight.
  ///
  /// In en, this message translates to:
  /// **'Height above takeoff'**
  String get altitudeAnnouncementPlaceholderTakeoffHeight;

  /// No description provided for @altitudeAnnouncementPlaceholderMaxAltitude.
  ///
  /// In en, this message translates to:
  /// **'Max altitude'**
  String get altitudeAnnouncementPlaceholderMaxAltitude;

  /// No description provided for @altitudeAnnouncementPlaceholderGlideRatio.
  ///
  /// In en, this message translates to:
  /// **'Glide ratio'**
  String get altitudeAnnouncementPlaceholderGlideRatio;

  /// No description provided for @altitudeAnnouncementPlaceholderWindSpeed.
  ///
  /// In en, this message translates to:
  /// **'Wind speed'**
  String get altitudeAnnouncementPlaceholderWindSpeed;

  /// No description provided for @altitudeAnnouncementPlaceholderFlightTime.
  ///
  /// In en, this message translates to:
  /// **'Flight time'**
  String get altitudeAnnouncementPlaceholderFlightTime;

  /// No description provided for @altitudeAnnouncementPlaceholderDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance flown'**
  String get altitudeAnnouncementPlaceholderDistance;

  /// No description provided for @altitudeAnnouncementPlaceholderDistanceUnit.
  ///
  /// In en, this message translates to:
  /// **'Distance unit'**
  String get altitudeAnnouncementPlaceholderDistanceUnit;

  /// No description provided for @altitudeAnnouncementPlaceholderTime.
  ///
  /// In en, this message translates to:
  /// **'Clock time'**
  String get altitudeAnnouncementPlaceholderTime;

  /// No description provided for @altitudeAnnouncementTest.
  ///
  /// In en, this message translates to:
  /// **'Test announcement'**
  String get altitudeAnnouncementTest;

  /// No description provided for @altitudeAnnouncementTestSuccess.
  ///
  /// In en, this message translates to:
  /// **'Voice announcement is working.'**
  String get altitudeAnnouncementTestSuccess;

  /// No description provided for @altitudeAnnouncementUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No text-to-speech voice is available. Install or enable a speech engine with an English or Chinese voice in the system settings, check the media volume, then test again.'**
  String get altitudeAnnouncementUnavailable;

  /// No description provided for @altitudeAnnouncementTemplate.
  ///
  /// In en, this message translates to:
  /// **'Announcement text'**
  String get altitudeAnnouncementTemplate;

  /// No description provided for @altitudeAnnouncementTemplateDescription.
  ///
  /// In en, this message translates to:
  /// **'Write what should be spoken and tap a value to insert it. Text containing Chinese is spoken with a Chinese voice, other text with an English voice. Leave empty to use the default.'**
  String get altitudeAnnouncementTemplateDescription;

  /// No description provided for @altitudeAnnouncementTemplateReset.
  ///
  /// In en, this message translates to:
  /// **'Restore default'**
  String get altitudeAnnouncementTemplateReset;

  /// No description provided for @altitudeAnnouncementTemplatePreview.
  ///
  /// In en, this message translates to:
  /// **'Preview: {text}'**
  String altitudeAnnouncementTemplatePreview(String text);

  /// No description provided for @altitudeAnnouncementPlaceholderAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get altitudeAnnouncementPlaceholderAltitude;

  /// No description provided for @altitudeAnnouncementPlaceholderAltitudeUnit.
  ///
  /// In en, this message translates to:
  /// **'Altitude unit'**
  String get altitudeAnnouncementPlaceholderAltitudeUnit;

  /// No description provided for @altitudeAnnouncementPlaceholderClimb.
  ///
  /// In en, this message translates to:
  /// **'Climb rate'**
  String get altitudeAnnouncementPlaceholderClimb;

  /// No description provided for @altitudeAnnouncementPlaceholderClimbUnit.
  ///
  /// In en, this message translates to:
  /// **'Climb unit'**
  String get altitudeAnnouncementPlaceholderClimbUnit;

  /// No description provided for @altitudeAnnouncementPlaceholderGroundSpeed.
  ///
  /// In en, this message translates to:
  /// **'Ground speed'**
  String get altitudeAnnouncementPlaceholderGroundSpeed;

  /// No description provided for @altitudeAnnouncementPlaceholderSpeedUnit.
  ///
  /// In en, this message translates to:
  /// **'Speed unit'**
  String get altitudeAnnouncementPlaceholderSpeedUnit;

  /// No description provided for @altitudeAnnouncementDuckVario.
  ///
  /// In en, this message translates to:
  /// **'Lower vario sound while speaking'**
  String get altitudeAnnouncementDuckVario;

  /// No description provided for @altitudeAnnouncementSpeechRate.
  ///
  /// In en, this message translates to:
  /// **'Speaking speed: {rate}×'**
  String altitudeAnnouncementSpeechRate(String rate);

  /// No description provided for @altitudeAnnouncementSpeechRateNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get altitudeAnnouncementSpeechRateNormal;

  /// No description provided for @altitudeAnnouncementVolume.
  ///
  /// In en, this message translates to:
  /// **'Voice volume: {percent}%'**
  String altitudeAnnouncementVolume(String percent);

  /// No description provided for @altitudeAnnouncementDuckVarioDescription.
  ///
  /// In en, this message translates to:
  /// **'Turns the vario tone down during announcements so the voice can be heard over a loud vario.'**
  String get altitudeAnnouncementDuckVarioDescription;

  /// No description provided for @altitudeAnnouncementDuckLevel.
  ///
  /// In en, this message translates to:
  /// **'Vario volume while speaking: {percent}%'**
  String altitudeAnnouncementDuckLevel(String percent);

  /// No description provided for @altitudeAnnouncementSectionSafety.
  ///
  /// In en, this message translates to:
  /// **'Safety & status'**
  String get altitudeAnnouncementSectionSafety;

  /// No description provided for @altitudeAnnouncementSectionNavigation.
  ///
  /// In en, this message translates to:
  /// **'Navigation & tasks'**
  String get altitudeAnnouncementSectionNavigation;

  /// No description provided for @altitudeAnnouncementSectionTimed.
  ///
  /// In en, this message translates to:
  /// **'Timed reminders'**
  String get altitudeAnnouncementSectionTimed;

  /// No description provided for @altitudeAnnouncementSectionChatThermal.
  ///
  /// In en, this message translates to:
  /// **'Messages & thermals'**
  String get altitudeAnnouncementSectionChatThermal;

  /// No description provided for @altitudeAnnouncementPhoneBatteryEnabled.
  ///
  /// In en, this message translates to:
  /// **'Device battery announcements'**
  String get altitudeAnnouncementPhoneBatteryEnabled;

  /// No description provided for @altitudeAnnouncementPhoneBatteryEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Speak when the phone battery is low or critical.'**
  String get altitudeAnnouncementPhoneBatteryEnabledDescription;

  /// No description provided for @altitudeAnnouncementSensorBatteryEnabled.
  ///
  /// In en, this message translates to:
  /// **'Sensor battery announcements'**
  String get altitudeAnnouncementSensorBatteryEnabled;

  /// No description provided for @altitudeAnnouncementSensorBatteryEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Speak when a paired sensor battery falls below the threshold.'**
  String get altitudeAnnouncementSensorBatteryEnabledDescription;

  /// No description provided for @altitudeAnnouncementSensorBatteryThreshold.
  ///
  /// In en, this message translates to:
  /// **'Sensor battery threshold: {percent}%'**
  String altitudeAnnouncementSensorBatteryThreshold(String percent);

  /// No description provided for @altitudeAnnouncementGpsEnabled.
  ///
  /// In en, this message translates to:
  /// **'GPS status announcements'**
  String get altitudeAnnouncementGpsEnabled;

  /// No description provided for @altitudeAnnouncementGpsEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Speak when GPS is lost or restored during a flight.'**
  String get altitudeAnnouncementGpsEnabledDescription;

  /// No description provided for @altitudeAnnouncementLowAglEnabled.
  ///
  /// In en, this message translates to:
  /// **'Low altitude warning'**
  String get altitudeAnnouncementLowAglEnabled;

  /// No description provided for @altitudeAnnouncementLowAglEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Speak when height above ground falls below the threshold.'**
  String get altitudeAnnouncementLowAglEnabledDescription;

  /// No description provided for @altitudeAnnouncementLowAglThreshold.
  ///
  /// In en, this message translates to:
  /// **'Low altitude threshold: {altitude} m'**
  String altitudeAnnouncementLowAglThreshold(String altitude);

  /// No description provided for @altitudeAnnouncementStrongSinkEnabled.
  ///
  /// In en, this message translates to:
  /// **'Strong sink warning'**
  String get altitudeAnnouncementStrongSinkEnabled;

  /// No description provided for @altitudeAnnouncementStrongSinkEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Speak when the sink rate exceeds the threshold.'**
  String get altitudeAnnouncementStrongSinkEnabledDescription;

  /// No description provided for @altitudeAnnouncementStrongSinkThreshold.
  ///
  /// In en, this message translates to:
  /// **'Strong sink threshold: {threshold} m/s'**
  String altitudeAnnouncementStrongSinkThreshold(String threshold);

  /// No description provided for @altitudeAnnouncementLandingPointEnabled.
  ///
  /// In en, this message translates to:
  /// **'Landing point announcements'**
  String get altitudeAnnouncementLandingPointEnabled;

  /// No description provided for @altitudeAnnouncementLandingPointEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Speak when approaching or reaching the default or nearest landing point.'**
  String get altitudeAnnouncementLandingPointEnabledDescription;

  /// No description provided for @altitudeAnnouncementLandingPointDistance.
  ///
  /// In en, this message translates to:
  /// **'Approach distance: {distance} m'**
  String altitudeAnnouncementLandingPointDistance(String distance);

  /// No description provided for @altitudeAnnouncementTaskEnabled.
  ///
  /// In en, this message translates to:
  /// **'Task turnpoint announcements'**
  String get altitudeAnnouncementTaskEnabled;

  /// No description provided for @altitudeAnnouncementTaskEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Speak the next turnpoint, turnpoint reached and task completion.'**
  String get altitudeAnnouncementTaskEnabledDescription;

  /// No description provided for @altitudeAnnouncementTakeoffDistanceEnabled.
  ///
  /// In en, this message translates to:
  /// **'Takeoff distance reminder'**
  String get altitudeAnnouncementTakeoffDistanceEnabled;

  /// No description provided for @altitudeAnnouncementTakeoffDistanceEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Speak when the distance from takeoff exceeds the threshold.'**
  String get altitudeAnnouncementTakeoffDistanceEnabledDescription;

  /// No description provided for @altitudeAnnouncementTakeoffDistanceThreshold.
  ///
  /// In en, this message translates to:
  /// **'Distance from takeoff threshold: {distance} m'**
  String altitudeAnnouncementTakeoffDistanceThreshold(String distance);

  /// No description provided for @altitudeAnnouncementPeriodicSummaryEnabled.
  ///
  /// In en, this message translates to:
  /// **'Periodic summary announcement'**
  String get altitudeAnnouncementPeriodicSummaryEnabled;

  /// No description provided for @altitudeAnnouncementPeriodicSummaryEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Speak flight time, altitude, height above ground and speed at a fixed interval.'**
  String get altitudeAnnouncementPeriodicSummaryEnabledDescription;

  /// No description provided for @altitudeAnnouncementPeriodicSummaryInterval.
  ///
  /// In en, this message translates to:
  /// **'Summary interval: {minutes} min'**
  String altitudeAnnouncementPeriodicSummaryInterval(String minutes);

  /// No description provided for @altitudeAnnouncementMilestoneEnabled.
  ///
  /// In en, this message translates to:
  /// **'Milestone announcements'**
  String get altitudeAnnouncementMilestoneEnabled;

  /// No description provided for @altitudeAnnouncementMilestoneEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Speak every 30 minutes of flight time or 10 km flown.'**
  String get altitudeAnnouncementMilestoneEnabledDescription;

  /// No description provided for @altitudeAnnouncementSunsetReminderEnabled.
  ///
  /// In en, this message translates to:
  /// **'Sunset reminder announcement'**
  String get altitudeAnnouncementSunsetReminderEnabled;

  /// No description provided for @altitudeAnnouncementSunsetReminderEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Remind 30 and 15 minutes before sunset.'**
  String get altitudeAnnouncementSunsetReminderEnabledDescription;

  /// No description provided for @altitudeAnnouncementChatEnabled.
  ///
  /// In en, this message translates to:
  /// **'Chat message announcements'**
  String get altitudeAnnouncementChatEnabled;

  /// No description provided for @altitudeAnnouncementChatEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Speak the sender and content of incoming chat messages.'**
  String get altitudeAnnouncementChatEnabledDescription;

  /// No description provided for @altitudeAnnouncementChatDirectOnly.
  ///
  /// In en, this message translates to:
  /// **'Direct messages only'**
  String get altitudeAnnouncementChatDirectOnly;

  /// No description provided for @altitudeAnnouncementChatDirectOnlyDescription.
  ///
  /// In en, this message translates to:
  /// **'When off, public and channel messages are also spoken.'**
  String get altitudeAnnouncementChatDirectOnlyDescription;

  /// No description provided for @altitudeAnnouncementThermalEnabled.
  ///
  /// In en, this message translates to:
  /// **'Thermal announcements'**
  String get altitudeAnnouncementThermalEnabled;

  /// No description provided for @altitudeAnnouncementThermalEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Speak the average climb when a thermal is detected.'**
  String get altitudeAnnouncementThermalEnabledDescription;

  /// No description provided for @altitudeAnnouncementEventPhoneBatteryLow.
  ///
  /// In en, this message translates to:
  /// **'Device battery low'**
  String get altitudeAnnouncementEventPhoneBatteryLow;

  /// No description provided for @altitudeAnnouncementEventPhoneBatteryCritical.
  ///
  /// In en, this message translates to:
  /// **'Device battery critical'**
  String get altitudeAnnouncementEventPhoneBatteryCritical;

  /// No description provided for @altitudeAnnouncementEventSensorBatteryLow.
  ///
  /// In en, this message translates to:
  /// **'Sensor battery low'**
  String get altitudeAnnouncementEventSensorBatteryLow;

  /// No description provided for @altitudeAnnouncementEventGpsLost.
  ///
  /// In en, this message translates to:
  /// **'GPS signal lost'**
  String get altitudeAnnouncementEventGpsLost;

  /// No description provided for @altitudeAnnouncementEventGpsRestored.
  ///
  /// In en, this message translates to:
  /// **'GPS signal restored'**
  String get altitudeAnnouncementEventGpsRestored;

  /// No description provided for @altitudeAnnouncementEventLowAgl.
  ///
  /// In en, this message translates to:
  /// **'Low altitude'**
  String get altitudeAnnouncementEventLowAgl;

  /// No description provided for @altitudeAnnouncementEventStrongSink.
  ///
  /// In en, this message translates to:
  /// **'Strong sink'**
  String get altitudeAnnouncementEventStrongSink;

  /// No description provided for @altitudeAnnouncementEventLandingPointApproach.
  ///
  /// In en, this message translates to:
  /// **'Approaching landing point'**
  String get altitudeAnnouncementEventLandingPointApproach;

  /// No description provided for @altitudeAnnouncementEventLandingPointReached.
  ///
  /// In en, this message translates to:
  /// **'Landing point reached'**
  String get altitudeAnnouncementEventLandingPointReached;

  /// No description provided for @altitudeAnnouncementEventTaskNextTurnpoint.
  ///
  /// In en, this message translates to:
  /// **'Next turnpoint'**
  String get altitudeAnnouncementEventTaskNextTurnpoint;

  /// No description provided for @altitudeAnnouncementEventTaskTurnpointReached.
  ///
  /// In en, this message translates to:
  /// **'Turnpoint reached'**
  String get altitudeAnnouncementEventTaskTurnpointReached;

  /// No description provided for @altitudeAnnouncementEventTaskFinished.
  ///
  /// In en, this message translates to:
  /// **'Task complete'**
  String get altitudeAnnouncementEventTaskFinished;

  /// No description provided for @altitudeAnnouncementEventTakeoffPointFar.
  ///
  /// In en, this message translates to:
  /// **'Distance from takeoff'**
  String get altitudeAnnouncementEventTakeoffPointFar;

  /// No description provided for @altitudeAnnouncementEventPeriodicSummary.
  ///
  /// In en, this message translates to:
  /// **'Periodic summary'**
  String get altitudeAnnouncementEventPeriodicSummary;

  /// No description provided for @altitudeAnnouncementEventFlightTimeMilestone.
  ///
  /// In en, this message translates to:
  /// **'Flight time milestone'**
  String get altitudeAnnouncementEventFlightTimeMilestone;

  /// No description provided for @altitudeAnnouncementEventDistanceMilestone.
  ///
  /// In en, this message translates to:
  /// **'Distance milestone'**
  String get altitudeAnnouncementEventDistanceMilestone;

  /// No description provided for @altitudeAnnouncementEventSunsetReminder.
  ///
  /// In en, this message translates to:
  /// **'Sunset reminder'**
  String get altitudeAnnouncementEventSunsetReminder;

  /// No description provided for @altitudeAnnouncementEventChatMessage.
  ///
  /// In en, this message translates to:
  /// **'Chat message'**
  String get altitudeAnnouncementEventChatMessage;

  /// No description provided for @altitudeAnnouncementEventThermalDetected.
  ///
  /// In en, this message translates to:
  /// **'Thermal detected'**
  String get altitudeAnnouncementEventThermalDetected;

  /// No description provided for @altitudeAnnouncementPlaceholderBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get altitudeAnnouncementPlaceholderBattery;

  /// No description provided for @altitudeAnnouncementPlaceholderSatellites.
  ///
  /// In en, this message translates to:
  /// **'Satellites'**
  String get altitudeAnnouncementPlaceholderSatellites;

  /// No description provided for @altitudeAnnouncementPlaceholderGpsAccuracy.
  ///
  /// In en, this message translates to:
  /// **'GPS accuracy'**
  String get altitudeAnnouncementPlaceholderGpsAccuracy;

  /// No description provided for @altitudeAnnouncementPlaceholderHeading.
  ///
  /// In en, this message translates to:
  /// **'Heading'**
  String get altitudeAnnouncementPlaceholderHeading;

  /// No description provided for @altitudeAnnouncementPlaceholderWindDirection.
  ///
  /// In en, this message translates to:
  /// **'Wind direction'**
  String get altitudeAnnouncementPlaceholderWindDirection;

  /// No description provided for @altitudeAnnouncementPlaceholderTakeoffDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance from takeoff'**
  String get altitudeAnnouncementPlaceholderTakeoffDistance;

  /// No description provided for @altitudeAnnouncementPlaceholderLandingName.
  ///
  /// In en, this message translates to:
  /// **'Landing point name'**
  String get altitudeAnnouncementPlaceholderLandingName;

  /// No description provided for @altitudeAnnouncementPlaceholderLandingDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance to landing point'**
  String get altitudeAnnouncementPlaceholderLandingDistance;

  /// No description provided for @altitudeAnnouncementPlaceholderArrivalHeight.
  ///
  /// In en, this message translates to:
  /// **'Height above landing point'**
  String get altitudeAnnouncementPlaceholderArrivalHeight;

  /// No description provided for @altitudeAnnouncementPlaceholderRequiredGlideRatio.
  ///
  /// In en, this message translates to:
  /// **'Required glide ratio'**
  String get altitudeAnnouncementPlaceholderRequiredGlideRatio;

  /// No description provided for @altitudeAnnouncementPlaceholderLandingEta.
  ///
  /// In en, this message translates to:
  /// **'ETA to landing point'**
  String get altitudeAnnouncementPlaceholderLandingEta;

  /// No description provided for @altitudeAnnouncementPlaceholderTurnpointName.
  ///
  /// In en, this message translates to:
  /// **'Turnpoint name'**
  String get altitudeAnnouncementPlaceholderTurnpointName;

  /// No description provided for @altitudeAnnouncementPlaceholderNextTurnpointName.
  ///
  /// In en, this message translates to:
  /// **'Next turnpoint name'**
  String get altitudeAnnouncementPlaceholderNextTurnpointName;

  /// No description provided for @altitudeAnnouncementPlaceholderNextTurnpointDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance to next turnpoint'**
  String get altitudeAnnouncementPlaceholderNextTurnpointDistance;

  /// No description provided for @altitudeAnnouncementPlaceholderTaskRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining task distance'**
  String get altitudeAnnouncementPlaceholderTaskRemaining;

  /// No description provided for @altitudeAnnouncementPlaceholderTaskEta.
  ///
  /// In en, this message translates to:
  /// **'Task ETA'**
  String get altitudeAnnouncementPlaceholderTaskEta;

  /// No description provided for @altitudeAnnouncementPlaceholderSunsetMinutes.
  ///
  /// In en, this message translates to:
  /// **'Minutes to sunset'**
  String get altitudeAnnouncementPlaceholderSunsetMinutes;

  /// No description provided for @altitudeAnnouncementPlaceholderSender.
  ///
  /// In en, this message translates to:
  /// **'Sender'**
  String get altitudeAnnouncementPlaceholderSender;

  /// No description provided for @altitudeAnnouncementPlaceholderMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get altitudeAnnouncementPlaceholderMessage;

  /// No description provided for @altitudeAnnouncementMetricHeightAboveGround.
  ///
  /// In en, this message translates to:
  /// **'Height above ground'**
  String get altitudeAnnouncementMetricHeightAboveGround;

  /// No description provided for @altitudeAnnouncementMetricHeightAboveTakeoff.
  ///
  /// In en, this message translates to:
  /// **'Height above takeoff'**
  String get altitudeAnnouncementMetricHeightAboveTakeoff;

  /// No description provided for @altitudeAnnouncementMetricFlightTime.
  ///
  /// In en, this message translates to:
  /// **'Flight time'**
  String get altitudeAnnouncementMetricFlightTime;

  /// No description provided for @altitudeAnnouncementMetricFlightDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance flown'**
  String get altitudeAnnouncementMetricFlightDistance;

  /// No description provided for @altitudeAnnouncementMetricDistanceFromTakeoff.
  ///
  /// In en, this message translates to:
  /// **'Distance from takeoff'**
  String get altitudeAnnouncementMetricDistanceFromTakeoff;

  /// No description provided for @altitudeAnnouncementMetricDistanceToNextTurnpoint.
  ///
  /// In en, this message translates to:
  /// **'Distance to next turnpoint'**
  String get altitudeAnnouncementMetricDistanceToNextTurnpoint;

  /// No description provided for @altitudeAnnouncementMetricDistanceToLandingPoint.
  ///
  /// In en, this message translates to:
  /// **'Distance to landing point'**
  String get altitudeAnnouncementMetricDistanceToLandingPoint;

  /// No description provided for @altitudeAnnouncementMetricMinutesToSunset.
  ///
  /// In en, this message translates to:
  /// **'Minutes to sunset'**
  String get altitudeAnnouncementMetricMinutesToSunset;

  /// No description provided for @altitudeAnnouncementMetricSatellites.
  ///
  /// In en, this message translates to:
  /// **'Satellites'**
  String get altitudeAnnouncementMetricSatellites;

  /// No description provided for @altitudeAnnouncementMetricGpsAccuracy.
  ///
  /// In en, this message translates to:
  /// **'GPS accuracy'**
  String get altitudeAnnouncementMetricGpsAccuracy;

  /// No description provided for @altitudeAnnouncementMetricPhoneBattery.
  ///
  /// In en, this message translates to:
  /// **'Device battery'**
  String get altitudeAnnouncementMetricPhoneBattery;

  /// No description provided for @altitudeAnnouncementMetricWindDirection.
  ///
  /// In en, this message translates to:
  /// **'Wind direction'**
  String get altitudeAnnouncementMetricWindDirection;

  /// No description provided for @varioSoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Vario Sound Settings'**
  String get varioSoundTitle;

  /// No description provided for @varioSoundResetTooltip.
  ///
  /// In en, this message translates to:
  /// **'Reset to defaults'**
  String get varioSoundResetTooltip;

  /// No description provided for @varioSoundSectionProfile.
  ///
  /// In en, this message translates to:
  /// **'Vario sound profile'**
  String get varioSoundSectionProfile;

  /// No description provided for @varioSoundProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Vario sound profile'**
  String get varioSoundProfileTitle;

  /// No description provided for @varioSoundProfileXcTrack.
  ///
  /// In en, this message translates to:
  /// **'XC Track'**
  String get varioSoundProfileXcTrack;

  /// No description provided for @varioSoundProfileCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get varioSoundProfileCustom;

  /// No description provided for @varioSoundProfileXcTrackDescription.
  ///
  /// In en, this message translates to:
  /// **'Stock XCTrack sound. Custom tuning is disabled.'**
  String get varioSoundProfileXcTrackDescription;

  /// No description provided for @varioSoundProfileCustomDescription.
  ///
  /// In en, this message translates to:
  /// **'Tune thresholds, pitch, waveform and keypoints yourself.'**
  String get varioSoundProfileCustomDescription;

  /// No description provided for @varioSoundPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview sound'**
  String get varioSoundPreview;

  /// No description provided for @varioSoundPreviewLive.
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get varioSoundPreviewLive;

  /// No description provided for @varioSoundPreviewMuted.
  ///
  /// In en, this message translates to:
  /// **'MUTED'**
  String get varioSoundPreviewMuted;

  /// No description provided for @varioSoundVerticalSpeed.
  ///
  /// In en, this message translates to:
  /// **'Vertical speed'**
  String get varioSoundVerticalSpeed;

  /// No description provided for @varioSoundKeypointsTitle.
  ///
  /// In en, this message translates to:
  /// **'Vertical speed keypoints'**
  String get varioSoundKeypointsTitle;

  /// No description provided for @varioSoundKeypointsDescription.
  ///
  /// In en, this message translates to:
  /// **'Pin a custom pitch, beep rate, duty and waveform to a vertical speed. The vario interpolates between keypoints and uses the default sound outside their range.'**
  String get varioSoundKeypointsDescription;

  /// No description provided for @varioSoundKeypointAddAt.
  ///
  /// In en, this message translates to:
  /// **'Add at {speed}'**
  String varioSoundKeypointAddAt(String speed);

  /// No description provided for @varioSoundKeypointClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get varioSoundKeypointClearAll;

  /// No description provided for @varioSoundKeypointsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No keypoints yet. Drag the vertical speed slider above and add one.'**
  String get varioSoundKeypointsEmpty;

  /// No description provided for @varioSoundKeypointsNeedTwo.
  ///
  /// In en, this message translates to:
  /// **'Add at least two keypoints to shape the sound.'**
  String get varioSoundKeypointsNeedTwo;

  /// No description provided for @varioSoundKeypointAudition.
  ///
  /// In en, this message translates to:
  /// **'Audition'**
  String get varioSoundKeypointAudition;

  /// No description provided for @varioSoundKeypointDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete keypoint'**
  String get varioSoundKeypointDelete;

  /// No description provided for @varioSoundKeypointPitch.
  ///
  /// In en, this message translates to:
  /// **'Pitch'**
  String get varioSoundKeypointPitch;

  /// No description provided for @varioSoundKeypointCycle.
  ///
  /// In en, this message translates to:
  /// **'Beep cycle'**
  String get varioSoundKeypointCycle;

  /// No description provided for @varioSoundKeypointDuty.
  ///
  /// In en, this message translates to:
  /// **'Duty'**
  String get varioSoundKeypointDuty;

  /// No description provided for @varioSoundKeypointContinuous.
  ///
  /// In en, this message translates to:
  /// **'Continuous'**
  String get varioSoundKeypointContinuous;

  /// No description provided for @varioSoundKeypointWaveform.
  ///
  /// In en, this message translates to:
  /// **'Waveform'**
  String get varioSoundKeypointWaveform;

  /// No description provided for @varioSoundSectionThresholds.
  ///
  /// In en, this message translates to:
  /// **'Thresholds'**
  String get varioSoundSectionThresholds;

  /// No description provided for @varioSoundLiftThreshold.
  ///
  /// In en, this message translates to:
  /// **'Lift threshold'**
  String get varioSoundLiftThreshold;

  /// No description provided for @varioSoundSinkThreshold.
  ///
  /// In en, this message translates to:
  /// **'Sink threshold'**
  String get varioSoundSinkThreshold;

  /// No description provided for @varioSoundSectionPitch.
  ///
  /// In en, this message translates to:
  /// **'Pitch'**
  String get varioSoundSectionPitch;

  /// No description provided for @varioSoundLiftBasePitch.
  ///
  /// In en, this message translates to:
  /// **'Lift base pitch'**
  String get varioSoundLiftBasePitch;

  /// No description provided for @varioSoundLiftPitchRange.
  ///
  /// In en, this message translates to:
  /// **'Lift pitch range'**
  String get varioSoundLiftPitchRange;

  /// No description provided for @varioSoundSinkBasePitch.
  ///
  /// In en, this message translates to:
  /// **'Sink base pitch'**
  String get varioSoundSinkBasePitch;

  /// No description provided for @varioSoundSectionWaveform.
  ///
  /// In en, this message translates to:
  /// **'Waveform'**
  String get varioSoundSectionWaveform;

  /// No description provided for @varioSoundLiftWaveform.
  ///
  /// In en, this message translates to:
  /// **'Lift waveform'**
  String get varioSoundLiftWaveform;

  /// No description provided for @varioSoundSinkWaveform.
  ///
  /// In en, this message translates to:
  /// **'Sink waveform'**
  String get varioSoundSinkWaveform;

  /// No description provided for @varioSoundSectionOutput.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get varioSoundSectionOutput;

  /// No description provided for @varioSoundVarioSound.
  ///
  /// In en, this message translates to:
  /// **'Vario sound'**
  String get varioSoundVarioSound;

  /// No description provided for @varioSoundVarioSoundDescription.
  ///
  /// In en, this message translates to:
  /// **'Master on/off for the vario beeper.'**
  String get varioSoundVarioSoundDescription;

  /// No description provided for @varioSoundVolume.
  ///
  /// In en, this message translates to:
  /// **'Vario volume'**
  String get varioSoundVolume;

  /// No description provided for @varioSoundMasterGain.
  ///
  /// In en, this message translates to:
  /// **'Master gain'**
  String get varioSoundMasterGain;

  /// No description provided for @varioSoundSectionBehavior.
  ///
  /// In en, this message translates to:
  /// **'Behavior'**
  String get varioSoundSectionBehavior;

  /// No description provided for @varioSoundOnlyWhenFlying.
  ///
  /// In en, this message translates to:
  /// **'Sound only when flying'**
  String get varioSoundOnlyWhenFlying;

  /// No description provided for @varioSoundOnlyWhenFlyingDescription.
  ///
  /// In en, this message translates to:
  /// **'Stay silent until a flight is started, then beep normally.'**
  String get varioSoundOnlyWhenFlyingDescription;

  /// No description provided for @varioSoundOnlyWhenSensorConnected.
  ///
  /// In en, this message translates to:
  /// **'Sound only when sensor connected'**
  String get varioSoundOnlyWhenSensorConnected;

  /// No description provided for @varioSoundOnlyWhenSensorConnectedDescription.
  ///
  /// In en, this message translates to:
  /// **'Stay silent unless a Bluetooth sensor is connected.'**
  String get varioSoundOnlyWhenSensorConnectedDescription;

  /// No description provided for @varioSoundSinkZoneCue.
  ///
  /// In en, this message translates to:
  /// **'Sink notification zone'**
  String get varioSoundSinkZoneCue;

  /// No description provided for @varioSoundSinkZoneCueDescription.
  ///
  /// In en, this message translates to:
  /// **'Play the deadband cue between the sink threshold ({sink} m/s) and 0.0 m/s instead of staying silent.'**
  String varioSoundSinkZoneCueDescription(String sink);

  /// No description provided for @varioWaveformTick.
  ///
  /// In en, this message translates to:
  /// **'Tick'**
  String get varioWaveformTick;

  /// No description provided for @varioWaveformTack.
  ///
  /// In en, this message translates to:
  /// **'Tack'**
  String get varioWaveformTack;

  /// No description provided for @varioWaveformSquare.
  ///
  /// In en, this message translates to:
  /// **'Square'**
  String get varioWaveformSquare;

  /// No description provided for @varioWaveformLong.
  ///
  /// In en, this message translates to:
  /// **'Long'**
  String get varioWaveformLong;

  /// No description provided for @dashboardLayoutManagerTitle.
  ///
  /// In en, this message translates to:
  /// **'Dashboard layouts'**
  String get dashboardLayoutManagerTitle;

  /// No description provided for @dashboardLayoutCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current dashboard'**
  String get dashboardLayoutCurrent;

  /// No description provided for @dashboardLayoutLocalSection.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device'**
  String get dashboardLayoutLocalSection;

  /// No description provided for @dashboardLayoutRemoteSection.
  ///
  /// In en, this message translates to:
  /// **'ParaBeacon Server'**
  String get dashboardLayoutRemoteSection;

  /// No description provided for @dashboardLayoutLocalEmpty.
  ///
  /// In en, this message translates to:
  /// **'No layouts saved yet.'**
  String get dashboardLayoutLocalEmpty;

  /// No description provided for @dashboardLayoutRemoteEmpty.
  ///
  /// In en, this message translates to:
  /// **'No layouts on the server yet.'**
  String get dashboardLayoutRemoteEmpty;

  /// No description provided for @dashboardLayoutSaveCurrent.
  ///
  /// In en, this message translates to:
  /// **'Save current layout'**
  String get dashboardLayoutSaveCurrent;

  /// No description provided for @dashboardLayoutSaveSnapshot.
  ///
  /// In en, this message translates to:
  /// **'Update with current dashboard'**
  String get dashboardLayoutSaveSnapshot;

  /// No description provided for @dashboardLayoutSaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Save dashboard layout'**
  String get dashboardLayoutSaveTitle;

  /// No description provided for @dashboardLayoutRenameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename layout'**
  String get dashboardLayoutRenameTitle;

  /// No description provided for @dashboardLayoutNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Layout name'**
  String get dashboardLayoutNameLabel;

  /// No description provided for @dashboardLayoutInvalidName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name of 1–60 characters.'**
  String get dashboardLayoutInvalidName;

  /// No description provided for @dashboardLayoutUploadTitle.
  ///
  /// In en, this message translates to:
  /// **'Upload to ParaBeacon Server'**
  String get dashboardLayoutUploadTitle;

  /// No description provided for @dashboardLayoutUploadConfirm.
  ///
  /// In en, this message translates to:
  /// **'Upload “{name}” to the ParaBeacon Server?'**
  String dashboardLayoutUploadConfirm(String name);

  /// No description provided for @dashboardLayoutDeleteRemoteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}” from the ParaBeacon Server? This cannot be undone.'**
  String dashboardLayoutDeleteRemoteConfirm(String name);

  /// No description provided for @dashboardLayoutDeleteLocalConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}” from this device?'**
  String dashboardLayoutDeleteLocalConfirm(String name);

  /// No description provided for @dashboardLayoutSnapshotConfirm.
  ///
  /// In en, this message translates to:
  /// **'Update “{name}” with the current dashboard?'**
  String dashboardLayoutSnapshotConfirm(String name);

  /// No description provided for @dashboardLayoutApply.
  ///
  /// In en, this message translates to:
  /// **'Apply to dashboard'**
  String get dashboardLayoutApply;

  /// No description provided for @dashboardLayoutRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get dashboardLayoutRename;

  /// No description provided for @dashboardLayoutUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get dashboardLayoutUpload;

  /// No description provided for @dashboardLayoutDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get dashboardLayoutDelete;

  /// No description provided for @dashboardLayoutPageCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String dashboardLayoutPageCount(int count);

  /// No description provided for @dashboardLayoutUntitledPage.
  ///
  /// In en, this message translates to:
  /// **'Page {number}'**
  String dashboardLayoutUntitledPage(int number);

  /// No description provided for @dashboardLayoutUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Updated {date}'**
  String dashboardLayoutUpdatedAt(String date);

  /// No description provided for @dashboardLayoutSaved.
  ///
  /// In en, this message translates to:
  /// **'Layout saved.'**
  String get dashboardLayoutSaved;

  /// No description provided for @dashboardLayoutSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to save the layout.'**
  String get dashboardLayoutSaveFailed;

  /// No description provided for @dashboardLayoutRenamed.
  ///
  /// In en, this message translates to:
  /// **'Layout renamed.'**
  String get dashboardLayoutRenamed;

  /// No description provided for @dashboardLayoutRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to rename the layout.'**
  String get dashboardLayoutRenameFailed;

  /// No description provided for @dashboardLayoutDeleted.
  ///
  /// In en, this message translates to:
  /// **'Layout deleted.'**
  String get dashboardLayoutDeleted;

  /// No description provided for @dashboardLayoutDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to delete the layout.'**
  String get dashboardLayoutDeleteFailed;

  /// No description provided for @dashboardLayoutUploaded.
  ///
  /// In en, this message translates to:
  /// **'Layout uploaded to the ParaBeacon Server.'**
  String get dashboardLayoutUploaded;

  /// No description provided for @dashboardLayoutUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to upload the layout.'**
  String get dashboardLayoutUploadFailed;

  /// No description provided for @dashboardLayoutDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to download the layout.'**
  String get dashboardLayoutDownloadFailed;

  /// No description provided for @dashboardLayoutApplied.
  ///
  /// In en, this message translates to:
  /// **'Layout applied.'**
  String get dashboardLayoutApplied;

  /// No description provided for @dashboardLayoutSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to a ParaBeacon account to manage server layouts.'**
  String get dashboardLayoutSignInRequired;

  /// No description provided for @dashboardLayoutLimitReached.
  ///
  /// In en, this message translates to:
  /// **'The layout limit has been reached.'**
  String get dashboardLayoutLimitReached;

  /// No description provided for @dashboardLayoutTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This layout is too large to upload.'**
  String get dashboardLayoutTooLarge;

  /// No description provided for @dashboardLayoutRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get dashboardLayoutRefresh;

  /// No description provided for @dashboardLayoutLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load the server layouts.'**
  String get dashboardLayoutLoadFailed;

  /// No description provided for @dashboardLayoutRenamePage.
  ///
  /// In en, this message translates to:
  /// **'Rename page'**
  String get dashboardLayoutRenamePage;

  /// No description provided for @dashboardLayoutPageNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Page name'**
  String get dashboardLayoutPageNameLabel;

  /// No description provided for @dashboardLayoutPageNameHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty for an untitled page.'**
  String get dashboardLayoutPageNameHint;

  /// No description provided for @dashboardLayoutPageRenamed.
  ///
  /// In en, this message translates to:
  /// **'Page renamed.'**
  String get dashboardLayoutPageRenamed;

  /// No description provided for @dashboardLayoutPageRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to rename the page.'**
  String get dashboardLayoutPageRenameFailed;

  /// No description provided for @dashboardLayoutSelectPages.
  ///
  /// In en, this message translates to:
  /// **'Pages to upload'**
  String get dashboardLayoutSelectPages;

  /// No description provided for @dashboardLayoutSelectAllPages.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get dashboardLayoutSelectAllPages;

  /// No description provided for @dashboardLayoutSelectPagesRequired.
  ///
  /// In en, this message translates to:
  /// **'Select at least one page.'**
  String get dashboardLayoutSelectPagesRequired;

  /// No description provided for @dashboardLayoutRemotePageConfirm.
  ///
  /// In en, this message translates to:
  /// **'Renaming a page also updates “{name}” on the ParaBeacon Server.'**
  String dashboardLayoutRemotePageConfirm(String name);

  /// No description provided for @dashboardLayoutApplyTitle.
  ///
  /// In en, this message translates to:
  /// **'Apply layout'**
  String get dashboardLayoutApplyTitle;

  /// No description provided for @dashboardLayoutApplyEntire.
  ///
  /// In en, this message translates to:
  /// **'Entire dashboard'**
  String get dashboardLayoutApplyEntire;

  /// No description provided for @dashboardLayoutApplyEntireSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Replace every page of the dashboard.'**
  String get dashboardLayoutApplyEntireSubtitle;

  /// No description provided for @dashboardLayoutApplyPage.
  ///
  /// In en, this message translates to:
  /// **'This page only'**
  String get dashboardLayoutApplyPage;

  /// No description provided for @dashboardLayoutApplyPageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Replace the page you are viewing.'**
  String get dashboardLayoutApplyPageSubtitle;

  /// No description provided for @dashboardLayoutApplyChoosePage.
  ///
  /// In en, this message translates to:
  /// **'Page to apply'**
  String get dashboardLayoutApplyChoosePage;

  /// No description provided for @dashboardLayoutSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search layouts, pages or pilots'**
  String get dashboardLayoutSearchHint;

  /// No description provided for @dashboardLayoutYou.
  ///
  /// In en, this message translates to:
  /// **'you'**
  String get dashboardLayoutYou;

  /// No description provided for @dashboardLayoutNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No layouts match your search.'**
  String get dashboardLayoutNoMatches;

  /// No description provided for @dashboardLayoutLike.
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get dashboardLayoutLike;

  /// No description provided for @dashboardLayoutUnlike.
  ///
  /// In en, this message translates to:
  /// **'Unlike'**
  String get dashboardLayoutUnlike;

  /// No description provided for @dashboardLayoutLikeFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to update the like.'**
  String get dashboardLayoutLikeFailed;

  /// No description provided for @dashboardLayoutUseAsTemplate.
  ///
  /// In en, this message translates to:
  /// **'Use as page template'**
  String get dashboardLayoutUseAsTemplate;

  /// No description provided for @dashboardLayoutUsingAsTemplate.
  ///
  /// In en, this message translates to:
  /// **'Used as the page layout template'**
  String get dashboardLayoutUsingAsTemplate;

  /// No description provided for @airspaceEditor.
  ///
  /// In en, this message translates to:
  /// **'Airspace editor'**
  String get airspaceEditor;

  /// No description provided for @airspaceEditorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Draw, edit, and import or export airspace volumes'**
  String get airspaceEditorSubtitle;

  /// No description provided for @airspaceEditorSummary.
  ///
  /// In en, this message translates to:
  /// **'{total} volumes · {active} enabled'**
  String airspaceEditorSummary(int total, int active);

  /// No description provided for @airspaceEditorEmptySummary.
  ///
  /// In en, this message translates to:
  /// **'No volumes yet'**
  String get airspaceEditorEmptySummary;

  /// No description provided for @airspaceTabMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get airspaceTabMap;

  /// No description provided for @airspaceTabLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get airspaceTabLibrary;

  /// No description provided for @airspaceTabIo.
  ///
  /// In en, this message translates to:
  /// **'Import/export'**
  String get airspaceTabIo;

  /// No description provided for @airspaceMapTitle.
  ///
  /// In en, this message translates to:
  /// **'Airspace drawing and editing map'**
  String get airspaceMapTitle;

  /// No description provided for @airspaceMapActiveStats.
  ///
  /// In en, this message translates to:
  /// **'{active} of {total} enabled'**
  String airspaceMapActiveStats(int active, int total);

  /// No description provided for @airspaceMapScale.
  ///
  /// In en, this message translates to:
  /// **'Scale {value} km'**
  String airspaceMapScale(String value);

  /// No description provided for @airspaceDrawPolygonTitle.
  ///
  /// In en, this message translates to:
  /// **'Drawing polygon airspace'**
  String get airspaceDrawPolygonTitle;

  /// No description provided for @airspaceDrawPolygonMeta.
  ///
  /// In en, this message translates to:
  /// **'{count} points · {area} km²'**
  String airspaceDrawPolygonMeta(int count, String area);

  /// No description provided for @airspaceDrawCircleTitle.
  ///
  /// In en, this message translates to:
  /// **'Circle airspace mode'**
  String get airspaceDrawCircleTitle;

  /// No description provided for @airspaceDrawCircleMeta.
  ///
  /// In en, this message translates to:
  /// **'Tap anywhere on the map to place the centre'**
  String get airspaceDrawCircleMeta;

  /// No description provided for @airspaceUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get airspaceUndo;

  /// No description provided for @airspaceFinishDrawing.
  ///
  /// In en, this message translates to:
  /// **'Finish drawing'**
  String get airspaceFinishDrawing;

  /// No description provided for @airspaceGeometryEdit.
  ///
  /// In en, this message translates to:
  /// **'Geometry'**
  String get airspaceGeometryEdit;

  /// No description provided for @airspacePropertiesAndVertices.
  ///
  /// In en, this message translates to:
  /// **'Properties / vertices'**
  String get airspacePropertiesAndVertices;

  /// No description provided for @airspacePolygonMetrics.
  ///
  /// In en, this message translates to:
  /// **'{area} km² · perimeter {perimeter} km'**
  String airspacePolygonMetrics(String area, String perimeter);

  /// No description provided for @airspaceNudgeNorth.
  ///
  /// In en, this message translates to:
  /// **'Move north (lat +0.0005°)'**
  String get airspaceNudgeNorth;

  /// No description provided for @airspaceNudgeSouth.
  ///
  /// In en, this message translates to:
  /// **'Move south (lat −0.0005°)'**
  String get airspaceNudgeSouth;

  /// No description provided for @airspaceNudgeWest.
  ///
  /// In en, this message translates to:
  /// **'Move west (lon −0.0005°)'**
  String get airspaceNudgeWest;

  /// No description provided for @airspaceNudgeEast.
  ///
  /// In en, this message translates to:
  /// **'Move east (lon +0.0005°)'**
  String get airspaceNudgeEast;

  /// No description provided for @airspaceDeleteVertex.
  ///
  /// In en, this message translates to:
  /// **'Delete point'**
  String get airspaceDeleteVertex;

  /// No description provided for @airspaceToolSelect.
  ///
  /// In en, this message translates to:
  /// **'Select / edit'**
  String get airspaceToolSelect;

  /// No description provided for @airspaceToolPolygon.
  ///
  /// In en, this message translates to:
  /// **'Draw polygon'**
  String get airspaceToolPolygon;

  /// No description provided for @airspaceToolCircle.
  ///
  /// In en, this message translates to:
  /// **'Draw circle'**
  String get airspaceToolCircle;

  /// No description provided for @airspaceZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get airspaceZoomIn;

  /// No description provided for @airspaceZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get airspaceZoomOut;

  /// No description provided for @airspaceZoomReset.
  ///
  /// In en, this message translates to:
  /// **'Reset view'**
  String get airspaceZoomReset;

  /// No description provided for @airspaceDrawerTitle.
  ///
  /// In en, this message translates to:
  /// **'Airspace properties and vertices'**
  String get airspaceDrawerTitle;

  /// No description provided for @airspaceDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get airspaceDuplicate;

  /// No description provided for @airspacePropertiesTab.
  ///
  /// In en, this message translates to:
  /// **'Properties'**
  String get airspacePropertiesTab;

  /// No description provided for @airspaceVerticesTab.
  ///
  /// In en, this message translates to:
  /// **'Vertices ({count})'**
  String airspaceVerticesTab(int count);

  /// No description provided for @airspaceNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Airspace name (AN)'**
  String get airspaceNameLabel;

  /// No description provided for @airspaceEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get airspaceEnabled;

  /// No description provided for @airspaceClassLabel.
  ///
  /// In en, this message translates to:
  /// **'Class (AC)'**
  String get airspaceClassLabel;

  /// No description provided for @airspaceClassCtr.
  ///
  /// In en, this message translates to:
  /// **'CTR control'**
  String get airspaceClassCtr;

  /// No description provided for @airspaceClassTma.
  ///
  /// In en, this message translates to:
  /// **'TMA terminal'**
  String get airspaceClassTma;

  /// No description provided for @airspaceClassRestricted.
  ///
  /// In en, this message translates to:
  /// **'R restricted'**
  String get airspaceClassRestricted;

  /// No description provided for @airspaceClassProhibited.
  ///
  /// In en, this message translates to:
  /// **'P prohibited'**
  String get airspaceClassProhibited;

  /// No description provided for @airspaceClassDanger.
  ///
  /// In en, this message translates to:
  /// **'D danger'**
  String get airspaceClassDanger;

  /// No description provided for @airspaceClassGunnery.
  ///
  /// In en, this message translates to:
  /// **'Q gunnery'**
  String get airspaceClassGunnery;

  /// No description provided for @airspaceClassGliding.
  ///
  /// In en, this message translates to:
  /// **'G gliding'**
  String get airspaceClassGliding;

  /// No description provided for @airspaceAltitudeBand.
  ///
  /// In en, this message translates to:
  /// **'Altitude band (AL / AH)'**
  String get airspaceAltitudeBand;

  /// No description provided for @airspaceMeters.
  ///
  /// In en, this message translates to:
  /// **'Metres (m)'**
  String get airspaceMeters;

  /// No description provided for @airspaceFeet.
  ///
  /// In en, this message translates to:
  /// **'Feet (ft)'**
  String get airspaceFeet;

  /// No description provided for @airspaceLowerLimit.
  ///
  /// In en, this message translates to:
  /// **'Lower (AL)'**
  String get airspaceLowerLimit;

  /// No description provided for @airspaceUpperLimit.
  ///
  /// In en, this message translates to:
  /// **'Upper (AH)'**
  String get airspaceUpperLimit;

  /// No description provided for @airspaceCircleRadiusLabel.
  ///
  /// In en, this message translates to:
  /// **'Circle radius (DC)'**
  String get airspaceCircleRadiusLabel;

  /// No description provided for @airspaceFrequency.
  ///
  /// In en, this message translates to:
  /// **'Frequency (MHz)'**
  String get airspaceFrequency;

  /// No description provided for @airspaceNote.
  ///
  /// In en, this message translates to:
  /// **'Remark'**
  String get airspaceNote;

  /// No description provided for @airspaceVertexSequence.
  ///
  /// In en, this message translates to:
  /// **'WGS84 vertices (latitude / longitude)'**
  String get airspaceVertexSequence;

  /// No description provided for @airspaceInsertVertex.
  ///
  /// In en, this message translates to:
  /// **'Insert vertex'**
  String get airspaceInsertVertex;

  /// No description provided for @airspaceSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get airspaceSaveChanges;

  /// No description provided for @airspaceLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Airspace library'**
  String get airspaceLibraryTitle;

  /// No description provided for @airspaceLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Search, filter, duplicate, and batch enable volumes'**
  String get airspaceLibrarySubtitle;

  /// No description provided for @airspaceBatchOperations.
  ///
  /// In en, this message translates to:
  /// **'Batch'**
  String get airspaceBatchOperations;

  /// No description provided for @airspaceExitBatch.
  ///
  /// In en, this message translates to:
  /// **'Exit batch'**
  String get airspaceExitBatch;

  /// No description provided for @airspaceNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get airspaceNew;

  /// No description provided for @airspaceSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String airspaceSelectedCount(int count);

  /// No description provided for @airspaceBatchEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get airspaceBatchEnable;

  /// No description provided for @airspaceBatchDisable.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get airspaceBatchDisable;

  /// No description provided for @airspaceExportSelected.
  ///
  /// In en, this message translates to:
  /// **'Export selected'**
  String get airspaceExportSelected;

  /// No description provided for @airspaceBatchSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get airspaceBatchSelectAll;

  /// No description provided for @airspaceBatchSelectNone.
  ///
  /// In en, this message translates to:
  /// **'Select none'**
  String get airspaceBatchSelectNone;

  /// No description provided for @airspaceBatchDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete selected'**
  String get airspaceBatchDelete;

  /// No description provided for @airspaceBatchDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete airspaces'**
  String get airspaceBatchDeleteTitle;

  /// No description provided for @airspaceBatchDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} selected airspaces from this device? This cannot be undone.'**
  String airspaceBatchDeleteMessage(int count);

  /// No description provided for @airspaceBatchDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted {count} airspaces.'**
  String airspaceBatchDeleted(int count);

  /// No description provided for @airspaceSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search name, class, or frequency…'**
  String get airspaceSearchHint;

  /// No description provided for @airspaceFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get airspaceFilterAll;

  /// No description provided for @airspaceFilterCtrTma.
  ///
  /// In en, this message translates to:
  /// **'CTR / TMA'**
  String get airspaceFilterCtrTma;

  /// No description provided for @airspaceFilterRpd.
  ///
  /// In en, this message translates to:
  /// **'R / P / D'**
  String get airspaceFilterRpd;

  /// No description provided for @airspaceFilterGq.
  ///
  /// In en, this message translates to:
  /// **'G / Q'**
  String get airspaceFilterGq;

  /// No description provided for @airspaceEmptyLibrary.
  ///
  /// In en, this message translates to:
  /// **'No airspaces yet. Tap New and draw your first volume on the map.'**
  String get airspaceEmptyLibrary;

  /// No description provided for @airspaceNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No airspaces match your search.'**
  String get airspaceNoMatches;

  /// No description provided for @airspaceLocateVertices.
  ///
  /// In en, this message translates to:
  /// **'Locate'**
  String get airspaceLocateVertices;

  /// No description provided for @airspaceIoTitle.
  ///
  /// In en, this message translates to:
  /// **'OpenAir / GeoJSON'**
  String get airspaceIoTitle;

  /// No description provided for @airspaceIoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Generate standard airspace text, or parse an OpenAir snippet into the editor'**
  String get airspaceIoSubtitle;

  /// No description provided for @airspaceCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get airspaceCopyCode;

  /// No description provided for @airspaceImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Parse OpenAir text'**
  String get airspaceImportTitle;

  /// No description provided for @airspaceFillSample.
  ///
  /// In en, this message translates to:
  /// **'Insert sample'**
  String get airspaceFillSample;

  /// No description provided for @airspaceParseImport.
  ///
  /// In en, this message translates to:
  /// **'Parse and add to map'**
  String get airspaceParseImport;

  /// No description provided for @airspaceImportHint.
  ///
  /// In en, this message translates to:
  /// **'Paste OpenAir code (AC / AN / AL / AH / DP)…'**
  String get airspaceImportHint;

  /// No description provided for @airspaceSampleOpenAir.
  ///
  /// In en, this message translates to:
  /// **'* Example data only — replace it with your own\nAC D\nAN Example danger area\nAL SFC\nAH 1200m AMSL\nDP 46.5200 N 6.6300 E\nDP 46.5200 N 6.6500 E\nDP 46.5100 N 6.6500 E\nDP 46.5100 N 6.6300 E'**
  String get airspaceSampleOpenAir;

  /// No description provided for @airspaceSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved \"{name}\".'**
  String airspaceSaved(String name);

  /// No description provided for @airspaceCreated.
  ///
  /// In en, this message translates to:
  /// **'Created \"{name}\".'**
  String airspaceCreated(String name);

  /// No description provided for @airspaceDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted \"{name}\".'**
  String airspaceDeleted(String name);

  /// No description provided for @airspaceDuplicated.
  ///
  /// In en, this message translates to:
  /// **'Duplicated \"{name}\".'**
  String airspaceDuplicated(String name);

  /// No description provided for @airspaceCopiedCode.
  ///
  /// In en, this message translates to:
  /// **'Copied {format} code.'**
  String airspaceCopiedCode(String format);

  /// No description provided for @airspaceImported.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} airspaces.'**
  String airspaceImported(int count);

  /// No description provided for @airspaceImportNone.
  ///
  /// In en, this message translates to:
  /// **'No usable airspaces found in that OpenAir text.'**
  String get airspaceImportNone;

  /// No description provided for @airspaceImportSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped {count} invalid record(s).'**
  String airspaceImportSkipped(int count);

  /// No description provided for @airspaceServerTitle.
  ///
  /// In en, this message translates to:
  /// **'ParaBeacon Server'**
  String get airspaceServerTitle;

  /// No description provided for @airspaceServerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Download the airspace file ParaBeacon Server currently publishes and add its volumes to this library'**
  String get airspaceServerSubtitle;

  /// No description provided for @airspaceServerApply.
  ///
  /// In en, this message translates to:
  /// **'Apply from server'**
  String get airspaceServerApply;

  /// No description provided for @airspaceServerApplying.
  ///
  /// In en, this message translates to:
  /// **'Downloading the airspace file from ParaBeacon Server…'**
  String get airspaceServerApplying;

  /// No description provided for @airspaceServerApplied.
  ///
  /// In en, this message translates to:
  /// **'Applied {count} airspaces from ParaBeacon Server.'**
  String airspaceServerApplied(int count);

  /// No description provided for @airspaceServerEmpty.
  ///
  /// In en, this message translates to:
  /// **'The airspace file on ParaBeacon Server has no usable volumes.'**
  String get airspaceServerEmpty;

  /// No description provided for @airspaceServerNothingNew.
  ///
  /// In en, this message translates to:
  /// **'Your library already has every airspace in the server file.'**
  String get airspaceServerNothingNew;

  /// No description provided for @airspaceServerNoFile.
  ///
  /// In en, this message translates to:
  /// **'ParaBeacon Server has not published an airspace file yet.'**
  String get airspaceServerNoFile;

  /// No description provided for @airspaceServerFailed.
  ///
  /// In en, this message translates to:
  /// **'ParaBeacon Server request failed: {error}'**
  String airspaceServerFailed(String error);

  /// No description provided for @airspaceMinimumVertices.
  ///
  /// In en, this message translates to:
  /// **'A polygon needs at least 3 vertices.'**
  String get airspaceMinimumVertices;

  /// No description provided for @airspaceVertexInserted.
  ///
  /// In en, this message translates to:
  /// **'Inserted vertex V{index}.'**
  String airspaceVertexInserted(int index);

  /// No description provided for @airspaceVertexDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted the selected vertex.'**
  String get airspaceVertexDeleted;

  /// No description provided for @airspaceCircleCreated.
  ///
  /// In en, this message translates to:
  /// **'Circle airspace created. Drag the edge handle to resize it.'**
  String get airspaceCircleCreated;

  /// No description provided for @airspaceGeometryDone.
  ///
  /// In en, this message translates to:
  /// **'Geometry editing finished.'**
  String get airspaceGeometryDone;

  /// No description provided for @airspaceMapReset.
  ///
  /// In en, this message translates to:
  /// **'Map view reset.'**
  String get airspaceMapReset;

  /// No description provided for @airspaceNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter an airspace name.'**
  String get airspaceNameRequired;

  /// No description provided for @airspaceDefaultPolygonName.
  ///
  /// In en, this message translates to:
  /// **'New polygon airspace #{index}'**
  String airspaceDefaultPolygonName(int index);

  /// No description provided for @airspaceDefaultCircleName.
  ///
  /// In en, this message translates to:
  /// **'New circle airspace #{index}'**
  String airspaceDefaultCircleName(int index);

  /// No description provided for @airspaceCircleCenter.
  ///
  /// In en, this message translates to:
  /// **'Circle centre (WGS84)'**
  String get airspaceCircleCenter;

  /// No description provided for @airspaceLatitude.
  ///
  /// In en, this message translates to:
  /// **'Latitude'**
  String get airspaceLatitude;

  /// No description provided for @airspaceLongitude.
  ///
  /// In en, this message translates to:
  /// **'Longitude'**
  String get airspaceLongitude;

  /// No description provided for @airspaceMapSource.
  ///
  /// In en, this message translates to:
  /// **'Map source'**
  String get airspaceMapSource;

  /// No description provided for @airspaceMapSourceGrid.
  ///
  /// In en, this message translates to:
  /// **'Tactical grid (no basemap)'**
  String get airspaceMapSourceGrid;

  /// No description provided for @airspaceAlertApproaching.
  ///
  /// In en, this message translates to:
  /// **'Airspace nearby'**
  String get airspaceAlertApproaching;

  /// No description provided for @airspaceAlertImminent.
  ///
  /// In en, this message translates to:
  /// **'Airspace entry imminent'**
  String get airspaceAlertImminent;

  /// No description provided for @airspaceAlertInside.
  ///
  /// In en, this message translates to:
  /// **'Inside airspace'**
  String get airspaceAlertInside;

  /// No description provided for @airspaceAlertDistanceToBoundary.
  ///
  /// In en, this message translates to:
  /// **'{distance} to boundary'**
  String airspaceAlertDistanceToBoundary(String distance);

  /// No description provided for @airspaceAlertAboveCeiling.
  ///
  /// In en, this message translates to:
  /// **'{distance} above ceiling'**
  String airspaceAlertAboveCeiling(String distance);

  /// No description provided for @airspaceAlertBelowFloor.
  ///
  /// In en, this message translates to:
  /// **'{distance} below floor'**
  String airspaceAlertBelowFloor(String distance);

  /// No description provided for @airspaceAlertWithinBand.
  ///
  /// In en, this message translates to:
  /// **'Within altitude band'**
  String get airspaceAlertWithinBand;

  /// No description provided for @airspaceAlertEntryIn.
  ///
  /// In en, this message translates to:
  /// **'Entry in {seconds}'**
  String airspaceAlertEntryIn(String seconds);

  /// No description provided for @airspaceAlertNoEntryProjected.
  ///
  /// In en, this message translates to:
  /// **'No entry projected'**
  String get airspaceAlertNoEntryProjected;

  /// No description provided for @airspaceAlertSnooze.
  ///
  /// In en, this message translates to:
  /// **'Snooze'**
  String get airspaceAlertSnooze;

  /// No description provided for @airspaceAlertSnoozeFor.
  ///
  /// In en, this message translates to:
  /// **'Snooze {duration}'**
  String airspaceAlertSnoozeFor(String duration);

  /// No description provided for @airspaceAlertDismissToday.
  ///
  /// In en, this message translates to:
  /// **'Dismiss for today'**
  String get airspaceAlertDismissToday;

  /// No description provided for @airspaceAlertRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get airspaceAlertRestore;

  /// No description provided for @airspaceAlertRestoreAll.
  ///
  /// In en, this message translates to:
  /// **'Restore all'**
  String get airspaceAlertRestoreAll;

  /// No description provided for @airspaceAlertDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Airspace alert'**
  String get airspaceAlertDetailsTitle;

  /// No description provided for @airspaceAlertSectionAirspace.
  ///
  /// In en, this message translates to:
  /// **'Airspace'**
  String get airspaceAlertSectionAirspace;

  /// No description provided for @airspaceAlertSectionPosition.
  ///
  /// In en, this message translates to:
  /// **'Relative position'**
  String get airspaceAlertSectionPosition;

  /// No description provided for @airspaceAlertHorizontalDistance.
  ///
  /// In en, this message translates to:
  /// **'Horizontal distance'**
  String get airspaceAlertHorizontalDistance;

  /// No description provided for @airspaceAlertVerticalClearance.
  ///
  /// In en, this message translates to:
  /// **'Vertical clearance'**
  String get airspaceAlertVerticalClearance;

  /// No description provided for @airspaceAlertEntryTime.
  ///
  /// In en, this message translates to:
  /// **'Projected entry'**
  String get airspaceAlertEntryTime;

  /// No description provided for @airspaceAlertStatusClear.
  ///
  /// In en, this message translates to:
  /// **'No airspace alert'**
  String get airspaceAlertStatusClear;

  /// No description provided for @airspaceAlertClassCode.
  ///
  /// In en, this message translates to:
  /// **'Class {code}'**
  String airspaceAlertClassCode(String code);

  /// No description provided for @airspaceAlertBand.
  ///
  /// In en, this message translates to:
  /// **'Band'**
  String get airspaceAlertBand;

  /// No description provided for @airspaceAlertBandValue.
  ///
  /// In en, this message translates to:
  /// **'{floor} – {ceiling}'**
  String airspaceAlertBandValue(String floor, String ceiling);

  /// No description provided for @airspaceAlertActiveHours.
  ///
  /// In en, this message translates to:
  /// **'Active hours'**
  String get airspaceAlertActiveHours;

  /// No description provided for @airspaceAlertFrequencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get airspaceAlertFrequencyLabel;

  /// No description provided for @airspaceAlertNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get airspaceAlertNoteLabel;

  /// No description provided for @airspaceAlertAltitudeReference.
  ///
  /// In en, this message translates to:
  /// **'Altitude reference'**
  String get airspaceAlertAltitudeReference;

  /// No description provided for @airspaceAlertRefAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get airspaceAlertRefAutomatic;

  /// No description provided for @airspaceAlertRefBarometric.
  ///
  /// In en, this message translates to:
  /// **'Barometric MSL'**
  String get airspaceAlertRefBarometric;

  /// No description provided for @airspaceAlertRefGps.
  ///
  /// In en, this message translates to:
  /// **'GPS MSL'**
  String get airspaceAlertRefGps;

  /// No description provided for @airspaceAlertRefMsl.
  ///
  /// In en, this message translates to:
  /// **'Effective MSL'**
  String get airspaceAlertRefMsl;

  /// No description provided for @airspaceAlertMuted.
  ///
  /// In en, this message translates to:
  /// **'Alarm muted'**
  String get airspaceAlertMuted;

  /// No description provided for @airspaceAlertSilencedHint.
  ///
  /// In en, this message translates to:
  /// **'{count} silenced'**
  String airspaceAlertSilencedHint(int count);

  /// No description provided for @airspaceAlertManageSilenced.
  ///
  /// In en, this message translates to:
  /// **'Manage silenced airspaces'**
  String get airspaceAlertManageSilenced;

  /// No description provided for @airspaceAlertSilencedTitle.
  ///
  /// In en, this message translates to:
  /// **'Silenced airspaces'**
  String get airspaceAlertSilencedTitle;

  /// No description provided for @airspaceAlertSilencedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No airspace alerts are silenced right now.'**
  String get airspaceAlertSilencedEmpty;

  /// No description provided for @airspaceAlertSilencedSnoozed.
  ///
  /// In en, this message translates to:
  /// **'Snoozed until {time}'**
  String airspaceAlertSilencedSnoozed(String time);

  /// No description provided for @airspaceAlertSilencedDismissed.
  ///
  /// In en, this message translates to:
  /// **'Dismissed until midnight'**
  String get airspaceAlertSilencedDismissed;

  /// No description provided for @airspaceAlertSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Airspace alerts'**
  String get airspaceAlertSettingsTitle;

  /// No description provided for @airspaceAlertSettingsEnabled.
  ///
  /// In en, this message translates to:
  /// **'Airspace proximity & intrusion alerts'**
  String get airspaceAlertSettingsEnabled;

  /// No description provided for @airspaceAlertSettingsEnabledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Warn before entering an airspace, and while inside it.'**
  String get airspaceAlertSettingsEnabledSubtitle;

  /// No description provided for @airspaceAlertSettingsProximity.
  ///
  /// In en, this message translates to:
  /// **'Far proximity distance'**
  String get airspaceAlertSettingsProximity;

  /// No description provided for @airspaceAlertSettingsProximitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show the advisory banner when a boundary is this close.'**
  String get airspaceAlertSettingsProximitySubtitle;

  /// No description provided for @airspaceAlertSettingsVertical.
  ///
  /// In en, this message translates to:
  /// **'Altitude proximity band'**
  String get airspaceAlertSettingsVertical;

  /// No description provided for @airspaceAlertSettingsVerticalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Vertical clearance still counted as near the airspace band.'**
  String get airspaceAlertSettingsVerticalSubtitle;

  /// No description provided for @airspaceAlertSettingsImminent.
  ///
  /// In en, this message translates to:
  /// **'Imminent warning'**
  String get airspaceAlertSettingsImminent;

  /// No description provided for @airspaceAlertSettingsImminentSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Escalate to an audio warning when entry is projected within this time.'**
  String get airspaceAlertSettingsImminentSubtitle;

  /// No description provided for @airspaceAlertSettingsSnooze.
  ///
  /// In en, this message translates to:
  /// **'Snooze duration'**
  String get airspaceAlertSettingsSnooze;

  /// No description provided for @airspaceAlertSettingsRepeat.
  ///
  /// In en, this message translates to:
  /// **'Intrusion alarm repeat interval'**
  String get airspaceAlertSettingsRepeat;

  /// No description provided for @airspaceAlertSettingsMute.
  ///
  /// In en, this message translates to:
  /// **'Mute alarms'**
  String get airspaceAlertSettingsMute;

  /// No description provided for @airspaceAlertSettingsMuteSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep the banner but stop the audio.'**
  String get airspaceAlertSettingsMuteSubtitle;

  /// No description provided for @airspaceAlertSettingsRespectVarioMute.
  ///
  /// In en, this message translates to:
  /// **'Follow vario mute'**
  String get airspaceAlertSettingsRespectVarioMute;

  /// No description provided for @airspaceAlertSettingsRespectVarioMuteSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Silence airspace audio while the vario is muted.'**
  String get airspaceAlertSettingsRespectVarioMuteSubtitle;

  /// No description provided for @airspaceAlertSettingsDuck.
  ///
  /// In en, this message translates to:
  /// **'Lower vario while alarming'**
  String get airspaceAlertSettingsDuck;

  /// No description provided for @airspaceAlertSettingsDuckSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Duck the climb tone so the intrusion alarm stays intelligible.'**
  String get airspaceAlertSettingsDuckSubtitle;

  /// No description provided for @airspaceAlertSettingsVoice.
  ///
  /// In en, this message translates to:
  /// **'Spoken warnings (offline voice)'**
  String get airspaceAlertSettingsVoice;

  /// No description provided for @airspaceAlertSettingsVoiceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Announce proximity and intrusion with the device voice so you can keep your eyes outside the cockpit.'**
  String get airspaceAlertSettingsVoiceSubtitle;

  /// No description provided for @airspaceAlertSettingsVoiceApproaching.
  ///
  /// In en, this message translates to:
  /// **'Announce approaching airspace'**
  String get airspaceAlertSettingsVoiceApproaching;

  /// No description provided for @airspaceAlertSettingsVoiceApproachingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Speak once when a boundary enters the far-proximity band.'**
  String get airspaceAlertSettingsVoiceApproachingSubtitle;

  /// No description provided for @airspaceAlertSettingsVoiceExited.
  ///
  /// In en, this message translates to:
  /// **'Announce leaving airspace'**
  String get airspaceAlertSettingsVoiceExited;

  /// No description provided for @airspaceAlertSettingsVoiceExitedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Speak once when leaving an airspace you were inside.'**
  String get airspaceAlertSettingsVoiceExitedSubtitle;

  /// No description provided for @airspaceAlertSettingsVoiceRepeat.
  ///
  /// In en, this message translates to:
  /// **'Intrusion reminder interval'**
  String get airspaceAlertSettingsVoiceRepeat;

  /// No description provided for @airspaceAlertSettingsVoiceRepeatSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How often the inside-airspace warning is repeated.'**
  String get airspaceAlertSettingsVoiceRepeatSubtitle;

  /// No description provided for @airspaceAlertVoicePhrases.
  ///
  /// In en, this message translates to:
  /// **'Voice phrases'**
  String get airspaceAlertVoicePhrases;

  /// No description provided for @airspaceAlertVoicePhrasesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Spoken in the app language ({language}). Each language keeps its own wording.'**
  String airspaceAlertVoicePhrasesSubtitle(String language);

  /// No description provided for @airspaceAlertVoicePhraseApproaching.
  ///
  /// In en, this message translates to:
  /// **'Approaching airspace'**
  String get airspaceAlertVoicePhraseApproaching;

  /// No description provided for @airspaceAlertVoicePhraseImminent.
  ///
  /// In en, this message translates to:
  /// **'Entry imminent'**
  String get airspaceAlertVoicePhraseImminent;

  /// No description provided for @airspaceAlertVoicePhraseInside.
  ///
  /// In en, this message translates to:
  /// **'Inside airspace'**
  String get airspaceAlertVoicePhraseInside;

  /// No description provided for @airspaceAlertVoicePhraseExited.
  ///
  /// In en, this message translates to:
  /// **'Exited airspace'**
  String get airspaceAlertVoicePhraseExited;

  /// No description provided for @airspaceAlertVoicePreview.
  ///
  /// In en, this message translates to:
  /// **'Preview: {text}'**
  String airspaceAlertVoicePreview(String text);

  /// No description provided for @airspaceAlertVoiceEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit phrase'**
  String get airspaceAlertVoiceEdit;

  /// No description provided for @airspaceAlertVoiceReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get airspaceAlertVoiceReset;

  /// No description provided for @airspaceAlertVoicePlaceholders.
  ///
  /// In en, this message translates to:
  /// **'Placeholders: {tokens}'**
  String airspaceAlertVoicePlaceholders(String tokens);

  /// No description provided for @airspaceAlertSettingsAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude reference'**
  String get airspaceAlertSettingsAltitude;

  /// No description provided for @airspaceAlertSettingsAltitudeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Which altitude is compared with the airspace floor and ceiling (metres MSL).'**
  String get airspaceAlertSettingsAltitudeSubtitle;

  /// No description provided for @airspaceAlertSettingsHideAbove.
  ///
  /// In en, this message translates to:
  /// **'Ignore airspaces above'**
  String get airspaceAlertSettingsHideAbove;

  /// No description provided for @airspaceAlertSettingsHideAboveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Volumes whose floor is higher are not evaluated.'**
  String get airspaceAlertSettingsHideAboveSubtitle;

  /// No description provided for @airspaceAlertOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get airspaceAlertOff;

  /// No description provided for @airspaceAlertStatusNoFix.
  ///
  /// In en, this message translates to:
  /// **'Alerts paused — no GPS fix'**
  String get airspaceAlertStatusNoFix;

  /// No description provided for @airspaceAlertStatusPoorAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Alerts paused — low GPS accuracy'**
  String get airspaceAlertStatusPoorAccuracy;

  /// No description provided for @airspaceAlertDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Airspace alerts are situational-awareness and navigation aids only. Accuracy depends on airspace data currency, the selected altitude reference, and GPS/sensor accuracy. They do not replace pilot see-and-avoid or legal airspace compliance.'**
  String get airspaceAlertDisclaimer;

  /// No description provided for @airspaceAlertSurfaceFloor.
  ///
  /// In en, this message translates to:
  /// **'SFC'**
  String get airspaceAlertSurfaceFloor;

  /// No description provided for @airspaceAlertUnlimitedCeiling.
  ///
  /// In en, this message translates to:
  /// **'UNL'**
  String get airspaceAlertUnlimitedCeiling;

  /// No description provided for @airspaceAlertSecondsShort.
  ///
  /// In en, this message translates to:
  /// **'{count} s'**
  String airspaceAlertSecondsShort(int count);

  /// No description provided for @airspaceAlertMinutesShort.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String airspaceAlertMinutesShort(int count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

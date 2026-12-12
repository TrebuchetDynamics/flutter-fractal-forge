import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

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

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
  ];

  /// No description provided for @moduleMilnorBrieskorn.
  ///
  /// In en, this message translates to:
  /// **'Milnor — Brieskorn Orbit (Inspired)'**
  String get moduleMilnorBrieskorn;

  /// No description provided for @milnorGpuOnly.
  ///
  /// In en, this message translates to:
  /// **'This inspired orbit requires the shader renderer. CPU viewing is not supported; no substitute image is shown.'**
  String get milnorGpuOnly;

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Fractal Forge'**
  String get appTitle;

  /// No description provided for @tabExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get tabExplore;

  /// No description provided for @gaussianWalk.
  ///
  /// In en, this message translates to:
  /// **'Walk'**
  String get gaussianWalk;

  /// No description provided for @gaussianZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get gaussianZoomIn;

  /// No description provided for @gaussianZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get gaussianZoomOut;

  /// No description provided for @gaussianMapOnly.
  ///
  /// In en, this message translates to:
  /// **'Exact bounded map — walking and component search are not available yet.'**
  String get gaussianMapOnly;

  /// No description provided for @gaussianDomain.
  ///
  /// In en, this message translates to:
  /// **'Computed domain B={bound}: −B ≤ a,b ≤ B; outside is uncomputed'**
  String gaussianDomain(int bound);

  /// No description provided for @gaussianComputing.
  ///
  /// In en, this message translates to:
  /// **'Computing exact primes…'**
  String get gaussianComputing;

  /// No description provided for @gaussianReady.
  ///
  /// In en, this message translates to:
  /// **'Ready: {count} exact primes'**
  String gaussianReady(int count);

  /// No description provided for @gaussianError.
  ///
  /// In en, this message translates to:
  /// **'Computation failed. Retry or reduce the domain.'**
  String get gaussianError;

  /// No description provided for @gaussianBound.
  ///
  /// In en, this message translates to:
  /// **'Domain half-width B (1–128)'**
  String get gaussianBound;

  /// No description provided for @gaussianInvalidBound.
  ///
  /// In en, this message translates to:
  /// **'Enter an integer from 1 to 128.'**
  String get gaussianInvalidBound;

  /// No description provided for @gaussianCoordinates.
  ///
  /// In en, this message translates to:
  /// **'Enter integer coordinates a and b.'**
  String get gaussianCoordinates;

  /// No description provided for @gaussianSelect.
  ///
  /// In en, this message translates to:
  /// **'Select candidate'**
  String get gaussianSelect;

  /// No description provided for @gaussianSetStart.
  ///
  /// In en, this message translates to:
  /// **'Set start'**
  String get gaussianSetStart;

  /// No description provided for @gaussianStepLimit.
  ///
  /// In en, this message translates to:
  /// **'Maximum squared step'**
  String get gaussianStepLimit;

  /// No description provided for @gaussianPlay.
  ///
  /// In en, this message translates to:
  /// **'Play radius growth'**
  String get gaussianPlay;

  /// No description provided for @gaussianPause.
  ///
  /// In en, this message translates to:
  /// **'Pause radius growth'**
  String get gaussianPause;

  /// No description provided for @gaussianStep.
  ///
  /// In en, this message translates to:
  /// **'Step to candidate'**
  String get gaussianStep;

  /// No description provided for @gaussianUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo step'**
  String get gaussianUndo;

  /// No description provided for @gaussianResetPath.
  ///
  /// In en, this message translates to:
  /// **'Reset path'**
  String get gaussianResetPath;

  /// No description provided for @gaussianBoundaryUnknown.
  ///
  /// In en, this message translates to:
  /// **' · boundary may continue'**
  String get gaussianBoundaryUnknown;

  /// No description provided for @gaussianBoundaryContained.
  ///
  /// In en, this message translates to:
  /// **' · no boundary contact found'**
  String get gaussianBoundaryContained;

  /// No description provided for @gaussianPathState.
  ///
  /// In en, this message translates to:
  /// **'Path: {steps} steps · component: {size} primes{truncated}'**
  String gaussianPathState(int steps, int size, String truncated);

  /// No description provided for @gaussianRoot.
  ///
  /// In en, this message translates to:
  /// **'Start: ({a}, {b}) · {steps} steps'**
  String gaussianRoot(int a, int b, int steps);

  /// No description provided for @gaussianCandidate.
  ///
  /// In en, this message translates to:
  /// **'Candidate: ({a}, {b}) · norm {norm} · {state}'**
  String gaussianCandidate(int a, int b, int norm, String state);

  /// No description provided for @gaussianPrime.
  ///
  /// In en, this message translates to:
  /// **'Gaussian prime'**
  String get gaussianPrime;

  /// No description provided for @gaussianComposite.
  ///
  /// In en, this message translates to:
  /// **'not a Gaussian prime'**
  String get gaussianComposite;

  /// No description provided for @gaussianUncomputed.
  ///
  /// In en, this message translates to:
  /// **'uncomputed — outside domain'**
  String get gaussianUncomputed;

  /// No description provided for @gaussianUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Effects, compare and Fourier are available only in Explore mode.'**
  String get gaussianUnavailable;

  /// No description provided for @gaussianAbout.
  ///
  /// In en, this message translates to:
  /// **'About the math'**
  String get gaussianAbout;

  /// No description provided for @gaussianMath.
  ///
  /// In en, this message translates to:
  /// **'Off-axis a+bi is prime when a²+b² is an ordinary prime. On an axis, the absolute coordinate must be prime and 3 modulo 4. Origin and units are excluded. This finite map cannot certify an infinite moat theorem.'**
  String get gaussianMath;

  /// No description provided for @quaternionBack.
  ///
  /// In en, this message translates to:
  /// **'Back to Gaussian map'**
  String get quaternionBack;

  /// No description provided for @quaternionTitle.
  ///
  /// In en, this message translates to:
  /// **'Prime-norm quaternion slice'**
  String get quaternionTitle;

  /// No description provided for @quaternionDisclosure.
  ///
  /// In en, this message translates to:
  /// **'Integer points (a,b,c,d), −6 ≤ a,b,c ≤ 6 · d = {slice} · N(q)=a²+b²+c²+d² is ordinary prime; fixed-d slice only.'**
  String quaternionDisclosure(int slice);

  /// No description provided for @quaternionSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected ({a}, {b}, {c}, {d}) · norm {norm}'**
  String quaternionSelected(int a, int b, int c, int d, int norm);

  /// No description provided for @quaternionWalkState.
  ///
  /// In en, this message translates to:
  /// **'Walk: {steps} steps · component {size} · fixed d={slice} only · {boundary}'**
  String quaternionWalkState(int steps, int size, int slice, String boundary);

  /// No description provided for @quaternionBoundaryMayContinue.
  ///
  /// In en, this message translates to:
  /// **'boundary may continue'**
  String get quaternionBoundaryMayContinue;

  /// No description provided for @quaternionBoundaryContained.
  ///
  /// In en, this message translates to:
  /// **'boundary contained'**
  String get quaternionBoundaryContained;

  /// No description provided for @quaternionStepLimit.
  ///
  /// In en, this message translates to:
  /// **'Squared step limit: {limit}'**
  String quaternionStepLimit(int limit);

  /// No description provided for @quaternionStep.
  ///
  /// In en, this message translates to:
  /// **'Step'**
  String get quaternionStep;

  /// No description provided for @quaternionUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo step'**
  String get quaternionUndo;

  /// No description provided for @quaternionResetPath.
  ///
  /// In en, this message translates to:
  /// **'Reset path'**
  String get quaternionResetPath;

  /// No description provided for @quaternionCapture.
  ///
  /// In en, this message translates to:
  /// **'Capture PNG'**
  String get quaternionCapture;

  /// No description provided for @quaternionCaptureRequires3d.
  ///
  /// In en, this message translates to:
  /// **'Switch to 3D view to capture a plot PNG.'**
  String get quaternionCaptureRequires3d;

  /// No description provided for @quaternionCaptured.
  ///
  /// In en, this message translates to:
  /// **'Captured fixed-d view as PNG'**
  String get quaternionCaptured;

  /// No description provided for @quaternionDecreaseSlice.
  ///
  /// In en, this message translates to:
  /// **'Decrease fixed d'**
  String get quaternionDecreaseSlice;

  /// No description provided for @quaternionIncreaseSlice.
  ///
  /// In en, this message translates to:
  /// **'Increase fixed d'**
  String get quaternionIncreaseSlice;

  /// No description provided for @quaternionCoordinateList.
  ///
  /// In en, this message translates to:
  /// **'Coordinate list'**
  String get quaternionCoordinateList;

  /// No description provided for @quaternionView3d.
  ///
  /// In en, this message translates to:
  /// **'3D view'**
  String get quaternionView3d;

  /// No description provided for @quaternionResetView.
  ///
  /// In en, this message translates to:
  /// **'Reset view'**
  String get quaternionResetView;

  /// No description provided for @quaternionNormLegend.
  ///
  /// In en, this message translates to:
  /// **'Norm legend: ordinary prime norms are shown · camera rotation changes projection, not membership'**
  String get quaternionNormLegend;

  /// No description provided for @quaternionPointsSemantic.
  ///
  /// In en, this message translates to:
  /// **'Prime-norm quaternion points; use arrow keys to rotate and Coordinate list to select overlapping points'**
  String get quaternionPointsSemantic;

  /// No description provided for @quaternionListSemantic.
  ///
  /// In en, this message translates to:
  /// **'Prime-norm quaternion coordinates; activate a row to preview a point'**
  String get quaternionListSemantic;

  /// No description provided for @tabFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get tabFavorites;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @catalogTitle.
  ///
  /// In en, this message translates to:
  /// **'Fractal Catalog'**
  String get catalogTitle;

  /// No description provided for @semanticExploreCatalog.
  ///
  /// In en, this message translates to:
  /// **'Explore catalog'**
  String get semanticExploreCatalog;

  /// No description provided for @viewerBackToCatalog.
  ///
  /// In en, this message translates to:
  /// **'Back to catalog'**
  String get viewerBackToCatalog;

  /// No description provided for @viewerAddToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get viewerAddToFavorites;

  /// No description provided for @viewerRemoveFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get viewerRemoveFromFavorites;

  /// No description provided for @autoExploreSaveView.
  ///
  /// In en, this message translates to:
  /// **'Save this view'**
  String get autoExploreSaveView;

  /// No description provided for @viewerAddedToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Added to favorites'**
  String get viewerAddedToFavorites;

  /// No description provided for @viewerRemovedFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Removed from favorites'**
  String get viewerRemovedFromFavorites;

  /// No description provided for @catalogFavoriteSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save the favorite change. Try again.'**
  String get catalogFavoriteSaveFailed;

  /// No description provided for @catalogStartHere.
  ///
  /// In en, this message translates to:
  /// **'Start here'**
  String get catalogStartHere;

  /// No description provided for @catalogRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get catalogRecent;

  /// No description provided for @catalogAllDimensions.
  ///
  /// In en, this message translates to:
  /// **'All dimensions'**
  String get catalogAllDimensions;

  /// Accessible name and tooltip of the catalog dimension filter.
  ///
  /// In en, this message translates to:
  /// **'Dimension filter: {value}'**
  String catalogDimensionFilterLabel(String value);

  /// No description provided for @catalogDimensionFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Opens a menu'**
  String get catalogDimensionFilterHint;

  /// No description provided for @catalogSearchByNameFormulaOrFamily.
  ///
  /// In en, this message translates to:
  /// **'Search by name, formula or family'**
  String get catalogSearchByNameFormulaOrFamily;

  /// No description provided for @catalogNameFormulaOrFamily.
  ///
  /// In en, this message translates to:
  /// **'Name, formula or family'**
  String get catalogNameFormulaOrFamily;

  /// No description provided for @catalogSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search fractals'**
  String get catalogSearchHint;

  /// No description provided for @catalogFavoritesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet. Tap the star on a fractal to keep it here.'**
  String get catalogFavoritesEmpty;

  /// No description provided for @catalogRecentEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing opened yet. Fractals you open appear here.'**
  String get catalogRecentEmpty;

  /// No description provided for @catalogGoToExplore.
  ///
  /// In en, this message translates to:
  /// **'Go to Explore'**
  String get catalogGoToExplore;

  /// No description provided for @catalogSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No fractals match your search.'**
  String get catalogSearchEmpty;

  /// Shown under the empty search result when the user searched for text; both names must stay searchable catalog families.
  ///
  /// In en, this message translates to:
  /// **'Try a family name such as Julia or Lyapunov.'**
  String get catalogSearchSuggestion;

  /// No description provided for @catalogApproximatePreview.
  ///
  /// In en, this message translates to:
  /// **'Approximate preview; reduced quality'**
  String get catalogApproximatePreview;

  /// Short badge on an approximate catalog thumbnail.
  ///
  /// In en, this message translates to:
  /// **'Approximate preview'**
  String get catalogApproximatePreviewShort;

  /// No description provided for @catalogMathDetails.
  ///
  /// In en, this message translates to:
  /// **'Formula and limits'**
  String get catalogMathDetails;

  /// No description provided for @actionClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get actionClearSearch;

  /// No description provided for @catalogClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get catalogClearFilters;

  /// No description provided for @catalogResultsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 result} other{{count} results}}'**
  String catalogResultsCount(int count);

  /// No description provided for @viewerTitle.
  ///
  /// In en, this message translates to:
  /// **'Fractal Viewer'**
  String get viewerTitle;

  /// No description provided for @semanticFractalCanvas.
  ///
  /// In en, this message translates to:
  /// **'Interactive fractal canvas'**
  String get semanticFractalCanvas;

  /// No description provided for @controlsTitle.
  ///
  /// In en, this message translates to:
  /// **'Controls'**
  String get controlsTitle;

  /// No description provided for @presetsTitle.
  ///
  /// In en, this message translates to:
  /// **'Presets'**
  String get presetsTitle;

  /// No description provided for @batchExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Batch Export'**
  String get batchExportTitle;

  /// No description provided for @batchExportAllPresets.
  ///
  /// In en, this message translates to:
  /// **'Export all presets'**
  String get batchExportAllPresets;

  /// No description provided for @batchExportPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing…'**
  String get batchExportPreparing;

  /// No description provided for @batchExportCancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling…'**
  String get batchExportCancelling;

  /// No description provided for @batchExportCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get batchExportCancelled;

  /// No description provided for @batchExportDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get batchExportDone;

  /// No description provided for @batchExportPartial.
  ///
  /// In en, this message translates to:
  /// **'{exported} of {total} exported'**
  String batchExportPartial(int exported, int total);

  /// No description provided for @batchExportGalleryCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} image not copied to the gallery (saved in the app folder only).} other{{count} images not copied to the gallery (saved in the app folder only).}}'**
  String batchExportGalleryCopyFailed(int count);

  /// No description provided for @batchExportNoPresets.
  ///
  /// In en, this message translates to:
  /// **'No presets to export.'**
  String get batchExportNoPresets;

  /// No description provided for @batchExportSavedTo.
  ///
  /// In en, this message translates to:
  /// **'Saved to:'**
  String get batchExportSavedTo;

  /// No description provided for @batchExportContactSheet.
  ///
  /// In en, this message translates to:
  /// **'Contact sheet'**
  String get batchExportContactSheet;

  /// No description provided for @batchExportCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get batchExportCancel;

  /// No description provided for @actionClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get actionClose;

  /// No description provided for @actionDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get actionDismiss;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get actionApply;

  /// No description provided for @builtInPresets.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get builtInPresets;

  /// No description provided for @userPresets.
  ///
  /// In en, this message translates to:
  /// **'Your Presets'**
  String get userPresets;

  /// No description provided for @loadingPresets.
  ///
  /// In en, this message translates to:
  /// **'Loading presets…'**
  String get loadingPresets;

  /// No description provided for @noUserPresets.
  ///
  /// In en, this message translates to:
  /// **'No saved presets yet.'**
  String get noUserPresets;

  /// No description provided for @presetsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load presets.'**
  String get presetsLoadFailed;

  /// No description provided for @savePreset.
  ///
  /// In en, this message translates to:
  /// **'Save Preset'**
  String get savePreset;

  /// No description provided for @presetNameHint.
  ///
  /// In en, this message translates to:
  /// **'Preset name'**
  String get presetNameHint;

  /// No description provided for @presetSaved.
  ///
  /// In en, this message translates to:
  /// **'Preset saved'**
  String get presetSaved;

  /// No description provided for @presetNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a preset name.'**
  String get presetNameRequired;

  /// No description provided for @presetSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save preset: {error}'**
  String presetSaveFailed(Object error);

  /// No description provided for @sectionActions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get sectionActions;

  /// No description provided for @sectionParameters.
  ///
  /// In en, this message translates to:
  /// **'Parameters'**
  String get sectionParameters;

  /// No description provided for @sectionGlow.
  ///
  /// In en, this message translates to:
  /// **'Glow'**
  String get sectionGlow;

  /// No description provided for @glowEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get glowEnable;

  /// No description provided for @glowStrength.
  ///
  /// In en, this message translates to:
  /// **'Strength'**
  String get glowStrength;

  /// No description provided for @glowSoftness.
  ///
  /// In en, this message translates to:
  /// **'Softness'**
  String get glowSoftness;

  /// No description provided for @resetView.
  ///
  /// In en, this message translates to:
  /// **'Reset View'**
  String get resetView;

  /// No description provided for @resetParams.
  ///
  /// In en, this message translates to:
  /// **'Reset Params'**
  String get resetParams;

  /// No description provided for @randomize.
  ///
  /// In en, this message translates to:
  /// **'Randomize'**
  String get randomize;

  /// No description provided for @kaleidoscopeEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get kaleidoscopeEnable;

  /// No description provided for @kaleidoscopeSectors.
  ///
  /// In en, this message translates to:
  /// **'Sectors'**
  String get kaleidoscopeSectors;

  /// No description provided for @kaleidoscopeRotation.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get kaleidoscopeRotation;

  /// No description provided for @kaleidoscopeMirror.
  ///
  /// In en, this message translates to:
  /// **'Mirror'**
  String get kaleidoscopeMirror;

  /// No description provided for @kaleidoscopeMirrorAlternate.
  ///
  /// In en, this message translates to:
  /// **'Alternate'**
  String get kaleidoscopeMirrorAlternate;

  /// No description provided for @kaleidoscopeMirrorDouble.
  ///
  /// In en, this message translates to:
  /// **'Double'**
  String get kaleidoscopeMirrorDouble;

  /// No description provided for @kaleidoscopeMirrorTriple.
  ///
  /// In en, this message translates to:
  /// **'Triple'**
  String get kaleidoscopeMirrorTriple;

  /// No description provided for @kaleidoscopeMirrorNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get kaleidoscopeMirrorNone;

  /// No description provided for @exportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get exportTitle;

  /// No description provided for @exportQuickPresets.
  ///
  /// In en, this message translates to:
  /// **'Quick Presets'**
  String get exportQuickPresets;

  /// No description provided for @exportPresetSocial.
  ///
  /// In en, this message translates to:
  /// **'Social'**
  String get exportPresetSocial;

  /// No description provided for @exportPresetHighQuality.
  ///
  /// In en, this message translates to:
  /// **'High Quality'**
  String get exportPresetHighQuality;

  /// No description provided for @exportPresetWeb.
  ///
  /// In en, this message translates to:
  /// **'Web'**
  String get exportPresetWeb;

  /// No description provided for @exportPresetTransparent.
  ///
  /// In en, this message translates to:
  /// **'Transparent'**
  String get exportPresetTransparent;

  /// No description provided for @exportFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get exportFormat;

  /// No description provided for @exportFormatHintPng.
  ///
  /// In en, this message translates to:
  /// **'Lossless quality, supports transparency. Best for editing.'**
  String get exportFormatHintPng;

  /// No description provided for @exportFormatHintJpg.
  ///
  /// In en, this message translates to:
  /// **'Smaller file size, great for sharing. No transparency.'**
  String get exportFormatHintJpg;

  /// No description provided for @exportFormatHintWebp.
  ///
  /// In en, this message translates to:
  /// **'WebP is not encoded yet; exports use PNG fallback.'**
  String get exportFormatHintWebp;

  /// No description provided for @exportResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get exportResolution;

  /// No description provided for @exportWidth.
  ///
  /// In en, this message translates to:
  /// **'Width'**
  String get exportWidth;

  /// No description provided for @exportHeight.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get exportHeight;

  /// No description provided for @exportQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get exportQuality;

  /// No description provided for @exportAdvancedOptions.
  ///
  /// In en, this message translates to:
  /// **'Advanced Options'**
  String get exportAdvancedOptions;

  /// No description provided for @exportTransparentBg.
  ///
  /// In en, this message translates to:
  /// **'Transparent Background'**
  String get exportTransparentBg;

  /// No description provided for @exportTransparentBgHint.
  ///
  /// In en, this message translates to:
  /// **'Remove the background for overlay use'**
  String get exportTransparentBgHint;

  /// No description provided for @exportEmbedMetadata.
  ///
  /// In en, this message translates to:
  /// **'Embed Metadata'**
  String get exportEmbedMetadata;

  /// No description provided for @exportEmbedMetadataHint.
  ///
  /// In en, this message translates to:
  /// **'Include fractal parameters in the image file'**
  String get exportEmbedMetadataHint;

  /// No description provided for @exportWatermark.
  ///
  /// In en, this message translates to:
  /// **'Watermark'**
  String get exportWatermark;

  /// No description provided for @exportWatermarkHint.
  ///
  /// In en, this message translates to:
  /// **'Add a small @FractalForge tag in the corner'**
  String get exportWatermarkHint;

  /// No description provided for @exportQuoteOverlay.
  ///
  /// In en, this message translates to:
  /// **'Quote overlay'**
  String get exportQuoteOverlay;

  /// No description provided for @exportQuoteOverlayHint.
  ///
  /// In en, this message translates to:
  /// **'Text exports with each glyph pixel inverted against the fractal.'**
  String get exportQuoteOverlayHint;

  /// No description provided for @exportQuoteOverlayPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Type a quote to place in the center'**
  String get exportQuoteOverlayPlaceholder;

  /// No description provided for @textOverlayTitle.
  ///
  /// In en, this message translates to:
  /// **'Text overlay'**
  String get textOverlayTitle;

  /// No description provided for @textOverlaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add a short caption over the rendered image.'**
  String get textOverlaySubtitle;

  /// No description provided for @tooltipTextOverlayOn.
  ///
  /// In en, this message translates to:
  /// **'Text overlay on. Long press to edit.'**
  String get tooltipTextOverlayOn;

  /// No description provided for @tooltipTextOverlayOff.
  ///
  /// In en, this message translates to:
  /// **'Text overlay off. Tap to add text.'**
  String get tooltipTextOverlayOff;

  /// No description provided for @exportScreenResolution.
  ///
  /// In en, this message translates to:
  /// **'Screen size'**
  String get exportScreenResolution;

  /// No description provided for @exportSummary.
  ///
  /// In en, this message translates to:
  /// **'Export Summary'**
  String get exportSummary;

  /// No description provided for @exportNow.
  ///
  /// In en, this message translates to:
  /// **'Export Now'**
  String get exportNow;

  /// No description provided for @exportPng.
  ///
  /// In en, this message translates to:
  /// **'PNG'**
  String get exportPng;

  /// No description provided for @exportTransparentPng.
  ///
  /// In en, this message translates to:
  /// **'Transparent PNG'**
  String get exportTransparentPng;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String exportFailed(Object error);

  /// No description provided for @exportSaved.
  ///
  /// In en, this message translates to:
  /// **'Export saved'**
  String get exportSaved;

  /// No description provided for @exportSavedAppFolderOnly.
  ///
  /// In en, this message translates to:
  /// **'Saved in the app folder only.'**
  String get exportSavedAppFolderOnly;

  /// No description provided for @exportSavedAppFolderOnlyShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Saved in the app folder only. Sharing did not open.'**
  String get exportSavedAppFolderOnlyShareFailed;

  /// No description provided for @exporting.
  ///
  /// In en, this message translates to:
  /// **'Exporting...'**
  String get exporting;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get actionRetry;

  /// No description provided for @actionOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get actionOpenSettings;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @loadingShaders.
  ///
  /// In en, this message translates to:
  /// **'Loading shaders...'**
  String get loadingShaders;

  /// No description provided for @moduleMandelbrot.
  ///
  /// In en, this message translates to:
  /// **'Mandelbrot'**
  String get moduleMandelbrot;

  /// No description provided for @moduleJulia.
  ///
  /// In en, this message translates to:
  /// **'Julia'**
  String get moduleJulia;

  /// No description provided for @moduleFibonacciComplexJulia.
  ///
  /// In en, this message translates to:
  /// **'Fibonacci prime-degree Julia'**
  String get moduleFibonacciComplexJulia;

  /// No description provided for @fibonacciComplexLegend.
  ///
  /// In en, this message translates to:
  /// **'H_c(z,w) = (zw+c,z), fixed c; initial (z,w) = (p,p). C² has four real coordinates; this 2D initial slice is not invariant. After k updates the first coordinate has degree F(k+2). Gold: escape at a prime degree (k=1: 2; k=2: 3; k=3: 5; k=5: 13). Blue: other escape steps. Dark: not escaped within N, not proven bounded. Magenta: numerically unresolved, always opaque. Both moduli must exceed R=max(2+|c|, bailout); floating comparisons are not proofs. Prime index is insufficient: F19 = 4181 = 37 × 113. Prime accents are always on; these fixed discrete bands do not use quadratic smoothing.'**
  String get fibonacciComplexLegend;

  /// No description provided for @fibonacciComplexCpuTransparencyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Transparent Fibonacci PNG requires a working GPU renderer. CPU output is RGB only. Choose an opaque export or switch to GPU.'**
  String get fibonacciComplexCpuTransparencyUnavailable;

  /// No description provided for @moduleBurningShip.
  ///
  /// In en, this message translates to:
  /// **'Burning Ship'**
  String get moduleBurningShip;

  /// No description provided for @modulePhoenix.
  ///
  /// In en, this message translates to:
  /// **'Phoenix'**
  String get modulePhoenix;

  /// No description provided for @moduleMandelbulb.
  ///
  /// In en, this message translates to:
  /// **'Mandelbulb'**
  String get moduleMandelbulb;

  /// No description provided for @numberWalls.
  ///
  /// In en, this message translates to:
  /// **'Number Walls'**
  String get numberWalls;

  /// No description provided for @numberWallSource.
  ///
  /// In en, this message translates to:
  /// **'Sequence'**
  String get numberWallSource;

  /// No description provided for @numberWallPrime.
  ///
  /// In en, this message translates to:
  /// **'Prime modulus'**
  String get numberWallPrime;

  /// No description provided for @numberWallColumns.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get numberWallColumns;

  /// No description provided for @numberWallRows.
  ///
  /// In en, this message translates to:
  /// **'Rows'**
  String get numberWallRows;

  /// No description provided for @numberWallOrigin.
  ///
  /// In en, this message translates to:
  /// **'Column origin'**
  String get numberWallOrigin;

  /// No description provided for @numberWallColorMode.
  ///
  /// In en, this message translates to:
  /// **'Cell coloring'**
  String get numberWallColorMode;

  /// No description provided for @numberWallWindows.
  ///
  /// In en, this message translates to:
  /// **'Binary windows'**
  String get numberWallWindows;

  /// No description provided for @numberWallPrimeHint.
  ///
  /// In en, this message translates to:
  /// **'Enter decimal digits, then apply to verify primality.'**
  String get numberWallPrimeHint;

  /// No description provided for @numberWallApplyPrime.
  ///
  /// In en, this message translates to:
  /// **'Apply verified prime'**
  String get numberWallApplyPrime;

  /// No description provided for @numberWallCheckingPrime.
  ///
  /// In en, this message translates to:
  /// **'Checking exact primality…'**
  String get numberWallCheckingPrime;

  /// No description provided for @numberWallPrimeApplied.
  ///
  /// In en, this message translates to:
  /// **'Verified prime applied.'**
  String get numberWallPrimeApplied;

  /// No description provided for @numberWallPrimeUnverified.
  ///
  /// In en, this message translates to:
  /// **'Not verified; previous value retained.'**
  String get numberWallPrimeUnverified;

  /// No description provided for @numberWallPrimeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid prime; previous value retained.'**
  String get numberWallPrimeInvalid;

  /// No description provided for @numberWallVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying modulus…'**
  String get numberWallVerifying;

  /// No description provided for @numberWallComputing.
  ///
  /// In en, this message translates to:
  /// **'Computing exact finite-field wall…'**
  String get numberWallComputing;

  /// No description provided for @numberWallVerificationFailed.
  ///
  /// In en, this message translates to:
  /// **'Number Wall settings could not be verified.'**
  String get numberWallVerificationFailed;

  /// No description provided for @numberWallRetainedUnverified.
  ///
  /// In en, this message translates to:
  /// **'Modulus unverified; previous exact wall retained.'**
  String get numberWallRetainedUnverified;

  /// No description provided for @numberWallRetainedInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid prime modulus; previous exact wall retained.'**
  String get numberWallRetainedInvalid;

  /// No description provided for @numberWallRetainedOrigin.
  ///
  /// In en, this message translates to:
  /// **'Column origin is too small; previous wall retained.'**
  String get numberWallRetainedOrigin;

  /// No description provided for @numberWallCancelled.
  ///
  /// In en, this message translates to:
  /// **'Check cancelled; previous wall retained.'**
  String get numberWallCancelled;

  /// No description provided for @numberWallContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue checking'**
  String get numberWallContinue;

  /// No description provided for @numberWallExactCanvas.
  ///
  /// In en, this message translates to:
  /// **'Exact integer field · Canvas display'**
  String get numberWallExactCanvas;

  /// No description provided for @numberWallExactSampler.
  ///
  /// In en, this message translates to:
  /// **'Exact integer field · GPU display'**
  String get numberWallExactSampler;

  /// No description provided for @numberWallGpuUnavailable.
  ///
  /// In en, this message translates to:
  /// **'GPU display unavailable; choose Auto or CPU.'**
  String get numberWallGpuUnavailable;

  /// No description provided for @numberWallCell.
  ///
  /// In en, this message translates to:
  /// **'Cell m={row}, n={column}, p={prime}, residue={residue}. {divisibility}'**
  String numberWallCell(
    Object row,
    Object column,
    Object prime,
    Object residue,
    Object divisibility,
  );

  /// No description provided for @numberWallDivisible.
  ///
  /// In en, this message translates to:
  /// **'Divisible by p'**
  String get numberWallDivisible;

  /// No description provided for @numberWallNonzero.
  ///
  /// In en, this message translates to:
  /// **'Not divisible by p'**
  String get numberWallNonzero;

  /// No description provided for @numberWallForeground.
  ///
  /// In en, this message translates to:
  /// **'Nonzero colour'**
  String get numberWallForeground;

  /// No description provided for @numberWallZero.
  ///
  /// In en, this message translates to:
  /// **'Zero colour'**
  String get numberWallZero;

  /// No description provided for @numberWallBackground.
  ///
  /// In en, this message translates to:
  /// **'Background colour'**
  String get numberWallBackground;

  /// No description provided for @numberWallGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid lines'**
  String get numberWallGrid;

  /// No description provided for @numberWallRandomizeModulus.
  ///
  /// In en, this message translates to:
  /// **'Randomize modulus (verified quick picks only)'**
  String get numberWallRandomizeModulus;

  /// No description provided for @numberWallSeed.
  ///
  /// In en, this message translates to:
  /// **'Random seed'**
  String get numberWallSeed;

  /// No description provided for @numberWallUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo randomization'**
  String get numberWallUndo;

  /// No description provided for @numberWallReplay.
  ///
  /// In en, this message translates to:
  /// **'Replay seed'**
  String get numberWallReplay;

  /// No description provided for @numberWallColorHex.
  ///
  /// In en, this message translates to:
  /// **'RGB hex (RRGGBB)'**
  String get numberWallColorHex;

  /// No description provided for @numberWallUnsupportedTools.
  ///
  /// In en, this message translates to:
  /// **'Exact static wall: animation, looper and visual effects are unavailable.'**
  String get numberWallUnsupportedTools;

  /// No description provided for @numberWallResidues.
  ///
  /// In en, this message translates to:
  /// **'Residues'**
  String get numberWallResidues;

  /// No description provided for @numberWallSignedPagoda.
  ///
  /// In en, this message translates to:
  /// **'Signed Pagoda'**
  String get numberWallSignedPagoda;

  /// No description provided for @numberWallRook.
  ///
  /// In en, this message translates to:
  /// **'Rook'**
  String get numberWallRook;

  /// No description provided for @numberWallThueMorse.
  ///
  /// In en, this message translates to:
  /// **'Thue–Morse'**
  String get numberWallThueMorse;

  /// No description provided for @numberWallRudinShapiro.
  ///
  /// In en, this message translates to:
  /// **'Rudin–Shapiro'**
  String get numberWallRudinShapiro;

  /// No description provided for @numberWallFibonacci.
  ///
  /// In en, this message translates to:
  /// **'Fibonacci'**
  String get numberWallFibonacci;

  /// No description provided for @numberWallSquares.
  ///
  /// In en, this message translates to:
  /// **'Squares'**
  String get numberWallSquares;

  /// No description provided for @dimension2d.
  ///
  /// In en, this message translates to:
  /// **'2D'**
  String get dimension2d;

  /// No description provided for @dimension3d.
  ///
  /// In en, this message translates to:
  /// **'3D'**
  String get dimension3d;

  /// No description provided for @dimensionKaleidoscope.
  ///
  /// In en, this message translates to:
  /// **'Kaleidoscope'**
  String get dimensionKaleidoscope;

  /// No description provided for @paramIterations.
  ///
  /// In en, this message translates to:
  /// **'Iterations'**
  String get paramIterations;

  /// No description provided for @moduleFeedbackLoop.
  ///
  /// In en, this message translates to:
  /// **'Feedback Loop'**
  String get moduleFeedbackLoop;

  /// No description provided for @feedbackRotation.
  ///
  /// In en, this message translates to:
  /// **'Rotation per frame (°)'**
  String get feedbackRotation;

  /// No description provided for @feedbackScale.
  ///
  /// In en, this message translates to:
  /// **'Scale per frame'**
  String get feedbackScale;

  /// No description provided for @feedbackOffsetX.
  ///
  /// In en, this message translates to:
  /// **'Horizontal offset (fraction of width)'**
  String get feedbackOffsetX;

  /// No description provided for @feedbackOffsetY.
  ///
  /// In en, this message translates to:
  /// **'Vertical offset (fraction of height)'**
  String get feedbackOffsetY;

  /// No description provided for @feedbackHue.
  ///
  /// In en, this message translates to:
  /// **'Hue shift per frame (°)'**
  String get feedbackHue;

  /// No description provided for @feedbackDecay.
  ///
  /// In en, this message translates to:
  /// **'Decay per frame'**
  String get feedbackDecay;

  /// No description provided for @feedbackSeed.
  ///
  /// In en, this message translates to:
  /// **'Seed shape'**
  String get feedbackSeed;

  /// No description provided for @feedbackDot.
  ///
  /// In en, this message translates to:
  /// **'Dot'**
  String get feedbackDot;

  /// No description provided for @feedbackRing.
  ///
  /// In en, this message translates to:
  /// **'Ring'**
  String get feedbackRing;

  /// No description provided for @feedbackLine.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get feedbackLine;

  /// No description provided for @feedbackTunnel.
  ///
  /// In en, this message translates to:
  /// **'Tunnel'**
  String get feedbackTunnel;

  /// No description provided for @feedbackBloom.
  ///
  /// In en, this message translates to:
  /// **'Bloom'**
  String get feedbackBloom;

  /// No description provided for @feedbackStep.
  ///
  /// In en, this message translates to:
  /// **'Step'**
  String get feedbackStep;

  /// No description provided for @feedbackReset.
  ///
  /// In en, this message translates to:
  /// **'Reset feedback'**
  String get feedbackReset;

  /// No description provided for @feedbackFrame.
  ///
  /// In en, this message translates to:
  /// **'Frame {count}'**
  String feedbackFrame(int count);

  /// No description provided for @feedbackSettings.
  ///
  /// In en, this message translates to:
  /// **'Rotate {rotation}°, scale {scale}, decay {decay}, offset {offsetX} horizontal and {offsetY} vertical, hue shift {hue}°, seed {seed}'**
  String feedbackSettings(
    double rotation,
    double scale,
    double decay,
    double offsetX,
    double offsetY,
    int hue,
    String seed,
  );

  /// No description provided for @feedbackReducedMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduced motion is on. Use Step to advance one frame.'**
  String get feedbackReducedMotion;

  /// No description provided for @feedbackRenderFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not draw the feedback frame. Reset feedback and try Step.'**
  String get feedbackRenderFailed;

  /// No description provided for @langtonAntRule.
  ///
  /// In en, this message translates to:
  /// **'Turn rule (L/R)'**
  String get langtonAntRule;

  /// No description provided for @langtonAntInvalidRule.
  ///
  /// In en, this message translates to:
  /// **'Enter 2–20 letters, using only L or R.'**
  String get langtonAntInvalidRule;

  /// No description provided for @langtonAntComputing.
  ///
  /// In en, this message translates to:
  /// **'Computing ant grid…'**
  String get langtonAntComputing;

  /// No description provided for @langtonAntBoundary.
  ///
  /// In en, this message translates to:
  /// **'Stopped at step {steps}: grid boundary reached.'**
  String langtonAntBoundary(int steps);

  /// No description provided for @langtonAntCurrentStep.
  ///
  /// In en, this message translates to:
  /// **'Current step: {steps}'**
  String langtonAntCurrentStep(int steps);

  /// No description provided for @paramSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get paramSteps;

  /// No description provided for @paramBailout.
  ///
  /// In en, this message translates to:
  /// **'Bailout'**
  String get paramBailout;

  /// No description provided for @paramPower.
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get paramPower;

  /// No description provided for @paramColorScheme.
  ///
  /// In en, this message translates to:
  /// **'Color Scheme'**
  String get paramColorScheme;

  /// No description provided for @paramFractalType.
  ///
  /// In en, this message translates to:
  /// **'Fractal Type'**
  String get paramFractalType;

  /// No description provided for @paramJuliaCReal.
  ///
  /// In en, this message translates to:
  /// **'Julia C (Real)'**
  String get paramJuliaCReal;

  /// No description provided for @paramJuliaCImag.
  ///
  /// In en, this message translates to:
  /// **'Julia C (Imag)'**
  String get paramJuliaCImag;

  /// No description provided for @paramPhoenixCReal.
  ///
  /// In en, this message translates to:
  /// **'Phoenix C (Real)'**
  String get paramPhoenixCReal;

  /// No description provided for @paramPhoenixCImag.
  ///
  /// In en, this message translates to:
  /// **'Phoenix C (Imag)'**
  String get paramPhoenixCImag;

  /// No description provided for @paramPhoenixP.
  ///
  /// In en, this message translates to:
  /// **'Phoenix P (Memory)'**
  String get paramPhoenixP;

  /// No description provided for @paramOpacity.
  ///
  /// In en, this message translates to:
  /// **'Opacity'**
  String get paramOpacity;

  /// No description provided for @paramLockOverlay.
  ///
  /// In en, this message translates to:
  /// **'Lock Overlay'**
  String get paramLockOverlay;

  /// No description provided for @paramTransparentBg.
  ///
  /// In en, this message translates to:
  /// **'Transparent Background'**
  String get paramTransparentBg;

  /// No description provided for @fractalSection2d.
  ///
  /// In en, this message translates to:
  /// **'2D'**
  String get fractalSection2d;

  /// No description provided for @fractalSection3d.
  ///
  /// In en, this message translates to:
  /// **'3D'**
  String get fractalSection3d;

  /// No description provided for @colorSculptural.
  ///
  /// In en, this message translates to:
  /// **'Sculptural'**
  String get colorSculptural;

  /// No description provided for @colorFire.
  ///
  /// In en, this message translates to:
  /// **'Fire'**
  String get colorFire;

  /// No description provided for @colorOcean.
  ///
  /// In en, this message translates to:
  /// **'Ocean'**
  String get colorOcean;

  /// No description provided for @colorPsychedelic.
  ///
  /// In en, this message translates to:
  /// **'Psychedelic'**
  String get colorPsychedelic;

  /// No description provided for @colorGrayscale.
  ///
  /// In en, this message translates to:
  /// **'Grayscale'**
  String get colorGrayscale;

  /// No description provided for @colorPhoenix.
  ///
  /// In en, this message translates to:
  /// **'Phoenix'**
  String get colorPhoenix;

  /// No description provided for @fractalTypeMandelbulb.
  ///
  /// In en, this message translates to:
  /// **'Mandelbulb'**
  String get fractalTypeMandelbulb;

  /// No description provided for @fractalTypeMandelbox.
  ///
  /// In en, this message translates to:
  /// **'Mandelbox'**
  String get fractalTypeMandelbox;

  /// No description provided for @fractalTypeJulia.
  ///
  /// In en, this message translates to:
  /// **'Julia'**
  String get fractalTypeJulia;

  /// No description provided for @fractalTypeSierpinski.
  ///
  /// In en, this message translates to:
  /// **'Sierpinski'**
  String get fractalTypeSierpinski;

  /// No description provided for @tooltipOpenControls.
  ///
  /// In en, this message translates to:
  /// **'Controls'**
  String get tooltipOpenControls;

  /// No description provided for @tooltipOpenPresets.
  ///
  /// In en, this message translates to:
  /// **'Presets'**
  String get tooltipOpenPresets;

  /// No description provided for @tooltipExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get tooltipExport;

  /// No description provided for @viewerActionsMenu.
  ///
  /// In en, this message translates to:
  /// **'Viewer actions'**
  String get viewerActionsMenu;

  /// No description provided for @tooltipWallpaper.
  ///
  /// In en, this message translates to:
  /// **'Set as Wallpaper'**
  String get tooltipWallpaper;

  /// No description provided for @tooltipResetViewWithParams.
  ///
  /// In en, this message translates to:
  /// **'Reset View. Long press for Reset Params'**
  String get tooltipResetViewWithParams;

  /// No description provided for @tooltipIncreaseIterationsWithDecrease.
  ///
  /// In en, this message translates to:
  /// **'Iterations +. Long press for −'**
  String get tooltipIncreaseIterationsWithDecrease;

  /// No description provided for @tooltipColorSchemeWithPalette.
  ///
  /// In en, this message translates to:
  /// **'Color Scheme. Long press for palette'**
  String get tooltipColorSchemeWithPalette;

  /// No description provided for @tooltipRandomizePaletteWithSettings.
  ///
  /// In en, this message translates to:
  /// **'Randomize palette. Long press for palette settings'**
  String get tooltipRandomizePaletteWithSettings;

  /// No description provided for @tooltipQuickSaveWithOptions.
  ///
  /// In en, this message translates to:
  /// **'Save image. Long press for save and share options'**
  String get tooltipQuickSaveWithOptions;

  /// No description provided for @tooltipKaleidoscopeOn.
  ///
  /// In en, this message translates to:
  /// **'Kaleidoscope on'**
  String get tooltipKaleidoscopeOn;

  /// No description provided for @tooltipKaleidoscopeOff.
  ///
  /// In en, this message translates to:
  /// **'Kaleidoscope off'**
  String get tooltipKaleidoscopeOff;

  /// No description provided for @tooltipCameraLooper.
  ///
  /// In en, this message translates to:
  /// **'Camera looper'**
  String get tooltipCameraLooper;

  /// No description provided for @tooltipPlayLooper.
  ///
  /// In en, this message translates to:
  /// **'Play camera loop'**
  String get tooltipPlayLooper;

  /// No description provided for @tooltipPauseLooper.
  ///
  /// In en, this message translates to:
  /// **'Pause camera loop'**
  String get tooltipPauseLooper;

  /// No description provided for @tooltipFourierOn.
  ///
  /// In en, this message translates to:
  /// **'Fourier view on'**
  String get tooltipFourierOn;

  /// No description provided for @tooltipFourierOff.
  ///
  /// In en, this message translates to:
  /// **'Fourier view off'**
  String get tooltipFourierOff;

  /// No description provided for @fourierOptionsDescription.
  ///
  /// In en, this message translates to:
  /// **'View the current fractal in spatial and frequency domains.'**
  String get fourierOptionsDescription;

  /// No description provided for @fourierSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Fourier view'**
  String get fourierSettingsTitle;

  /// No description provided for @fourierDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get fourierDisplay;

  /// No description provided for @fourierSplit.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get fourierSplit;

  /// No description provided for @fourierSpectrum.
  ///
  /// In en, this message translates to:
  /// **'Spectrum'**
  String get fourierSpectrum;

  /// No description provided for @fourierResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get fourierResolution;

  /// No description provided for @fourierResolutionAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get fourierResolutionAuto;

  /// No description provided for @fourierWindowHann.
  ///
  /// In en, this message translates to:
  /// **'Window rendered image (Hann)'**
  String get fourierWindowHann;

  /// No description provided for @fourierRemoveDc.
  ///
  /// In en, this message translates to:
  /// **'Remove average level (DC)'**
  String get fourierRemoveDc;

  /// No description provided for @fourierOpenLab.
  ///
  /// In en, this message translates to:
  /// **'Open Fractal Uncertainty Lab'**
  String get fourierOpenLab;

  /// No description provided for @fourierSpatialUnitsNote.
  ///
  /// In en, this message translates to:
  /// **'Spatial frequencies are cycles per viewport, not Hertz.'**
  String get fourierSpatialUnitsNote;

  /// No description provided for @fourierFiniteDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Finite numerical experiment—not a mathematical proof.'**
  String get fourierFiniteDisclaimer;

  /// No description provided for @fourierUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Fourier analysis unavailable'**
  String get fourierUnavailable;

  /// No description provided for @fourierUpdatingSpectrum.
  ///
  /// In en, this message translates to:
  /// **'Updating spectrum…'**
  String get fourierUpdatingSpectrum;

  /// No description provided for @fourierFrameUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Spectrum unavailable for this frame'**
  String get fourierFrameUnavailable;

  /// No description provided for @fourierFrameUnavailableRetained.
  ///
  /// In en, this message translates to:
  /// **'Spectrum unavailable for the current frame. Showing the last available result.'**
  String get fourierFrameUnavailableRetained;

  /// No description provided for @fourierSpectrumSemantic.
  ///
  /// In en, this message translates to:
  /// **'Fourier spectrum'**
  String get fourierSpectrumSemantic;

  /// No description provided for @fourierLowPower.
  ///
  /// In en, this message translates to:
  /// **'low-frequency power'**
  String get fourierLowPower;

  /// No description provided for @fourierMidPower.
  ///
  /// In en, this message translates to:
  /// **'mid-frequency power'**
  String get fourierMidPower;

  /// No description provided for @fourierHighPower.
  ///
  /// In en, this message translates to:
  /// **'high-frequency power'**
  String get fourierHighPower;

  /// No description provided for @fourierDominantVariation.
  ///
  /// In en, this message translates to:
  /// **'Dominant Fourier-energy axis'**
  String get fourierDominantVariation;

  /// No description provided for @fourierNoStrongDirectionalAxis.
  ///
  /// In en, this message translates to:
  /// **'No strong directional axis detected'**
  String get fourierNoStrongDirectionalAxis;

  /// No description provided for @fourierOrientationHorizontal.
  ///
  /// In en, this message translates to:
  /// **'horizontal'**
  String get fourierOrientationHorizontal;

  /// No description provided for @fourierOrientationVertical.
  ///
  /// In en, this message translates to:
  /// **'vertical'**
  String get fourierOrientationVertical;

  /// No description provided for @fourierOrientationDiagonal.
  ///
  /// In en, this message translates to:
  /// **'diagonal'**
  String get fourierOrientationDiagonal;

  /// No description provided for @fourierDegrees.
  ///
  /// In en, this message translates to:
  /// **'degrees'**
  String get fourierDegrees;

  /// No description provided for @fourierAt.
  ///
  /// In en, this message translates to:
  /// **'at'**
  String get fourierAt;

  /// No description provided for @fourierPercent.
  ///
  /// In en, this message translates to:
  /// **'percent'**
  String get fourierPercent;

  /// No description provided for @fourierEntropy.
  ///
  /// In en, this message translates to:
  /// **'spectral entropy'**
  String get fourierEntropy;

  /// No description provided for @fourierFlatness.
  ///
  /// In en, this message translates to:
  /// **'spectral flatness'**
  String get fourierFlatness;

  /// No description provided for @fourierAnisotropy.
  ///
  /// In en, this message translates to:
  /// **'anisotropy'**
  String get fourierAnisotropy;

  /// No description provided for @fourierFlux.
  ///
  /// In en, this message translates to:
  /// **'spectral flux'**
  String get fourierFlux;

  /// No description provided for @fourierViewportAnalysis.
  ///
  /// In en, this message translates to:
  /// **'Finite numerical base-field analysis of the current viewport.'**
  String get fourierViewportAnalysis;

  /// No description provided for @fourierBaseFieldNote.
  ///
  /// In en, this message translates to:
  /// **'Analysis replays the visible renderer\'s effective base field. Fluid, morph, celebration, and interface overlays are excluded.'**
  String get fourierBaseFieldNote;

  /// No description provided for @compareDivider.
  ///
  /// In en, this message translates to:
  /// **'Comparison divider'**
  String get compareDivider;

  /// No description provided for @fourierSpatialPane.
  ///
  /// In en, this message translates to:
  /// **'Rendered spatial base field'**
  String get fourierSpatialPane;

  /// No description provided for @fourierSpectrumPane.
  ///
  /// In en, this message translates to:
  /// **'Sampled Fourier magnitude'**
  String get fourierSpectrumPane;

  /// No description provided for @uncertaintyLabTitle.
  ///
  /// In en, this message translates to:
  /// **'Fractal Uncertainty Lab'**
  String get uncertaintyLabTitle;

  /// No description provided for @uncertaintyLabIntro.
  ///
  /// In en, this message translates to:
  /// **'Estimate how strongly a finite signal can remain concentrated in both selected spatial and Fourier masks. Spectrum coordinates are finite grid frequencies, not audible Hertz.'**
  String get uncertaintyLabIntro;

  /// No description provided for @uncertaintyExperiment.
  ///
  /// In en, this message translates to:
  /// **'Experiment'**
  String get uncertaintyExperiment;

  /// No description provided for @uncertaintyProductDust.
  ///
  /// In en, this message translates to:
  /// **'Middle-thirds product dust'**
  String get uncertaintyProductDust;

  /// No description provided for @uncertaintySierpinski.
  ///
  /// In en, this message translates to:
  /// **'Sierpiński carpet'**
  String get uncertaintySierpinski;

  /// No description provided for @uncertaintyOrthogonalLines.
  ///
  /// In en, this message translates to:
  /// **'Orthogonal line pair'**
  String get uncertaintyOrthogonalLines;

  /// No description provided for @uncertaintyLineObstruction.
  ///
  /// In en, this message translates to:
  /// **'Known orthogonal-line obstruction'**
  String get uncertaintyLineObstruction;

  /// No description provided for @uncertaintyLineObstructionExplanation.
  ///
  /// In en, this message translates to:
  /// **'Ball porosity alone does not exclude straight frequency highways. Cohen’s higher-dimensional theorem assumes physical-space ball porosity and frequency-space line porosity across the relevant scales.'**
  String get uncertaintyLineObstructionExplanation;

  /// No description provided for @uncertaintyRecursionDepth.
  ///
  /// In en, this message translates to:
  /// **'Recursion depth'**
  String get uncertaintyRecursionDepth;

  /// No description provided for @uncertaintyBaseGrid.
  ///
  /// In en, this message translates to:
  /// **'Base 3 grid'**
  String get uncertaintyBaseGrid;

  /// No description provided for @uncertaintySpatialMask.
  ///
  /// In en, this message translates to:
  /// **'Spatial mask X'**
  String get uncertaintySpatialMask;

  /// No description provided for @uncertaintyFourierMask.
  ///
  /// In en, this message translates to:
  /// **'Fourier mask Y'**
  String get uncertaintyFourierMask;

  /// No description provided for @uncertaintyOccupiedCells.
  ///
  /// In en, this message translates to:
  /// **'occupied cells'**
  String get uncertaintyOccupiedCells;

  /// No description provided for @uncertaintyTotalCells.
  ///
  /// In en, this message translates to:
  /// **'total cells'**
  String get uncertaintyTotalCells;

  /// No description provided for @uncertaintyEstimating.
  ///
  /// In en, this message translates to:
  /// **'Estimating…'**
  String get uncertaintyEstimating;

  /// No description provided for @uncertaintyRun.
  ///
  /// In en, this message translates to:
  /// **'Run finite experiment'**
  String get uncertaintyRun;

  /// No description provided for @uncertaintyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Experiment unavailable'**
  String get uncertaintyUnavailable;

  /// No description provided for @uncertaintyEstimatedNorm.
  ///
  /// In en, this message translates to:
  /// **'Estimated restricted Fourier norm'**
  String get uncertaintyEstimatedNorm;

  /// No description provided for @uncertaintyRetainedEnergy.
  ///
  /// In en, this message translates to:
  /// **'Estimated maximum retained energy'**
  String get uncertaintyRetainedEnergy;

  /// No description provided for @uncertaintyWorstLeakage.
  ///
  /// In en, this message translates to:
  /// **'Estimated minimum leakage'**
  String get uncertaintyWorstLeakage;

  /// No description provided for @uncertaintyHilbertSchmidt.
  ///
  /// In en, this message translates to:
  /// **'Hilbert–Schmidt bound'**
  String get uncertaintyHilbertSchmidt;

  /// No description provided for @uncertaintyConvergenceResidual.
  ///
  /// In en, this message translates to:
  /// **'Convergence residual'**
  String get uncertaintyConvergenceResidual;

  /// No description provided for @uncertaintyAfterIterations.
  ///
  /// In en, this message translates to:
  /// **'after iterations'**
  String get uncertaintyAfterIterations;

  /// No description provided for @uncertaintyConverged.
  ///
  /// In en, this message translates to:
  /// **'converged'**
  String get uncertaintyConverged;

  /// No description provided for @uncertaintyNotConverged.
  ///
  /// In en, this message translates to:
  /// **'not converged'**
  String get uncertaintyNotConverged;

  /// No description provided for @uncertaintyFiniteEstimate.
  ///
  /// In en, this message translates to:
  /// **'Finite empirical estimate.'**
  String get uncertaintyFiniteEstimate;

  /// No description provided for @shareToSocialTargets.
  ///
  /// In en, this message translates to:
  /// **'Share to X / Reddit'**
  String get shareToSocialTargets;

  /// No description provided for @tooltipShareImage.
  ///
  /// In en, this message translates to:
  /// **'Share image'**
  String get tooltipShareImage;

  /// No description provided for @wallpaperTitle.
  ///
  /// In en, this message translates to:
  /// **'Wallpaper'**
  String get wallpaperTitle;

  /// No description provided for @wallpaperAndroidNote.
  ///
  /// In en, this message translates to:
  /// **'Exports at your device’s native resolution and sets it as wallpaper.'**
  String get wallpaperAndroidNote;

  /// No description provided for @wallpaperIosNote.
  ///
  /// In en, this message translates to:
  /// **'iOS doesn’t allow apps to set wallpapers directly. We’ll save the image to Photos so you can set it from there.'**
  String get wallpaperIosNote;

  /// No description provided for @wallpaperTarget.
  ///
  /// In en, this message translates to:
  /// **'Target'**
  String get wallpaperTarget;

  /// No description provided for @wallpaperTargetHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get wallpaperTargetHome;

  /// No description provided for @wallpaperTargetLock.
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get wallpaperTargetLock;

  /// No description provided for @wallpaperTargetBoth.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get wallpaperTargetBoth;

  /// No description provided for @wallpaperPresets.
  ///
  /// In en, this message translates to:
  /// **'Presets'**
  String get wallpaperPresets;

  /// No description provided for @wallpaperPresetPlain.
  ///
  /// In en, this message translates to:
  /// **'Plain'**
  String get wallpaperPresetPlain;

  /// No description provided for @wallpaperPresetHome.
  ///
  /// In en, this message translates to:
  /// **'Home optimized'**
  String get wallpaperPresetHome;

  /// No description provided for @wallpaperPresetLock.
  ///
  /// In en, this message translates to:
  /// **'Lock optimized'**
  String get wallpaperPresetLock;

  /// No description provided for @wallpaperSaveCopy.
  ///
  /// In en, this message translates to:
  /// **'Save a copy'**
  String get wallpaperSaveCopy;

  /// No description provided for @wallpaperSaveCopySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Also saves a copy to your gallery.'**
  String get wallpaperSaveCopySubtitle;

  /// No description provided for @wallpaperApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get wallpaperApply;

  /// No description provided for @wallpaperApplied.
  ///
  /// In en, this message translates to:
  /// **'Wallpaper ready'**
  String get wallpaperApplied;

  /// No description provided for @wallpaperSavedToPhotos.
  ///
  /// In en, this message translates to:
  /// **'Saved to Photos'**
  String get wallpaperSavedToPhotos;

  /// No description provided for @wallpaperFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t apply wallpaper'**
  String get wallpaperFailed;

  /// No description provided for @wallpaperAppliedCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Wallpaper ready, but the copy couldn’t be saved'**
  String get wallpaperAppliedCopyFailed;

  /// No description provided for @wallpaperCopySavedAppFolderOnly.
  ///
  /// In en, this message translates to:
  /// **'The copy was saved in the app folder only.'**
  String get wallpaperCopySavedAppFolderOnly;

  /// No description provided for @wallpaperFailedWithError.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t apply wallpaper: {error}'**
  String wallpaperFailedWithError(Object error);

  /// No description provided for @presetDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get presetDefault;

  /// No description provided for @presetClassic.
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get presetClassic;

  /// No description provided for @presetSoftGlow.
  ///
  /// In en, this message translates to:
  /// **'Soft Glow'**
  String get presetSoftGlow;

  /// No description provided for @presetPsychedelic.
  ///
  /// In en, this message translates to:
  /// **'Psychedelic'**
  String get presetPsychedelic;

  /// No description provided for @presetDeepBloom.
  ///
  /// In en, this message translates to:
  /// **'Deep Bloom'**
  String get presetDeepBloom;

  /// No description provided for @tooltipExpand.
  ///
  /// In en, this message translates to:
  /// **'Expand'**
  String get tooltipExpand;

  /// No description provided for @tooltipCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get tooltipCollapse;

  /// No description provided for @tooltipPreviousParameter.
  ///
  /// In en, this message translates to:
  /// **'Previous parameter'**
  String get tooltipPreviousParameter;

  /// No description provided for @tooltipNextParameter.
  ///
  /// In en, this message translates to:
  /// **'Next parameter'**
  String get tooltipNextParameter;

  /// No description provided for @errorOverlayNotReady.
  ///
  /// In en, this message translates to:
  /// **'Overlay not ready'**
  String get errorOverlayNotReady;

  /// No description provided for @errorCameraNotReady.
  ///
  /// In en, this message translates to:
  /// **'Camera not ready'**
  String get errorCameraNotReady;

  /// No description provided for @shaderLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load shader'**
  String get shaderLoadFailed;

  /// No description provided for @contextMenuResetView.
  ///
  /// In en, this message translates to:
  /// **'Reset View'**
  String get contextMenuResetView;

  /// No description provided for @contextMenuOpenControls.
  ///
  /// In en, this message translates to:
  /// **'Open Controls'**
  String get contextMenuOpenControls;

  /// No description provided for @contextMenuOpenPresets.
  ///
  /// In en, this message translates to:
  /// **'Open Presets'**
  String get contextMenuOpenPresets;

  /// No description provided for @contextMenuRandomize.
  ///
  /// In en, this message translates to:
  /// **'Randomize'**
  String get contextMenuRandomize;

  /// No description provided for @contextMenuExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get contextMenuExport;

  /// No description provided for @gestureDoubleTapReset.
  ///
  /// In en, this message translates to:
  /// **'View reset'**
  String get gestureDoubleTapReset;

  /// No description provided for @exportActionSaveImage.
  ///
  /// In en, this message translates to:
  /// **'Save image'**
  String get exportActionSaveImage;

  /// No description provided for @exportActionSaveAndShare.
  ///
  /// In en, this message translates to:
  /// **'Save & share'**
  String get exportActionSaveAndShare;

  /// No description provided for @exportSaveLocationHint.
  ///
  /// In en, this message translates to:
  /// **'Saves to Pictures/FractalForge. No storage permission prompt.'**
  String get exportSaveLocationHint;

  /// No description provided for @exportFormatFallbackPng.
  ///
  /// In en, this message translates to:
  /// **'PNG fallback'**
  String get exportFormatFallbackPng;

  /// No description provided for @exportSavedShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Export saved. Sharing did not open; try sharing the saved image from Photos.'**
  String get exportSavedShareFailed;

  /// No description provided for @accessibilityTitle.
  ///
  /// In en, this message translates to:
  /// **'Accessibility'**
  String get accessibilityTitle;

  /// No description provided for @accessibilityHighContrast.
  ///
  /// In en, this message translates to:
  /// **'High Contrast'**
  String get accessibilityHighContrast;

  /// No description provided for @accessibilityHighContrastHint.
  ///
  /// In en, this message translates to:
  /// **'Use bright colors with maximum contrast'**
  String get accessibilityHighContrastHint;

  /// No description provided for @accessibilityReducedMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduced Motion'**
  String get accessibilityReducedMotion;

  /// No description provided for @accessibilityReducedMotionHint.
  ///
  /// In en, this message translates to:
  /// **'Minimize animations and transitions'**
  String get accessibilityReducedMotionHint;

  /// No description provided for @accessibilityLargeTargets.
  ///
  /// In en, this message translates to:
  /// **'Large Touch Targets'**
  String get accessibilityLargeTargets;

  /// No description provided for @accessibilityLargeTargetsHint.
  ///
  /// In en, this message translates to:
  /// **'Increase size of interactive elements'**
  String get accessibilityLargeTargetsHint;

  /// No description provided for @accessibilityZoomButtons.
  ///
  /// In en, this message translates to:
  /// **'Zoom Buttons'**
  String get accessibilityZoomButtons;

  /// No description provided for @accessibilityZoomButtonsHint.
  ///
  /// In en, this message translates to:
  /// **'Show zoom in and zoom out buttons in the fractal viewer'**
  String get accessibilityZoomButtonsHint;

  /// No description provided for @accessibilityZoomSizeComparison.
  ///
  /// In en, this message translates to:
  /// **'Zoom Size Comparison'**
  String get accessibilityZoomSizeComparison;

  /// No description provided for @accessibilityZoomSizeComparisonHint.
  ///
  /// In en, this message translates to:
  /// **'Compare the 2D view with familiar sizes, assuming the starting view is one metre wide.'**
  String get accessibilityZoomSizeComparisonHint;

  /// Compact power-of-ten zoom. The exponent contains superscript digits.
  ///
  /// In en, this message translates to:
  /// **'10{exponent}×'**
  String viewerZoomPower(String exponent);

  /// Spoken power-of-ten zoom. The exponent is an ordinary number.
  ///
  /// In en, this message translates to:
  /// **'Zoom about 10 to the power of {exponent}.'**
  String viewerZoomPowerSpoken(int exponent);

  /// Hypothetical width for a 2D zoom decade, using a one-metre opening view.
  ///
  /// In en, this message translates to:
  /// **'If the starting view were 1 metre wide, this view would be about {size, select, metre{one metre wide} tenCentimetres{as wide as ten centimetres on a ruler} centimetre{as wide as one centimetre on a ruler} millimetre{as wide as the gap between millimetre marks on a ruler} hair{the width of a human hair} redBloodCell{the width of a red blood cell} bacterium{the width of a bacterium} influenzaVirus{the width of a flu virus} antibody{the width of an antibody} glucoseMolecule{the width of a glucose molecule} hydrogenAtom{the width of a hydrogen atom} tenthOfAtom{a tenth of the width of a hydrogen atom} other{a hundredth of the width of a hydrogen atom}}.'**
  String viewerZoomSizeComparison(String size);

  /// No description provided for @accessibilityScreenReaderActive.
  ///
  /// In en, this message translates to:
  /// **'Screen reader is active'**
  String get accessibilityScreenReaderActive;

  /// No description provided for @accessibilitySystemReducedMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduced motion is enabled at system level'**
  String get accessibilitySystemReducedMotion;

  /// No description provided for @accessibilitySystemHighContrast.
  ///
  /// In en, this message translates to:
  /// **'High contrast is enabled at system level'**
  String get accessibilitySystemHighContrast;

  /// No description provided for @soundEffectsTitle.
  ///
  /// In en, this message translates to:
  /// **'Sound Effects'**
  String get soundEffectsTitle;

  /// No description provided for @soundEffectsEnabled.
  ///
  /// In en, this message translates to:
  /// **'UI Sounds'**
  String get soundEffectsEnabled;

  /// No description provided for @soundEffectsEnabledHint.
  ///
  /// In en, this message translates to:
  /// **'Play subtle sounds for button taps and transitions'**
  String get soundEffectsEnabledHint;

  /// No description provided for @soundEffectsVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get soundEffectsVolume;

  /// No description provided for @semanticFractalViewer.
  ///
  /// In en, this message translates to:
  /// **'Interactive fractal viewer. Pinch to zoom, drag to pan.'**
  String get semanticFractalViewer;

  /// No description provided for @semanticFractalCard.
  ///
  /// In en, this message translates to:
  /// **'{name} fractal, {dimension}'**
  String semanticFractalCard(Object name, Object dimension);

  /// Accessible label for the copy of a catalog card in the Start here section; the same fractal also appears in its family section.
  ///
  /// In en, this message translates to:
  /// **'{name} fractal, {dimension}, in Start here'**
  String semanticFractalCardStartHere(String name, String dimension);

  /// No description provided for @semanticSlider.
  ///
  /// In en, this message translates to:
  /// **'{label} slider. Current value: {value}. Minimum: {min}, Maximum: {max}'**
  String semanticSlider(Object label, Object value, Object min, Object max);

  /// No description provided for @semanticNavExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore tab. Browse fractal catalog.'**
  String get semanticNavExplore;

  /// No description provided for @semanticBackButton.
  ///
  /// In en, this message translates to:
  /// **'Go back to previous screen'**
  String get semanticBackButton;

  /// No description provided for @semanticCloseButton.
  ///
  /// In en, this message translates to:
  /// **'Close this dialog'**
  String get semanticCloseButton;

  /// No description provided for @semanticSearchField.
  ///
  /// In en, this message translates to:
  /// **'Search fractals by name'**
  String get semanticSearchField;

  /// No description provided for @semanticExportButton.
  ///
  /// In en, this message translates to:
  /// **'Export current fractal as image'**
  String get semanticExportButton;

  /// No description provided for @semanticControlsButton.
  ///
  /// In en, this message translates to:
  /// **'Open fractal parameter controls'**
  String get semanticControlsButton;

  /// No description provided for @semanticPresetsButton.
  ///
  /// In en, this message translates to:
  /// **'Open saved presets'**
  String get semanticPresetsButton;

  /// No description provided for @semanticRandomizeButton.
  ///
  /// In en, this message translates to:
  /// **'Randomize all fractal parameters'**
  String get semanticRandomizeButton;

  /// No description provided for @semanticResetViewButton.
  ///
  /// In en, this message translates to:
  /// **'Reset view to default position'**
  String get semanticResetViewButton;

  /// No description provided for @semanticResetParamsButton.
  ///
  /// In en, this message translates to:
  /// **'Reset all parameters to defaults'**
  String get semanticResetParamsButton;

  /// No description provided for @semanticZoomLevel.
  ///
  /// In en, this message translates to:
  /// **'Zoom level: {percent} percent'**
  String semanticZoomLevel(Object percent);

  /// No description provided for @semanticLoadingShaders.
  ///
  /// In en, this message translates to:
  /// **'Loading fractal shaders, please wait'**
  String get semanticLoadingShaders;

  /// No description provided for @semanticExportProgress.
  ///
  /// In en, this message translates to:
  /// **'Exporting image, {percent} percent complete'**
  String semanticExportProgress(Object percent);

  /// No description provided for @announceFractalLoaded.
  ///
  /// In en, this message translates to:
  /// **'{name} fractal loaded'**
  String announceFractalLoaded(Object name);

  /// No description provided for @announcePresetApplied.
  ///
  /// In en, this message translates to:
  /// **'Preset {name} applied'**
  String announcePresetApplied(Object name);

  /// No description provided for @announceExportComplete.
  ///
  /// In en, this message translates to:
  /// **'Export complete'**
  String get announceExportComplete;

  /// No description provided for @announceViewReset.
  ///
  /// In en, this message translates to:
  /// **'View reset to default'**
  String get announceViewReset;

  /// No description provided for @announceParamsRandomized.
  ///
  /// In en, this message translates to:
  /// **'Parameters randomized'**
  String get announceParamsRandomized;

  /// No description provided for @semanticSplashScreen.
  ///
  /// In en, this message translates to:
  /// **'Fractal Forge splash screen'**
  String get semanticSplashScreen;

  /// No description provided for @splashTagline.
  ///
  /// In en, this message translates to:
  /// **'Explore infinite mathematical patterns'**
  String get splashTagline;

  /// No description provided for @semanticOnboardingProgress.
  ///
  /// In en, this message translates to:
  /// **'Onboarding progress, step {step} of {total}'**
  String semanticOnboardingProgress(Object step, Object total);

  /// No description provided for @tooltipExitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit fullscreen view'**
  String get tooltipExitFullscreen;

  /// No description provided for @announceEnteredFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Entered fullscreen view'**
  String get announceEnteredFullscreen;

  /// No description provided for @announceExitedFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exited fullscreen view'**
  String get announceExitedFullscreen;

  /// No description provided for @shareViewLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Share view link'**
  String get shareViewLinkTitle;

  /// No description provided for @shareViewLinkDescription.
  ///
  /// In en, this message translates to:
  /// **'Send an interactive view that others can open and explore. To share an image, use Export image.'**
  String get shareViewLinkDescription;

  /// No description provided for @shareViewLinkCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get shareViewLinkCopy;

  /// No description provided for @shareViewLinkShare.
  ///
  /// In en, this message translates to:
  /// **'Share link'**
  String get shareViewLinkShare;

  /// No description provided for @shareViewLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'{action} failed: {error}'**
  String shareViewLinkFailed(String action, String error);

  /// No description provided for @shareViewLinkPreviewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Preview unavailable'**
  String get shareViewLinkPreviewUnavailable;

  /// No description provided for @shareFullLinkShow.
  ///
  /// In en, this message translates to:
  /// **'Show full link'**
  String get shareFullLinkShow;

  /// No description provided for @shareFullLinkHide.
  ///
  /// In en, this message translates to:
  /// **'Hide full link'**
  String get shareFullLinkHide;

  /// No description provided for @shareTitle.
  ///
  /// In en, this message translates to:
  /// **'Share Fractal'**
  String get shareTitle;

  /// No description provided for @shareSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Check out this {fractalName} fractal I created!'**
  String shareSubtitle(Object fractalName);

  /// No description provided for @tooltipShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get tooltipShare;

  /// No description provided for @shareExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Share & export'**
  String get shareExportTitle;

  /// No description provided for @shareLinkAction.
  ///
  /// In en, this message translates to:
  /// **'Copy view link'**
  String get shareLinkAction;

  /// No description provided for @actionCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get actionCopy;

  /// No description provided for @actionShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get actionShare;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied to clipboard'**
  String get linkCopied;

  /// No description provided for @shareMessage.
  ///
  /// In en, this message translates to:
  /// **'Check out this {fractalName} fractal! {link}'**
  String shareMessage(Object fractalName, Object link);

  /// No description provided for @shareSubject.
  ///
  /// In en, this message translates to:
  /// **'{fractalName} Fractal - Flutter Fractals'**
  String shareSubject(Object fractalName);

  /// No description provided for @videoExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export Video'**
  String get videoExportTitle;

  /// No description provided for @videoPresetQuickGif.
  ///
  /// In en, this message translates to:
  /// **'Quick GIF'**
  String get videoPresetQuickGif;

  /// No description provided for @videoPresetSocial.
  ///
  /// In en, this message translates to:
  /// **'Social'**
  String get videoPresetSocial;

  /// No description provided for @videoPresetHighQuality.
  ///
  /// In en, this message translates to:
  /// **'High Quality'**
  String get videoPresetHighQuality;

  /// No description provided for @videoPresetLoop.
  ///
  /// In en, this message translates to:
  /// **'Loop GIF'**
  String get videoPresetLoop;

  /// No description provided for @videoTabAnimation.
  ///
  /// In en, this message translates to:
  /// **'Animation'**
  String get videoTabAnimation;

  /// No description provided for @videoTabQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get videoTabQuality;

  /// No description provided for @videoTabAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get videoTabAdvanced;

  /// No description provided for @videoAnimationType.
  ///
  /// In en, this message translates to:
  /// **'Animation Type'**
  String get videoAnimationType;

  /// No description provided for @videoDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get videoDuration;

  /// No description provided for @videoFrames.
  ///
  /// In en, this message translates to:
  /// **'frames'**
  String get videoFrames;

  /// No description provided for @videoZoomFactor.
  ///
  /// In en, this message translates to:
  /// **'Zoom Factor'**
  String get videoZoomFactor;

  /// No description provided for @videoEasing.
  ///
  /// In en, this message translates to:
  /// **'Easing'**
  String get videoEasing;

  /// No description provided for @videoParameterSweep.
  ///
  /// In en, this message translates to:
  /// **'Parameter Sweep'**
  String get videoParameterSweep;

  /// No description provided for @videoSelectParameter.
  ///
  /// In en, this message translates to:
  /// **'Select Parameter'**
  String get videoSelectParameter;

  /// No description provided for @videoSweepStart.
  ///
  /// In en, this message translates to:
  /// **'Start Value'**
  String get videoSweepStart;

  /// No description provided for @videoSweepEnd.
  ///
  /// In en, this message translates to:
  /// **'End Value'**
  String get videoSweepEnd;

  /// No description provided for @videoPingPong.
  ///
  /// In en, this message translates to:
  /// **'Ping-Pong'**
  String get videoPingPong;

  /// No description provided for @videoPingPongHint.
  ///
  /// In en, this message translates to:
  /// **'Animate back to start value'**
  String get videoPingPongHint;

  /// No description provided for @videoFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get videoFormat;

  /// No description provided for @videoResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get videoResolution;

  /// No description provided for @videoFrameRate.
  ///
  /// In en, this message translates to:
  /// **'Frame Rate'**
  String get videoFrameRate;

  /// No description provided for @videoQualityPreset.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get videoQualityPreset;

  /// No description provided for @videoLoop.
  ///
  /// In en, this message translates to:
  /// **'Loop'**
  String get videoLoop;

  /// No description provided for @videoLoopHint.
  ///
  /// In en, this message translates to:
  /// **'Repeat animation continuously'**
  String get videoLoopHint;

  /// No description provided for @videoWatermark.
  ///
  /// In en, this message translates to:
  /// **'Add Watermark'**
  String get videoWatermark;

  /// No description provided for @videoWatermarkHint.
  ///
  /// In en, this message translates to:
  /// **'Add \'Flutter Fractals\' branding'**
  String get videoWatermarkHint;

  /// No description provided for @videoEstimatedOutput.
  ///
  /// In en, this message translates to:
  /// **'Estimated Output'**
  String get videoEstimatedOutput;

  /// No description provided for @videoTotalFrames.
  ///
  /// In en, this message translates to:
  /// **'Total Frames'**
  String get videoTotalFrames;

  /// No description provided for @videoEstimatedSize.
  ///
  /// In en, this message translates to:
  /// **'Est. File Size'**
  String get videoEstimatedSize;

  /// No description provided for @videoExportNow.
  ///
  /// In en, this message translates to:
  /// **'Export Video'**
  String get videoExportNow;

  /// No description provided for @videoExporting.
  ///
  /// In en, this message translates to:
  /// **'Exporting video...'**
  String get videoExporting;

  /// No description provided for @videoExportProgress.
  ///
  /// In en, this message translates to:
  /// **'Rendering frame {current} of {total}'**
  String videoExportProgress(Object current, Object total);

  /// No description provided for @videoExportComplete.
  ///
  /// In en, this message translates to:
  /// **'Video exported successfully'**
  String get videoExportComplete;

  /// No description provided for @videoExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Video export failed: {error}'**
  String videoExportFailed(Object error);

  /// No description provided for @tooltipExportVideo.
  ///
  /// In en, this message translates to:
  /// **'Export Video'**
  String get tooltipExportVideo;

  /// No description provided for @tooltipOpenHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get tooltipOpenHistory;

  /// Live semantics announcement while auto-pilot yields to manual zoom alignment
  ///
  /// In en, this message translates to:
  /// **'Auto-pilot paused. Align zoom with the center crosshair.'**
  String get autoPilotAlignmentLabel;

  /// No description provided for @autoExploreTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-Explore'**
  String get autoExploreTitle;

  /// No description provided for @autoExploreSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically discover interesting areas'**
  String get autoExploreSubtitle;

  /// No description provided for @autoExplorePausedUserCorrection.
  ///
  /// In en, this message translates to:
  /// **'Auto-pilot paused while you adjust the view.'**
  String get autoExplorePausedUserCorrection;

  /// No description provided for @autoExploreZoomOnlyDescription.
  ///
  /// In en, this message translates to:
  /// **'Auto Explore pans toward detail in 2D fractals. In 3D, it only zooms.'**
  String get autoExploreZoomOnlyDescription;

  /// No description provided for @autoExploreMiniCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'Dive to a mini copy'**
  String get autoExploreMiniCopyTitle;

  /// No description provided for @autoExploreMiniCopyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not plan a mini copy dive. Zoom out and try again, or turn off mini copy dives.'**
  String get autoExploreMiniCopyUnavailable;

  /// No description provided for @autoExploreContinueTitle.
  ///
  /// In en, this message translates to:
  /// **'Continue to next fractal'**
  String get autoExploreContinueTitle;

  /// No description provided for @autoExploreContinueSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Explore a random fractal after each dive.'**
  String get autoExploreContinueSubtitle;

  /// No description provided for @autoExploreTourLength.
  ///
  /// In en, this message translates to:
  /// **'Tour length'**
  String get autoExploreTourLength;

  /// No description provided for @autoExploreEndlessTour.
  ///
  /// In en, this message translates to:
  /// **'Endless'**
  String get autoExploreEndlessTour;

  /// No description provided for @autoExploreTourFinished.
  ///
  /// In en, this message translates to:
  /// **'Tour finished'**
  String get autoExploreTourFinished;

  /// No description provided for @autoExploreContinueTour.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get autoExploreContinueTour;

  /// No description provided for @actionResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get actionResume;

  /// No description provided for @tooltipStartExplore.
  ///
  /// In en, this message translates to:
  /// **'Start auto-explore'**
  String get tooltipStartExplore;

  /// No description provided for @tooltipPauseExplore.
  ///
  /// In en, this message translates to:
  /// **'Pause auto-explore'**
  String get tooltipPauseExplore;

  /// No description provided for @statusIdle.
  ///
  /// In en, this message translates to:
  /// **'Ready to explore'**
  String get statusIdle;

  /// No description provided for @statusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get statusPaused;

  /// No description provided for @statusExploring.
  ///
  /// In en, this message translates to:
  /// **'Exploring...'**
  String get statusExploring;

  /// No description provided for @speedLabel.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get speedLabel;

  /// No description provided for @speedSlow.
  ///
  /// In en, this message translates to:
  /// **'Slow'**
  String get speedSlow;

  /// No description provided for @speedFast.
  ///
  /// In en, this message translates to:
  /// **'Fast'**
  String get speedFast;

  /// No description provided for @actionPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get actionPlay;

  /// No description provided for @actionPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get actionPause;

  /// No description provided for @actionStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get actionStop;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @historyPosition.
  ///
  /// In en, this message translates to:
  /// **'{current} of {total}'**
  String historyPosition(Object current, Object total);

  /// No description provided for @historyGoBack.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get historyGoBack;

  /// No description provided for @historyGoForward.
  ///
  /// In en, this message translates to:
  /// **'Go forward'**
  String get historyGoForward;

  /// No description provided for @historyTabHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTabHistory;

  /// No description provided for @historyTabFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get historyTabFavorites;

  /// No description provided for @historyEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No history yet'**
  String get historyEmptyTitle;

  /// No description provided for @historyEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start exploring fractals to build your history'**
  String get historyEmptySubtitle;

  /// No description provided for @favoritesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet'**
  String get favoritesEmptyTitle;

  /// No description provided for @favoritesEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save your favorite views to access them quickly'**
  String get favoritesEmptySubtitle;

  /// No description provided for @saveFavoriteTitle.
  ///
  /// In en, this message translates to:
  /// **'Save Favorite'**
  String get saveFavoriteTitle;

  /// No description provided for @favoritePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Enter a name for this view'**
  String get favoritePlaceholder;

  /// No description provided for @buttonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get buttonCancel;

  /// No description provided for @buttonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get buttonSave;

  /// No description provided for @renameFavoriteTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename Favorite'**
  String get renameFavoriteTitle;

  /// No description provided for @deleteFavoriteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Favorite'**
  String get deleteFavoriteTitle;

  /// No description provided for @deleteFavoriteMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? This cannot be undone.'**
  String deleteFavoriteMessage(Object name);

  /// No description provided for @buttonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get buttonDelete;

  /// No description provided for @alreadyFavorite.
  ///
  /// In en, this message translates to:
  /// **'Already saved'**
  String get alreadyFavorite;

  /// No description provided for @saveAsFavorite.
  ///
  /// In en, this message translates to:
  /// **'Save as favorite'**
  String get saveAsFavorite;

  /// No description provided for @disable3dMessage.
  ///
  /// In en, this message translates to:
  /// **'3D fractals are disabled on this device.\n(Mandelbulb shader load stalls.)'**
  String get disable3dMessage;

  /// No description provided for @deepZoomCpuFallback.
  ///
  /// In en, this message translates to:
  /// **'Deep Zoom — tap for CPU precision'**
  String get deepZoomCpuFallback;

  /// No description provided for @rendererAuto.
  ///
  /// In en, this message translates to:
  /// **'Renderer preference: Auto'**
  String get rendererAuto;

  /// No description provided for @rendererCpu.
  ///
  /// In en, this message translates to:
  /// **'Renderer preference: CPU only'**
  String get rendererCpu;

  /// No description provided for @rendererGpu.
  ///
  /// In en, this message translates to:
  /// **'Renderer preference: GPU only (debug)'**
  String get rendererGpu;

  /// No description provided for @tooltipGpuDebug.
  ///
  /// In en, this message translates to:
  /// **'GPU debug report'**
  String get tooltipGpuDebug;

  /// No description provided for @tooltipRandomFractal.
  ///
  /// In en, this message translates to:
  /// **'Random Fractal'**
  String get tooltipRandomFractal;

  /// No description provided for @deletePresetTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Preset'**
  String get deletePresetTitle;

  /// No description provided for @deletePresetMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? This cannot be undone.'**
  String deletePresetMessage(Object name);

  /// No description provided for @presetDeleted.
  ///
  /// In en, this message translates to:
  /// **'Preset deleted'**
  String get presetDeleted;

  /// No description provided for @presetDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete preset'**
  String get presetDeleteFailed;

  /// No description provided for @renamePresetTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename Preset'**
  String get renamePresetTitle;

  /// No description provided for @renamePresetHint.
  ///
  /// In en, this message translates to:
  /// **'New preset name'**
  String get renamePresetHint;

  /// No description provided for @presetRenamed.
  ///
  /// In en, this message translates to:
  /// **'Preset renamed'**
  String get presetRenamed;

  /// No description provided for @presetRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t rename preset'**
  String get presetRenameFailed;

  /// No description provided for @tooltipDeletePreset.
  ///
  /// In en, this message translates to:
  /// **'Delete preset'**
  String get tooltipDeletePreset;

  /// No description provided for @tooltipRenamePreset.
  ///
  /// In en, this message translates to:
  /// **'Rename preset'**
  String get tooltipRenamePreset;

  /// No description provided for @quickActionSaveLocation.
  ///
  /// In en, this message translates to:
  /// **'Save location'**
  String get quickActionSaveLocation;

  /// No description provided for @quickActionOpenPresets.
  ///
  /// In en, this message translates to:
  /// **'Open presets'**
  String get quickActionOpenPresets;

  /// No description provided for @quickActionRandomFractal.
  ///
  /// In en, this message translates to:
  /// **'Random fractal'**
  String get quickActionRandomFractal;

  /// No description provided for @quickActionBackInHistory.
  ///
  /// In en, this message translates to:
  /// **'Back in view history'**
  String get quickActionBackInHistory;

  /// No description provided for @quickActionForwardInHistory.
  ///
  /// In en, this message translates to:
  /// **'Forward in view history'**
  String get quickActionForwardInHistory;

  /// No description provided for @quickActionRendererMode.
  ///
  /// In en, this message translates to:
  /// **'Renderer mode'**
  String get quickActionRendererMode;

  /// No description provided for @quickActionViewLogs.
  ///
  /// In en, this message translates to:
  /// **'View logs'**
  String get quickActionViewLogs;

  /// No description provided for @quickActionGpuDebugReport.
  ///
  /// In en, this message translates to:
  /// **'GPU debug report'**
  String get quickActionGpuDebugReport;

  /// No description provided for @debugReportOpenShaderLab.
  ///
  /// In en, this message translates to:
  /// **'Open Shader Lab'**
  String get debugReportOpenShaderLab;

  /// No description provided for @debugReportCopyJson.
  ///
  /// In en, this message translates to:
  /// **'Copy JSON'**
  String get debugReportCopyJson;

  /// No description provided for @rendererBackendTitle.
  ///
  /// In en, this message translates to:
  /// **'Renderer Backend'**
  String get rendererBackendTitle;

  /// No description provided for @rendererBackendSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose how fractals are rendered. Auto is recommended.'**
  String get rendererBackendSubtitle;

  /// No description provided for @rendererBackendAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get rendererBackendAuto;

  /// No description provided for @rendererBackendAutoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use GPU when healthy; fall back to CPU when needed.'**
  String get rendererBackendAutoSubtitle;

  /// No description provided for @rendererBackendCpuOnly.
  ///
  /// In en, this message translates to:
  /// **'CPU only (stable)'**
  String get rendererBackendCpuOnly;

  /// No description provided for @rendererBackendCpuOnlySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Always use the stable CPU renderer.'**
  String get rendererBackendCpuOnlySubtitle;

  /// No description provided for @rendererBackendGpuOnly.
  ///
  /// In en, this message translates to:
  /// **'GPU only (debug)'**
  String get rendererBackendGpuOnly;

  /// No description provided for @rendererBackendGpuOnlySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Always try GPU rendering. May show black/invalid output on some devices.'**
  String get rendererBackendGpuOnlySubtitle;

  /// No description provided for @cpuFallbackTryGpu.
  ///
  /// In en, this message translates to:
  /// **'Try GPU'**
  String get cpuFallbackTryGpu;

  /// No description provided for @cpuFallbackReport.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get cpuFallbackReport;

  /// No description provided for @cpuFallbackBannerMessage.
  ///
  /// In en, this message translates to:
  /// **'CPU fallback enabled (GPU output appeared black).'**
  String get cpuFallbackBannerMessage;

  /// No description provided for @looperTitle.
  ///
  /// In en, this message translates to:
  /// **'Camera looper'**
  String get looperTitle;

  /// No description provided for @looperKeyframeLoop.
  ///
  /// In en, this message translates to:
  /// **'A/B loop'**
  String get looperKeyframeLoop;

  /// No description provided for @looperSeamlessZoom.
  ///
  /// In en, this message translates to:
  /// **'Seamless zoom'**
  String get looperSeamlessZoom;

  /// No description provided for @looperSuggestMiniCopy.
  ///
  /// In en, this message translates to:
  /// **'Use a mini copy for B'**
  String get looperSuggestMiniCopy;

  /// No description provided for @looperMiniCopyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No deeper mini copy found. Set B manually or try a wider view for A.'**
  String get looperMiniCopyUnavailable;

  /// No description provided for @looperSeamlessDeeperB.
  ///
  /// In en, this message translates to:
  /// **'Zoom in farther, then set B again.'**
  String get looperSeamlessDeeperB;

  /// No description provided for @looperSeamlessUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Seamless zoom needs a shader-based 2D view. Use the A/B loop for this view.'**
  String get looperSeamlessUnsupported;

  /// No description provided for @looperCrossfade.
  ///
  /// In en, this message translates to:
  /// **'Seam crossfade'**
  String get looperCrossfade;

  /// No description provided for @looperCloseMatch.
  ///
  /// In en, this message translates to:
  /// **'Close match'**
  String get looperCloseMatch;

  /// No description provided for @looperPartialMatch.
  ///
  /// In en, this message translates to:
  /// **'Partial match'**
  String get looperPartialMatch;

  /// No description provided for @looperPoorMatch.
  ///
  /// In en, this message translates to:
  /// **'Poor match'**
  String get looperPoorMatch;

  /// No description provided for @looperSimilaritySemantics.
  ///
  /// In en, this message translates to:
  /// **'{match}. Mean greyscale difference: {difference} out of 255.'**
  String looperSimilaritySemantics(String match, double difference);

  /// No description provided for @looperSimilarityPending.
  ///
  /// In en, this message translates to:
  /// **'Checking the match…'**
  String get looperSimilarityPending;

  /// No description provided for @looperSimilarityUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Match estimate unavailable.'**
  String get looperSimilarityUnavailable;

  /// No description provided for @looperGifSummary.
  ///
  /// In en, this message translates to:
  /// **'GIF · {duration} · Repeats forever'**
  String looperGifSummary(String duration);

  /// No description provided for @looperSeamlessCpuPrecision.
  ///
  /// In en, this message translates to:
  /// **'This zoom needs a CPU renderer. Choose shallower keyframes or use the A/B loop.'**
  String get looperSeamlessCpuPrecision;

  /// No description provided for @looperCrossfadeValue.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String looperCrossfadeValue(int percent);

  /// No description provided for @looperSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save camera + parameter keyframes, then preview or export a looping GIF. Max 15s.'**
  String get looperSubtitle;

  /// No description provided for @looperSetStartHint.
  ///
  /// In en, this message translates to:
  /// **'Move to a starting view, then set A.'**
  String get looperSetStartHint;

  /// No description provided for @looperSetEndHint.
  ///
  /// In en, this message translates to:
  /// **'Move to the next view, then set B.'**
  String get looperSetEndHint;

  /// No description provided for @looperIdenticalKeyframes.
  ///
  /// In en, this message translates to:
  /// **'All keyframes are the same. Move the view or change a parameter, then set B again.'**
  String get looperIdenticalKeyframes;

  /// No description provided for @looperReadyStatus.
  ///
  /// In en, this message translates to:
  /// **'{count} keyframes ready. Preview the loop or export it.'**
  String looperReadyStatus(Object count);

  /// No description provided for @looperSetA.
  ///
  /// In en, this message translates to:
  /// **'Set A'**
  String get looperSetA;

  /// No description provided for @looperSetB.
  ///
  /// In en, this message translates to:
  /// **'Set B'**
  String get looperSetB;

  /// No description provided for @looperRandomizePoint.
  ///
  /// In en, this message translates to:
  /// **'Randomize {label}'**
  String looperRandomizePoint(Object label);

  /// No description provided for @looperPointRandomized.
  ///
  /// In en, this message translates to:
  /// **'Camera point {label} randomized. Preview is stopped.'**
  String looperPointRandomized(Object label);

  /// No description provided for @looperPointUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Camera point {label} unchanged: unavailable, invalid, or at its bounds.'**
  String looperPointUnchanged(Object label);

  /// No description provided for @looperAddRandomPoint.
  ///
  /// In en, this message translates to:
  /// **'Add random point'**
  String get looperAddRandomPoint;

  /// No description provided for @looperRandomUnavailableTrajectory.
  ///
  /// In en, this message translates to:
  /// **'Random camera points are unavailable while trajectory settings are active.'**
  String get looperRandomUnavailableTrajectory;

  /// No description provided for @looperUpdatePoint.
  ///
  /// In en, this message translates to:
  /// **'Update {label}'**
  String looperUpdatePoint(Object label);

  /// No description provided for @looperAddPoint.
  ///
  /// In en, this message translates to:
  /// **'Add {label}'**
  String looperAddPoint(Object label);

  /// No description provided for @looperRemovePoint.
  ///
  /// In en, this message translates to:
  /// **'Remove keyframe {label}'**
  String looperRemovePoint(Object label);

  /// No description provided for @looperDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get looperDuration;

  /// No description provided for @looperDurationValue.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s / 15s max'**
  String looperDurationValue(Object seconds);

  /// No description provided for @looperSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String looperSeconds(Object seconds);

  /// No description provided for @looperPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get looperPreview;

  /// No description provided for @looperStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get looperStop;

  /// No description provided for @looperExportGif.
  ///
  /// In en, this message translates to:
  /// **'Export GIF'**
  String get looperExportGif;

  /// No description provided for @looperShareLoopTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The loop was too large for the link.'**
  String get looperShareLoopTooLarge;

  /// No description provided for @looperExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Looper GIF exported'**
  String get looperExportSuccess;

  /// No description provided for @looperExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Looper GIF export failed: {error}'**
  String looperExportFailed(Object error);

  /// No description provided for @looperExportSavedShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Looper GIF saved. Sharing did not open; share the saved file manually.'**
  String get looperExportSavedShareFailed;

  /// No description provided for @shaderErrorTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try Again'**
  String get shaderErrorTryAgain;

  /// No description provided for @shaderErrorGoBack.
  ///
  /// In en, this message translates to:
  /// **'Go Back'**
  String get shaderErrorGoBack;

  /// No description provided for @logViewerTitle.
  ///
  /// In en, this message translates to:
  /// **'Log ({filtered}/{total})'**
  String logViewerTitle(Object filtered, Object total);

  /// No description provided for @logExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export Log ({count} entries)'**
  String logExportTitle(Object count);

  /// No description provided for @logCopyText.
  ///
  /// In en, this message translates to:
  /// **'Copy Text'**
  String get logCopyText;

  /// No description provided for @logShareText.
  ///
  /// In en, this message translates to:
  /// **'Share Text'**
  String get logShareText;

  /// No description provided for @logShareJson.
  ///
  /// In en, this message translates to:
  /// **'Share JSON'**
  String get logShareJson;

  /// No description provided for @logCopied.
  ///
  /// In en, this message translates to:
  /// **'Log copied to clipboard'**
  String get logCopied;

  /// No description provided for @logShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Share failed: {error}'**
  String logShareFailed(Object error);

  /// No description provided for @logFilterTooltip.
  ///
  /// In en, this message translates to:
  /// **'Filter level'**
  String get logFilterTooltip;

  /// No description provided for @logFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get logFilterAll;

  /// No description provided for @logFilterDebug.
  ///
  /// In en, this message translates to:
  /// **'Debug+'**
  String get logFilterDebug;

  /// No description provided for @logFilterInfo.
  ///
  /// In en, this message translates to:
  /// **'Info+'**
  String get logFilterInfo;

  /// No description provided for @logFilterWarn.
  ///
  /// In en, this message translates to:
  /// **'Warn+'**
  String get logFilterWarn;

  /// No description provided for @logFilterError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get logFilterError;

  /// No description provided for @logNoEntries.
  ///
  /// In en, this message translates to:
  /// **'No log entries'**
  String get logNoEntries;

  /// No description provided for @logTooltipExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get logTooltipExport;

  /// No description provided for @logTooltipClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get logTooltipClear;

  /// No description provided for @exportSimpleModeHint.
  ///
  /// In en, this message translates to:
  /// **'Simple mode — choose a quick preset, then tap Save image or Save & share.'**
  String get exportSimpleModeHint;

  /// No description provided for @exportCustomizeModeHint.
  ///
  /// In en, this message translates to:
  /// **'Customization enabled — full export controls visible.'**
  String get exportCustomizeModeHint;

  /// No description provided for @exportButtonSimple.
  ///
  /// In en, this message translates to:
  /// **'Simple'**
  String get exportButtonSimple;

  /// No description provided for @exportButtonCustomize.
  ///
  /// In en, this message translates to:
  /// **'Customize'**
  String get exportButtonCustomize;

  /// No description provided for @exportFormatPng.
  ///
  /// In en, this message translates to:
  /// **'PNG'**
  String get exportFormatPng;

  /// No description provided for @exportFormatJpg.
  ///
  /// In en, this message translates to:
  /// **'JPG'**
  String get exportFormatJpg;

  /// No description provided for @exportFormatWebp.
  ///
  /// In en, this message translates to:
  /// **'WebP'**
  String get exportFormatWebp;

  /// No description provided for @homeLinkBusy.
  ///
  /// In en, this message translates to:
  /// **'Finish the current operation, then open the link again.'**
  String get homeLinkBusy;

  /// No description provided for @homeLinkRenderUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'The previous viewer did not finish rendering, so the link was not opened.'**
  String get homeLinkRenderUnconfirmed;

  /// No description provided for @homeOpenLinkAnyway.
  ///
  /// In en, this message translates to:
  /// **'Open link anyway'**
  String get homeOpenLinkAnyway;

  /// No description provided for @homeUnknownFractalType.
  ///
  /// In en, this message translates to:
  /// **'Unknown fractal type: {type}'**
  String homeUnknownFractalType(Object type);

  /// No description provided for @homeFractalCountBadge.
  ///
  /// In en, this message translates to:
  /// **'1106 fractals'**
  String get homeFractalCountBadge;

  /// No description provided for @catalogAllFractals.
  ///
  /// In en, this message translates to:
  /// **'All Fractals'**
  String get catalogAllFractals;

  /// No description provided for @catalogCategoriesScrollForward.
  ///
  /// In en, this message translates to:
  /// **'More categories'**
  String get catalogCategoriesScrollForward;

  /// No description provided for @catalogCategoriesScrollBack.
  ///
  /// In en, this message translates to:
  /// **'Previous categories'**
  String get catalogCategoriesScrollBack;

  /// No description provided for @catalogFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get catalogFilterAll;

  /// No description provided for @catalogFilterSortOrder.
  ///
  /// In en, this message translates to:
  /// **'Sort order'**
  String get catalogFilterSortOrder;

  /// No description provided for @catalogSortByCategory.
  ///
  /// In en, this message translates to:
  /// **'By Category'**
  String get catalogSortByCategory;

  /// No description provided for @catalogSortAlphabetical.
  ///
  /// In en, this message translates to:
  /// **'Alphabetical A-Z'**
  String get catalogSortAlphabetical;

  /// No description provided for @catalogSortAlphabeticalShort.
  ///
  /// In en, this message translates to:
  /// **'A-Z'**
  String get catalogSortAlphabeticalShort;

  /// No description provided for @catalogSwitchToList.
  ///
  /// In en, this message translates to:
  /// **'Switch to list view'**
  String get catalogSwitchToList;

  /// No description provided for @catalogSwitchToMiniatures.
  ///
  /// In en, this message translates to:
  /// **'Switch to miniatures'**
  String get catalogSwitchToMiniatures;

  /// No description provided for @catalogSwitchToGrid.
  ///
  /// In en, this message translates to:
  /// **'Switch to grid view'**
  String get catalogSwitchToGrid;

  /// No description provided for @catalogListView.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get catalogListView;

  /// No description provided for @catalogGridView.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get catalogGridView;

  /// No description provided for @catalogFeatured.
  ///
  /// In en, this message translates to:
  /// **'FEATURED'**
  String get catalogFeatured;

  /// No description provided for @catalogFilterCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get catalogFilterCategories;

  /// No description provided for @catalogResults.
  ///
  /// In en, this message translates to:
  /// **'Results'**
  String get catalogResults;

  /// No description provided for @catalogCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get catalogCategories;

  /// No description provided for @actionClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get actionClearFilters;

  /// No description provided for @historyCurrentLocation.
  ///
  /// In en, this message translates to:
  /// **'HERE'**
  String get historyCurrentLocation;

  /// No description provided for @historySaveAsFavorite.
  ///
  /// In en, this message translates to:
  /// **'Save as favorite'**
  String get historySaveAsFavorite;

  /// No description provided for @historyUnnamed.
  ///
  /// In en, this message translates to:
  /// **'Unnamed'**
  String get historyUnnamed;

  /// No description provided for @historyRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get historyRename;

  /// No description provided for @historyDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get historyDelete;

  /// No description provided for @navBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get navBack;

  /// No description provided for @navDockZoomOutTooltip.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get navDockZoomOutTooltip;

  /// No description provided for @navDockZoomInTooltip.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get navDockZoomInTooltip;

  /// No description provided for @viewerSecondaryActionHint.
  ///
  /// In en, this message translates to:
  /// **'Long press or Shift+Enter opens the secondary action.'**
  String get viewerSecondaryActionHint;

  /// No description provided for @viewerSecondaryActionTouchHint.
  ///
  /// In en, this message translates to:
  /// **'Long press opens the secondary action.'**
  String get viewerSecondaryActionTouchHint;

  /// No description provided for @viewerRandomizeShape.
  ///
  /// In en, this message translates to:
  /// **'Randomize shape'**
  String get viewerRandomizeShape;

  /// No description provided for @viewerRandomizeColors.
  ///
  /// In en, this message translates to:
  /// **'Randomize colors'**
  String get viewerRandomizeColors;

  /// No description provided for @viewerRandomizeHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to randomize. Hold to edit.'**
  String get viewerRandomizeHint;

  /// No description provided for @viewerDismissRandomHint.
  ///
  /// In en, this message translates to:
  /// **'Dismiss tip'**
  String get viewerDismissRandomHint;

  /// No description provided for @tooltipFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen view'**
  String get tooltipFullscreen;

  /// No description provided for @semanticSliderAdjust.
  ///
  /// In en, this message translates to:
  /// **'Adjust from {min} to {max}'**
  String semanticSliderAdjust(Object min, Object max);

  /// No description provided for @semanticSectionHeader.
  ///
  /// In en, this message translates to:
  /// **'{name} section, {count, plural, =1{1 fractal} other{{count} fractals}}'**
  String semanticSectionHeader(Object name, int count);

  /// Accessible label for a catalog filter chip; selection is exposed separately.
  ///
  /// In en, this message translates to:
  /// **'{label} filter, {count, plural, one{1 fractal} other{{count} fractals}}'**
  String semanticCatalogFilterChip(String label, int count);

  /// No description provided for @semanticControlsSectionHeader.
  ///
  /// In en, this message translates to:
  /// **'{title} controls section'**
  String semanticControlsSectionHeader(Object title);

  /// No description provided for @tooltipReportFractal.
  ///
  /// In en, this message translates to:
  /// **'Report fractal'**
  String get tooltipReportFractal;

  /// No description provided for @randomOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Random options'**
  String get randomOptionsTitle;

  /// No description provided for @randomOptionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle fractals, parameters, or colors. Pick categories.'**
  String get randomOptionsSubtitle;

  /// No description provided for @randomCategoriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Random categories'**
  String get randomCategoriesTitle;

  /// No description provided for @randomCategoriesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose the fractal categories random can pick from.'**
  String get randomCategoriesSubtitle;

  /// No description provided for @randomCategoriesAll.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get randomCategoriesAll;

  /// No description provided for @randomCategoriesRequired.
  ///
  /// In en, this message translates to:
  /// **'Keep at least one category selected.'**
  String get randomCategoriesRequired;

  /// No description provided for @randomOptionsCatalogDescription.
  ///
  /// In en, this message translates to:
  /// **'Switch to another catalog entry.'**
  String get randomOptionsCatalogDescription;

  /// No description provided for @randomOptionsParamsDescription.
  ///
  /// In en, this message translates to:
  /// **'Stay on this fractal and randomize its controls.'**
  String get randomOptionsParamsDescription;

  /// No description provided for @randomOptionsColors.
  ///
  /// In en, this message translates to:
  /// **'Random colors'**
  String get randomOptionsColors;

  /// No description provided for @randomOptionsColorsDescription.
  ///
  /// In en, this message translates to:
  /// **'Stay on this fractal and pick another palette.'**
  String get randomOptionsColorsDescription;

  /// No description provided for @exportOptionsSubtitleWithWallpaper.
  ///
  /// In en, this message translates to:
  /// **'Save, share, or fit the current render to your device.'**
  String get exportOptionsSubtitleWithWallpaper;

  /// No description provided for @exportOptionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save or share the current render.'**
  String get exportOptionsSubtitle;

  /// No description provided for @exportOptionsExportDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose resolution and transparent-background options.'**
  String get exportOptionsExportDescription;

  /// No description provided for @exportOptionsLinkDescription.
  ///
  /// In en, this message translates to:
  /// **'Copy a replayable link to this exact view.'**
  String get exportOptionsLinkDescription;

  /// No description provided for @exportOptionsImageDescription.
  ///
  /// In en, this message translates to:
  /// **'Render an image and send it to installed apps.'**
  String get exportOptionsImageDescription;

  /// No description provided for @exportOptionsWallpaperDescription.
  ///
  /// In en, this message translates to:
  /// **'Set this view as your home or lock screen wallpaper.'**
  String get exportOptionsWallpaperDescription;

  /// No description provided for @kaleidoscopeOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Kaleidoscope sections'**
  String get kaleidoscopeOptionsTitle;

  /// No description provided for @kaleidoscopeOptionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick a symmetry count and mirror behavior for this view.'**
  String get kaleidoscopeOptionsSubtitle;

  /// No description provided for @kaleidoscopeWedgeCount.
  ///
  /// In en, this message translates to:
  /// **'Wedge count'**
  String get kaleidoscopeWedgeCount;

  /// No description provided for @kaleidoscopeMirrorWedges.
  ///
  /// In en, this message translates to:
  /// **'Mirror wedges'**
  String get kaleidoscopeMirrorWedges;

  /// No description provided for @kaleidoscopeMirrorWedgesDescription.
  ///
  /// In en, this message translates to:
  /// **'Reflect each wedge for sharper radial symmetry.'**
  String get kaleidoscopeMirrorWedgesDescription;

  /// No description provided for @hudPalette.
  ///
  /// In en, this message translates to:
  /// **'Palette'**
  String get hudPalette;

  /// No description provided for @hudKaleidoscope.
  ///
  /// In en, this message translates to:
  /// **'Kaleidoscope'**
  String get hudKaleidoscope;

  /// No description provided for @hudRotation.
  ///
  /// In en, this message translates to:
  /// **'Rotation'**
  String get hudRotation;

  /// No description provided for @hudResetViewLabel.
  ///
  /// In en, this message translates to:
  /// **'Reset view'**
  String get hudResetViewLabel;

  /// No description provided for @hudResetParamsLabel.
  ///
  /// In en, this message translates to:
  /// **'Reset parameters'**
  String get hudResetParamsLabel;

  /// No description provided for @hudRandomizeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Randomize parameters'**
  String get hudRandomizeTooltip;

  /// No description provided for @hudSemanticKaleidoscopeSectors.
  ///
  /// In en, this message translates to:
  /// **'Kaleidoscope sectors'**
  String get hudSemanticKaleidoscopeSectors;

  /// No description provided for @hudSemanticKaleidoscopeRotation.
  ///
  /// In en, this message translates to:
  /// **'Kaleidoscope rotation'**
  String get hudSemanticKaleidoscopeRotation;

  /// No description provided for @palettePickerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a palette for this render.'**
  String get palettePickerSubtitle;

  /// No description provided for @settingsAccessibilitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'High contrast, reduced motion, large targets'**
  String get settingsAccessibilitySubtitle;

  /// No description provided for @settingsControlsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Adjust touch gestures and viewer tools'**
  String get settingsControlsSubtitle;

  /// No description provided for @controlsDragSensitivity.
  ///
  /// In en, this message translates to:
  /// **'Drag sensitivity'**
  String get controlsDragSensitivity;

  /// No description provided for @controlsDragSensitivityValue.
  ///
  /// In en, this message translates to:
  /// **'{factor}×'**
  String controlsDragSensitivityValue(double factor);

  /// No description provided for @controlsDoubleTapZoom.
  ///
  /// In en, this message translates to:
  /// **'Double-tap zoom'**
  String get controlsDoubleTapZoom;

  /// No description provided for @controlsViewerToolbar.
  ///
  /// In en, this message translates to:
  /// **'Viewer toolbar'**
  String get controlsViewerToolbar;

  /// No description provided for @controlsMoveToolUp.
  ///
  /// In en, this message translates to:
  /// **'Move {tool} up'**
  String controlsMoveToolUp(String tool);

  /// No description provided for @controlsMoveToolDown.
  ///
  /// In en, this message translates to:
  /// **'Move {tool} down'**
  String controlsMoveToolDown(String tool);

  /// No description provided for @settingsPaletteSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Customize color palettes'**
  String get settingsPaletteSubtitle;

  /// No description provided for @settingsFormulaLab.
  ///
  /// In en, this message translates to:
  /// **'Formula Lab'**
  String get settingsFormulaLab;

  /// No description provided for @settingsFormulaLabSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Write & preview custom FRM formulas'**
  String get settingsFormulaLabSubtitle;

  /// No description provided for @settingsDebugMode.
  ///
  /// In en, this message translates to:
  /// **'Debug mode'**
  String get settingsDebugMode;

  /// No description provided for @settingsDebugModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show the Report fractal button in the viewer'**
  String get settingsDebugModeSubtitle;

  /// No description provided for @ambientSound.
  ///
  /// In en, this message translates to:
  /// **'Ambient sound'**
  String get ambientSound;

  /// No description provided for @ambientSoundVolume.
  ///
  /// In en, this message translates to:
  /// **'Ambient sound volume'**
  String get ambientSoundVolume;

  /// No description provided for @ambientSoundVolumePercent.
  ///
  /// In en, this message translates to:
  /// **'Ambient sound volume: {percent}%'**
  String ambientSoundVolumePercent(int percent);

  /// No description provided for @ambientSoundUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Ambient sound unavailable. Turn it on again to retry.'**
  String get ambientSoundUnavailable;

  /// No description provided for @settingsExplorationReminder.
  ///
  /// In en, this message translates to:
  /// **'Exploration time reminder'**
  String get settingsExplorationReminder;

  /// No description provided for @settingsExplorationReminderInterval.
  ///
  /// In en, this message translates to:
  /// **'Reminder interval'**
  String get settingsExplorationReminderInterval;

  /// No description provided for @settingsExplorationReminderMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String settingsExplorationReminderMinutes(int minutes);

  /// No description provided for @viewerExplorationReminder.
  ///
  /// In en, this message translates to:
  /// **'You have been exploring for {minutes} minutes.'**
  String viewerExplorationReminder(int minutes);

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String settingsVersion(Object version);

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @settingsThemeDarkDescription.
  ///
  /// In en, this message translates to:
  /// **'Cosmic purple theme with dark gray background'**
  String get settingsThemeDarkDescription;

  /// No description provided for @settingsThemeOled.
  ///
  /// In en, this message translates to:
  /// **'OLED Black'**
  String get settingsThemeOled;

  /// No description provided for @settingsThemeOledDescription.
  ///
  /// In en, this message translates to:
  /// **'Pure black background for OLED displays'**
  String get settingsThemeOledDescription;

  /// No description provided for @settingsThemeHighContrast.
  ///
  /// In en, this message translates to:
  /// **'High Contrast'**
  String get settingsThemeHighContrast;

  /// No description provided for @settingsThemeHighContrastDescription.
  ///
  /// In en, this message translates to:
  /// **'Maximum contrast for accessibility'**
  String get settingsThemeHighContrastDescription;

  /// No description provided for @exportResolutionScreen.
  ///
  /// In en, this message translates to:
  /// **'Screen'**
  String get exportResolutionScreen;

  /// No description provided for @exportResolutionHd.
  ///
  /// In en, this message translates to:
  /// **'HD (1280×720)'**
  String get exportResolutionHd;

  /// No description provided for @exportResolutionFullHd.
  ///
  /// In en, this message translates to:
  /// **'Full HD (1920×1080)'**
  String get exportResolutionFullHd;

  /// No description provided for @exportResolutionQuadHd.
  ///
  /// In en, this message translates to:
  /// **'2K (2560×1440)'**
  String get exportResolutionQuadHd;

  /// No description provided for @exportResolution4k.
  ///
  /// In en, this message translates to:
  /// **'4K (3840×2160)'**
  String get exportResolution4k;

  /// No description provided for @exportResolutionInstagram.
  ///
  /// In en, this message translates to:
  /// **'Instagram (1080×1080)'**
  String get exportResolutionInstagram;

  /// No description provided for @exportResolutionInstagramStory.
  ///
  /// In en, this message translates to:
  /// **'Instagram Story (1080×1920)'**
  String get exportResolutionInstagramStory;

  /// No description provided for @exportResolutionTwitter.
  ///
  /// In en, this message translates to:
  /// **'Twitter (2400×1350)'**
  String get exportResolutionTwitter;

  /// No description provided for @exportResolutionCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get exportResolutionCustom;

  /// No description provided for @settingsColorTheme.
  ///
  /// In en, this message translates to:
  /// **'Color Theme'**
  String get settingsColorTheme;

  /// No description provided for @settingsColorThemeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a contrast and surface style.'**
  String get settingsColorThemeSubtitle;

  /// No description provided for @settingsAboutBlurb.
  ///
  /// In en, this message translates to:
  /// **'GPU-accelerated exploration of 1106 production fractals, with deep zoom and real-time rendering.'**
  String get settingsAboutBlurb;

  /// No description provided for @settingsSourceCode.
  ///
  /// In en, this message translates to:
  /// **'Source code'**
  String get settingsSourceCode;

  /// No description provided for @settingsSourceCodeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View Fractal Forge on GitHub ↗'**
  String get settingsSourceCodeSubtitle;

  /// No description provided for @settingsSourceCodeOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to open source code.'**
  String get settingsSourceCodeOpenFailed;

  /// No description provided for @settingsLicencesAndCredits.
  ///
  /// In en, this message translates to:
  /// **'Licences and credits'**
  String get settingsLicencesAndCredits;

  /// No description provided for @settingsLicencesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load licences and credits. Please try again.'**
  String get settingsLicencesLoadFailed;

  /// No description provided for @frmFormulaFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'FRM formula'**
  String get frmFormulaFieldLabel;

  /// No description provided for @frmRender.
  ///
  /// In en, this message translates to:
  /// **'Render'**
  String get frmRender;

  /// No description provided for @frmTapRenderToPreview.
  ///
  /// In en, this message translates to:
  /// **'Tap Render to preview'**
  String get frmTapRenderToPreview;

  /// No description provided for @frmSyntaxHelp.
  ///
  /// In en, this message translates to:
  /// **'Supports + - * / ^, functions (sqr, conj, exp, sin, …) and (re, im) literals with variables pixel / z / c. Escape defaults to |z|² > 4; add a line like cabs2(z) <= 4 to set your own.'**
  String get frmSyntaxHelp;

  /// No description provided for @debugReportTitle.
  ///
  /// In en, this message translates to:
  /// **'GPU Debug Report'**
  String get debugReportTitle;

  /// No description provided for @debugReportSavedReport.
  ///
  /// In en, this message translates to:
  /// **'Saved report: {path}'**
  String debugReportSavedReport(Object path);

  /// No description provided for @debugReportSavedScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Saved screenshot: {path}'**
  String debugReportSavedScreenshot(Object path);

  /// No description provided for @debugReportCopiedJson.
  ///
  /// In en, this message translates to:
  /// **'Copied GPU debug JSON to clipboard. Paste it into Telegram.'**
  String get debugReportCopiedJson;

  /// No description provided for @fractalReportSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved report: {path}'**
  String fractalReportSaved(Object path);

  /// No description provided for @fractalReportFailed.
  ///
  /// In en, this message translates to:
  /// **'Report failed: {error}'**
  String fractalReportFailed(Object error);

  /// No description provided for @reportDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Report rendering issue'**
  String get reportDialogTitle;

  /// No description provided for @reportDialogSymptoms.
  ///
  /// In en, this message translates to:
  /// **'Pick every symptom you see'**
  String get reportDialogSymptoms;

  /// No description provided for @reportDialogSymptomsHint.
  ///
  /// In en, this message translates to:
  /// **'This saves the current view, params, and tags.'**
  String get reportDialogSymptomsHint;

  /// No description provided for @reportDialogNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get reportDialogNotes;

  /// No description provided for @reportDialogNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Optional details for the fix pass'**
  String get reportDialogNotesHint;

  /// No description provided for @reportDialogCopyHint.
  ///
  /// In en, this message translates to:
  /// **'Select labels and add notes, then copy the report to an AI coding agent. Nothing is sent automatically.'**
  String get reportDialogCopyHint;

  /// No description provided for @reportDialogPreview.
  ///
  /// In en, this message translates to:
  /// **'Report preview'**
  String get reportDialogPreview;

  /// No description provided for @reportDialogCopiedText.
  ///
  /// In en, this message translates to:
  /// **'Report copied'**
  String get reportDialogCopiedText;

  /// No description provided for @reportDialogAiInstructions.
  ///
  /// In en, this message translates to:
  /// **'Please investigate and fix or improve this fractal in Flutter Fractal Forge based on the selected labels and notes below. Use the reproduction link and captured parameters/view to reproduce it. Renderer status describes the selected backend, not a measured performance result. Identify the cause, make a focused change, and verify it with relevant tests and rendering checks.'**
  String get reportDialogAiInstructions;

  /// No description provided for @reportDialogSave.
  ///
  /// In en, this message translates to:
  /// **'Save report'**
  String get reportDialogSave;

  /// No description provided for @reportDialogCopyJsonTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy report JSON'**
  String get reportDialogCopyJsonTitle;

  /// No description provided for @reportDialogCopiedJson.
  ///
  /// In en, this message translates to:
  /// **'Report JSON copied'**
  String get reportDialogCopiedJson;

  /// No description provided for @reportTagLowPerformance.
  ///
  /// In en, this message translates to:
  /// **'Low performance'**
  String get reportTagLowPerformance;

  /// No description provided for @reportTagWeakDeepZoom.
  ///
  /// In en, this message translates to:
  /// **'Weak deep zoom'**
  String get reportTagWeakDeepZoom;

  /// No description provided for @reportTagLowDetail.
  ///
  /// In en, this message translates to:
  /// **'Low detail'**
  String get reportTagLowDetail;

  /// No description provided for @reportTagNoImage.
  ///
  /// In en, this message translates to:
  /// **'No image'**
  String get reportTagNoImage;

  /// No description provided for @reportTagBadInitialView.
  ///
  /// In en, this message translates to:
  /// **'Bad initial view'**
  String get reportTagBadInitialView;

  /// No description provided for @reportTagBadDefaultParams.
  ///
  /// In en, this message translates to:
  /// **'Bad default params'**
  String get reportTagBadDefaultParams;

  /// No description provided for @reportTagNeedsMoreControlParams.
  ///
  /// In en, this message translates to:
  /// **'Needs more Control Params'**
  String get reportTagNeedsMoreControlParams;

  /// No description provided for @reportTagRandomizeBreaks.
  ///
  /// In en, this message translates to:
  /// **'Randomize breaks'**
  String get reportTagRandomizeBreaks;

  /// No description provided for @reportTagRemoveCandidate.
  ///
  /// In en, this message translates to:
  /// **'Remove candidate'**
  String get reportTagRemoveCandidate;

  /// No description provided for @reportTagBadThumbnail.
  ///
  /// In en, this message translates to:
  /// **'Bad thumbnail'**
  String get reportTagBadThumbnail;

  /// No description provided for @reportTagWrongFractal.
  ///
  /// In en, this message translates to:
  /// **'Wrong fractal'**
  String get reportTagWrongFractal;

  /// No description provided for @reportTagMissingShader.
  ///
  /// In en, this message translates to:
  /// **'Missing shader'**
  String get reportTagMissingShader;

  /// No description provided for @reportTagOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get reportTagOther;

  /// No description provided for @moduleZetaCriticalStrip.
  ///
  /// In en, this message translates to:
  /// **'Riemann Zeta Critical Strip'**
  String get moduleZetaCriticalStrip;

  /// No description provided for @zetaContours.
  ///
  /// In en, this message translates to:
  /// **'Colour contours'**
  String get zetaContours;

  /// No description provided for @zetaPhaseOnly.
  ///
  /// In en, this message translates to:
  /// **'Phase only'**
  String get zetaPhaseOnly;

  /// No description provided for @zetaPhaseAndModulus.
  ///
  /// In en, this message translates to:
  /// **'Phase + modulus bands'**
  String get zetaPhaseAndModulus;

  /// No description provided for @zetaGpuOnly.
  ///
  /// In en, this message translates to:
  /// **'This zeta plot requires its shader. Switch to the GPU renderer to view it; no CPU substitute is available.'**
  String get zetaGpuOnly;

  /// No description provided for @zetaGuides.
  ///
  /// In en, this message translates to:
  /// **'Strip and window guides'**
  String get zetaGuides;

  /// No description provided for @moduleRecamanArcs.
  ///
  /// In en, this message translates to:
  /// **'Recamán\'s Sequence'**
  String get moduleRecamanArcs;

  /// No description provided for @moduleSacksSpiral.
  ///
  /// In en, this message translates to:
  /// **'Sacks Spiral'**
  String get moduleSacksSpiral;

  /// No description provided for @sacksMarks.
  ///
  /// In en, this message translates to:
  /// **'Marks'**
  String get sacksMarks;

  /// No description provided for @sacksPrimes.
  ///
  /// In en, this message translates to:
  /// **'Primes'**
  String get sacksPrimes;

  /// No description provided for @sacksPrimesAndSquares.
  ///
  /// In en, this message translates to:
  /// **'Primes and squares'**
  String get sacksPrimesAndSquares;

  /// No description provided for @moduleUlamSpiral.
  ///
  /// In en, this message translates to:
  /// **'Ulam Spiral'**
  String get moduleUlamSpiral;

  /// No description provided for @ulamStartValue.
  ///
  /// In en, this message translates to:
  /// **'Centre value'**
  String get ulamStartValue;

  /// No description provided for @ulamPattern.
  ///
  /// In en, this message translates to:
  /// **'Pattern'**
  String get ulamPattern;

  /// No description provided for @ulamPrimes.
  ///
  /// In en, this message translates to:
  /// **'Primes'**
  String get ulamPrimes;

  /// No description provided for @ulamRandom.
  ///
  /// In en, this message translates to:
  /// **'Random with prime density'**
  String get ulamRandom;

  /// No description provided for @recamanTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get recamanTerms;

  /// No description provided for @recamanLineWidth.
  ///
  /// In en, this message translates to:
  /// **'Line width (px)'**
  String get recamanLineWidth;

  /// No description provided for @recamanLayout.
  ///
  /// In en, this message translates to:
  /// **'Arc layout'**
  String get recamanLayout;

  /// No description provided for @recamanAlternating.
  ///
  /// In en, this message translates to:
  /// **'Alternating'**
  String get recamanAlternating;

  /// No description provided for @recamanAllAbove.
  ///
  /// In en, this message translates to:
  /// **'All above'**
  String get recamanAllAbove;

  /// No description provided for @modulePerronTree.
  ///
  /// In en, this message translates to:
  /// **'Besicovitch — Perron Tree (Finite)'**
  String get modulePerronTree;

  /// No description provided for @perronDepth.
  ///
  /// In en, this message translates to:
  /// **'Construction depth'**
  String get perronDepth;

  /// No description provided for @perronOverlap.
  ///
  /// In en, this message translates to:
  /// **'Heart scale'**
  String get perronOverlap;

  /// No description provided for @perronAngle.
  ///
  /// In en, this message translates to:
  /// **'Rotation (degrees)'**
  String get perronAngle;

  /// No description provided for @perronGlow.
  ///
  /// In en, this message translates to:
  /// **'Glow strength'**
  String get perronGlow;

  /// No description provided for @perronStyle.
  ///
  /// In en, this message translates to:
  /// **'Render style'**
  String get perronStyle;

  /// No description provided for @perronGeometric.
  ///
  /// In en, this message translates to:
  /// **'Geometric'**
  String get perronGeometric;

  /// No description provided for @perronLuminous.
  ///
  /// In en, this message translates to:
  /// **'Luminous'**
  String get perronLuminous;

  /// No description provided for @perronHue.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get perronHue;

  /// No description provided for @perronGpuOnly.
  ///
  /// In en, this message translates to:
  /// **'This finite Perron-tree visualization requires the shader renderer. CPU rendering is not available; no substitute image is shown.'**
  String get perronGpuOnly;

  /// No description provided for @recursiveSineSphereName.
  ///
  /// In en, this message translates to:
  /// **'Recursive Sine-Warped Sphere'**
  String get recursiveSineSphereName;

  /// No description provided for @recursiveSineSphereDepth.
  ///
  /// In en, this message translates to:
  /// **'Warp depth'**
  String get recursiveSineSphereDepth;

  /// No description provided for @recursiveSineSphereStrength.
  ///
  /// In en, this message translates to:
  /// **'Warp strength'**
  String get recursiveSineSphereStrength;

  /// No description provided for @recursiveSineSphereRadius.
  ///
  /// In en, this message translates to:
  /// **'Sphere radius'**
  String get recursiveSineSphereRadius;

  /// No description provided for @recursiveSineSpherePhase.
  ///
  /// In en, this message translates to:
  /// **'Phase (radians)'**
  String get recursiveSineSpherePhase;

  /// No description provided for @recursiveSineSphereRaySteps.
  ///
  /// In en, this message translates to:
  /// **'Ray step budget'**
  String get recursiveSineSphereRaySteps;

  /// No description provided for @recursiveSineSphereAnimate.
  ///
  /// In en, this message translates to:
  /// **'Animate phase'**
  String get recursiveSineSphereAnimate;

  /// No description provided for @viewerFormulaDetails.
  ///
  /// In en, this message translates to:
  /// **'Formula details'**
  String get viewerFormulaDetails;

  /// Accessible label for the viewer title button that opens the formula and limits sheet.
  ///
  /// In en, this message translates to:
  /// **'{name}. Show formula and limits.'**
  String viewerShowFormulaAndLimits(String name);

  /// No description provided for @viewerUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get viewerUndo;

  /// No description provided for @viewerRedo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get viewerRedo;

  /// No description provided for @viewerPlayCompact.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get viewerPlayCompact;

  /// No description provided for @viewerEditCompact.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get viewerEditCompact;

  /// No description provided for @viewerColorCompact.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get viewerColorCompact;

  /// No description provided for @viewerMixCompact.
  ///
  /// In en, this message translates to:
  /// **'Mix'**
  String get viewerMixCompact;

  /// No description provided for @viewerSaveCompact.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get viewerSaveCompact;

  /// No description provided for @viewerEditTools.
  ///
  /// In en, this message translates to:
  /// **'Edit fractal'**
  String get viewerEditTools;

  /// No description provided for @viewerChooseColors.
  ///
  /// In en, this message translates to:
  /// **'Choose colors. Long press to randomize'**
  String get viewerChooseColors;

  /// No description provided for @viewerToolsCompact.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get viewerToolsCompact;

  /// No description provided for @viewerMoreTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get viewerMoreTools;

  /// No description provided for @viewerToolOptions.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get viewerToolOptions;

  /// No description provided for @viewerCopyLinkAction.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get viewerCopyLinkAction;

  /// No description provided for @viewerActionSectionSaveShare.
  ///
  /// In en, this message translates to:
  /// **'Save & share'**
  String get viewerActionSectionSaveShare;

  /// No description provided for @viewerActionSectionExploreAnimate.
  ///
  /// In en, this message translates to:
  /// **'Explore & animate'**
  String get viewerActionSectionExploreAnimate;

  /// No description provided for @viewerActionSectionVisualEffects.
  ///
  /// In en, this message translates to:
  /// **'Visual effects'**
  String get viewerActionSectionVisualEffects;

  /// No description provided for @viewerActionSectionViewReport.
  ///
  /// In en, this message translates to:
  /// **'View & report'**
  String get viewerActionSectionViewReport;

  /// No description provided for @viewerActionSettingsPalette.
  ///
  /// In en, this message translates to:
  /// **'Palette settings'**
  String get viewerActionSettingsPalette;

  /// No description provided for @viewerActionSettingsExplore.
  ///
  /// In en, this message translates to:
  /// **'Exploration settings'**
  String get viewerActionSettingsExplore;

  /// No description provided for @viewerActionSettingsKaleidoscope.
  ///
  /// In en, this message translates to:
  /// **'Kaleidoscope settings'**
  String get viewerActionSettingsKaleidoscope;

  /// No description provided for @viewerActionSettingsFourier.
  ///
  /// In en, this message translates to:
  /// **'Fourier settings'**
  String get viewerActionSettingsFourier;

  /// No description provided for @viewerActionSettingsText.
  ///
  /// In en, this message translates to:
  /// **'Edit text overlay'**
  String get viewerActionSettingsText;

  /// No description provided for @viewerActionSettingsCyclePalette.
  ///
  /// In en, this message translates to:
  /// **'Next palette'**
  String get viewerActionSettingsCyclePalette;

  /// No description provided for @viewerActionSettingsExploreCompact.
  ///
  /// In en, this message translates to:
  /// **'Explore setup'**
  String get viewerActionSettingsExploreCompact;

  /// No description provided for @viewerActionSettingsPaletteCompact.
  ///
  /// In en, this message translates to:
  /// **'Edit palette'**
  String get viewerActionSettingsPaletteCompact;

  /// No description provided for @viewerActionSettingsCyclePaletteCompact.
  ///
  /// In en, this message translates to:
  /// **'Next palette'**
  String get viewerActionSettingsCyclePaletteCompact;

  /// No description provided for @viewerActionSettingsFourierCompact.
  ///
  /// In en, this message translates to:
  /// **'Fourier setup'**
  String get viewerActionSettingsFourierCompact;

  /// No description provided for @viewerActionSettingsTextCompact.
  ///
  /// In en, this message translates to:
  /// **'Edit text'**
  String get viewerActionSettingsTextCompact;

  /// No description provided for @viewerActionSettingsTextCompactTitle.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get viewerActionSettingsTextCompactTitle;

  /// No description provided for @viewerActionSettingsReportCompact.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get viewerActionSettingsReportCompact;

  /// No description provided for @viewerActionSettingsRandomCompact.
  ///
  /// In en, this message translates to:
  /// **'Random choices'**
  String get viewerActionSettingsRandomCompact;

  /// No description provided for @viewerActionSettingsFourierCompactTitle.
  ///
  /// In en, this message translates to:
  /// **'Fourier'**
  String get viewerActionSettingsFourierCompactTitle;

  /// No description provided for @paletteRainbow.
  ///
  /// In en, this message translates to:
  /// **'Rainbow'**
  String get paletteRainbow;

  /// No description provided for @paletteReliefName.
  ///
  /// In en, this message translates to:
  /// **'{base} relief {number}'**
  String paletteReliefName(String base, int number);

  /// No description provided for @paletteHueRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get paletteHueRed;

  /// No description provided for @paletteHueOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get paletteHueOrange;

  /// No description provided for @paletteHueYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get paletteHueYellow;

  /// No description provided for @paletteHueLime.
  ///
  /// In en, this message translates to:
  /// **'Lime'**
  String get paletteHueLime;

  /// No description provided for @paletteHueGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get paletteHueGreen;

  /// No description provided for @paletteHueTeal.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get paletteHueTeal;

  /// No description provided for @paletteHueCyan.
  ///
  /// In en, this message translates to:
  /// **'Cyan'**
  String get paletteHueCyan;

  /// No description provided for @paletteHueBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get paletteHueBlue;

  /// No description provided for @paletteHueViolet.
  ///
  /// In en, this message translates to:
  /// **'Violet'**
  String get paletteHueViolet;

  /// No description provided for @paletteHueMagenta.
  ///
  /// In en, this message translates to:
  /// **'Magenta'**
  String get paletteHueMagenta;

  /// No description provided for @paletteHuePink.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get paletteHuePink;

  /// No description provided for @palettePreviewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Palette preview unavailable'**
  String get palettePreviewUnavailable;

  /// No description provided for @mathStartingConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Starting configuration'**
  String get mathStartingConfiguration;

  /// No description provided for @mathCurrentRule.
  ///
  /// In en, this message translates to:
  /// **'Current rule / formula'**
  String get mathCurrentRule;

  /// No description provided for @mathFibonacciStatus.
  ///
  /// In en, this message translates to:
  /// **'2D initial slice of C², not invariant. Dark: not escaped within N, not proven bounded. Floating comparisons are not proofs.'**
  String get mathFibonacciStatus;

  /// No description provided for @moduleEpicycles.
  ///
  /// In en, this message translates to:
  /// **'Epicycles'**
  String get moduleEpicycles;

  /// No description provided for @epicyclesPath.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get epicyclesPath;

  /// No description provided for @epicyclesStar.
  ///
  /// In en, this message translates to:
  /// **'Star'**
  String get epicyclesStar;

  /// No description provided for @epicyclesSquare.
  ///
  /// In en, this message translates to:
  /// **'Square'**
  String get epicyclesSquare;

  /// No description provided for @epicyclesKoch.
  ///
  /// In en, this message translates to:
  /// **'Koch snowflake'**
  String get epicyclesKoch;

  /// No description provided for @epicyclesHilbert.
  ///
  /// In en, this message translates to:
  /// **'Hilbert loop'**
  String get epicyclesHilbert;

  /// No description provided for @epicyclesCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom path'**
  String get epicyclesCustom;

  /// No description provided for @epicyclesTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get epicyclesTerms;

  /// No description provided for @epicyclesSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get epicyclesSpeed;

  /// No description provided for @epicyclesShowCircles.
  ///
  /// In en, this message translates to:
  /// **'Show circles'**
  String get epicyclesShowCircles;

  /// No description provided for @epicyclesShowTrace.
  ///
  /// In en, this message translates to:
  /// **'Show trace'**
  String get epicyclesShowTrace;

  /// No description provided for @epicyclesWave.
  ///
  /// In en, this message translates to:
  /// **'Circle and wave'**
  String get epicyclesWave;

  /// No description provided for @epicyclesDrawing.
  ///
  /// In en, this message translates to:
  /// **'Drawing with circles'**
  String get epicyclesDrawing;

  /// No description provided for @epicyclesDraw.
  ///
  /// In en, this message translates to:
  /// **'Draw'**
  String get epicyclesDraw;

  /// No description provided for @epicyclesTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get epicyclesTime;

  /// No description provided for @epicyclesReadyToDraw.
  ///
  /// In en, this message translates to:
  /// **'Draw one stroke on the plot. It will close when you release.'**
  String get epicyclesReadyToDraw;

  /// No description provided for @epicyclesShortStroke.
  ///
  /// In en, this message translates to:
  /// **'Draw a longer stroke (at least 8 points). The previous path was kept.'**
  String get epicyclesShortStroke;

  /// No description provided for @epicyclesEmptyStroke.
  ///
  /// In en, this message translates to:
  /// **'Draw a stroke that moves across the plot. The previous path was kept.'**
  String get epicyclesEmptyStroke;

  /// No description provided for @epicyclesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Epicycles could not load. Reopen the module to try again.'**
  String get epicyclesUnavailable;

  /// Screen reader summary of the closed path, Fourier terms and mean reconstruction error.
  ///
  /// In en, this message translates to:
  /// **'Epicycles: {path}, {count, plural, one{1 circle} other{{count} circles}}, error {error}% of path size.'**
  String epicyclesPlotValue(String path, int count, double error);

  /// No description provided for @epicyclesWaveValue.
  ///
  /// In en, this message translates to:
  /// **'Circle and wave: the rotating point’s height traces a sine wave.'**
  String get epicyclesWaveValue;

  /// No description provided for @param4DSlice.
  ///
  /// In en, this message translates to:
  /// **'4D Slice'**
  String get param4DSlice;

  /// No description provided for @moduleTesseract.
  ///
  /// In en, this message translates to:
  /// **'Tesseract'**
  String get moduleTesseract;

  /// No description provided for @tesseractView.
  ///
  /// In en, this message translates to:
  /// **'4D view'**
  String get tesseractView;

  /// No description provided for @tesseractWireframe.
  ///
  /// In en, this message translates to:
  /// **'Tesseract wireframe'**
  String get tesseractWireframe;

  /// No description provided for @tesseractHypersphere.
  ///
  /// In en, this message translates to:
  /// **'Hypersphere slice'**
  String get tesseractHypersphere;

  /// No description provided for @tesseractSlicePosition.
  ///
  /// In en, this message translates to:
  /// **'Slice position (w)'**
  String get tesseractSlicePosition;

  /// No description provided for @tesseractAngle.
  ///
  /// In en, this message translates to:
  /// **'{plane} rotation'**
  String tesseractAngle(String plane);

  /// No description provided for @tesseractProjectionDistance.
  ///
  /// In en, this message translates to:
  /// **'Projection distance (w)'**
  String get tesseractProjectionDistance;

  /// No description provided for @tesseractAxis.
  ///
  /// In en, this message translates to:
  /// **'{axis} axis'**
  String tesseractAxis(String axis);

  /// No description provided for @tesseractRotationSummary.
  ///
  /// In en, this message translates to:
  /// **'Rotation: {angles}.'**
  String tesseractRotationSummary(String angles);

  /// No description provided for @tesseractEmpty.
  ///
  /// In en, this message translates to:
  /// **'Slice at w = {w}: empty. Move w between −1 and 1 to see a slice.'**
  String tesseractEmpty(double w);

  /// No description provided for @tesseractPoint.
  ///
  /// In en, this message translates to:
  /// **'Slice at w = {w}: a point.'**
  String tesseractPoint(double w);

  /// No description provided for @tesseractBall.
  ///
  /// In en, this message translates to:
  /// **'Slice at w = {w}: a ball of radius {radius}.'**
  String tesseractBall(double w, double radius);

  /// No description provided for @tesseractLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading 4D geometry…'**
  String get tesseractLoading;

  /// No description provided for @tesseractUnavailable.
  ///
  /// In en, this message translates to:
  /// **'4D geometry could not load. Restart the app or reload the page to try again.'**
  String get tesseractUnavailable;

  /// No description provided for @coastlineMeasure.
  ///
  /// In en, this message translates to:
  /// **'Measure'**
  String get coastlineMeasure;

  /// No description provided for @coastlineTitle.
  ///
  /// In en, this message translates to:
  /// **'Coastline ruler'**
  String get coastlineTitle;

  /// No description provided for @coastlineShape.
  ///
  /// In en, this message translates to:
  /// **'Reference shape'**
  String get coastlineShape;

  /// No description provided for @coastlineSnowflake.
  ///
  /// In en, this message translates to:
  /// **'Koch snowflake'**
  String get coastlineSnowflake;

  /// No description provided for @coastlineOpenCurve.
  ///
  /// In en, this message translates to:
  /// **'Open Koch curve'**
  String get coastlineOpenCurve;

  /// No description provided for @coastlineReference.
  ///
  /// In en, this message translates to:
  /// **'Compass steps on the reference curve. Lengths are in units of one base side.'**
  String get coastlineReference;

  /// No description provided for @coastlineRuler.
  ///
  /// In en, this message translates to:
  /// **'Ruler length'**
  String get coastlineRuler;

  /// No description provided for @coastlineRulerValue.
  ///
  /// In en, this message translates to:
  /// **'Ruler length: {ruler}'**
  String coastlineRulerValue(String ruler);

  /// No description provided for @coastlineLength.
  ///
  /// In en, this message translates to:
  /// **'Measured length'**
  String get coastlineLength;

  /// No description provided for @coastlineLengthValue.
  ///
  /// In en, this message translates to:
  /// **'Measured length: {length}'**
  String coastlineLengthValue(String length);

  /// No description provided for @coastlineEstimate.
  ///
  /// In en, this message translates to:
  /// **'Dimension estimate: {estimate}. Known: {known}.'**
  String coastlineEstimate(String estimate, String known);

  /// No description provided for @coastlineRange.
  ///
  /// In en, this message translates to:
  /// **'Depth {depth} · Ruler range: {small} to {large}'**
  String coastlineRange(int depth, String small, String large);

  /// No description provided for @coastlineChart.
  ///
  /// In en, this message translates to:
  /// **'Log-log fit · Dimension = 1 − slope'**
  String get coastlineChart;

  /// No description provided for @coastlineLogRuler.
  ///
  /// In en, this message translates to:
  /// **'ln(ruler length)'**
  String get coastlineLogRuler;

  /// No description provided for @coastlineLogLength.
  ///
  /// In en, this message translates to:
  /// **'ln(measured length)'**
  String get coastlineLogLength;

  /// No description provided for @coastlineTableRow.
  ///
  /// In en, this message translates to:
  /// **'Ruler length {ruler}; measured length {length}.'**
  String coastlineTableRow(String ruler, String length);

  /// No description provided for @coastlineLoading.
  ///
  /// In en, this message translates to:
  /// **'Measuring the reference curve…'**
  String get coastlineLoading;

  /// No description provided for @coastlineUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not load the measurement. Close Measure and reopen it to try again, or reload the app if the problem persists.'**
  String get coastlineUnavailable;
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
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

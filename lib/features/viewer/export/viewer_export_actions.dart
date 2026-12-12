part of '../fractal_viewer_screen.dart';

/// Mixin that owns export/wallpaper action state and orchestration.
///
/// Apply to `State<FractalViewerScreen>`.
mixin _ExportActionsMixin on State<FractalViewerScreen>, _GpuHealthMixin {
  // Abstract members satisfied by _FractalViewerScreenState.
  ExportService get _exportService;
  WallpaperService get _wallpaperService;
  AutoExploreService? get _autoExploreService;
  bool get _appVisible;
  LooperController? get _looperController;
  FractalController _activeController(BuildContext context);
  GlobalKey _activeBoundaryKey();
  Uri _shareUriFor(FractalController controller);

  // Successful notices belong to this viewer, not to the app-wide queue.
  final _exportNoticeMessenger = GlobalKey<ScaffoldMessengerState>();

  ViewerExportSession _session = const ViewerExportSession();
  ViewerExportSession get _exportSession => _session;
  set _exportSession(ViewerExportSession value) {
    if (!_session.freezeFrame && value.freezeFrame) _silenceAmbientForExport();
    _session = value;
  }

  void _silenceAmbientForExport();

  NumberWallExportCapture? _numberWallExportCapture;

  bool _freezeNumberWallForExport(BuildContext context) {
    final controller = _activeController(context);
    _numberWallExportCapture = null;
    if (controller.module.id != 'number_wall') return true;
    if (controller.numberWallGrid == null) {
      ScaffoldMessenger.of(context).showSnackBar(appFeedbackSnackBar(
          message: AppLocalizations.of(context)!.numberWallComputing,
          success: false));
      return false;
    }
    _numberWallExportCapture = NumberWallExportCapture.freeze(controller);
    return true;
  }

  String? get _activeQuoteText;
  bool get _exporting => _exportSession.isExporting;
  bool get _exportFlowActive => _exportSession.phase != ViewerExportPhase.idle;
  bool get _freezeFrameForExport => _exportSession.freezeFrame;
  double? get _exportProgress => _exportSession.progress;

  bool _pauseAutoExploreForExportFlow() {
    final svc = _autoExploreService;
    if (svc == null) {
      return false;
    }

    final plan = ViewerExportAutoExplorePausePlan.fromPlayback(
      ViewerExportAutoExplorePlayback(
        isExploring: svc.isExploring,
        isPaused: svc.isPaused,
        pausedByUserCorrection: svc.pausedByUserCorrection,
      ),
    );
    if (plan.pauseService) {
      svc.pause();
    }
    return plan.resumeWhenFinished;
  }

  void _resumeAutoExploreAfterExportFlowIfNeeded(bool shouldResume) {
    if (!mounted || !_appVisible) return;
    final svc = _autoExploreService;
    if (svc == null) return;

    if (shouldResume && svc.isExploring && svc.isPaused) {
      svc.resume();
    }
  }

  void _finishExportFlow() {
    final shouldResume = _exportSession.resumeAutoExploreWhenFinished;
    _resumeAutoExploreAfterExportFlowIfNeeded(shouldResume);
    _exportSession = _exportSession.finish();
    _numberWallExportCapture = null;
  }

  // Frame A and all diving frames share the captured viewport aspect ratio.
  // This aligns the user-framed copy with A without stretching either view.
  Future<Uint8List> Function(LooperPoint) _seamlessRasterizer(
    BuildContext context,
    FractalController controller,
    FractalModule module,
  ) {
    final boundary = _activeBoundaryKey().currentContext?.findRenderObject();
    if (boundary is! RenderBox || !boundary.hasSize || boundary.size.isEmpty) {
      throw StateError('No looper viewport to capture');
    }
    final size = boundary.size;
    final scale = math.min(1.0, 480 / size.longestSide);
    final width = math.max(1, (size.width * scale).round());
    final height = math.max(1, (size.height * scale).round());
    final l10n = AppLocalizations.of(context)!;
    final renderer = FourierOffscreenRenderer();
    return (point) async {
      final image = await renderer.render(
        width: width,
        height: height,
        snapshot: _seamlessSnapshot(l10n, controller, module, point),
      );
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw StateError('Could not encode loop frame');
        return Uint8List.sublistView(data);
      } finally {
        image.dispose();
      }
    };
  }

  FractalRenderSnapshot _seamlessSnapshot(
    AppLocalizations l10n,
    FractalController controller,
    FractalModule module,
    LooperPoint point,
  ) {
    final precision = const PrecisionLadderPolicy().decide(
      moduleId: module.id,
      dimension: module.dimension,
      zoom: point.view.zoom,
      power: (point.params['power'] as num?)?.toDouble() ?? 2,
    );
    if (precision.usesCpuRenderer) {
      throw StateError(l10n.looperSeamlessCpuPrecision);
    }
    return FractalRenderSnapshot(
      module: RendererPlanModuleResolver().resolve(
        plan: RendererPlan.gpu(precision),
        module: module,
      ),
      state: FractalRenderState(
        params: point.params,
        view: point.view,
        transparentBackground: controller.transparentBackground,
      ),
      time: 0,
      glowEnabled: controller.glowEnabled,
      glowSigma: controller.glowSigma,
      glowIntensity: controller.glowIntensity,
      kaleidoscopeEnabled: controller.kaleidoscopeEnabled,
      kaleidoscopeSectors: controller.kaleidoscopeSectors,
      kaleidoscopeMirror: controller.kaleidoscopeMirror,
      kaleidoscopeRotation: controller.kaleidoscopeRotation,
      kaleidoscopeMirrorMode: controller.kaleidoscopeMirrorMode,
    );
  }

  Future<double> _measureLooperSimilarity(
      BuildContext context, LooperController looper, LooperPlan plan) async {
    final render = _seamlessRasterizer(context, looper.controller, plan.module);
    final start = img.decodePng(await render(plan.points[0]))!;
    final deep = img.decodePng(await render(plan.points[1]))!;
    return VideoExportService.loopFrameDifference(start, deep);
  }

  Future<void> _exportLooperGif(BuildContext context,
      {required VoidCallback onAccepted}) async {
    final looper = _looperController;
    final plan = looper?.plan;
    if (looper == null ||
        plan == null ||
        looper.isExporting ||
        _exportFlowActive ||
        _exportService.coordinator.isBusy) return;
    looper.setExporting(true);
    try {
      if (plan.kind == LooperKind.seamlessZoom) {
        final confirmed = await showAppBottomSheet<bool>(
          context: context,
          builder: (_) => VideoExportSheet.loopGif(duration: plan.duration),
        );
        if (!context.mounted ||
            confirmed != true ||
            _looperController != looper ||
            looper.controller.module != plan.module ||
            _exportService.coordinator.isBusy) return;
      }
      looper.stop();
      onAccepted();
      await _exportLooperPlan(context, plan);
    } finally {
      looper.setExporting(false);
    }
  }

  Future<void> _exportLooperPlan(BuildContext context, LooperPlan plan) async {
    final seamless = plan.kind == LooperKind.seamlessZoom;
    _log.info('action', 'Export looper GIF');
    final controller = _activeController(context);
    final boundaryKey = _activeBoundaryKey();
    final l10n = AppLocalizations.of(context)!;
    try {
      if (!await _exportService.chooseLinuxExportDirectory()) return;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedbackSnackBar(
            message: l10n.looperExportFailed(error.toString()),
            success: false,
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    final shouldResumeAutoExplore = _pauseAutoExploreForExportFlow();
    final originalView = controller.view;
    final originalParams = controller.params;
    final originalTransparency = controller.transparentBackground;
    final originalSectors = controller.kaleidoscopeSectors;
    final originalMirrorMode = controller.kaleidoscopeMirrorMode;

    // Loading a pose reapplies dedicated kaleidoscope modules' defaults.
    // Keep the starting controls for both captured frames and viewer restore.
    void restoreKaleidoscopeControls() {
      controller.setKaleidoscopeSectors(originalSectors);
      controller.setKaleidoscopeMirrorMode(originalMirrorMode);
    }

    setState(() {
      _exportSession = _exportSession
          .openSheet(resumeAutoExploreWhenFinished: shouldResumeAutoExplore)
          .startExport();
    });

    try {
      final render = seamless
          ? _seamlessRasterizer(context, controller, plan.module)
          : null;
      final first = plan.points.first;
      final link = seamless
          ? null
          : buildViewerShareUri(
              moduleId: plan.module.id,
              params: first.params,
              view: first.view,
              loop: plan,
              controller: controller,
              transparentBackground: originalTransparency,
            );
      final (galleryCopyFailed, shareFailed) =
          await _exportService.coordinator.run<(bool, bool)>(
        ExportKind.looper,
        (token) async {
          final pngFrames = <(Uint8List, double, double, Uint8List?)>[];
          for (var i = 0; i < plan.frameCount; i++) {
            token.throwIfCancelled();
            final phase = plan.phaseAtFrame(i);
            final opacity = plan.startOpacityAtPhase(phase);
            final point = plan.stateAtPhase(phase);
            final Uint8List png;
            Uint8List? alignedStart;
            if (opacity >= 1) {
              png = pngFrames.first.$1;
            } else if (render != null) {
              png = await render(point);
              if (opacity > 0) {
                token.throwIfCancelled();
                alignedStart = await render(plan.alignedStart(point.view));
              }
            } else {
              controller.loadState(
                params: point.params,
                view: point.view,
                transparentBackground: originalTransparency,
                onCommitted: restoreKaleidoscopeControls,
              );
              await WidgetsBinding.instance.endOfFrame;
              token.throwIfCancelled();
              png =
                  await _exportService.capturePng(boundaryKey, pixelRatio: 1.0);
            }
            pngFrames.add((png, opacity, phase, alignedStart));
            if (mounted) {
              setState(() {
                _exportSession = _exportSession.updateProgress(
                  (i + 1) / plan.frameCount,
                );
              });
            }
          }

          final bytes = await _exportService.worker.runWithInput(
            VideoExportService.encodeLoopGif,
            (
              frames: pngFrames,
              fps: LooperPlan.exportFps,
              seamlessDuration: seamless ? plan.duration : null
            ),
            token: token,
          );
          token.throwIfCancelled();
          final filename =
              'looper_${plan.module.id}_${DateTime.now().millisecondsSinceEpoch}.gif';
          if (kIsWeb && seamless) {
            downloadExportBytes(bytes,
                filename: filename, mimeType: 'image/gif');
            return (false, false);
          }
          final saved = await _exportService.saveBytesWithGalleryStatus(
            bytes,
            filename: filename,
            cancellationToken: token,
          );
          if (link == null) return (saved.galleryCopyFailed, false);
          token.throwIfCancelled();

          try {
            final caption = ViewerShareCaption.build(
              fractalName: plan.module.displayName(l10n),
              shareUrl: link.uri.toString(),
            );
            await _exportService.shareFile(
              saved.file,
              text: link.loopOmitted
                  ? '$caption\n${l10n.looperShareLoopTooLarge}'
                  : caption,
            );
            token.throwIfCancelled();
            return (saved.galleryCopyFailed, false);
          } catch (_) {
            token.throwIfCancelled();
            return (saved.galleryCopyFailed, true);
          }
        },
      );

      if (mounted) {
        final message = galleryCopyFailed
            ? (shareFailed
                ? l10n.exportSavedAppFolderOnlyShareFailed
                : l10n.exportSavedAppFolderOnly)
            : (shareFailed
                ? l10n.looperExportSavedShareFailed
                : l10n.looperExportSuccess);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } on ExportCancelledException {
      _log.info('export', 'Looper export cancelled');
    } catch (error, stackTrace) {
      _log.error(
        'export',
        'Looper export failed',
        data: {'error': '$error', 'stackTrace': '$stackTrace'},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedbackSnackBar(
            message: l10n.looperExportFailed(error.toString()),
            success: false,
          ),
        );
      }
    } finally {
      if (!seamless) {
        controller.loadState(
          params: originalParams,
          view: originalView,
          transparentBackground: originalTransparency,
          onCommitted: restoreKaleidoscopeControls,
        );
      }
      if (mounted) {
        setState(() {
          _finishExportFlow();
        });
      }
    }
  }

  Future<void> _saveCurrentImage(BuildContext context) async {
    if (_exportSession.phase != ViewerExportPhase.idle) return;
    if (_activeController(context).module.id == 'langton_ant') {
      await _exportLangtonAnt(context, offerShare: true);
      return;
    }
    if (!_freezeNumberWallForExport(context)) return;
    _log.info('action', 'Quick save image');
    final shouldResumeAutoExplore = _pauseAutoExploreForExportFlow();
    setState(() {
      _exportSession = _exportSession.openSheet(
        resumeAutoExploreWhenFinished: shouldResumeAutoExplore,
      );
    });

    await _performExport(
      context,
      const ExportOptions().copyWith(quoteText: _activeQuoteText),
      shareAfterSave: false,
      offerShare: true,
    );
  }

  Future<void> _shareCurrentImage(BuildContext context) async {
    if (_exportSession.phase != ViewerExportPhase.idle) return;
    if (_activeController(context).module.id == 'langton_ant') {
      await _exportLangtonAnt(context, share: true);
      return;
    }
    if (!_freezeNumberWallForExport(context)) return;
    _log.info('action', 'Quick share image');
    final shouldResumeAutoExplore = _pauseAutoExploreForExportFlow();
    setState(() {
      _exportSession = _exportSession.openSheet(
        resumeAutoExploreWhenFinished: shouldResumeAutoExplore,
      );
    });

    await _performExport(
      context,
      const ExportOptions(
        format: ExportFormat.jpg,
        resolution: ExportResolution.twitter,
        quality: 90,
      ).copyWith(
        quoteText: _activeQuoteText,
      ),
      shareAfterSave: true,
    );
  }

  Future<void> _openExport(BuildContext context) async {
    if (_exportFlowActive) return;
    if (_activeController(context).module.id == 'langton_ant') {
      await _exportLangtonAnt(context);
      return;
    }
    if (!_freezeNumberWallForExport(context)) return;
    _log.info('action', 'Open export');
    final controller = _activeController(context);
    final shouldResumeAutoExplore = _pauseAutoExploreForExportFlow();
    setState(() {
      _exportSession = _exportSession.openSheet(
        resumeAutoExploreWhenFinished: shouldResumeAutoExplore,
      );
    });

    final submission = await ExportOptionsSheet.show(
      context,
      initialOptions: const ExportOptions().copyWith(
        quoteText: _activeQuoteText,
      ),
      fractalType: controller.module.id,
    );

    if (!mounted) return;

    if (submission == null) {
      setState(() {
        _finishExportFlow();
      });
      return;
    }

    if (submission.action == ExportAction.setWallpaper) {
      await _openWallpaper(context);
      return;
    }

    await _performExport(
      context,
      submission.options,
      shareAfterSave: submission.action == ExportAction.saveAndShare,
    );
  }

  Future<void> _exportLangtonAnt(
    BuildContext context, {
    bool share = false,
    bool offerShare = false,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final boundary = _activeBoundaryKey();
    if (boundary.currentContext == null) {
      ScaffoldMessenger.of(context).showSnackBar(appFeedbackSnackBar(
          message: l10n.langtonAntComputing, success: false));
      return;
    }
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final messenger = ScaffoldMessenger.of(context);
    final controller = _activeController(context);
    final shareCaption = offerShare
        ? ViewerShareCaption.build(
            fractalName: controller.module.displayName(l10n),
            shareUrl: _shareUriFor(controller).toString(),
          )
        : null;
    setState(() {
      _exportSession = _exportSession
          .openSheet(resumeAutoExploreWhenFinished: false)
          .startExport();
    });
    try {
      await _exportService.coordinator.run<void>(ExportKind.image,
          (token) async {
        final png =
            await _exportService.capturePng(boundary, pixelRatio: ratio);
        token.throwIfCancelled();
        if (!await _exportService.chooseLinuxExportDirectory()) return;
        token.throwIfCancelled();
        final decoded = img.decodePng(png);
        if (decoded == null) throw const FormatException('Invalid PNG data');
        final result = await _exportService.saveExportBytes(
          png,
          filename: _exportService.generateFilename(
              format: ExportFormat.png, fractalType: 'langton_ant'),
          format: ExportFormat.png,
          width: decoded.width,
          height: decoded.height,
        );
        await _exportService.saveExportResult(result);
        if (share) await _exportService.shareExportResult(result);
        if (mounted && shareCaption != null) {
          _showExportCompletionSnackBar(
            context,
            l10n,
            ViewerExportFeedback(result: result, usedFallback: false),
            shareCaption: shareCaption,
          );
        } else if (mounted) {
          messenger.showSnackBar(appFeedbackSnackBar(
            message: result.galleryCopyFailed
                ? l10n.exportSavedAppFolderOnly
                : l10n.exportSaved,
            success: true,
          ));
        }
      });
    } on ExportCancelledException {
      _log.info('export', 'Langton ant export cancelled');
    } catch (error) {
      if (mounted) {
        messenger.showSnackBar(appFeedbackSnackBar(
            message: l10n.exportFailed(error.toString()), success: false));
      }
    } finally {
      if (mounted) setState(_finishExportFlow);
    }
  }

  Future<void> _performExport(
    BuildContext context,
    ExportOptions options, {
    required bool shareAfterSave,
    bool offerShare = false,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final boundarySize = MediaQuery.of(context).size;
    final physicalScreenSize = View.of(context).physicalSize;
    final targetDims = options.getTargetDimensions(
      boundarySize.width,
      boundarySize.height,
      physicalScreenWidth: physicalScreenSize.width,
      physicalScreenHeight: physicalScreenSize.height,
    );
    try {
      ExportSizePolicy.validateTargetDimensions(targetDims.$1, targetDims.$2);
    } on StateError catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedbackSnackBar(
          message: l10n.exportFailed(error.toString()),
          success: false,
        ),
      );
      setState(_finishExportFlow);
      return;
    }

    final controller = _activeController(context);
    final boundaryKey = _activeBoundaryKey();
    final previousTransparency = controller.transparentBackground;
    final numberWallCapture = _numberWallExportCapture;
    final exportModule = numberWallCapture?.module ?? controller.module;
    final exportParams = numberWallCapture?.params ?? controller.params;
    final exportView = numberWallCapture?.view ?? controller.view;
    final exportShareUrl = buildViewerShareUri(
      moduleId: exportModule.id,
      params: exportParams,
      view: exportView,
      controller: controller,
      transparentBackground: options.transparentBackground,
    ).uri.toString();
    String shareCaption() => ViewerShareCaption.build(
          fractalName: exportModule.displayName(l10n),
          shareUrl: exportShareUrl,
        );
    final fibonacciCapture = exportModule.id == 'fibonacci_complex_julia'
        ? FibonacciComplexExportCapture.fromBoundary(
            snapshot: FractalRenderSnapshot(
              module: exportModule,
              state: FractalRenderState(
                  params: exportParams,
                  view: exportView,
                  transparentBackground: options.transparentBackground),
              time: 0,
              glowEnabled: controller.glowEnabled,
              glowSigma: controller.glowSigma,
              glowIntensity: controller.glowIntensity,
              kaleidoscopeEnabled: controller.kaleidoscopeEnabled,
              kaleidoscopeSectors: controller.kaleidoscopeSectors,
              kaleidoscopeMirror: controller.kaleidoscopeMirror,
              kaleidoscopeRotation: controller.kaleidoscopeRotation,
              kaleidoscopeMirrorMode: controller.kaleidoscopeMirrorMode,
            ),
            requiresCpu: _currentRendererPlan(controller).usesCpuRenderer ||
                _currentRendererPlan(controller).precision.usesCpuRenderer,
            boundaryKey: boundaryKey,
          )
        : null;
    if (fibonacciCapture != null &&
        fibonacciCapture.requiresCpu &&
        options.transparentBackground) {
      ScaffoldMessenger.of(context).showSnackBar(appFeedbackSnackBar(
        message: l10n.fibonacciComplexCpuTransparencyUnavailable,
        success: false,
      ));
      setState(_finishExportFlow);
      return;
    }

    final bool directoryChosen;
    try {
      directoryChosen = await _exportService.chooseLinuxExportDirectory();
    } catch (error) {
      // The session is already open; a picker failure must not leave it open.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedbackSnackBar(
          message: l10n.exportFailed(error.toString()),
          success: false,
        ),
      );
      setState(_finishExportFlow);
      return;
    }
    if (!mounted) return;
    if (!directoryChosen) {
      setState(() {
        _finishExportFlow();
      });
      return;
    }

    setState(() {
      _exportSession = _exportSession.startExport();
    });

    try {
      if (numberWallCapture == null &&
          fibonacciCapture == null &&
          options.transparentBackground != previousTransparency) {
        controller.setTransparentBackground(options.transparentBackground);
        await Future.delayed(const Duration(milliseconds: 100));
      }

      final (result, usedFallback, shareError) =
          await _exportService.coordinator.run<(ExportResult, bool, Object?)>(
        ExportKind.image,
        (token) async {
          late final ExportResult result;
          var usedFallback = false;
          try {
            final service = numberWallCapture != null
                ? _exportService.withRasterizer((width, height, transparent) =>
                    numberWallCapture.capturePng(
                        width: width,
                        height: height,
                        transparentBackground: transparent,
                        cancellationToken: token))
                : fibonacciCapture == null
                    ? _exportService
                    : _exportService.withCapture((ratio) => fibonacciCapture
                        .capturePng(ratio, cancellationToken: token));
            result = await service.exportWithOptions(
              boundaryKey,
              options: options,
              screenWidth: boundarySize.width,
              screenHeight: boundarySize.height,
              physicalScreenWidth: physicalScreenSize.width,
              physicalScreenHeight: physicalScreenSize.height,
              fractalType: exportModule.id,
              parameters: exportParams,
              onProgress: (progress) {
                if (mounted) {
                  setState(() {
                    _exportSession = _exportSession.updateProgress(progress);
                  });
                }
              },
            );
          } on ExportCancelledException {
            rethrow;
          } catch (primaryError) {
            // A boundary fallback would recapture mutable/new navigation state
            // and could turn a GPU alpha failure into an opaque CPU success.
            if (numberWallCapture != null || fibonacciCapture != null) rethrow;
            _log.error(
              'export',
              'Primary export failed, trying PNG fallback',
              data: {'error': primaryError.toString()},
            );
            result = await _performFallbackPngExport(
              boundaryKey: boundaryKey,
              options: options,
              targetDims: targetDims,
              screenWidth: boundarySize.width,
              screenHeight: boundarySize.height,
              physicalScreenWidth: physicalScreenSize.width,
              physicalScreenHeight: physicalScreenSize.height,
              fractalType: controller.module.id,
              cancellationToken: token,
            );
            usedFallback = true;
          }

          // A native file is complete once its rename commits. Cancellation
          // after that point may skip sharing, but must not hide the saved file.
          final committedNativeFile = !kIsWeb && result.file != null;
          if (!committedNativeFile) token.throwIfCancelled();
          Object? shareError;
          if (shareAfterSave && committedNativeFile && token.isCancelled) {
            shareError = const ExportCancelledException();
          } else if (shareAfterSave) {
            try {
              await _exportService.shareExportResult(
                result,
                text: shareCaption(),
              );
            } on ExportCancelledException catch (error) {
              if (!committedNativeFile) rethrow;
              shareError = error;
            } catch (error) {
              shareError = error;
              _log.warn(
                'export',
                'Share failed after export saved',
                data: {'error': error.toString()},
              );
            }
          } else {
            await _exportService.saveExportResult(result);
          }
          if (!committedNativeFile) token.throwIfCancelled();
          return (result, usedFallback, shareError);
        },
      );

      if (mounted) {
        await HapticService.heavy();
        context.read<ExplorationStatsService?>()?.recordScreenshot();

        if (!mounted) return;
        _showExportCompletionSnackBar(
          context,
          l10n,
          ViewerExportFeedback(
            result: result,
            usedFallback: usedFallback,
            shareError: shareError,
          ),
          shareCaption: offerShare ? shareCaption() : null,
        );
      }
    } on ExportCancelledException {
      _log.info('export', 'Image export cancelled');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedbackSnackBar(
            message: l10n.exportFailed(e.toString()),
            success: false,
          ),
        );
      }
    } finally {
      if (numberWallCapture == null && fibonacciCapture == null) {
        controller.setTransparentBackground(previousTransparency);
      }
      if (mounted) {
        setState(() {
          _finishExportFlow();
        });
      }
    }
  }

  void _showExportCompletionSnackBar(
    BuildContext context,
    AppLocalizations l10n,
    ViewerExportFeedback feedback, {
    String? shareCaption,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    final shareExportResult = _exportService.shareExportResult;
    final log = _log;
    final warning = feedback.shareFailed || feedback.result.galleryCopyFailed;
    final icon =
        warning ? Icons.warning_amber_rounded : Icons.check_circle_rounded;
    final iconColor = warning ? AppColors.warning : AppColors.success;
    final noticeMessenger =
        feedback.shareFailed ? messenger : _exportNoticeMessenger.currentState!;

    noticeMessenger.showSnackBar(
      SnackBar(
        action: shareCaption == null
            ? null
            : SnackBarAction(
                label: l10n.actionShare,
                onPressed: () async {
                  try {
                    await shareExportResult(feedback.result,
                        text: shareCaption);
                  } catch (error) {
                    log.warn(
                      'export',
                      'Share failed after export saved',
                      data: {'error': error.toString()},
                    );
                    if (!messenger.mounted) return;
                    messenger.showSnackBar(appFeedbackSnackBar(
                      message: feedback.result.galleryCopyFailed
                          ? l10n.exportSavedAppFolderOnlyShareFailed
                          : l10n.exportSavedShareFailed,
                      success: false,
                    ));
                  }
                },
              ),
        content: Row(
          children: [
            Icon(icon, color: iconColor),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(feedback.title(l10n)),
                  Text(
                    feedback.detail(l10n),
                    style: AppTypography.bodySmall.copyWith(
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: feedback.shareFailed ? 6 : 4),
      ),
    );
  }

  Future<void> _openWallpaper(BuildContext context) async {
    _log.info('action', 'Open wallpaper');
    final canSetWallpaper = ExportActionAvailability.canSetWallpaper(
      isWeb: kIsWeb,
      platform: defaultTargetPlatform,
    );
    if (!canSetWallpaper) {
      if (mounted && _exportSession.freezeFrame) {
        setState(_finishExportFlow);
      }
      return;
    }

    if (!_exportSession.freezeFrame) {
      final shouldResumeAutoExplore = _pauseAutoExploreForExportFlow();
      setState(() {
        _exportSession = _exportSession.openSheet(
          resumeAutoExploreWhenFinished: shouldResumeAutoExplore,
        );
      });
    }

    final options = await WallpaperOptionsSheet.show(
      context,
      initial: const WallpaperOptions(),
    );
    if (!mounted) return;

    if (options == null) {
      setState(_finishExportFlow);
      return;
    }

    await _applyWallpaper(context, options);
  }

  Future<void> _applyWallpaper(
    BuildContext context,
    WallpaperOptions options,
  ) async {
    final controller = _activeController(context);
    final boundaryKey = _activeBoundaryKey();
    final l10n = AppLocalizations.of(context)!;
    final devicePixelRatio = MediaQuery.of(context).devicePixelRatio;

    setState(() {
      _exportSession = _exportSession.startExport();
    });

    var galleryCopyFailed = false;
    try {
      final saveCopy =
          options.saveCopy && await _exportService.chooseLinuxExportDirectory();
      if (!mounted) return;

      final (ok, copyFailed) =
          await _exportService.coordinator.run<(bool, bool)>(
        ExportKind.image,
        (token) async {
          token.throwIfCancelled();
          // Capture the current frame at the device's native resolution
          // (capped), apply the legibility overlay, then hand it to the
          // platform while retaining the global image-export lease.
          final pngBytes = await _exportService.capturePng(
            boundaryKey,
            pixelRatio: devicePixelRatio.clamp(1.0, 3.0).toDouble(),
          );
          token.throwIfCancelled();
          final styled = await _exportService.applyWallpaperStyleInWorker(
            pngBytes,
            style: options.style.name,
            cancellationToken: token,
          );
          token.throwIfCancelled();

          // Tracked, not just logged. The copy is something the user asked
          // for, so a failure has to reach them rather than only the log.
          var copyFailed = false;
          if (saveCopy) {
            final filename = _exportService.generateFilename(
              format: ExportFormat.png,
              fractalType: controller.module.id,
            );
            try {
              final copy = await _exportService.saveBytesWithGalleryStatus(
                styled,
                filename: filename,
                cancellationToken: token,
              );
              galleryCopyFailed = copy.galleryCopyFailed;
            } catch (error) {
              copyFailed = true;
              _log.warn(
                'wallpaper',
                'Save wallpaper copy failed',
                data: {'error': error.toString()},
              );
            }
            token.throwIfCancelled();
          }

          token.throwIfCancelled();
          final ok = await _wallpaperService.setWallpaper(
            styled,
            target: options.target,
          );
          token.throwIfCancelled();
          return (ok, copyFailed);
        },
      );

      if (!mounted) return;
      await HapticService.heavy();
      // iOS can't set wallpaper programmatically — the image was saved to
      // Photos instead, so report that rather than claiming it was applied.
      final savedToPhotosOnly = !kIsWeb && Platform.isIOS;
      final applied = savedToPhotosOnly
          ? l10n.wallpaperSavedToPhotos
          : l10n.wallpaperApplied;
      final successMessage =
          copyFailed ? l10n.wallpaperAppliedCopyFailed : applied;
      final message = ok ? successMessage : l10n.wallpaperFailed;
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedbackSnackBar(
          message: galleryCopyFailed
              ? '$message. ${l10n.wallpaperCopySavedAppFolderOnly}'
              : message,
          success: ok,
        ),
      );
    } on ExportCancelledException {
      _log.info('wallpaper', 'Wallpaper export cancelled');
    } catch (e) {
      _log.warn('wallpaper', 'Set wallpaper failed',
          data: {'error': e.toString()});
      if (!mounted) return;
      final message = l10n.wallpaperFailedWithError(e.toString());
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedbackSnackBar(
          message: galleryCopyFailed
              ? '$message\n${l10n.wallpaperCopySavedAppFolderOnly}'
              : message,
          success: false,
        ),
      );
    } finally {
      if (mounted) {
        setState(_finishExportFlow);
      }
    }
  }

  Future<ExportResult> _performFallbackPngExport({
    required GlobalKey boundaryKey,
    required ExportOptions options,
    required (int, int) targetDims,
    required double screenWidth,
    required double screenHeight,
    required double physicalScreenWidth,
    required double physicalScreenHeight,
    required String fractalType,
    required ExportCancellationToken cancellationToken,
  }) async {
    cancellationToken.throwIfCancelled();
    final pixelRatio = options.calculatePixelRatio(
      screenWidth,
      screenHeight,
      physicalScreenWidth: physicalScreenWidth,
      physicalScreenHeight: physicalScreenHeight,
    );
    final capturedBytes = await _exportService.capturePng(
      boundaryKey,
      pixelRatio: pixelRatio,
    );
    cancellationToken.throwIfCancelled();
    final bytes = await _exportService.resizePngInWorker(
      capturedBytes,
      width: targetDims.$1,
      height: targetDims.$2,
      quoteText: options.quoteText,
      cancellationToken: cancellationToken,
    );
    cancellationToken.throwIfCancelled();

    final filename = _exportService.generateFilename(
      format: ExportFormat.png,
      fractalType: fractalType,
    );
    cancellationToken.throwIfCancelled();
    if (kIsWeb) {
      return _exportService.saveExportBytes(
        bytes,
        filename: filename,
        format: ExportFormat.png,
        width: targetDims.$1,
        height: targetDims.$2,
      );
    }
    return _exportService.saveExportBytesCancellable(
      bytes,
      filename: filename,
      format: ExportFormat.png,
      width: targetDims.$1,
      height: targetDims.$2,
      cancellationToken: cancellationToken,
    );
  }
}

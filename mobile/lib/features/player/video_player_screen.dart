import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/widgets/cinematic_error_state.dart';
import 'package:reelgatha/core/widgets/cinematic_loader.dart';
import 'package:reelgatha/core/widgets/drama_poster_art.dart';
import 'package:reelgatha/core/widgets/guest_auth_prompt.dart';
import 'package:reelgatha/data/models/episode_model.dart';
import 'package:reelgatha/data/models/series_model.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/data/repositories/service_contracts.dart';
import 'package:reelgatha/domain/monetization/entitlement_evaluator.dart';
import 'package:reelgatha/features/episodes/widgets/unlock_options_sheet.dart';
import 'package:video_player/video_player.dart';

/// Full-screen portrait OTT episode player with quality, speed, auto-play next,
/// episode navigation, and watch-progress syncing (Cloudflare Stream HLS ready).
class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({
    super.key,
    required this.series,
    required this.initialEpisode,
    required this.appState,
    this.initialPositionSeconds = 0,
  });

  final SeriesModel series;
  final EpisodeModel initialEpisode;
  final ReelGathaAppState appState;
  final int initialPositionSeconds;

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  late EpisodeModel _currentEpisode;
  VideoPlaybackDescriptor? _playbackDescriptor;

  bool _isPlaying = true;
  bool _isLoadingStream = true;
  String? _streamError;
  late int _positionSeconds;
  late String _selectedQuality;
  double _playbackSpeed = 1.0;
  bool _controlsVisible = true;
  int? _nextEpisodeCountdown;

  Timer? _playbackTicker;
  Timer? _countdownTimer;
  VideoPlayerController? _videoController;
  bool _hasActiveVideoController = false;

  @override
  void initState() {
    super.initState();
    _currentEpisode = widget.initialEpisode;
    _selectedQuality = widget.appState.playbackSettings.preferredQuality;
    _positionSeconds = widget.initialPositionSeconds.clamp(
      0,
      _currentEpisode.durationSeconds,
    );
    _resolveStreamAndStart();
  }

  @override
  void dispose() {
    final seriesId = widget.series.id;
    final episodeNumber = _currentEpisode.episodeNumber;
    final progressSeconds = _positionSeconds;
    final durationSeconds = _currentEpisode.durationSeconds;
    final appState = widget.appState;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      appState.recordWatchProgress(
        seriesId: seriesId,
        episodeNumber: episodeNumber,
        progressSeconds: progressSeconds,
        durationSeconds: durationSeconds,
      );
    });
    _playbackTicker?.cancel();
    _countdownTimer?.cancel();
    _videoController?.removeListener(_onVideoTick);
    _videoController?.dispose();
    super.dispose();
  }

  void _onVideoTick() {
    final ctrl = _videoController;
    if (ctrl == null || !mounted || !ctrl.value.isInitialized) return;
    final pos = ctrl.value.position.inSeconds;
    final dur = ctrl.value.duration.inSeconds;
    if (pos != _positionSeconds) {
      setState(() => _positionSeconds = pos.clamp(0, dur > 0 ? dur : _currentEpisode.durationSeconds));
    }
    if (dur > 0 && !ctrl.value.isPlaying && pos >= dur) {
      _isPlaying = false;
      _onEpisodeCompleted();
    }
  }

  Future<void> _disposeVideoController() async {
    final prev = _videoController;
    _videoController = null;
    _hasActiveVideoController = false;
    if (prev != null) {
      prev.removeListener(_onVideoTick);
      await prev.dispose();
    }
  }

  Future<void> _resolveStreamAndStart() async {
    setState(() {
      _isLoadingStream = true;
      _streamError = null;
    });
    await _disposeVideoController();
    try {
      final status = widget.appState.evaluateEpisodeEntitlement(
        widget.series,
        _currentEpisode,
      );
      final descriptor = await widget.appState.videoStreamRepository
          .resolvePlayback(
            series: widget.series,
            episode: _currentEpisode,
            isGuest: widget.appState.isGuest,
            entitlementStatus: status,
          );
      if (!mounted) return;

      final url = descriptor.signedHlsUrl;
      if (url != null && url.isNotEmpty) {
        try {
          final ctrl = VideoPlayerController.networkUrl(Uri.parse(url));
          await ctrl.initialize();
          if (_positionSeconds > 0) {
            await ctrl.seekTo(Duration(seconds: _positionSeconds));
          }
          await ctrl.setPlaybackSpeed(_playbackSpeed);
          if (_isPlaying) {
            await ctrl.play();
          }
          ctrl.addListener(_onVideoTick);
          if (mounted) {
            setState(() {
              _videoController = ctrl;
              _hasActiveVideoController = true;
              _playbackDescriptor = descriptor;
              _isLoadingStream = false;
            });
            return;
          } else {
            await ctrl.dispose();
          }
        } catch (_) {
          // Fallback to preview timer cleanly if device/test runtime cannot open codec
        }
      }

      if (!mounted) return;
      setState(() {
        _playbackDescriptor = descriptor;
        _isLoadingStream = false;
      });
      _startTicker();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _streamError = 'Unable to prepare episode playback: $error';
        _isLoadingStream = false;
        _isPlaying = false;
      });
    }
  }

  void _startTicker() {
    _playbackTicker?.cancel();
    if (!_isPlaying) return;

    _playbackTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_isPlaying) return;
      setState(() {
        if (_positionSeconds < _currentEpisode.durationSeconds) {
          _positionSeconds += 1;
        } else {
          _isPlaying = false;
          _playbackTicker?.cancel();
          _onEpisodeCompleted();
        }
      });
    });
  }

  void _onEpisodeCompleted() {
    _persistCurrentProgress();
    if (widget.appState.playbackSettings.autoPlayNextEpisode &&
        _currentEpisode.episodeNumber < widget.series.totalEpisodes) {
      _startNextEpisodeCountdown();
    }
  }

  void _startNextEpisodeCountdown() {
    _countdownTimer?.cancel();
    setState(() => _nextEpisodeCountdown = 3);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if ((_nextEpisodeCountdown ?? 0) <= 1) {
        timer.cancel();
        setState(() => _nextEpisodeCountdown = null);
        _jumpToEpisodeNumber(_currentEpisode.episodeNumber + 1);
      } else {
        setState(() {
          _nextEpisodeCountdown = (_nextEpisodeCountdown ?? 1) - 1;
        });
      }
    });
  }

  void _persistCurrentProgress() {
    widget.appState.recordWatchProgress(
      seriesId: widget.series.id,
      episodeNumber: _currentEpisode.episodeNumber,
      progressSeconds: _positionSeconds,
      durationSeconds: _currentEpisode.durationSeconds,
    );
  }

  void _togglePlayPause() {
    _countdownTimer?.cancel();
    setState(() {
      _nextEpisodeCountdown = null;
      _isPlaying = !_isPlaying;
    });
    if (_hasActiveVideoController && _videoController != null) {
      if (_isPlaying) {
        _videoController!.play();
      } else {
        _videoController!.pause();
        _persistCurrentProgress();
      }
      return;
    }
    if (_isPlaying) {
      _startTicker();
    } else {
      _playbackTicker?.cancel();
      _persistCurrentProgress();
    }
  }

  void _seekBy(int deltaSeconds) {
    final nextPos = (_positionSeconds + deltaSeconds).clamp(
      0,
      _currentEpisode.durationSeconds,
    );
    setState(() {
      _positionSeconds = nextPos;
    });
    if (_hasActiveVideoController && _videoController != null) {
      _videoController!.seekTo(Duration(seconds: nextPos));
    }
    _persistCurrentProgress();
  }

  Future<void> _jumpToEpisodeNumber(int episodeNumber) async {
    if (episodeNumber < 1 || episodeNumber > widget.series.totalEpisodes) {
      return;
    }

    final pageIndex = ((episodeNumber - 1) ~/ 15) + 1;
    final page = await widget.appState.repository.fetchEpisodesPage(
      seriesId: widget.series.id,
      page: pageIndex,
      pageSize: 15,
    );
    if (!mounted) return;

    EpisodeModel? target;
    for (final ep in page.items) {
      if (ep.episodeNumber == episodeNumber) {
        target = ep;
        break;
      }
    }
    if (target == null) return;

    final status = widget.appState.evaluateEpisodeEntitlement(
      widget.series,
      target,
    );
    if (!EntitlementEvaluator.isUnlocked(status)) {
      _playbackTicker?.cancel();
      setState(() => _isPlaying = false);
      showUnlockOptionsSheet(
        context,
        series: widget.series,
        episode: target,
        appState: widget.appState,
      );
      return;
    }

    _persistCurrentProgress();
    _countdownTimer?.cancel();
    setState(() {
      _currentEpisode = target!;
      _positionSeconds = 0;
      _nextEpisodeCountdown = null;
      _isPlaying = true;
    });
    await _resolveStreamAndStart();
  }

  void _showQualitySheet() {
    final qualities =
        _playbackDescriptor?.availableQualities ??
        const <String>['Auto', '1080p', '720p', '480p', '360p'];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.charcoalCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Video Quality',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                for (final q in qualities)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      _selectedQuality == q
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: _selectedQuality == q
                          ? AppColors.goldBright
                          : AppColors.textMuted,
                    ),
                    title: Text(q == 'Auto' ? 'Auto (Adaptive Bitrate)' : q),
                    onTap: () {
                      setState(() => _selectedQuality = q);
                      widget.appState.updatePlaybackSettings(
                        widget.appState.playbackSettings.copyWith(
                          preferredQuality: q,
                        ),
                      );
                      Navigator.of(sheetContext).pop();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSpeedSheet() {
    const speeds = <double>[0.75, 1.0, 1.25, 1.5, 2.0];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.charcoalCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Playback Speed',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                for (final s in speeds)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      _playbackSpeed == s
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: _playbackSpeed == s
                          ? AppColors.goldBright
                          : AppColors.textMuted,
                    ),
                    title: Text('${s}x'),
                    onTap: () {
                      setState(() => _playbackSpeed = s);
                      _videoController?.setPlaybackSpeed(s);
                      Navigator.of(sheetContext).pop();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showEpisodeSwitcher() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.charcoalCard,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: 420,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Episodes (${widget.series.totalEpisodes})',
                        style: Theme.of(sheetContext).textTheme.titleLarge,
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 5,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 1.1,
                        ),
                    itemCount: widget.series.totalEpisodes,
                    itemBuilder: (context, index) {
                      final epNum = index + 1;
                      final isCurrent = epNum == _currentEpisode.episodeNumber;
                      final isFree = epNum <= widget.series.freeEpisodesCount;

                      return InkWell(
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _jumpToEpisodeNumber(epNum);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? AppColors.goldBright
                                : AppColors.charcoalElevated,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isCurrent
                                  ? AppColors.goldBright
                                  : isFree
                                  ? AppColors.goldBorder
                                  : AppColors.borderSubtle,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$epNum',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: isCurrent
                                      ? AppColors.obsidian
                                      : AppColors.textPrimary,
                                ),
                              ),
                              if (!isFree)
                                Icon(
                                  Icons.lock_rounded,
                                  size: 11,
                                  color: isCurrent
                                      ? AppColors.obsidian
                                      : AppColors.goldBright,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatSeconds(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final inWatchlist = widget.appState.isInWatchlist(widget.series.id);
        final isCloudflareLive =
            _playbackDescriptor?.isCloudflareLive ?? false;
        final title = widget.series.localizedTitle(
          widget.appState.languageCode,
        );

        return Scaffold(
          backgroundColor: Colors.black,
          body: GestureDetector(
            onTap: () => setState(() => _controlsVisible = !_controlsVisible),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 9:16 portrait stage
                Center(
                  child: AspectRatio(
                    aspectRatio: _hasActiveVideoController &&
                            _videoController != null &&
                            _videoController!.value.isInitialized &&
                            _videoController!.value.aspectRatio > 0
                        ? _videoController!.value.aspectRatio
                        : 9 / 16,
                    child: _hasActiveVideoController &&
                            _videoController != null &&
                            _videoController!.value.isInitialized
                        ? VideoPlayer(_videoController!)
                        : DramaPosterArtwork(
                            title: title,
                            genre: widget.series.genreName,
                            languageCode: widget.series.languageCode,
                            primaryColor: widget.series.primaryColor,
                            accentColor: widget.series.accentColor,
                            motifSeed:
                                widget.series.motifSeed +
                                _currentEpisode.episodeNumber,
                            showTitleOverlay: false,
                          ),
                  ),
                ),

                // Center preview playback indicator, loading, or error recovery state
                if (!_hasActiveVideoController || _isLoadingStream || _streamError != null)
                  Center(
                  child: _isLoadingStream
                      ? const CinematicLoader(label: 'Preparing stream...')
                      : _streamError != null
                      ? CinematicErrorState(
                          title: 'Playback Unavailable',
                          message: _streamError!,
                          onRetry: _resolveStreamAndStart,
                        )
                      : Container(
                    margin: const EdgeInsets.symmetric(horizontal: 28),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.obsidian.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.goldBorder),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.goldSurface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.goldBorder),
                          ),
                          child: Text(
                            isCloudflareLive
                                ? 'CLOUDFLARE STREAM HLS'
                                : 'PREVIEW STAGE • STREAMING READY FOR PHASE 4',
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: AppColors.goldBright,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _currentEpisode.title,
                          style: Theme.of(context).textTheme.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _isPlaying
                              ? 'Playing preview timeline ($_selectedQuality • ${_playbackSpeed}x)'
                              : 'Paused at ${_formatSeconds(_positionSeconds)}',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                        if (_nextEpisodeCountdown != null) ...[
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: () => _jumpToEpisodeNumber(
                              _currentEpisode.episodeNumber + 1,
                            ),
                            child: Text(
                              'Next Episode in ${_nextEpisodeCountdown}s',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // Top & Bottom OTT controls
                if (_controlsVisible) ...[
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        8,
                        MediaQuery.paddingOf(context).top + 6,
                        12,
                        12,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.85),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  'Episode ${_currentEpisode.episodeNumber} of ${widget.series.totalEpisodes}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.goldBright,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Save to Watchlist',
                            onPressed: () async {
                              if (widget.appState.isGuest) {
                                final signedIn = await showGuestAuthPrompt(
                                  context,
                                  appState: widget.appState,
                                  feature: GuestRestrictedFeature.watchlist,
                                );
                                if (!signedIn || !context.mounted) return;
                              }
                              widget.appState.toggleWatchlist(
                                widget.series.id,
                              );
                            },
                            icon: Icon(
                              inWatchlist
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_border_rounded,
                              color: AppColors.goldBright,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        16,
                        16,
                        MediaQuery.paddingOf(context).bottom + 14,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.92),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Text(
                                _formatSeconds(_positionSeconds),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white,
                                ),
                              ),
                              Expanded(
                                child: Slider(
                                  value: _positionSeconds.toDouble(),
                                  max: _currentEpisode.durationSeconds
                                      .toDouble(),
                                  activeColor: AppColors.goldBright,
                                  inactiveColor: AppColors.borderSubtle,
                                  onChanged: (value) {
                                    setState(
                                      () => _positionSeconds = value.round(),
                                    );
                                  },
                                  onChangeEnd: (value) {
                                    _videoController?.seekTo(
                                      Duration(seconds: value.round()),
                                    );
                                    _persistCurrentProgress();
                                  },
                                ),
                              ),
                              Text(
                                _currentEpisode.formattedDuration,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: 'Previous Episode',
                                onPressed: _currentEpisode.episodeNumber > 1
                                    ? () => _jumpToEpisodeNumber(
                                        _currentEpisode.episodeNumber - 1,
                                      )
                                    : null,
                                icon: const Icon(Icons.skip_previous_rounded),
                              ),
                              IconButton(
                                tooltip: 'Rewind 10s',
                                onPressed: () => _seekBy(-10),
                                icon: const Icon(Icons.replay_10_rounded),
                              ),
                              const SizedBox(width: 8),
                              FloatingActionButton.small(
                                backgroundColor: AppColors.goldBright,
                                foregroundColor: AppColors.obsidian,
                                onPressed: _togglePlayPause,
                                child: Icon(
                                  _isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                tooltip: 'Forward 10s',
                                onPressed: () => _seekBy(10),
                                icon: const Icon(Icons.forward_10_rounded),
                              ),
                              IconButton(
                                tooltip: 'Next Episode',
                                onPressed:
                                    _currentEpisode.episodeNumber <
                                        widget.series.totalEpisodes
                                    ? () => _jumpToEpisodeNumber(
                                        _currentEpisode.episodeNumber + 1,
                                      )
                                    : null,
                                icon: const Icon(Icons.skip_next_rounded),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              ActionChip(
                                avatar: const Icon(Icons.hd_outlined, size: 15),
                                label: Text(_selectedQuality),
                                onPressed: _showQualitySheet,
                              ),
                              ActionChip(
                                avatar: const Icon(Icons.speed_rounded, size: 15),
                                label: Text('${_playbackSpeed}x'),
                                onPressed: _showSpeedSheet,
                              ),
                              ActionChip(
                                avatar: const Icon(
                                  Icons.view_module_rounded,
                                  size: 15,
                                ),
                                label: const Text('Episodes'),
                                onPressed: _showEpisodeSwitcher,
                              ),
                              FilterChip(
                                label: const Text('Auto-Next'),
                                selected: widget
                                    .appState
                                    .playbackSettings
                                    .autoPlayNextEpisode,
                                onSelected: (selected) {
                                  widget.appState.updatePlaybackSettings(
                                    widget.appState.playbackSettings.copyWith(
                                      autoPlayNextEpisode: selected,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

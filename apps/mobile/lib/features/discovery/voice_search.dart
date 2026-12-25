import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import '../../core/networking/api_client.dart';
import '../../core/networking/api_failure.dart';
import 'live_voice.dart';

Future<String?> showVoiceSearch(BuildContext context, ApiClient api) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _VoiceSheet(api: api),
    );

class _VoiceSheet extends StatefulWidget {
  const _VoiceSheet({required this.api});
  final ApiClient api;
  @override
  State<_VoiceSheet> createState() => _VoiceSheetState();
}

enum _Stage { ready, requesting, listening, processing, review, error }

class _VoiceSheetState extends State<_VoiceSheet> with WidgetsBindingObserver {
  final recorder = AudioRecorder();
  final transcript = TextEditingController();
  final levels = List<double>.filled(25, 0);
  final watch = Stopwatch();
  StreamSubscription<Amplitude>? amplitude;
  Timer? timer;
  LiveVoice? live;
  StreamSubscription<List<int>>? liveAudio;
  String partial = "";
  Directory? folder;
  CancelToken? upload;
  var generation = 0;
  var levelSamples = 0;
  var detectedSignal = false;
  var stage = _Stage.ready;
  String? error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) start();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden) &&
        stage != _Stage.ready) {
      generation++;
      unawaited(clean());
      if (mounted) setState(() => stage = _Stage.ready);
    }
  }

  Future<void> clean() async {
    timer?.cancel();
    live?.cancel();
    live = null;
    await liveAudio?.cancel();
    await amplitude?.cancel();
    upload?.cancel();
    try {
      if (await recorder.isRecording()) await recorder.cancel();
    } on Object catch (_) {}
    await deleteTemp();
  }

  Future<void> deleteTemp() async {
    final dir = folder;
    folder = null;
    if (dir != null) {
      try {
        if (await dir.exists()) await dir.delete(recursive: true);
      } on FileSystemException catch (_) {}
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    generation++;
    unawaited(clean().whenComplete(recorder.dispose));
    transcript.dispose();
    super.dispose();
  }

  Future<void> start() async {
    final token = ++generation;
    setState(() {
      stage = _Stage.requesting;
      error = null;
    });
    try {
      final config = await widget.api
          .get<({bool available, int seconds, bool live})>(
            '/api/search/voice',
            (json) {
              if (json
                  case {
                    'available': final bool available,
                    'maxSeconds': final int seconds,
                  }
                  when seconds >= 1 && seconds <= 60) {
                return (
                  available: available,
                  seconds: seconds,
                  live: (json as Map)["live"] == true,
                );
              }
              throw const FormatException('Invalid voice configuration');
            },
          );
      if (!config.available) {
        throw const FormatException(
          'Voice search is unavailable. You can type your search.',
        );
      }
      final seconds = config.seconds;
      if (!mounted || token != generation) return;
      if (!await recorder.hasPermission()) {
        throw const FormatException(
          'Allow microphone access in Settings, or type your search.',
        );
      }
      if (!mounted || token != generation) return;
      partial = "";
      if (config.live &&
          await recorder.isEncoderSupported(AudioEncoder.pcm16bits)) {
        final audio = await recorder.startStream(
          const RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            numChannels: 1,
            sampleRate: 24000,
          ),
        );
        if (!mounted || token != generation) {
          await recorder.cancel();
          return;
        }
        final session = LiveVoice(widget.api, seconds, (text) {
          if (mounted && token == generation) setState(() => partial = text);
        });
        live = session;
        liveAudio = audio.listen(
          session.append,
          onError: (Object _) => session.cancel(),
        );
        unawaited(session.connect(''));
      } else {
        final dir = await Directory.systemTemp.createTemp('slotswap-voice-');
        if (!mounted || token != generation) {
          await dir.delete();
          return;
        }
        folder = dir;
        await recorder.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            numChannels: 1,
            sampleRate: 16000,
            bitRate: 64000,
          ),
          path: '${dir.path}/voice.m4a',
        );
      }
      if (!mounted || token != generation) {
        await clean();
        return;
      }
      levelSamples = 0;
      detectedSignal = false;
      watch.reset();
      watch.start();
      levels.fillRange(0, levels.length, 0);
      setState(() => stage = _Stage.listening);
      int? lastSpeechMs;
      amplitude = recorder
          .onAmplitudeChanged(const Duration(milliseconds: 80))
          .listen((amp) {
            if (mounted && token == generation) {
              setState(() {
                if (amp.current.isFinite) {
                  levelSamples++;
                  if (amp.current > -35) {
                    lastSpeechMs = watch.elapsedMilliseconds;
                  }
                  detectedSignal |= amp.current > -90;
                }
                levels.removeAt(0);
                levels.add(
                  amp.current.isFinite
                      ? ((amp.current + 60) / 60).clamp(0, 1)
                      : 0,
                );
              });
            }
          }, onError: (Object _) {});
      timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (watch.elapsedMilliseconds >= seconds * 1000 - 250 ||
            (lastSpeechMs != null &&
                watch.elapsedMilliseconds - lastSpeechMs! > 1300)) {
          unawaited(stop());
        } else if (mounted) {
          setState(() {});
        }
      });
    } on Object catch (e) {
      if (mounted && token == generation) {
        await clean();
        if (mounted && token == generation) {
          setState(() {
            stage = _Stage.error;
            error = e is FormatException
                ? e.message
                : 'Could not start recording. Check microphone access.';
          });
        }
      }
    }
  }

  void completeSearch(String value) {
    final query = value.trim();
    if (ModalRoute.of(context)?.isCurrent != true) return;
    if (query.isEmpty) {
      setState(() {
        error = 'Try saying a venue or service name.';
        stage = _Stage.error;
      });
    } else if (query.length <= 100) {
      Navigator.pop(context, query);
    } else {
      transcript.text = query;
      setState(() => stage = _Stage.review);
    }
  }

  Future<void> stop() async {
    if (stage != _Stage.listening) return;
    final token = generation;
    final recordingFolder = folder;
    setState(() => stage = _Stage.processing);
    watch.stop();
    timer?.cancel();
    try {
      await amplitude?.cancel();
      final path = await recorder.stop();
      if (!mounted || token != generation) return;
      final session = live;
      if ((path == null && session == null) ||
          (levelSamples >= 4 && !detectedSignal)) {
        session?.cancel();
        setState(() {
          stage = _Stage.error;
          error = "Couldn’t hear you clearly. Please try again.";
        });
        return;
      }
      MultipartFile audio;
      if (session != null) {
        final text = await session.finish();
        if (!mounted || token != generation) return;
        if (text.isNotEmpty) {
          completeSearch(text);
          return;
        }
        audio = MultipartFile.fromBytes(session.wav(), filename: 'voice.wav');
      } else {
        audio = await MultipartFile.fromFile(path!, filename: 'voice.m4a');
      }
      if (!mounted || token != generation) return;
      upload = CancelToken();
      final result = await widget.api.transcribe(audio, upload!);
      if (!mounted || token != generation) return;
      completeSearch(result);
    } on Object catch (e) {
      if (mounted && token == generation) {
        setState(() {
          stage = _Stage.error;
          error = e is ApiFailure && e.status == 422
              ? "Couldn't hear you clearly. Try again."
              : 'Voice search is unavailable. Retry or type your search.';
        });
      }
    } finally {
      if (generation == token) {
        live = null;
        await liveAudio?.cancel();
      }
      if (folder == recordingFolder) await deleteTemp();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final listening = stage == _Stage.listening;
    final level = MediaQuery.disableAnimationsOf(context) ? 0.0 : levels.last;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: 'Close voice search',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ),
          Text(
            listening
                ? 'Listening…'
                : stage == _Stage.review
                ? 'Review your search'
                : stage == _Stage.processing
                ? 'Finding openings…'
                : 'Voice search',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Container(
              width: 86,
              height: 86,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.primary.withValues(alpha: .08),
              ),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 95),
                width: 55 + 12 * level,
                height: 55 + 12 * level,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.primary,
                ),
                child: Icon(
                  Icons.mic_none_rounded,
                  color: colors.onPrimary,
                  size: 28,
                ),
              ),
            ),
          ),
          if (listening) ...[
            SizedBox(
              height: 36,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final v in levels)
                    Container(
                      width: 4,
                      height: math.max(3, v * 35),
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
            if (partial.isNotEmpty) Text(partial),
            Text('0:${watch.elapsed.inSeconds.toString().padLeft(2, '0')}'),
          ],
          if (error != null) Text(error!, textAlign: TextAlign.center),
          if (stage == _Stage.review)
            TextField(
              controller: transcript,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'What you said'),
              onChanged: (_) => setState(() {}),
            ),
          if (stage == _Stage.processing) const LinearProgressIndicator(),
          const SizedBox(height: 16),
          if (stage != _Stage.requesting && stage != _Stage.processing)
            SizedBox(
              child: FilledButton.icon(
                icon: Icon(listening ? Icons.stop : Icons.mic),
                onPressed:
                    stage == _Stage.requesting || stage == _Stage.processing
                    ? null
                    : listening
                    ? stop
                    : start,
                label: Text(
                  listening
                      ? 'Finish'
                      : stage == _Stage.processing
                      ? 'Transcribing…'
                      : stage == _Stage.ready
                      ? 'Start recording'
                      : 'Try again',
                ),
              ),
            ),
          if (stage == _Stage.review)
            TextButton(
              onPressed:
                  transcript.text.trim().isEmpty ||
                      transcript.text.trim().length > 100
                  ? null
                  : () => Navigator.pop(context, transcript.text.trim()),
              child: const Text('Search appointments'),
            ),
        ],
      ),
    );
  }
}

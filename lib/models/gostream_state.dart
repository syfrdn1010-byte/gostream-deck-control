import '../protocol/gostream_constants.dart';

class MaskConfig {
  bool enabled;
  double left;
  double right;
  double top;
  double bottom;

  MaskConfig({
    this.enabled = false,
    this.left = 0,
    this.right = 100,
    this.top = 0,
    this.bottom = 100,
  });
}

class UskSlotState {
  final int index;
  bool enabled;
  bool onAir;
  int keyType; // 0: Luma, 1: Chroma, 2: Pattern, 3: PIP

  // Luma Key
  int lumaFillSource;
  int lumaKeySource;
  bool lumaPreMultiplied;
  double lumaClip;
  double lumaGain;
  bool lumaInvert;
  bool lumaResize;
  double lumaSize;
  double lumaX;
  double lumaY;
  final MaskConfig lumaMask = MaskConfig();

  // Chroma Key
  int chromaFillSource;
  double chromaSmpX;
  double chromaSmpY;
  bool chromaSampleActive;
  int chromaColorHex;
  double chromaForeground;
  double chromaBackground;
  double chromaKeyEdge;
  bool chromaResize;
  double chromaSize;
  double chromaX;
  double chromaY;
  final MaskConfig chromaMask = MaskConfig();

  // Pattern Key
  int patternFillSource;
  int patternWipeIndex;
  double patternWipeSize;
  bool patternResize;
  double patternSize;
  double patternX;
  double patternY;
  final MaskConfig patternMask = MaskConfig();

  // PIP Key
  int pipFillSource;
  double pipSize;
  double pipX;
  double pipY;
  final MaskConfig pipMask = MaskConfig();
  bool pipBorderEnabled;
  double pipBorderWidth;
  double pipBorderHue;
  double pipBorderSaturation;
  double pipBorderBrightness;

  UskSlotState({
    required this.index,
    this.enabled = false,
    this.onAir = false,
    this.keyType = 3, // Default PIP for quick live usage
    this.lumaFillSource = GoStreamSourceId.mp1,
    this.lumaKeySource = GoStreamSourceId.mp1Key,
    this.lumaPreMultiplied = true,
    this.lumaClip = 15,
    this.lumaGain = 50,
    this.lumaInvert = false,
    this.lumaResize = false,
    this.lumaSize = 50,
    this.lumaX = 0,
    this.lumaY = 0,
    this.chromaFillSource = GoStreamSourceId.in2,
    this.chromaSmpX = 0,
    this.chromaSmpY = 0,
    this.chromaSampleActive = false,
    this.chromaColorHex = 0x00B140,
    this.chromaForeground = 25,
    this.chromaBackground = 55,
    this.chromaKeyEdge = 35,
    this.chromaResize = false,
    this.chromaSize = 100,
    this.chromaX = 0,
    this.chromaY = 0,
    this.patternFillSource = GoStreamSourceId.in3,
    this.patternWipeIndex = 7, // Circle
    this.patternWipeSize = 50,
    this.patternResize = false,
    this.patternSize = 50,
    this.patternX = 0,
    this.patternY = 0,
    this.pipFillSource = GoStreamSourceId.in2,
    this.pipSize = 33,
    this.pipX = 9.6,
    this.pipY = -4.8,
    this.pipBorderEnabled = true,
    this.pipBorderWidth = 3,
    this.pipBorderHue = 200,
    this.pipBorderSaturation = 85,
    this.pipBorderBrightness = 95,
  });

  String get keyTypeName {
    switch (keyType) {
      case 0:
        return 'Luma';
      case 1:
        return 'Chroma';
      case 2:
        return 'Pattern';
      case 3:
      default:
        return 'PIP';
    }
  }
}

class DskSlotState {
  final int index;
  bool enabled;
  bool onAir;
  int fillSource;
  int keySource;
  bool preMultipliedKey;
  double clip;
  double gain;
  bool invert;
  double rate;
  final MaskConfig mask = MaskConfig();
  bool resizeEnabled;
  double size;
  double xPos;
  double yPos;

  DskSlotState({
    required this.index,
    this.enabled = false,
    this.onAir = false,
    this.fillSource = GoStreamSourceId.mp1,
    this.keySource = GoStreamSourceId.mp1Key,
    this.preMultipliedKey = true,
    this.clip = 15,
    this.gain = 70,
    this.invert = false,
    this.rate = 1.0,
    this.resizeEnabled = false,
    this.size = 33,
    this.xPos = 10.0,
    this.yPos = -6.0,
  });
}

class MultiSourceWindowState {
  final int index;
  bool enabled;
  int sourceId;
  double xPos;
  double yPos;
  double size;
  bool cropEnabled;
  double cropLeft;
  double cropRight;
  double cropTop;
  double cropBottom;
  double borderWidth;
  double borderHue;
  double borderSaturation;
  double borderBrightness;

  MultiSourceWindowState({
    required this.index,
    this.enabled = true,
    required this.sourceId,
    this.xPos = 0,
    this.yPos = 0,
    this.size = 50,
    this.cropEnabled = false,
    this.cropLeft = 0,
    this.cropRight = 0,
    this.cropTop = 0,
    this.cropBottom = 0,
    this.borderWidth = 2,
    this.borderHue = 35,
    this.borderSaturation = 85,
    this.borderBrightness = 95,
  });
}

class AudioChannelState {
  final int sourceId;
  final bool isMic;
  final bool isMaster;
  int enableMode; // 0: Off, 1: On, 2: AFV
  double faderDb; // -75..+10
  double pan; // -100..+100
  bool effectEnable;
  bool hpfEnable;
  bool noiseGateEnable;
  bool compressorEnable;
  bool eqEnable;
  bool limiterEnable;

  // Mic-specific
  int micTypeIndex;
  List<String> micTypeOptions;
  double micInputGainDb; // -75..+6
  int delayMs; // 0..500

  // Live meter values (-60..0 dBFS)
  double meterLeftDb;
  double meterRightDb;

  AudioChannelState({
    required this.sourceId,
    this.isMic = false,
    this.isMaster = false,
    this.enableMode = 0,
    this.faderDb = 0.0,
    this.pan = 0.0,
    this.effectEnable = false,
    this.hpfEnable = false,
    this.noiseGateEnable = false,
    this.compressorEnable = false,
    this.eqEnable = false,
    this.limiterEnable = false,
    this.micTypeIndex = 0,
    List<String>? micTypeOptions,
    this.micInputGainDb = 0.0,
    this.delayMs = 0,
    this.meterLeftDb = -60.0,
    this.meterRightDb = -60.0,
  }) : micTypeOptions =
           micTypeOptions ?? <String>['Mic', 'Mic + 48V Phantom', 'Line'];
}

class StreamChannelState {
  final int index;
  bool enabled;
  int status; // 0: Off, 1: On/Live, 2: Abnormal
  String platform;
  String serverUrl;
  String streamKey;

  StreamChannelState({
    required this.index,
    this.enabled = false,
    this.status = 0,
    this.platform = 'YouTube Live',
    this.serverUrl = 'rtmp://a.rtmp.youtube.com/live2',
    this.streamKey = '',
  });
}

class StreamPlatformPreset {
  final String name;
  final String serverName;
  final String url;

  const StreamPlatformPreset({
    required this.name,
    required this.serverName,
    required this.url,
  });
}

class MacroSlotState {
  final int index;
  bool used;
  String name;
  String description;
  bool running;
  bool recording;

  MacroSlotState({
    required this.index,
    this.used = false,
    this.name = '',
    this.description = '',
    this.running = false,
    this.recording = false,
  });
}

class ColorGeneratorState {
  final int index;
  double hue; // 0..359
  double saturation; // 0..100
  double brightness; // 0..100

  ColorGeneratorState({
    required this.index,
    this.hue = 210,
    this.saturation = 80,
    this.brightness = 75,
  });
}

class MediaPlayerSlotState {
  final int index;
  int type; // 0: Still, 1: Browser
  int stillIndex; // 0..31
  String browserUrl;

  MediaPlayerSlotState({
    required this.index,
    this.type = 0,
    this.stillIndex = 0,
    this.browserUrl = 'https://osee-tech.com',
  });
}

class PlaybackSlotState {
  final int index;
  String mode;
  bool repeat;
  int playStatus; // 0: Stop, 1: Play, 2: Pause
  bool showProgressBar;
  String selectedFile;
  double playheadProgress; // 0.0 .. 1.0

  PlaybackSlotState({
    required this.index,
    this.mode = 'Play in One Group',
    this.repeat = true,
    this.playStatus = 0,
    this.showProgressBar = true,
    this.selectedFile = 'Intro_Show_1080p.mp4',
    this.playheadProgress = 0.0,
  });
}

class SavedDeviceEntry {
  final String name;
  final String ip;
  final int port;
  final String model;

  const SavedDeviceEntry({
    required this.name,
    required this.ip,
    this.port = 19010,
    this.model = 'OSEE GoStream Deck',
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'ip': ip,
    'port': port,
    'model': model,
  };

  factory SavedDeviceEntry.fromJson(Map<String, dynamic> json) {
    return SavedDeviceEntry(
      name: (json['name'] ?? 'OSEE GoStream Deck').toString(),
      ip: (json['ip'] ?? '').toString(),
      port: int.tryParse((json['port'] ?? '19010').toString()) ?? 19010,
      model: (json['model'] ?? 'OSEE GoStream Deck').toString(),
    );
  }
}

/// Complete aggregate state mirroring OSEE GoStream Desktop Control Software.
class GoStreamState {
  // 1. Device Identity & Capabilities
  GoStreamModelType deviceModel = GoStreamModelType.deck;
  String deviceName = 'GoStream Deck';
  String deviceId = 'GSD-0001';
  String fwVersion = '2.4.0';
  String buildInfo = '1105121B16160B011200';
  bool initComplete = false;

  List<int> inputSources = List<int>.from(
    GoStreamSourceId.defaultDeckSwitcherSources,
  );
  Map<int, String> customSourceNames = <int, String>{};

  int keyCount = 1;
  int dskCount = 1;
  int multiSourceWindowCount = 2;
  int mediaCount = 2;
  int playCount = 1;
  int streamCount = 3;

  // 2. Mix/Effect Switcher
  int pgmSrc = GoStreamSourceId.in1;
  int pvwSrc = GoStreamSourceId.in2;
  bool inTransition = false;
  double tBarPosition = 0.0; // 0.0 .. 1.0
  bool prevTransition = false;
  int transitionStyle = 0; // 0: Mix, 1: Dip, 2: Wipe
  double mixRate = 1.0;
  double dipRate = 1.0;
  int dipFillSource = GoStreamSourceId.color1;
  double wipeRate = 1.5;
  int wipePatternIndex = 0;
  int wipeDirection = 0; // 0: Normal, 1: Inverse
  double wipeX = 0.0;
  double wipeY = 0.0;
  double wipeSymmetry = 50.0;
  double wipeSoftness = 10.0;
  double wipeBorderWidth = 0.0;
  int wipeFillSource = GoStreamSourceId.color1;

  // Next Transition layers
  bool nextBkgd = true;
  bool nextKey1 = false;
  bool nextDsk1 = false;

  // Fade to Black (FTB)
  bool ftbActive = false;
  bool ftbInTransition = false;
  double ftbRate = 1.5;
  bool ftbAfv = true;

  // 3. Upstream & Downstream Keyers
  List<UskSlotState> uskSlots = <UskSlotState>[
    UskSlotState(index: 0),
    UskSlotState(index: 1, pipFillSource: GoStreamSourceId.in3, pipX: -9.6),
  ];
  List<DskSlotState> dskSlots = <DskSlotState>[
    DskSlotState(index: 0),
    DskSlotState(
      index: 1,
      fillSource: GoStreamSourceId.mp2,
      keySource: GoStreamSourceId.mp2Key,
    ),
  ];

  // 4. SuperSource / MultiSource
  bool multiSourceEnabled = false;
  int multiSourceStyle = 0; // 0..5
  int multiSourceFillSource = GoStreamSourceId.mp2;
  int multiSourceKeySource = GoStreamSourceId.black;
  double multiSourceControlY = 0.0;
  List<MultiSourceWindowState> multiSourceWindows = <MultiSourceWindowState>[
    MultiSourceWindowState(
      index: 0,
      sourceId: GoStreamSourceId.in1,
      xPos: -8,
      size: 48,
    ),
    MultiSourceWindowState(
      index: 1,
      sourceId: GoStreamSourceId.in2,
      xPos: 8,
      size: 48,
    ),
    MultiSourceWindowState(
      index: 2,
      sourceId: GoStreamSourceId.in3,
      yPos: 4.5,
      size: 35,
      enabled: false,
    ),
    MultiSourceWindowState(
      index: 3,
      sourceId: GoStreamSourceId.in4,
      yPos: -4.5,
      size: 35,
      enabled: false,
    ),
  ];

  // 5. Audio Mixer
  int audioSwitchFadeType = 0; // 0: Hard Cut, 1: Switch with Effect
  double headphoneLevelDb = -6.0; // -31..0
  int headphoneSource = GoStreamSourceId.pgm;
  Map<int, AudioChannelState> audioChannels = <int, AudioChannelState>{
    GoStreamSourceId.mic1: AudioChannelState(
      sourceId: GoStreamSourceId.mic1,
      isMic: true,
      enableMode: 1,
      faderDb: 0.0,
      hpfEnable: true,
      noiseGateEnable: true,
    ),
    GoStreamSourceId.mic2: AudioChannelState(
      sourceId: GoStreamSourceId.mic2,
      isMic: true,
      enableMode: 1,
      faderDb: -2.0,
      hpfEnable: true,
    ),
    GoStreamSourceId.in1: AudioChannelState(
      sourceId: GoStreamSourceId.in1,
      enableMode: 2, // AFV
      faderDb: 0.0,
    ),
    GoStreamSourceId.in2: AudioChannelState(
      sourceId: GoStreamSourceId.in2,
      enableMode: 2, // AFV
      faderDb: 0.0,
    ),
    GoStreamSourceId.in3: AudioChannelState(
      sourceId: GoStreamSourceId.in3,
      enableMode: 0,
      faderDb: -3.0,
    ),
    GoStreamSourceId.in4: AudioChannelState(
      sourceId: GoStreamSourceId.in4,
      enableMode: 0,
      faderDb: -3.0,
    ),
    GoStreamSourceId.aux1: AudioChannelState(
      sourceId: GoStreamSourceId.aux1,
      enableMode: 2, // AFV for SD video playback
      faderDb: 0.0,
    ),
    GoStreamSourceId.pgm: AudioChannelState(
      sourceId: GoStreamSourceId.pgm,
      isMaster: true,
      enableMode: 1,
      faderDb: 0.0,
      limiterEnable: true,
    ),
  };

  // 6. Auto Switching (Voice Podcast Mode)
  bool autoSwitchingEnabled = false;
  int autoAudioASource = GoStreamSourceId.mic1;
  double autoAudioAThreshold = -24.0;
  int autoAudioBSource = GoStreamSourceId.mic2;
  double autoAudioBThreshold = -24.0;
  int autoVideoAMap = GoStreamSourceId.in1;
  int autoVideoBMap = GoStreamSourceId.in2;
  int autoVideoABMap = GoStreamSourceId.multiSource;
  int autoPeriod = 1; // 0: Fast, 1: Normal, 2: Slow
  int autoPriority = 1; // 0: Low, 1: Balance, 2: High

  // 7. Media Players & 32 Stills
  List<MediaPlayerSlotState> mediaPlayers = <MediaPlayerSlotState>[
    MediaPlayerSlotState(index: 0, stillIndex: 0),
    MediaPlayerSlotState(index: 1, stillIndex: 1),
  ];
  List<String> stillPaths = List<String>.generate(32, (int i) {
    const defaults = <int, String>{
      0: 'LowerThird_Host.png',
      1: 'Studio_Backdrop_HD.png',
      2: 'Station_Logo_Alpha.png',
      3: 'Starting_Soon_1080p.png',
      4: 'BRB_Slate.png',
      5: 'Ending_Credits.png',
    };
    return defaults[i] ?? '';
  });

  // 8. SD/SSD Video Playback
  List<String> playbackModes = <String>[
    'Single Clip',
    'Play in One Group',
    'Play Cross Groups',
  ];
  List<String> playbackFiles = <String>[
    'Intro_Show_1080p.mp4',
    'Sponsor_Bumper_A.mp4',
    'Highlight_Reel_01.mp4',
    'Countdown_60s.mp4',
    'Outro_Loop.mp4',
  ];
  List<PlaybackSlotState> playbackSlots = <PlaybackSlotState>[
    PlaybackSlotState(index: 0),
    PlaybackSlotState(index: 1, selectedFile: 'Outro_Loop.mp4'),
  ];

  // 9. Live Streaming (3 simultaneous RTMP streams)
  int liveMasterStatus = 0; // 0: Off, 1: Live, 2: Abnormal
  int liveBitrateQuality = 2; // 0: Low, 1: Medium, 2: High, 3: Custom
  int liveDurationSec = 0;
  List<StreamChannelState> streams = <StreamChannelState>[
    StreamChannelState(
      index: 0,
      enabled: true,
      platform: 'YouTube Live',
      serverUrl: 'rtmp://a.rtmp.youtube.com/live2',
    ),
    StreamChannelState(
      index: 1,
      enabled: false,
      platform: 'Facebook Live',
      serverUrl: 'rtmps://live-api-s.facebook.com:443/rtmp/',
    ),
    StreamChannelState(
      index: 2,
      enabled: false,
      platform: 'TikTok / Custom RTMP',
      serverUrl: 'rtmp://push.rtmp.tiktok.com/live/',
    ),
  ];
  List<StreamPlatformPreset> streamPlatformPresets =
      const <StreamPlatformPreset>[
        StreamPlatformPreset(
          name: 'YouTube Live',
          serverName: 'Primary YouTube Ingest',
          url: 'rtmp://a.rtmp.youtube.com/live2',
        ),
        StreamPlatformPreset(
          name: 'Facebook Live',
          serverName: 'Facebook RTMPS',
          url: 'rtmps://live-api-s.facebook.com:443/rtmp/',
        ),
        StreamPlatformPreset(
          name: 'Twitch',
          serverName: 'Twitch Global (Asia/SG)',
          url: 'rtmp://sin.contribute.live-video.net/app/',
        ),
        StreamPlatformPreset(
          name: 'TikTok Live',
          serverName: 'TikTok Studio RTMP',
          url: 'rtmp://push.rtmp.tiktok.com/live/',
        ),
        StreamPlatformPreset(
          name: 'Restream.io',
          serverName: 'Restream Auto',
          url: 'rtmp://live.restream.io/live/',
        ),
        StreamPlatformPreset(
          name: 'Custom RTMP/SRT',
          serverName: 'Custom Server',
          url: 'rtmp://192.168.1.100/live',
        ),
      ];

  // 10. Recording & ISO Recording
  int recordingStatus = 0; // 0: Off, 1: PGM Recording, 2: ISO Recording
  int recordFormat = 0; // 0: H.264, 1: H.265
  int recordQuality = 0; // 0: High, 1: Good, 2: Medium, 3: Low
  int recordDurationSec = 0;
  double recordFreeSpaceGb = 58.4;
  int recordFreeTimeMin = 290;
  double isoFreeSpaceGb = 412.0;
  int isoFreeTimeMin = 380;
  Map<int, bool> isoRecordChannels = <int, bool>{
    GoStreamSourceId.in1: true,
    GoStreamSourceId.in2: true,
    GoStreamSourceId.in3: true,
    GoStreamSourceId.in4: true,
    GoStreamSourceId.pgm: true,
  };

  // 11. Macros (100 slots)
  List<MacroSlotState> macros = List<MacroSlotState>.generate(100, (int i) {
    if (i == 0) {
      return MacroSlotState(
        index: 0,
        used: true,
        name: 'Opening Bumper',
        description: 'Cut AUX + Play Intro + Fade Audio',
      );
    }
    if (i == 1) {
      return MacroSlotState(
        index: 1,
        used: true,
        name: '2-Shot Interview',
        description: 'Enable SuperSource IN1+IN2 + AFV',
      );
    }
    if (i == 2) {
      return MacroSlotState(
        index: 2,
        used: true,
        name: 'Lower Third 5s',
        description: 'DSK1 On Air -> Sleep 5000ms -> DSK1 Off',
      );
    }
    if (i == 3) {
      return MacroSlotState(
        index: 3,
        used: true,
        name: 'PIP Cam 2 Corner',
        description: 'Set USK1 PIP IN2 Bottom-Right On Air',
      );
    }
    return MacroSlotState(index: i);
  });
  int? activeRecordingMacroIndex;

  // 12. Color Generators (Color 1 & Color 2)
  List<ColorGeneratorState> colorGenerators = <ColorGeneratorState>[
    ColorGeneratorState(index: 0, hue: 215, saturation: 82, brightness: 70),
    ColorGeneratorState(index: 1, hue: 28, saturation: 90, brightness: 85),
  ];

  // 13. Multiview & I/O Settings
  int multiviewLayout = 0; // 0: PGM/PVW Top, 1: PVW/PGM Swapped
  bool multiviewMetersEnabled = true;
  bool multiviewSafeMarker = true;
  int inputAssignmentMode = 0;
  String outFormat = '1080p60';
  List<String> outFormatRange = List<String>.from(kDefaultOutFormats);
  List<String> colorSpaceRange = List<String>.from(kColorSpaceOptions);

  Map<int, int> videoOutRouting = <int, int>{
    GoStreamSourceId.hdmiOut1: GoStreamSourceId.multiview,
    GoStreamSourceId.hdmiOut2: GoStreamSourceId.pgm,
    GoStreamSourceId.usbOut: GoStreamSourceId.pgm,
    GoStreamSourceId.aux1: GoStreamSourceId.in1,
  };
  Map<int, String> inputColorSpaces = <int, String>{
    GoStreamSourceId.in1: 'Auto',
    GoStreamSourceId.in2: 'Auto',
    GoStreamSourceId.in3: 'Auto',
    GoStreamSourceId.in4: 'Auto',
  };
  Map<int, String> outputColorSpaces = <int, String>{
    GoStreamSourceId.hdmiOut1: 'Auto',
    GoStreamSourceId.hdmiOut2: 'Auto',
  };
  String ndiSourceName = 'OBS-NDI-Graphics (192.168.1.50)';
  String ndiSourceAddress = '192.168.1.50:5961';

  // 14. Active Tally lists (combined from TCP state + UDP 19019)
  List<int> tallyPgmSources = <int>[GoStreamSourceId.in1];
  List<int> tallyPvwSources = <int>[GoStreamSourceId.in2];

  List<int> computeActivePgmTally() {
    final active = <int>{pgmSrc};
    if (pgmSrc == GoStreamSourceId.multiSource || multiSourceEnabled) {
      for (
        int i = 0;
        i < multiSourceWindowCount && i < multiSourceWindows.length;
        i++
      ) {
        if (multiSourceWindows[i].enabled) {
          active.add(multiSourceWindows[i].sourceId);
        }
      }
    }
    for (int i = 0; i < keyCount && i < uskSlots.length; i++) {
      final u = uskSlots[i];
      if (u.onAir) {
        if (u.keyType == 0) active.add(u.lumaFillSource);
        if (u.keyType == 1) active.add(u.chromaFillSource);
        if (u.keyType == 2) active.add(u.patternFillSource);
        if (u.keyType == 3) active.add(u.pipFillSource);
      }
    }
    for (int i = 0; i < dskCount && i < dskSlots.length; i++) {
      if (dskSlots[i].onAir) {
        active.add(dskSlots[i].fillSource);
      }
    }
    return active.toList();
  }

  List<int> computeActivePvwTally() {
    final active = <int>{pvwSrc};
    for (int i = 0; i < keyCount && i < uskSlots.length; i++) {
      final u = uskSlots[i];
      if (u.enabled && !u.onAir) {
        if (u.keyType == 0) active.add(u.lumaFillSource);
        if (u.keyType == 1) active.add(u.chromaFillSource);
        if (u.keyType == 2) active.add(u.patternFillSource);
        if (u.keyType == 3) active.add(u.pipFillSource);
      }
    }
    return active.toList();
  }
}

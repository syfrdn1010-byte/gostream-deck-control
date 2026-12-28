/// Complete OSEE GoStream Series (GoStream Deck, Duet, Duet 8 ISO)
/// protocol constants, source IDs, enums, and action IDs.
class GoStreamSourceId {
  static const int black = 0;
  static const int in1 = 1;
  static const int in2 = 2;
  static const int in3 = 3;
  static const int in4 = 4;
  static const int in5 = 5;
  static const int in6 = 6;
  static const int in7 = 7;
  static const int in8 = 8;
  static const int colorBar = 1000;
  static const int mic1 = 1301;
  static const int mic2 = 1302;
  static const int color1 = 2001;
  static const int color2 = 2002;
  static const int headphone = 2301;
  static const int mp1 = 3010;
  static const int mp1Key = 3011;
  static const int mp2 = 3020;
  static const int mp2Key = 3021;
  static const int aux1 = 4001;
  static const int aux2 = 4002;
  static const int aux3 = 4003;
  static const int aux4 = 4004;
  static const int multiSource = 5001;
  static const int multiview = 9001;
  static const int pgm = 10010;
  static const int pvw = 10011;
  static const int sdiOut = 20001;
  static const int hdmiOut1 = 21001;
  static const int hdmiOut2 = 21002;
  static const int usbOut = 22001;
  static const int streamingOut = 25001;

  static const List<int> defaultDeckSwitcherSources = <int>[
    in1,
    in2,
    in3,
    in4,
    aux1,
    multiSource,
    mp1,
    mp2,
    color1,
    color2,
    colorBar,
    black,
  ];

  static const List<int> defaultDuet8SwitcherSources = <int>[
    in1,
    in2,
    in3,
    in4,
    in5,
    in6,
    in7,
    in8,
    aux1,
    aux2,
    multiSource,
    mp1,
    mp2,
    color1,
    color2,
    colorBar,
    black,
  ];

  static String shortLabel(int id, [Map<int, String>? customNames]) {
    if (customNames != null &&
        customNames.containsKey(id) &&
        customNames[id]!.trim().isNotEmpty) {
      return customNames[id]!;
    }
    switch (id) {
      case black:
        return 'BLK';
      case in1:
        return 'IN 1';
      case in2:
        return 'IN 2';
      case in3:
        return 'IN 3';
      case in4:
        return 'IN 4';
      case in5:
        return 'IN 5';
      case in6:
        return 'IN 6';
      case in7:
        return 'IN 7';
      case in8:
        return 'IN 8';
      case colorBar:
        return 'BARS';
      case mic1:
        return 'MIC 1';
      case mic2:
        return 'MIC 2';
      case color1:
        return 'COL 1';
      case color2:
        return 'COL 2';
      case headphone:
        return 'PHONE';
      case mp1:
        return 'MP 1';
      case mp1Key:
        return 'MP1 K';
      case mp2:
        return 'MP 2';
      case mp2Key:
        return 'MP2 K';
      case aux1:
        return 'AUX';
      case aux2:
        return 'AUX 2';
      case aux3:
        return 'AUX 3';
      case aux4:
        return 'AUX 4';
      case multiSource:
        return 'S/SRC';
      case multiview:
        return 'M/V';
      case pgm:
        return 'PGM';
      case pvw:
        return 'PVW';
      case sdiOut:
        return 'SDI OUT';
      case hdmiOut1:
        return 'HDMI 1';
      case hdmiOut2:
        return 'HDMI 2';
      case usbOut:
        return 'USB UVC';
      case streamingOut:
        return 'STREAM';
      default:
        return 'SRC $id';
    }
  }

  static String fullLabel(int id) {
    switch (id) {
      case black:
        return 'Black';
      case in1:
        return 'HDMI/SDI Input 1';
      case in2:
        return 'HDMI/SDI Input 2';
      case in3:
        return 'HDMI/SDI Input 3';
      case in4:
        return 'HDMI/SDI Input 4';
      case in5:
        return 'Input 5';
      case in6:
        return 'Input 6';
      case in7:
        return 'Input 7';
      case in8:
        return 'Input 8';
      case colorBar:
        return 'Color Bars';
      case mic1:
        return 'Mic / Line 1';
      case mic2:
        return 'Mic / Line 2';
      case color1:
        return 'Color Generator 1';
      case color2:
        return 'Color Generator 2';
      case headphone:
        return 'Headphone Monitor';
      case mp1:
        return 'Media Player 1 (Fill)';
      case mp1Key:
        return 'Media Player 1 (Key)';
      case mp2:
        return 'Media Player 2 (Fill)';
      case mp2Key:
        return 'Media Player 2 (Key)';
      case aux1:
        return 'AUX / SD Playback';
      case aux2:
        return 'AUX 2 / Player 2';
      case aux3:
        return 'AUX 3';
      case aux4:
        return 'AUX 4';
      case multiSource:
        return 'SuperSource (MultiSource)';
      case multiview:
        return 'Multiview';
      case pgm:
        return 'Program (PGM)';
      case pvw:
        return 'Preview (PVW)';
      case hdmiOut1:
        return 'HDMI Out 1';
      case hdmiOut2:
        return 'HDMI Out 2';
      case usbOut:
        return 'USB-C Webcam (UVC)';
      case sdiOut:
        return 'SDI Out';
      case streamingOut:
        return 'Live Stream Out';
      default:
        return 'Source $id';
    }
  }
}

enum GoStreamModelType {
  deck(0x00, 'OSEE GoStream Deck'),
  duetSdi(0x01, 'OSEE GoStream Duet SDI'),
  deckFans(0x02, 'OSEE GoStream Deck (Fan)'),
  deckPlus(0x03, 'OSEE GoStream Deck Plus'),
  duet8Iso(0x10, 'OSEE GoStream Duet 8 ISO'),
  unknown(0xFF, 'OSEE GoStream Series');

  final int code;
  final String displayName;
  const GoStreamModelType(this.code, this.displayName);

  static GoStreamModelType fromCode(int code) {
    if (code == 10 || code == 0x10) return GoStreamModelType.duet8Iso;
    for (final m in GoStreamModelType.values) {
      if (m.code == code) return m;
    }
    return GoStreamModelType.deck;
  }
}

/// Official OSEE GoStream JSON Action IDs across all 15 functional modules.
class GoStreamActionId {
  // 1. Device
  static const String deviceType = 'deviceType';
  static const String fwVersion = 'version';
  static const String buildInfo = 'buildInfo';
  static const String deviceId = 'deviceId';
  static const String deviceName = 'deviceName';
  static const String inputList = 'inputList';
  static const String audioMixerInputSourceList = 'audioMixerInputSourceList';
  static const String multiSourceWindowCount = 'multiSourceWindowCount';
  static const String keyCount = 'keyCount';
  static const String dskCount = 'dskCount';
  static const String playCount = 'playCount';
  static const String recordIsoChannelList = 'recordISOChannelList';
  static const String videoOutSourceList = 'outSourceList';
  static const String audioOutSourceList = 'audioMixerOutSourceList';

  // 2. Mix / Effect Switcher
  static const String pgmIndex = 'pgmIndex';
  static const String pvwIndex = 'pvwIndex';
  static const String cutTransition = 'cutTransition';
  static const String autoTransition = 'autoTransition';
  static const String tBar = 'tBar';
  static const String transitionStatus = 'transitionStatus';
  static const String previewTransition = 'previewTransition';
  static const String transitionStyle = 'transitionStyle';
  static const String transitionIndex = 'transitionIndex'; // v1.x compatibility
  static const String nextTransitionButtons = 'nextTransitionButtons';
  static const String transitionMixRate = 'transitionMixRate';
  static const String transitionDipRate = 'transitionDipRate';
  static const String transitionDipFillSourceList =
      'transitionDipFillSourceList';
  static const String transitionDipFillSource = 'transitionDipFillSource';
  static const String transitionWipeRate = 'transitionWipeRate';
  static const String transitionWipePatternList = 'transitionWipePatternList';
  static const String transitionWipePatternIndex = 'transitionWipePatternIndex';
  static const String transitionWipeXPosition = 'transitionWipeXPosition';
  static const String transitionWipeYPosition = 'transitionWipeYPosition';
  static const String transitionWipeDirection = 'transitionWipeDirection';
  static const String transitionWipeSymmetry = 'transitionWipeSymmetry';
  static const String transitionWipeSoftness = 'transitionWipeSoftness';
  static const String transitionWipeBorder = 'transitionWipeBorder';
  static const String transitionWipeFillSourceList =
      'transitionWipeFillSourceList';
  static const String transitionWipeFillSource = 'transitionWipeFillSource';
  static const String ftb = 'ftb';
  static const String ftbStatus = 'ftbStatus';
  static const String ftbAfv = 'ftbAfv';
  static const String ftbRate = 'ftbRate';

  // 3. Upstream Keyers (USK: Luma, Chroma, Pattern, PIP)
  static const String keyType = 'keyType';
  static const String keyEnable = 'keyEnable';
  static const String keyOnAir = 'keyOnAir';
  static const String lumaFillSourceList = 'lumaFillSourceList';
  static const String lumaFillSource = 'lumaFillSource';
  static const String lumaKeySourceList = 'lumaKeySourceList';
  static const String lumaKeySource = 'lumaKeySource';
  static const String lumaMaskEnable = 'lumaMaskEnable';
  static const String lumaMaskHStart = 'lumaMaskHStart';
  static const String lumaMaskVStart = 'lumaMaskVStart';
  static const String lumaMaskHEnd = 'lumaMaskHEnd';
  static const String lumaMaskVEnd = 'lumaMaskVEnd';
  static const String lumaPreMultipliedKey = 'lumaPreMultipliedKey';
  static const String lumaClip = 'lumaClip';
  static const String lumaGain = 'lumaGain';
  static const String lumaInvert = 'lumaInvert';
  static const String lumaResize = 'lumaResize';
  static const String lumaSize = 'lumaSize';
  static const String lumaXPosition = 'lumaXPosition';
  static const String lumaYPosition = 'lumaYPosition';

  static const String chromaFillSourceList = 'chromaFillSourceList';
  static const String chromaFillSource = 'chromaFillSource';
  static const String chromaMaskEnable = 'chromaMaskEnable';
  static const String chromaMaskHStart = 'chromaMaskHStart';
  static const String chromaMaskVStart = 'chromaMaskVStart';
  static const String chromaMaskHEnd = 'chromaMaskHEnd';
  static const String chromaMaskVEnd = 'chromaMaskVEnd';
  static const String chromaResize = 'chromaResize';
  static const String chromaSize = 'chromaSize';
  static const String chromaXPosition = 'chromaXPosition';
  static const String chromaYPosition = 'chromaYPosition';
  static const String chromaSmpXPosition = 'chromaSMPXPosition';
  static const String chromaSmpYPosition = 'chromaSMPYPosition';
  static const String chromaSample = 'chromaSample';
  static const String chromaCurrentColor = 'chromaCurrentColor';
  static const String chromaForeground = 'chromaForeground';
  static const String chromaBackground = 'chromaBackground';
  static const String chromaKeyEdge = 'chromaKeyEdge';

  static const String patternFillSourceList = 'patternFillSourceList';
  static const String patternFillSource = 'patternFillSource';
  static const String patternWipeList = 'patternWipeList';
  static const String patternWipeIndex = 'patternWipeIndex';
  static const String patternWipeSize = 'patternWipeSize';
  static const String patternMaskEnable = 'patternMaskEnable';
  static const String patternMaskHStart = 'patternMaskHStart';
  static const String patternMaskVStart = 'patternMaskVStart';
  static const String patternMaskHEnd = 'patternMaskHEnd';
  static const String patternMaskVEnd = 'patternMaskVEnd';
  static const String patternResize = 'patternResize';
  static const String patternSize = 'patternSize';
  static const String patternXPosition = 'patternXPosition';
  static const String patternYPosition = 'patternYPosition';

  static const String pipFillSourceList = 'pipFillSourceList';
  static const String pipFillSource = 'pipFillSource';
  static const String pipMaskEnable = 'pipMaskEnable';
  static const String pipMaskHStart = 'pipMaskHStart';
  static const String pipMaskVStart = 'pipMaskVStart';
  static const String pipMaskHEnd = 'pipMaskHEnd';
  static const String pipMaskVEnd = 'pipMaskVEnd';
  static const String pipSize = 'pipSize';
  static const String pipXPosition = 'pipXPosition';
  static const String pipYPosition = 'pipYPosition';
  static const String pipBorderEnable = 'pipBorderEnable';
  static const String pipBorderWidth = 'pipBorderWidth';
  static const String pipBorderColorHue = 'pipBorderColorHue';
  static const String pipBorderColorSaturation = 'pipBorderColorSaturation';
  static const String pipBorderColorBrightness = 'pipBorderColorBrightness';

  // 4. Downstream Keyer (DSK)
  static const String dskEnable = 'dskEnable';
  static const String dskOnAir = 'dskOnAir';
  static const String dskFillSourceList = 'dskFillSourceList';
  static const String dskFillSource = 'dskFillSource';
  static const String dskKeySourceList = 'dskKeySourceList';
  static const String dskKeySource = 'dskKeySource';
  static const String dskMaskEnable = 'dskMaskEnable';
  static const String dskMaskHStart = 'dskMaskHStart';
  static const String dskMaskVStart = 'dskMaskVStart';
  static const String dskMaskHEnd = 'dskMaskHEnd';
  static const String dskMaskVEnd = 'dskMaskVEnd';
  static const String dskPreMultipliedKey = 'dskPreMultipliedKey';
  static const String dskClip = 'dskClip';
  static const String dskGain = 'dskGain';
  static const String dskInvert = 'dskInvert';
  static const String dskRate = 'dskRate';
  static const String dskResize = 'dskResize';
  static const String dskSize = 'dskSize';
  static const String dskXPosition = 'dskXPosition';
  static const String dskYPosition = 'dskYPosition';

  // 5. SuperSource / MultiSource
  static const String multiSourceEnable = 'multiSourceEnable';
  static const String multiSourceFillSourceList = 'multiSourceFillSourceList';
  static const String multiSourceFillSource = 'multiSourceFillSource';
  static const String multiSourceKeySourceList = 'multiSourceKeySourceList';
  static const String multiSourceKeySource = 'multiSourceKeySource';
  static const String multiSourceControlStyle = 'multiSourceControlStyle';
  static const String multiSourceControlYPosition =
      'multiSourceControlYPosition';
  static const String multiSourceWindowSourceList =
      'multiSourceWindowSourceList';
  static const String multiSourceWindowSource = 'multiSourceWindowSource';
  static const String multiSourceWindowEnable = 'multiSourceWindowEnable';
  static const String multiSourceWindowXPosition = 'multiSourceWindowXPosition';
  static const String multiSourceWindowYPosition = 'multiSourceWindowYPosition';
  static const String multiSourceWindowSize = 'multiSourceWindowSize';
  static const String multiSourceWindowCropEnable =
      'multiSourceWindowCropEnable';
  static const String multiSourceWindowCropLeft = 'multiSourceWindowCropLeft';
  static const String multiSourceWindowCropRight = 'multiSourceWindowCropRight';
  static const String multiSourceWindowCropTop = 'multiSourceWindowCropTop';
  static const String multiSourceWindowCropBottom =
      'multiSourceWindowCropBottom';
  static const String multiSourceWindowBorderWidth =
      'multiSourceWindowBorderWidth';
  static const String multiSourceWindowBorderHue = 'multiSourceWindowBorderHue';
  static const String multiSourceWindowBorderSaturation =
      'multiSourceWindowBorderSaturation';
  static const String multiSourceWindowBorderBrightness =
      'multiSourceWindowBorderBrightness';

  // 6. Audio Mixer
  static const String audioMixerEffectEnable = 'audioMixerEffectEnable';
  static const String audioMixerEnable = 'audioMixerEnable';
  static const String audioMixerPanning = 'audioMixerPanning';
  static const String audioMixerFader = 'audioMixerFader';
  static const String audioMixerHpf = 'audioMixerHPF';
  static const String audioMixerHpfEnable = 'audioMixerHPFEnable';
  static const String audioMixerNoiseGate = 'audioMixerNoiseGate';
  static const String audioMixerNoiseGateEnable = 'audioMixerNoiseGateEnable';
  static const String audioMixerCompressor = 'audioMixerCompressor';
  static const String audioMixerCompressorEnable = 'audioMixerCompressorEnable';
  static const String audioMixerEqEnable = 'audioMixerEQEnable';
  static const String audioMixerLimiter = 'audioMixerLimiter';
  static const String audioMixerLimiterEnable = 'audioMixerLimiterEnable';
  static const String audioMixerHeadphoneSourceList =
      'audioMixerHeadphoneSourceList';
  static const String audioMixerSwitchType = 'audioMixerSwitchType';
  static const String audioMixerHeadphone = 'audioMixerHeadphone';
  static const String audioMixerMicType = 'audioMixerMicType';
  static const String audioMixerMicTypeList = 'audioMixerMicTypeList';
  static const String audioMixerInput = 'audioMixerInput';
  static const String audioMixerDelay = 'audioMixerDelay';

  // 7. Auto Switching (Voice Podcast Switching)
  static const String autoSwitchingEnable = 'autoSwitchingEnable';
  static const String autoSwitchingAudioAList = 'autoSwitchingAudioAList';
  static const String autoSwitchingAudioBList = 'autoSwitchingAudioBList';
  static const String autoSwitchingAudioThreshold =
      'autoSwitchingAudioThreshold';
  static const String autoSwitchingAudioSource = 'autoSwitchingAudioSource';
  static const String autoSwitchingVideoAMapList = 'autoSwitchingVideoAMapList';
  static const String autoSwitchingVideoBMapList = 'autoSwitchingVideoBMapList';
  static const String autoSwitchingVideoABMapList =
      'autoSwitchingVideoABMapList';
  static const String autoSwitchingVideoAMapping = 'autoSwitchingVideoAMapping';
  static const String autoSwitchingVideoBMapping = 'autoSwitchingVideoBMapping';
  static const String autoSwitchingVideoABMapping =
      'autoSwitchingVideoABMapping';
  static const String autoSwitchingVideoSwitchingPeriod =
      'autoSwitchingVideoSwitchingPeriod';
  static const String autoSwitchingVideoABPriority =
      'autoSwitchingVideoABPriority';

  // 8. Media Players & Still Generator
  static const String mediaPlayer = 'mediaPlayer';
  static const String still = 'still';
  static const String stillSelection = 'stillSelection'; // v1.x compatibility
  static const String browser = 'browser';

  // 9. SD/SSD Video Playback
  static const String playbackModeRange = 'playbackModeRange';
  static const String playbackMode = 'playbackMode';
  static const String playRepeat = 'playRepeat';
  static const String playPause = 'playPause';
  static const String playStatus = 'playStatus';
  static const String playFile = 'playFile';
  static const String playbackList = 'playbackList';
  static const String playbackBar = 'playbackBar';

  // 10. Live Streaming (3 RTMP Streams)
  static const String removeAllStreamSetting = 'removeAllStreamSetting';
  static const String liveStreamOutputEnable = 'liveStreamOutputEnable';
  static const String liveStreamOutputServiceName =
      'liveStreamOutputServiceName';
  static const String liveStreamOutputUrl = 'liveStreamOutputUrl';
  static const String liveStreamOutputKey = 'liveStreamOutputKey';
  static const String liveStreamOutputStatus = 'liveStreamOutputStatus';
  static const String liveStreamOutputProfile = 'liveStreamOutputProfile';
  static const String liveStreamOutputBitrate = 'liveStreamOutputBitrate';
  static const String live = 'live';

  // 11. Recording & ISO Recording
  static const String recordStart = 'recordStart';
  static const String recordStop = 'recordStop';
  static const String recordStatus = 'recordStatus';
  static const String recordFormat = 'recordFormat';
  static const String recordBitrate = 'recordBitrate';
  static const String recordIsoChannel = 'recordISOChannel';
  static const String recordDuration = 'recordDuration';
  static const String recordFree = 'recordFree';
  static const String isoRecordFree = 'ISORecordFree';
  static const String isoRecordStartError = 'ISORecordStartError';

  // 12. Macros (1..100)
  static const String macroRecordStart = 'macroRecordStart';
  static const String macroRecordStop = 'macroRecordStop';
  static const String macroRunStart = 'macroRunStart';
  static const String macroRunStop = 'macroRunStop';
  static const String macroRecordIndex = 'macroRecordIndex';
  static const String macroRunIndex = 'macroRunIndex';
  static const String macroInfo = 'macroInfo';
  static const String macroInfos = 'macroInfos';
  static const String removeMacro = 'removeMacro';
  static const String macroAddSleep = 'macroAddSleep';

  // 13. Color Back Generators (Color 1 & Color 2)
  static const String colorHue = 'colorHue';
  static const String colorSaturation = 'colorSaturation';
  static const String colorBrightness = 'colorBrightness';

  // 14. Multiview & UMD Labels
  static const String multiViewLayout = 'multiViewLayout';
  static const String multiViewWindows = 'multiViewWindows';
  static const String meterEnable = 'meterEnable';
  static const String marker = 'marker';
  static const String srcName = 'srcName';
  static const String mvMeter = 'mvMeter';

  // 15. I/O Routing, ColorSpace, Output Format & NDI
  static const String outFormatList = 'outFormatList';
  static const String outFormat = 'outFormat';
  static const String outSourceRange = 'outSourceRange';
  static const String outSource = 'outSource';
  static const String colorSpace = 'colorSpace';
  static const String audioMixerOutSource = 'audioMixerOutSource';
  static const String audioMixerOutSourceRange = 'audioMixerOutSourceRange';
  static const String inputMode = 'inputMode';
  static const String ndiConnect = 'ndiConnect';

  // 16. UDP Tally Protocol (19018 / 19019)
  static const String pgmTally = 'pgmTally';
  static const String pvwTally = 'pvwTally';
}

const List<String> kWipePatternNames = <String>[
  '1. Left → Right',
  '2. Top → Bottom',
  '3. Right → Left',
  '4. Bottom → Top',
  '5. Box Center Out',
  '6. Rectangle Center',
  '7. Diamond',
  '8. Circle Iris',
  '9. Top-Left Box',
  '10. Top-Right Box',
  '11. Bottom-Right Box',
  '12. Bottom-Left Box',
  '13. Top-Center Box',
  '14. Right-Center Box',
  '15. Bottom-Center Box',
  '16. Left-Center Box',
  '17. Diagonal TL → BR',
  '18. Diagonal TR → BL',
];

const List<String> kMultiSourceLayoutNames = <String>[
  'Side-by-Side Equal (Zoom Out)',
  'Left Focus + Right Crop',
  'Left Crop + Right Focus',
  'Dual Cropped 50/50',
  '2:3 Presenter Left + Slide Right',
  '3:2 Slide Left + Presenter Right',
];

const List<String> kDefaultOutFormats = <String>[
  '1080p60',
  '1080p59.94',
  '1080p50',
  '1080p30',
  '1080p29.97',
  '1080p25',
  '1080p24',
  '1080x1920p60 (Vertical)',
  '1080x1920p30 (Vertical)',
];

const List<String> kColorSpaceOptions = <String>[
  'Auto',
  'RGB Full',
  'RGB Limit',
  'YC422 Full',
  'YC422 Limit',
  'YC444 Full',
  'YC444 Limit',
];

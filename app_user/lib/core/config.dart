/// Build-time overrides:  flutter build apk --dart-define=API_BASE=https://api.example.com
const String kApiBase = String.fromEnvironment('API_BASE', defaultValue: 'http://5.57.32.75:8000');
const String kVersionName = '1.0.0-beta';
const int kVersionCode = 1;
const int kMaxVideoSeconds = 600; // 10 minutes (beta limit, also enforced by the server)

/// Bundled fonts: [family (name inside the font file), label, supportsPersian, regularFile, boldFile]
const List<List<Object>> kFonts = [
  ['Vazirmatn', 'وزیرمتن', true, 'Vazirmatn-Regular.ttf', 'Vazirmatn-Bold.ttf'],
  ['Lalezar', 'لالزار', true, 'Lalezar-Regular.ttf', 'Lalezar-Regular.ttf'],
  ['Poppins', 'Poppins', false, 'Poppins-Regular.ttf', 'Poppins-Bold.ttf'],
  ['Bebas Neue', 'Bebas Neue', false, 'BebasNeue-Regular.ttf', 'BebasNeue-Regular.ttf'],
  ['Anton', 'Anton', false, 'Anton-Regular.ttf', 'Anton-Regular.ttf'],
  ['Bangers', 'Bangers', false, 'Bangers-Regular.ttf', 'Bangers-Regular.ttf'],
  ['Pacifico', 'Pacifico', false, 'Pacifico-Regular.ttf', 'Pacifico-Regular.ttf'],
];

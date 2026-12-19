/// "4.10.3-LIVE.13165946" → "4.10.3"; a test channel stays named ("4.11.0
/// PTU").
String shortGameVersion(String version) {
  final parts = version.split('-');
  if (parts.length < 2) return version;
  final channel = parts[1].split('.').first;
  return channel == 'LIVE' ? parts.first : '${parts.first} $channel';
}

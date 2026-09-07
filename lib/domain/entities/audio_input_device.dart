/// A selectable microphone / audio capture device.
///
/// [id] is the platform handle used to open the stream; [label] is the
/// human-readable name shown in the UI. [isDefault] marks the OS default input.
class AudioInputDevice {
  const AudioInputDevice({
    required this.id,
    required this.label,
    this.isDefault = false,
  });

  final String id;
  final String label;
  final bool isDefault;

  @override
  bool operator ==(Object other) =>
      other is AudioInputDevice && other.id == id && other.label == label;

  @override
  int get hashCode => Object.hash(id, label);

  @override
  String toString() => 'AudioInputDevice($id, "$label")';
}

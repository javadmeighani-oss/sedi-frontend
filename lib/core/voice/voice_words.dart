/// R-184 am.6: the words read from a recorded voice message and the stored voice message they belong to (an attachment id).
class VoiceWords {
  const VoiceWords({required this.text, required this.attachmentId});

  final String text;
  final int attachmentId;
}

/// Why the server ended a call (`reason` of the `callEnded` event).
enum CallEndReason {
  cancelled,
  missed,
  rejected,
  ended,
  answeredElsewhere,
  notRinging,
  failed,
  unknown;

  /// Parses the server's text (`answered_elsewhere`, `not_ringing`, ...).
  static CallEndReason parse(Object? raw) {
    switch ('$raw'.toLowerCase().replaceAll(RegExp(r'[_\- ]'), '')) {
      case 'cancelled':
      case 'canceled':
        return cancelled;
      case 'missed':
        return missed;
      case 'rejected':
        return rejected;
      case 'ended':
        return ended;
      case 'answeredelsewhere':
        return answeredElsewhere;
      case 'notringing':
        return notRinging;
      case 'failed':
        return failed;
      default:
        return unknown;
    }
  }

  /// The call was already over before it connected: close the screen at once
  /// and send nothing back.
  bool get isDeadBeforeConnect => this != ended && this != unknown;
}

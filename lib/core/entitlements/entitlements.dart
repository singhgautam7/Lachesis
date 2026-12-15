/// Features that may become Pro. All free today. Gate new ones through
/// [Entitlements.isEnabled] so turning one into Pro is a change in one place.
enum Feature { calculatedFields, widgets, photoCompare, shareStyles, backup, csvExport, trackerLock, insights }

abstract final class Entitlements {
  static bool isEnabled(Feature f) => true;
}

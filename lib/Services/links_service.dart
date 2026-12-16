import '../Data/core/api_constants.dart';
import '../Data/core/api_functions.dart';
import '../Utils/hive_service.dart';

/// Terms of Use and Privacy Policy addresses from `GET /links` (public):
/// `{ "links": { "terms_of_use": "...", "privacy_policy": "..." } }`.
/// Cached on the phone so the links open instantly (and offline).
class LinksService {
  const LinksService._();

  /// Fetches the links and caches them; keeps the cached ones on failure.
  static Future<void> refresh() async {
    final response = await ApiFun.get(ApiConstants.links);
    final data = response.data;
    final links = data is Map ? data['links'] : null;
    if (!response.isSuccess || links is! Map) return;

    final terms = links['terms_of_use']?.toString() ?? '';
    final privacy = links['privacy_policy']?.toString() ?? '';
    await HiveService.setLegalLinks(
      termsOfUse: terms.isEmpty ? null : terms,
      privacyPolicy: privacy.isEmpty ? null : privacy,
    );
  }
}

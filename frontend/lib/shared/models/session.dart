import 'json.dart';

class SiteInfo {
  const SiteInfo({
    required this.id,
    required this.name,
    required this.location,
    required this.timezone,
    required this.utcOffset,
    required this.role,
  });

  factory SiteInfo.fromJson(Json json) => SiteInfo(
    id: json['id'] as String,
    name: json['name'] as String,
    location: json['location'] as String?,
    timezone: json['timezone'] as String? ?? 'UTC',
    utcOffset: Duration(minutes: readInt(json['utcOffsetMinutes'])),
    role: json['role'] as String? ?? '',
  );

  final String id;
  final String name;
  final String? location;
  final String timezone;
  final Duration utcOffset;
  final String role;
}

class UserProfile {
  const UserProfile({
    required this.userId,
    required this.displayName,
    required this.sites,
    required this.sessionExpiresAt,
  });

  factory UserProfile.fromJson(Json json) => UserProfile(
    userId: json['userId'] as String,
    displayName: json['displayName'] as String? ?? '',
    sites: readList(json['sites'], SiteInfo.fromJson),
    sessionExpiresAt: readTime(json['sessionExpiresAt']),
  );

  final String userId;
  final String displayName;
  final List<SiteInfo> sites;
  final DateTime? sessionExpiresAt;
}

class AppInfo {
  const AppInfo({required this.version, this.supportName = '', this.email = '', this.phone = ''});

  factory AppInfo.fromJson(Json json) {
    final support = json['support'] as Json? ?? const {};
    return AppInfo(
      version: json['version'] as String? ?? '',
      supportName: support['name'] as String? ?? '',
      email: support['email'] as String? ?? '',
      phone: support['phone'] as String? ?? '',
    );
  }

  final String version;
  final String supportName;
  final String email;
  final String phone;
}

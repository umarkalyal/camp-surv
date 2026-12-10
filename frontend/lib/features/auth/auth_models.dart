class AppUser {
  AppUser({
    required this.id,
    required this.username,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.phoneNumber,
    required this.roleCodes,
  });

  final int id;
  final String username;
  final String email;
  final String firstName;
  final String lastName;
  final String phoneNumber;
  final List<String> roleCodes;

  String get displayName {
    final name = '$firstName $lastName'.trim();
    return name.isEmpty ? username : name;
  }

  factory AppUser.fromJson(Map<String, dynamic> j) {
    final roles = (j['role_codes'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    return AppUser(
      id: j['id'] as int,
      username: (j['username'] ?? '') as String,
      email: (j['email'] ?? '') as String,
      firstName: (j['first_name'] ?? '') as String,
      lastName: (j['last_name'] ?? '') as String,
      phoneNumber: (j['phone_number'] ?? '') as String,
      roleCodes: roles,
    );
  }
}

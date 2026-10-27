/// Domain entity for authenticated user.
/// This is a pure business object without any framework dependencies.
class User {
  final int uid;
  final String name;
  final String username;

  /// Compañía actual del usuario (`user_companies.current_company`).
  final int? companyId;

  const User({
    required this.uid,
    required this.name,
    required this.username,
    this.companyId,
  });
}

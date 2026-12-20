/// What a user says they want to do. Self-chosen only: hospital staff and
/// admin are granted separately and can never be picked here.
enum UserRole {
  donor('I want to donate'),
  requester('I need blood'),
  both('Both');

  const UserRole(this.title);

  final String title;

  bool get includesDonor => this == donor || this == both;

  static UserRole? fromName(String? name) {
    for (final role in values) {
      if (role.name == name) return role;
    }
    return null;
  }
}

// The logged-in user, as returned by /auth/login, /auth/register and /auth/me.
// Immutable: to "change" a user, create a new one with copyWith().

class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    this.createdAt,
  });

  final String id;
  final String name;
  final String email;
  final DateTime? createdAt;

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: json['id'] as String,
    name: json['name'] as String,
    email: json['email'] as String,
    createdAt: json['created_at'] == null
        ? null
        : DateTime.parse(json['created_at'] as String),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'created_at': createdAt?.toIso8601String(),
  };

  User copyWith({String? name, String? email}) => User(
    id: id,
    name: name ?? this.name,
    email: email ?? this.email,
    createdAt: createdAt,
  );

  /// First name only, for the dashboard greeting ("Hi, Dhilshan").
  String get firstName => name.trim().split(RegExp(r'\s+')).first;
}

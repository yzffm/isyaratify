/// Data satu anggota tim.
class TeamMember {
  const TeamMember({
    required this.name,
    required this.role,
    this.photoAsset,
    this.githubUrl,
  });

  final String name;
  final String role;

  /// Path asset foto profil, mis. `assets/images/team/ellyka.jpg`.
  /// Bila null atau file belum ada, avatar menampilkan huruf inisial.
  final String? photoAsset;

  /// Link profil GitHub. Bila null atau kosong, baris link tidak ditampilkan.
  final String? githubUrl;

  /// Huruf pertama untuk avatar (aman kalau nama kosong).
  String get initial => name.isEmpty ? '?' : name[0].toUpperCase();

  /// Tampilan ringkas link tanpa skema, mis. `github.com/ellykaAl`.
  String? get githubLabel {
    final url = githubUrl?.trim();
    if (url == null || url.isEmpty) return null;
    return url
        .replaceFirst(RegExp(r'^https?://'), '')
        .replaceFirst(RegExp(r'/+$'), '');
  }
}

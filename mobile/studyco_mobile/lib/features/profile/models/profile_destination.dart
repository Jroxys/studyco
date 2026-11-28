enum ProfileDestination {
  edit('Profili Düzenle'),
  tokens('Token Yükle'),
  posts('Verdiğim Dersler'),
  applications('Ders Taleplerim'),
  incomingApplications('Gelen Ders Talepleri'),
  reviews('Değerlendirmelerim'),
  settings('Ayarlar'),
  logout('Çıkış Yap');

  const ProfileDestination(this.label);
  final String label;
}

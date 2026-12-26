/// Jenis tugas pekerja pada satu pesanan. [kode] sama dengan nilai di API.
enum JenisTugas {
  tidakIkut('tidak_ikut', 'Tidak Ikut'),
  bongkar('bongkar', 'Bongkar'),
  pasang('pasang', 'Pasang'),
  bongkarPasang('bongkar_pasang', 'Bongkar Pasang');

  const JenisTugas(this.kode, this.label);

  final String kode;
  final String label;

  static JenisTugas fromKode(String? kode) => JenisTugas.values.firstWhere(
    (t) => t.kode == kode,
    orElse: () => JenisTugas.tidakIkut,
  );
}

# Changelog

## Belum dirilis (menuju 1.0.0)

### Engine & stabilitas
- Migrasi Godot 4.3 → 4.8 (proyek, workflow validasi, build Android SDK 36).
- Traffic yang membeku diperbaiki; smoke test membuktikan kendaraan bergerak.
- Save progres atomik dengan backup `.bak` dan pemulihan file rusak.

### Kendaraan & traffic
- Kamera chase/hood/cockpit/cinematic dengan anti-clip dinding.
- RPM nyata dari transmisi, engine braking, kontrol gamepad.
- Sein kiri/kanan, hazard, toggle lampu depan, lampu rem reaktif.
- Asap ban saat drift/burnout, kerusakan visual dari tabrakan keras.
- Kepadatan traffic dapat diatur (Sepi–Macet) dan tersimpan.

### Grafis & dunia
- Preset Potato–Extreme jujur per renderer (Forward+ vs Mobile),
  koherensi MSAA/FXAA, motion blur hanya High/Extreme.
- Waktu & cuaca: siang, sore, malam, hujan (hujan hanya di mode Hujan).
- Grafis adaptif: skala resolusi turun otomatis saat FPS rendah.
- Kota malam, tambak garam, tanèyan lanjhâng, perbukitan kapur,
  minimap dengan rute/marker/jarak.

### UI, garage, audio
- HUD RPM, indikator sein/lampu/kerusakan, tombol kamera + sein sentuh.
- Garage: cat kendaraan yang bisa dibeli/dipakai dan perbaikan kerusakan.
- Audio prosedural orisinal: mesin, shift, turbo, drift, rem, tabrakan,
  angin, dan ambience laut.

### Catatan rilis
- Aset traffic BUSSID dipakai atas izin yang dinyatakan pemilik proyek
  (2 Jan 2027); lisensi model/tekstur pihak ketiga lain di `assets/`
  belum terverifikasi untuk distribusi komersial.
- Build APK/AAB/Windows dan playtest perangkat nyata masih harus
  dilakukan sebelum dinyatakan siap rilis.

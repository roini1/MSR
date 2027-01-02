# Madura Street Racing (MSR)

Open-world street racing 3D di Jembatan Suramadu, Surabaya, dan Madura.
Dibangun dengan **Godot 4.8** untuk Android dan PC.

## Menjalankan dari source

1. Pasang Godot 4.8 stable.
2. Buka `project.godot`, tunggu import aset selesai.
3. Jalankan proyek (F5). Scene awal adalah loading screen MSR.

Validasi headless:

```bash
godot --headless --editor --path . --quit
godot --headless --path . --script res://tests/world_smoke_test.gd
```

## Kontrol

| Aksi | Keyboard | Touch | Gamepad |
|---|---|---|---|
| Gas / rem-mundur | W / S atau ↑ / ↓ | GAS / REM | RT / LT atau A / B |
| Setir | A / D atau ← / → | ‹ › | Stick kiri |
| Handbrake / drift | Spasi | DRIFT | X |
| NOS | Shift | NOS | — |
| Kamera (chase/hood/cockpit/cinematic) | C atau V | KAMERA | Y |
| Sein kiri / kanan | Q / E | SEIN ◀ ▶ | — |
| Hazard | H | — | — |
| Lampu depan | F | — | — |
| Keluar / masuk mobil | tombol HUD | KELUAR / MASUK MOBIL | — |

## Grafis

Preset Potato / Low / Medium / High / Extreme di menu Settings, plus
override skala resolusi, bayangan, ambient occlusion, motion blur,
batas FPS, waktu & cuaca (siang/sore/malam/hujan), dan kepadatan traffic.
Semua pengaturan tersimpan otomatis. Efek Forward+ (SSAO/SSIL/volumetric
fog) hanya aktif di renderer Forward+ (PC); di Android (Mobile renderer)
preset memakai fog standar, glow, MSAA/FXAA, dan skala resolusi.

## Build rilis

- Android APK: preset `Android` (arm64).
- Android AAB (Google Play): preset `Android AAB` (Gradle build, butuh
  Android SDK + JDK 17 + keystore rilis milik pemilik proyek).
- Windows: preset `Windows Desktop` (x86_64).

Export membutuhkan export templates Godot 4.8. Keystore rilis tidak
disertakan di repo dan tidak boleh di-commit.

## Lisensi aset

Audio dan shader dibuat prosedural/orisinal di dalam proyek. HDRI langit
malam berasal dari Poly Haven (CC0). Aset traffic BUSSID (`full_pack_traffic_bussid_part_1.glb` dan
`pack_traffic_bussid_part_2.glb`) dipakai atas izin yang dinyatakan
oleh pemilik proyek (2 Jan 2027). Model/tekstur pihak ketiga lain di
`assets/` tetap harus diverifikasi lisensinya sebelum distribusi
komersial.

#!/bin/sh
# Skrip bersama untuk menjalankan pemeriksaan CI/CD lokal (analyze & test).
# Dipanggil oleh hook pre-commit (COMMIT) dan pre-push (PUSH).

ACTION="${1:-AKSI}"
ROOT_DIR=$(git rev-parse --show-toplevel)

echo ""
echo "🔍 Menjalankan pemeriksaan CI/CD lokal sebelum $ACTION (analyze & test)..."

# 1. Pemeriksaan aplikasi Flutter (bimbingan_ku)
if [ -f "$ROOT_DIR/bimbingan_ku/pubspec.yaml" ]; then
  echo ""
  echo "▶ [1/4] flutter analyze (bimbingan_ku)..."
  (cd "$ROOT_DIR/bimbingan_ku" && flutter analyze)
  if [ $? -ne 0 ]; then
    echo ""
    echo "❌ $ACTION DIBATALKAN: 'flutter analyze' gagal. Perbaiki error/warning terlebih dahulu."
    exit 1
  fi

  echo ""
  echo "▶ [2/4] flutter test (bimbingan_ku)..."
  (cd "$ROOT_DIR/bimbingan_ku" && flutter test)
  if [ $? -ne 0 ]; then
    echo ""
    echo "❌ $ACTION DIBATALKAN: 'flutter test' gagal. Pastikan semua test lolos terlebih dahulu."
    exit 1
  fi
fi

# 2. Pemeriksaan server Dart (server)
if [ -f "$ROOT_DIR/server/pubspec.yaml" ]; then
  echo ""
  echo "▶ [3/4] dart analyze (server)..."
  (cd "$ROOT_DIR/server" && dart analyze)
  if [ $? -ne 0 ]; then
    echo ""
    echo "❌ $ACTION DIBATALKAN: 'dart analyze' gagal. Perbaiki error/warning di server terlebih dahulu."
    exit 1
  fi

  if ls "$ROOT_DIR/server/test/"*_test.dart >/dev/null 2>&1; then
    echo ""
    echo "▶ [4/4] dart test (server)..."
    (cd "$ROOT_DIR/server" && dart test)
    if [ $? -ne 0 ]; then
      echo ""
      echo "❌ $ACTION DIBATALKAN: 'dart test' gagal. Pastikan semua test server lolos terlebih dahulu."
      exit 1
    fi
  else
    echo ""
    echo "ℹ [4/4] Melewati 'dart test' (belum ada file *_test.dart di server/test/)."
  fi
fi

echo ""
echo "✅ Semua pemeriksaan analyze dan test berhasil! Melanjutkan $ACTION..."
echo ""
exit 0

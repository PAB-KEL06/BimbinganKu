#!/bin/sh
# Jalankan sekali oleh setiap anggota tim di macOS / Linux / Git Bash:
#   sh scripts/setup-hooks.sh

chmod +x .githooks/commit-msg .githooks/pre-commit .githooks/pre-push .githooks/run-checks.sh
git config core.hooksPath .githooks
git config commit.template .gitmessage

echo "✅ Git hooks (.githooks) dan template commit (.gitmessage) berhasil diaktifkan!"
echo "   - Setiap commit wajib lolos flutter/dart analyze & test (pre-commit)."
echo "   - Setiap commit wajib memiliki format & penjelasan (commit-msg)."
echo "   - Setiap push wajib lolos flutter/dart analyze & test (pre-push)."

# Jalankan sekali oleh setiap anggota tim di Windows (PowerShell):
#   .\scripts\setup-hooks.ps1

git config core.hooksPath .githooks
git config commit.template .gitmessage

Write-Host "✅ Git hooks (.githooks) dan template commit (.gitmessage) berhasil diaktifkan!" -ForegroundColor Green
Write-Host "   - Setiap commit wajib lolos flutter/dart analyze & test (pre-commit)."
Write-Host "   - Setiap commit wajib memiliki format & penjelasan (commit-msg)."
Write-Host "   - Setiap push wajib lolos flutter/dart analyze & test (pre-push)."

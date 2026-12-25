import { selaraskanAkun } from './akun.js';
import { buatApp } from './app.js';
import { bacaKonfigurasi } from './konfigurasi.js';
import { bukaPenyimpanan } from './penyimpanan.js';

// Jalur relatif: jalankan dari folder server/.
const { port, jalurDb, akun, kepalaIp } = bacaKonfigurasi(process.env);
const db = bukaPenyimpanan(jalurDb, { seed: akun ? null : 'data/seed.json', hariIni: new Date() });
if (akun) selaraskanAkun(db, akun);

buatApp(db, { log: true, kepalaIp }).listen(port, '0.0.0.0', (galat) => {
  if (galat) {
    console.error(`Server gagal berjalan di port ${port}: ${galat.message}`);
    process.exit(1);
  }
  console.log(`BimbinganKu API berjalan di http://0.0.0.0:${port}`);
});

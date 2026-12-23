import { buatApp } from './app.js';
import { bukaPenyimpanan } from './penyimpanan.js';

// Jalur relatif: jalankan dari folder server/.
const db = bukaPenyimpanan('data/bimbingan.db', { seed: 'data/seed.json', hariIni: new Date() });
const port = Number.parseInt(process.env.PORT ?? '', 10) || 8080;

buatApp(db, { log: true }).listen(port, '0.0.0.0', (galat) => {
  if (galat) {
    console.error(`Server gagal berjalan di port ${port}: ${galat.message}`);
    process.exit(1);
  }
  console.log(`BimbinganKu API berjalan di http://0.0.0.0:${port}`);
});

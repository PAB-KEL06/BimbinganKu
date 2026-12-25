import express from 'express';
import { pasangRuteLogin, wajibToken } from './autentikasi.js';
import { pasangRuteBimbingan } from './rute_bimbingan.js';
import { pasangRuteSlot } from './rute_slot.js';
import { gagal, sukses } from './respons.js';

export function buatApp(db, { log = false, sekarang = () => new Date(), kepalaIp, batasGagalIp } = {}) {
  const app = express();
  app.disable('x-powered-by');
  app.set('etag', false);
  // Express mencocokkan jalur tanpa membedakan huruf dan garis miring akhir; /API/slot tidak boleh lolos dari token.
  app.set('case sensitive routing', true);
  app.set('strict routing', true);

  if (log) {
    app.use((req, res, next) => {
      const mulai = Date.now();
      res.on('finish', () => {
        console.log(`${new Date().toISOString()} ${Date.now() - mulai}ms ${req.method} ${req.path} [${res.statusCode}]`);
      });
      next();
    });
  }
  app.use(wajibToken(db));
  app.use(express.text({ type: () => true }));

  app.get('/', (req, res) => sukses(res, { pesan: 'BimbinganKu API berjalan', versi: '0.1' }));
  pasangRuteLogin(app, db, { kepalaIp, batasGagalIp });
  pasangRuteSlot(app, db, sekarang);
  pasangRuteBimbingan(app, db, sekarang);

  app.use((req, res) => gagal(res, 404, 'Rute tidak ditemukan'));
  app.use((galat, req, res, next) => {
    if (res.headersSent) return next(galat);
    const status = galat.status >= 400 && galat.status < 500 ? galat.status : 500;
    if (status === 500) console.error(galat);
    return gagal(res, status, status === 500 ? 'Kesalahan server' : 'Isi permintaan tidak valid');
  });
  return app;
}

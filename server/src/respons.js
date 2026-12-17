// Bentuk respons di docs/kontrak.md Bagian 3.
const kirim = (res, status, isi) =>
  res.status(status).set('content-type', 'application/json; charset=utf-8').send(JSON.stringify(isi));

export const sukses = (res, data, status = 200) =>
  kirim(res, status, { data, ...(Array.isArray(data) && { total: data.length }) });

export const gagal = (res, status, pesan, detail = {}) => kirim(res, status, { error: pesan, detail });

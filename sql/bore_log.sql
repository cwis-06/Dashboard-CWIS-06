-- =====================================================================
-- BORE LOG / SOIL BORING CWIS-06 (layer baru)
-- Sumber: sheet "DOKUMEN TESTPIT & GEORADAR & BORELOG", tab BORE LOG
-- (20 November 2026). Hanya baris yang punya nomor manhole yang dimasukkan
-- (BH 01-05, 07-11, 14-16, 18-22; BH 06 diganti BH 46 sesuai laporan WA, ditambah BH 47, MH 0772A, MH 0775). BH 23 dan seterusnya belum punya manhole/lokasi;
-- tambahkan nanti lewat QGIS (cukup isi bh_no dan mh_ref, titik terisi dari manhole).
-- BH 18 dan BH 20: koordinat di sheet sama dengan titik lain (salah salin),
-- jadi diambil dari posisi manhole. BH 21, 22 tanpa koordinat: dari manhole.
-- Dijalankan setup_otomasi.bat. Aman diulang (isian yang sudah ada tidak ditimpa).
-- =====================================================================
SET search_path = sewer, public;

CREATE TABLE IF NOT EXISTS sewer.bore_log (
    bh_id        text PRIMARY KEY,                -- 'BH 01'; dibentuk otomatis dari bh_no
    bh_no        integer UNIQUE,                  -- kosong bila nomor BH belum diketahui
    zone         smallint,
    mh_ref       text,
    surface      text,
    status       text NOT NULL DEFAULT 'Direncanakan',   -- Direncanakan / Selesai
    exec_date    date,                            -- tanggal pelaksanaan
    workers      smallint,                        -- jumlah pekerja
    soil_type    text,                            -- jenis tanah hasil bore log
    depth_m      numeric(6,2),                    -- kedalaman bor
    gwl_m        numeric(6,2),                    -- muka air tanah
    doc_link     text,                            -- link dokumen bore log
    gpr_link     text,                            -- link dokumen GPR
    note         text,
    x numeric(12,3), y numeric(12,3), lon numeric(10,7), lat numeric(10,7),
    updated_at   timestamptz NOT NULL DEFAULT now(),
    geom         geometry(Point, 32749)
);
ALTER TABLE sewer.bore_log ALTER COLUMN bh_no DROP NOT NULL;
CREATE INDEX IF NOT EXISTS bore_log_gix ON sewer.bore_log USING gist (geom);
COMMENT ON TABLE sewer.bore_log IS 'Titik bore log / soil boring. Titik kosong diisi dari posisi manhole mh_ref.';

CREATE OR REPLACE FUNCTION sewer.trg_bh() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.bh_no IS NULL AND NEW.bh_id ~* '^BH ?\d+$' THEN
        NEW.bh_no := regexp_replace(NEW.bh_id, '\D', '', 'g')::integer;
    END IF;
    IF NEW.bh_no IS NOT NULL THEN
        NEW.bh_id := 'BH ' || CASE WHEN NEW.bh_no < 10 THEN '0' ELSE '' END || NEW.bh_no;
    ELSIF NEW.bh_id IS NULL AND NEW.mh_ref IS NOT NULL THEN
        NEW.bh_id := 'BH di MH ' || substring(NEW.mh_ref from '(\d{4}[A-Z]?)$');   -- nomor BH belum diketahui
    END IF;
    IF NEW.bh_id IS NULL THEN RAISE EXCEPTION 'Isi bh_no, atau mh_ref bila nomor BH belum diketahui'; END IF;
    NEW.status := COALESCE(NULLIF(trim(NEW.status), ''), 'Direncanakan');
    IF NEW.geom IS NULL AND NEW.mh_ref IS NOT NULL THEN
        SELECT m.geom INTO NEW.geom FROM sewer.manhole m
         WHERE substring(m.manhole_id from '(\d{4}[A-Z]?)$') = substring(NEW.mh_ref from '(\d{4}[A-Z]?)$')
         LIMIT 1;
    END IF;
    IF NEW.geom IS NULL THEN
        RAISE EXCEPTION '% tanpa lokasi: isi titik di peta atau mh_ref yang ada di tabel manhole', NEW.bh_id;
    END IF;
    NEW.geom := ST_Force2D(NEW.geom);
    IF NEW.zone IS NULL THEN NEW.zone := sewer.zone_of(NEW.geom); END IF;
    NEW.x   := round(ST_X(NEW.geom)::numeric, 3);
    NEW.y   := round(ST_Y(NEW.geom)::numeric, 3);
    NEW.lon := round(ST_X(ST_Transform(NEW.geom, 4326))::numeric, 7);
    NEW.lat := round(ST_Y(ST_Transform(NEW.geom, 4326))::numeric, 7);
    IF TG_OP = 'UPDATE' AND NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
    NEW.updated_at := now();
    RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_bh_derive ON sewer.bore_log;
CREATE TRIGGER trg_bh_derive BEFORE INSERT OR UPDATE ON sewer.bore_log
    FOR EACH ROW EXECUTE FUNCTION sewer.trg_bh();

INSERT INTO sewer.bore_log AS t
       (bh_no, zone, mh_ref, surface, status, exec_date, workers, doc_link, geom) VALUES
  (1, 2, 'MH_06_0752', 'Paving block', 'Selesai', DATE '2026-06-23', 4, 'https://drive.google.com/drive/folders/17Ry5QvzIwIDKFzfg6aQfVunuHOUh3ill', ST_SetSRID(ST_MakePoint(442176.399, 9231246.663), 32749)),
  (2, 2, 'MH_06_0751', 'Paving block', 'Selesai', DATE '2026-06-25', 4, 'https://drive.google.com/drive/folders/1ArK409q2tzkMdfwNtJwRxZIe1MGcEfbq', ST_SetSRID(ST_MakePoint(442220.443, 9231213.614), 32749)),
  (3, 2, 'MH_06_0747', 'Paving block', 'Selesai', DATE '2026-06-19', 4, 'https://drive.google.com/drive/folders/1tI5kmM_TW5gmyd2sXCskJHVd108ggHQa', ST_SetSRID(ST_MakePoint(442245.430, 9231198.271), 32749)),
  (4, 2, 'MH_06_0746', 'Paving block', 'Selesai', DATE '2026-06-25', 4, 'https://drive.google.com/drive/folders/1vCy4ETns4830pcaznNNwpgF0l9d4gYAE', ST_SetSRID(ST_MakePoint(442270.261, 9231183.166), 32749)),
  (5, 2, 'MH_06_0745', 'Paving block', 'Selesai', DATE '2026-06-26', 5, 'https://drive.google.com/drive/folders/167ozpRCncsabdjXsYGigFHwMdnEO5evb', ST_SetSRID(ST_MakePoint(442304.189, 9231167.401), 32749)),
  (7, 2, 'MH_06_0744', 'Paving block', 'Selesai', DATE '2026-06-27', 4, 'https://drive.google.com/drive/folders/1BIAtpsacxQTLrbM4kS1Hax_nFAcTbbES', ST_SetSRID(ST_MakePoint(442355.406, 9231159.935), 32749)),
  (8, 2, 'MH_06_0742', 'Paving block', 'Selesai', DATE '2026-06-28', 4, 'https://drive.google.com/drive/folders/1jVzHsN7bACQet6tQdEW4uQtQgco6DTEL', ST_SetSRID(ST_MakePoint(442413.351, 9231158.560), 32749)),
  (9, 2, 'MH_06_0741', 'Paving block', 'Selesai', DATE '2026-06-30', 4, 'https://drive.google.com/drive/folders/12ys704Dt-FbzWIk9JidT3NuD9Rw1fOn6', ST_SetSRID(ST_MakePoint(442461.462, 9231145.661), 32749)),
  (10, 2, 'MH_06_0740', 'Paving block', 'Selesai', DATE '2026-07-03', 4, 'https://drive.google.com/drive/folders/1B7uS3lPPZowJ7Dt0cZbWT1zGq3xLF4Rf', ST_SetSRID(ST_MakePoint(442492.295, 9231123.453), 32749)),
  (11, 2, 'MH_06_0739', 'Paving block', 'Selesai', DATE '2026-07-01', 4, 'https://drive.google.com/drive/folders/18w3c8EXe96baJHqi6i3Q-7xHq1Ifao7-', ST_SetSRID(ST_MakePoint(442542.993, 9231108.112), 32749)),
  (14, 1, 'MH_06_0158', 'Cor beton', 'Selesai', DATE '2026-07-14', 5, 'https://drive.google.com/drive/folders/1eY2zg0ttn8vTJUEY94ox5cmPFNcSFbcG', ST_SetSRID(ST_MakePoint(442619.948, 9231362.338), 32749)),
  (15, 1, 'MH_06_0159', 'Cor beton', 'Selesai', DATE '2026-08-19', 4, 'https://drive.google.com/drive/folders/1bwFKqPBe8F8wdeUIfGhWvSs3j7CuP6k-', ST_SetSRID(ST_MakePoint(442612.965, 9231313.001), 32749)),
  (16, 1, 'MH_06_0160', 'Cor beton', 'Selesai', DATE '2026-07-15', 4, 'https://drive.google.com/drive/folders/16joXnvUPN8NPzekr-P5Avrz9lj6cFDJi', ST_SetSRID(ST_MakePoint(442607.285, 9231273.143), 32749)),
  (18, 1, 'MH_06_0162', 'Cor beton', 'Selesai', DATE '2026-07-16', 3, 'https://drive.google.com/drive/folders/1P5_TwBK70fmGOrQBq5WuwLkKGqInQYml', NULL),
  (19, 1, 'MH_06_0163', 'Cor beton', 'Selesai', DATE '2026-07-18', 3, 'https://drive.google.com/drive/folders/13w3IwBMKYrxxC9Cn64pgF4IQV-RET9li', ST_SetSRID(ST_MakePoint(442585.737, 9231092.835), 32749)),
  (20, 1, 'MH_06_0189', 'Cor beton', 'Selesai', DATE '2026-07-16', 3, 'https://drive.google.com/drive/folders/18XV0doH_tK2Ymcbs1Y88noRjKSAriCPM', NULL),
  (21, 1, 'MH_06_0190', 'Cor beton', 'Selesai', DATE '2026-07-20', 5, 'https://drive.google.com/drive/folders/1sSVSAP1peF8Y8_pdD-Z1J1clINMqzajN', NULL),
  (22, 1, 'MH_06_0191', 'Cor beton', 'Direncanakan', NULL, NULL, NULL, NULL)
ON CONFLICT (bh_id) DO UPDATE SET
    status    = CASE WHEN t.status = 'Direncanakan' THEN EXCLUDED.status ELSE t.status END,
    exec_date = COALESCE(t.exec_date, EXCLUDED.exec_date),
    workers   = COALESCE(t.workers,   EXCLUDED.workers),
    surface   = COALESCE(t.surface,   EXCLUDED.surface),
    doc_link  = COALESCE(t.doc_link,  EXCLUDED.doc_link),
    mh_ref    = COALESCE(t.mh_ref,    EXCLUDED.mh_ref);

-- Tambahan dari laporan WhatsApp grup "CWIS 06 SITE KSO" (diekspor 20 November 2026).
-- Mengikuti WhatsApp: MH 0755 = BH 46 (di sheet tercatat BH 06, jadi BH 06 dihapus
-- bila masih berstatus Direncanakan). MH 0772A dan MH 0775 sudah di-borlog tetapi
-- nomor BH-nya tidak disebut, jadi ID-nya 'BH di MH 0772A' / 'BH di MH 0775';
-- isi bh_no di QGIS bila nomornya sudah diketahui.
DELETE FROM sewer.bore_log WHERE bh_no = 6 AND status = 'Direncanakan';
INSERT INTO sewer.bore_log AS t (bh_no, zone, mh_ref, status, exec_date, note) VALUES
  (46,   2,    'MH_06_0755',  'Selesai', DATE '2026-09-15', 'WA SITE KSO 15/09/2026: setting alat, pagar, uji kebisingan dan getaran BH 46 MH 0755.'),
  (47,   2,    'MH_06_0753',  'Selesai', DATE '2026-09-16', 'WA SITE KSO 16/09/2026: rambu, pagar, dan proses soil boring BH 47 MH 0753.'),
  (NULL, 2,    'MH_06_0772A', 'Selesai', DATE '2026-09-12', 'WA SITE KSO 9-11/09/2026: proses soil boring MH 0772; 12/09/2026: penandatanganan BA borelog di MH 0772A.'),
  (NULL, NULL, 'MH_06_0775',  'Selesai', DATE '2026-09-15', 'WA SITE KSO 15/09/2026: borlog on-going 10 m di MH 0775.')
ON CONFLICT (bh_id) DO UPDATE SET
    status    = CASE WHEN t.status = 'Direncanakan' THEN EXCLUDED.status ELSE t.status END,
    exec_date = COALESCE(t.exec_date, EXCLUDED.exec_date),
    mh_ref    = COALESCE(t.mh_ref,    EXCLUDED.mh_ref),
    note      = COALESCE(t.note,      EXCLUDED.note);

-- =====================================================================
-- PEMBARUAN DARI LAPORAN BORING (Field Boring Report CWIS-06, 44 laporan,
-- dan Report Borlog Zona 2 Tambahan (Update Tanggal) untuk BH 40-47), 7 Desember 2026.
-- Laporan resmi menjadi acuan: status, tanggal, kedalaman, muka air tanah,
-- manhole acuan, dan posisi titik DITIMPA dengan isi laporan.
-- Posisi: koordinat di laporan dipakai bila berada <= 10 m dari manhole acuan.
-- Bila koordinat kosong atau jelas salah salin, dipakai posisi manhole acuan.
-- Manhole yang tidak ada di peta (0159, 0161, 0192, 0194, 0211, 0235, 0237,
-- 0267, 0269, 0271, 0746) diletakkan di tengah jalur jacking antara manhole
-- sebelum dan sesudahnya.
-- =====================================================================
DELETE FROM sewer.bore_log WHERE bh_id IN ('BH di MH 0772A', 'BH di MH 0775');
DELETE FROM sewer.bore_log WHERE bh_no = 6 AND status = 'Direncanakan';
INSERT INTO sewer.bore_log AS t (bh_no, mh_ref, status, exec_date, depth_m, gwl_m, soil_type, note, geom) VALUES
  (1, 'MHJ_06_0752', 'Selesai', NULL, 20, 0.50, NULL, 'Laporan boring (Des 2026): koordinat laporan (9.3 m dari manhole MHJ_06_0752).', ST_SetSRID(ST_MakePoint(442176.399, 9231246.662), 32749)),
  (2, 'MHJ_06_0751', 'Selesai', NULL, 20, 0.50, NULL, 'Laporan boring (Des 2026): posisi manhole MHJ_06_0751. Koordinat di laporan tersalin dari titik lain, dipakai posisi manhole.', NULL),
  (3, 'MHJ_06_0747', 'Selesai', NULL, 20, 0.50, NULL, 'Laporan boring (Des 2026): koordinat laporan (0.2 m dari manhole MHJ_06_0747).', ST_SetSRID(ST_MakePoint(442245.430, 9231198.271), 32749)),
  (4, 'MHJ_06_0746', 'Selesai', NULL, 20, 0.50, NULL, 'Laporan boring (Des 2026): koordinat laporan (4.2 m dari tengah jalur jacking (MH 0746 tidak ada di peta)).', ST_SetSRID(ST_MakePoint(442270.261, 9231183.166), 32749)),
  (5, 'MHJ_06_0745', 'Selesai', NULL, 20, 0.50, NULL, 'Laporan boring (Des 2026): koordinat laporan (0.7 m dari manhole MHJ_06_0745).', ST_SetSRID(ST_MakePoint(442304.189, 9231167.401), 32749)),
  (7, 'MHJ_06_0743', 'Selesai', NULL, 20, 0.50, NULL, 'Laporan boring (Des 2026): koordinat laporan (8.3 m dari manhole MHJ_06_0743). Laporan menulis MH 0743 (sebelumnya tercatat MH 0744).', ST_SetSRID(ST_MakePoint(442355.406, 9231159.935), 32749)),
  (8, 'MHJ_06_0742', 'Selesai', DATE '2026-06-29', 20, 0.50, NULL, 'Laporan boring (Des 2026): posisi manhole MHJ_06_0742. Pelaksanaan 28-29 Juni 2026.', NULL),
  (9, 'MHJ_06_0741', 'Selesai', DATE '2026-06-30', 20, NULL, NULL, 'Laporan boring (Des 2026): posisi manhole MHJ_06_0741.', NULL),
  (10, 'MHJ_06_0740', 'Selesai', DATE '2026-07-03', 20, 0.50, NULL, 'Laporan boring (Des 2026): koordinat laporan (6.3 m dari manhole MHJ_06_0740). Pelaksanaan 1-3 Juli 2026.', ST_SetSRID(ST_MakePoint(442492.295, 9231123.453), 32749)),
  (11, 'MHJ_06_0739', 'Selesai', DATE '2026-07-01', 20, 0.50, NULL, 'Laporan boring (Des 2026): koordinat laporan (2.4 m dari manhole MHJ_06_0739). Pelaksanaan 30 Juni - 1 Juli 2026.', ST_SetSRID(ST_MakePoint(442542.993, 9231108.112), 32749)),
  (14, 'MHJ_06_0158', 'Selesai', DATE '2026-07-14', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (0.8 m dari manhole MHJ_06_0158).', ST_SetSRID(ST_MakePoint(442619.948, 9231362.338), 32749)),
  (15, 'MHJ_06_0159', 'Selesai', DATE '2026-08-19', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (5.2 m dari tengah jalur jacking (MH 0159 tidak ada di peta)).', ST_SetSRID(ST_MakePoint(442612.965, 9231313.001), 32749)),
  (16, 'MHJ_06_0160', 'Selesai', DATE '2026-07-15', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (0.2 m dari manhole MHJ_06_0160).', ST_SetSRID(ST_MakePoint(442607.285, 9231273.143), 32749)),
  (17, 'MHJ_06_0161', 'Selesai', DATE '2026-08-22', 20, 1.00, NULL, 'Laporan boring (Des 2026): posisi tengah jalur jacking (MH 0161 tidak ada di peta).', ST_SetSRID(ST_MakePoint(442600.838, 9231221.307), 32749)),
  (18, 'MHJ_06_0162', 'Selesai', DATE '2026-07-16', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (2.9 m dari manhole MHJ_06_0162).', ST_SetSRID(ST_MakePoint(442594.097, 9231166.456), 32749)),
  (19, 'MHJ_06_0163', 'Selesai', DATE '2026-07-19', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (1.5 m dari manhole MHJ_06_0163).', ST_SetSRID(ST_MakePoint(442585.737, 9231092.835), 32749)),
  (20, 'MHJ_06_0189', 'Selesai', DATE '2026-07-16', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (1.1 m dari manhole MHJ_06_0189).', ST_SetSRID(ST_MakePoint(442578.410, 9231058.068), 32749)),
  (21, 'MHJ_06_0190', 'Selesai', DATE '2026-07-20', 20, 1.00, NULL, 'Laporan boring (Des 2026): posisi manhole MHJ_06_0190.', NULL),
  (22, 'MHJ_06_0191', 'Selesai', DATE '2026-07-22', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (0.7 m dari manhole MHJ_06_0191). Pelaksanaan 21-22 Juli 2026.', ST_SetSRID(ST_MakePoint(442552.236, 9230983.375), 32749)),
  (23, 'MHJ_06_0192', 'Selesai', DATE '2026-08-24', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (0.7 m dari tengah jalur jacking (MH 0192 tidak ada di peta)).', ST_SetSRID(ST_MakePoint(442536.447, 9230929.839), 32749)),
  (24, 'MHJ_06_0193', 'Selesai', DATE '2026-07-23', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (0.7 m dari manhole MHJ_06_0193).', ST_SetSRID(ST_MakePoint(442520.456, 9230876.374), 32749)),
  (25, 'MHJ_06_0194', 'Selesai', DATE '2026-08-25', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (0.1 m dari tengah jalur jacking (MH 0194 tidak ada di peta)).', ST_SetSRID(ST_MakePoint(442502.640, 9230816.373), 32749)),
  (26, 'MHJ_06_0195', 'Selesai', DATE '2026-07-25', 20, 1.00, NULL, 'Laporan boring (Des 2026): posisi manhole MHJ_06_0195.', NULL),
  (27, 'MHJ_06_0196', 'Selesai', DATE '2026-07-07', 20, NULL, NULL, 'Laporan boring (Des 2026): posisi manhole MHJ_06_0196.', NULL),
  (28, 'MHJ_06_0211', 'Selesai', DATE '2026-08-26', 20, 1.00, NULL, 'Laporan boring (Des 2026): posisi tengah jalur jacking (MH 0211 tidak ada di peta).', ST_SetSRID(ST_MakePoint(442448.566, 9230618.714), 32749)),
  (29, 'MHJ_06_0212', 'Selesai', DATE '2026-07-09', 20, NULL, NULL, 'Laporan boring (Des 2026): posisi manhole MHJ_06_0212. Koordinat di laporan tersalin dari titik lain, dipakai posisi manhole.', NULL),
  (30, 'MHJ_06_0235', 'Selesai', DATE '2026-08-27', 20, 1.00, NULL, 'Laporan boring (Des 2026): posisi tengah jalur jacking (MH 0235 tidak ada di peta).', ST_SetSRID(ST_MakePoint(442426.807, 9230501.772), 32749)),
  (31, 'MHJ_06_0236', 'Selesai', DATE '2026-07-11', 20, 1.00, NULL, 'Laporan boring (Des 2026): posisi manhole MHJ_06_0236.', NULL),
  (32, 'MHJ_06_0237', 'Selesai', DATE '2026-08-29', 20, 1.00, NULL, 'Laporan boring (Des 2026): posisi tengah jalur jacking (MH 0237 tidak ada di peta). Koordinat di laporan tersalin dari titik lain, dipakai posisi manhole.', ST_SetSRID(ST_MakePoint(442416.330, 9230400.905), 32749)),
  (33, 'MHJ_06_0238', 'Selesai', DATE '2026-07-13', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (0.2 m dari manhole MHJ_06_0238).', ST_SetSRID(ST_MakePoint(442412.562, 9230349.853), 32749)),
  (34, 'MHJ_06_0267', 'Selesai', DATE '2026-08-30', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (2.3 m dari tengah jalur jacking (MH 0267 tidak ada di peta)).', ST_SetSRID(ST_MakePoint(442411.265, 9230302.594), 32749)),
  (35, 'MHJ_06_0268', 'Selesai', DATE '2026-07-27', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (5.7 m dari manhole MHJ_06_0268).', ST_SetSRID(ST_MakePoint(442418.704, 9230256.354), 32749)),
  (36, 'MHJ_06_0269', 'Selesai', DATE '2026-08-31', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (2.5 m dari tengah jalur jacking (MH 0269 tidak ada di peta)). Laporan menulis MH_06_0296; urutan dan koordinat menunjukkan MH 0269.', ST_SetSRID(ST_MakePoint(442424.210, 9230205.710), 32749)),
  (37, 'MHJ_06_0270', 'Selesai', DATE '2026-07-28', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (0.2 m dari manhole MHJ_06_0270).', ST_SetSRID(ST_MakePoint(442437.605, 9230157.455), 32749)),
  (38, 'MHJ_06_0271', 'Selesai', DATE '2026-09-01', 20, 1.00, NULL, 'Laporan boring (Des 2026): posisi tengah jalur jacking (MH 0271 tidak ada di peta). Koordinat di laporan tersalin dari titik lain, dipakai posisi manhole.', ST_SetSRID(ST_MakePoint(442451.734, 9230110.007), 32749)),
  (39, 'MHJ_06_0272', 'Selesai', DATE '2026-07-29', 20, 1.00, NULL, 'Laporan boring (Des 2026): koordinat laporan (0.8 m dari manhole MHJ_06_0272).', ST_SetSRID(ST_MakePoint(442465.840, 9230061.611), 32749)),
  (40, 'MHJ_06_0776', 'Selesai', DATE '2026-11-14', 20, 1.00, 'Pasir lempungan; lempung pasiran; lempung lanauan; lempung', 'Laporan boring (Des 2026): posisi manhole MHJ_06_0776. Koordinat di laporan tidak sesuai posisi manhole, dipakai posisi manhole. Tanggal mengikuti laporan update (sebelumnya September 2026).', NULL),
  (41, 'MHJ_06_0775', 'Selesai', DATE '2026-11-15', 20, 1.00, 'Pasir lempungan; lempung pasiran; lempung lanauan; pasir halus; lempung', 'Laporan boring (Des 2026): posisi manhole MHJ_06_0775. Koordinat di laporan tidak sesuai posisi manhole, dipakai posisi manhole. Tanggal mengikuti laporan update (sebelumnya September 2026).', NULL),
  (42, 'MHJ_06_0773', 'Selesai', DATE '2026-11-16', 20, 1.00, 'Pasir lempungan; lempung pasiran; pasir halus; lempung', 'Laporan boring (Des 2026): koordinat laporan (0.0 m dari manhole MHJ_06_0773). Tanggal mengikuti laporan update (sebelumnya September 2026).', ST_SetSRID(ST_MakePoint(441956.190, 9231235.020), 32749)),
  (43, 'MHJ_06_0772A', 'Selesai', DATE '2026-11-17', 20, 1.00, 'Pasir lempungan; lempung pasiran; lempung lanauan; lempung', 'Laporan boring (Des 2026): koordinat laporan (0.0 m dari manhole MHJ_06_0772A). Tanggal mengikuti laporan update (sebelumnya September 2026).', ST_SetSRID(ST_MakePoint(442006.006, 9231230.896), 32749)),
  (44, 'MHJ_06_0771', 'Selesai', DATE '2026-11-18', 20, 1.00, 'Pasir lempungan; lempung pasiran; pasir halus; lempung lanauan; lempung', 'Laporan boring (Des 2026): koordinat laporan (0.0 m dari manhole MHJ_06_0771). Tanggal mengikuti laporan update (sebelumnya September 2026).', ST_SetSRID(ST_MakePoint(442041.877, 9231234.165), 32749)),
  (45, 'MHJ_06_0770', 'Selesai', DATE '2026-11-19', 20, 1.00, 'Pasir lempungan; lempung pasiran; pasir halus; lempung', 'Laporan boring (Des 2026): koordinat laporan (0.0 m dari manhole MHJ_06_0770). Tanggal mengikuti laporan update (sebelumnya September 2026).', ST_SetSRID(ST_MakePoint(442065.848, 9231228.771), 32749)),
  (46, 'MHJ_06_0755', 'Selesai', DATE '2026-11-20', 20, 1.00, 'Pasir lempungan; lempung pasiran; pasir halus; lempung', 'Laporan boring (Des 2026): koordinat laporan (0.0 m dari manhole MHJ_06_0755). Tanggal mengikuti laporan update (sebelumnya September 2026).', ST_SetSRID(ST_MakePoint(442099.598, 9231214.076), 32749)),
  (47, 'MHJ_06_0753', 'Selesai', DATE '2026-11-21', 20, 1.00, 'Pasir lempungan; lempung pasiran; pasir halus; lempung', 'Laporan boring (Des 2026): koordinat laporan (0.0 m dari manhole MHJ_06_0753). Tanggal mengikuti laporan update (sebelumnya September 2026).', ST_SetSRID(ST_MakePoint(442117.670, 9231278.899), 32749))
ON CONFLICT (bh_id) DO UPDATE SET
    mh_ref    = EXCLUDED.mh_ref,
    status    = EXCLUDED.status,
    exec_date = COALESCE(EXCLUDED.exec_date, t.exec_date),
    depth_m   = EXCLUDED.depth_m,
    gwl_m     = COALESCE(EXCLUDED.gwl_m, t.gwl_m),
    soil_type = COALESCE(EXCLUDED.soil_type, t.soil_type),
    note      = EXCLUDED.note,
    zone      = EXCLUDED.zone,
    geom      = EXCLUDED.geom;

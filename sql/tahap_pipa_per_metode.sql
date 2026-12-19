-- Tahap pekerjaan pipa lateral per metode (Jacking dan Open Trench).
-- Aman dijalankan ulang. Dijalankan oleh tahap_pipa.bat dalam satu transaksi.
--
-- Jacking     : belum_mulai > jacking_pilot_rod > jacking_casing > jacking_pipe
-- Open Trench : belum_mulai > galian > shoring > urugan_alas > pemasangan_pipa
--               > uji_kebocoran > urugan_kembali > pengembalian_permukaan
-- Angka di kolom terakhir = progres kumulatif (%) saat tahap itu selesai. Ubah di sini bila perlu.

-- 1. Daftar tahap baru
INSERT INTO sewer.ref_stage (asset_type, method, stage_order, stage_code, stage_label, cum_weight) VALUES
  ('lateral_pipe','Jacking',     1,'jacking_pilot_rod',      'Jacking Piloting Rod',     30),
  ('lateral_pipe','Jacking',     2,'jacking_casing',         'Jacking Casing',           60),
  ('lateral_pipe','Jacking',     3,'jacking_pipe',           'Jacking Pipe',            100),
  ('lateral_pipe','Open Trench', 1,'galian',                 'Galian',                   15),
  ('lateral_pipe','Open Trench', 2,'shoring',                'Shoring (Penahan Galian)', 25),
  ('lateral_pipe','Open Trench', 3,'urugan_alas',            'Urugan Pasir Alas',        35),
  ('lateral_pipe','Open Trench', 4,'pemasangan_pipa',        'Pemasangan Pipa',          60),
  ('lateral_pipe','Open Trench', 5,'uji_kebocoran',          'Uji Kebocoran',            70),
  ('lateral_pipe','Open Trench', 6,'urugan_kembali',         'Urugan Kembali',           85),
  ('lateral_pipe','Open Trench', 7,'pengembalian_permukaan', 'Pengembalian Permukaan',  100)
ON CONFLICT (asset_type, method, stage_code)
DO UPDATE SET stage_order = EXCLUDED.stage_order, stage_label = EXCLUDED.stage_label, cum_weight = EXCLUDED.cum_weight;

-- 2. Pemeriksaan tahap: boleh tahap khusus metode pipa itu, atau tahap umum (belum_mulai)
CREATE OR REPLACE FUNCTION sewer.trg_lp() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF TG_OP = 'INSERT' AND (NEW.pipe_id IS NULL OR NEW.pipe_id LIKE 'NEW-%') THEN
        NEW.pipe_id := NEW.from_mh || '>' || NEW.to_mh;
    END IF;
    NEW.geom := ST_LineMerge(ST_Force2D(NEW.geom));
    IF NEW.length_as_to_as_m IS NULL THEN
        NEW.length_as_to_as_m := round(ST_Length(NEW.geom)::numeric, 3);
    END IF;
    IF NEW.zone IS NULL THEN
        NEW.zone := sewer.zone_of(ST_LineInterpolatePoint(NEW.geom, 0.5));
    END IF;
    IF NEW.stage_code IS NULL OR trim(NEW.stage_code) = '' THEN
        NEW.stage_code := 'belum_mulai';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM sewer.ref_stage
                    WHERE asset_type = 'lateral_pipe' AND method IN (NEW.method, 'ALL')
                      AND stage_code = NEW.stage_code) THEN
        RAISE EXCEPTION 'Tahap % tidak sah untuk pipa % (metode %). Pilihan: %',
            NEW.stage_code, NEW.pipe_id, NEW.method,
            (SELECT string_agg(stage_code, ', ' ORDER BY stage_order)
               FROM sewer.ref_stage WHERE asset_type = 'lateral_pipe' AND method IN (NEW.method, 'ALL'));
    END IF;
    RETURN NEW;
END $$;

-- 3. Log progres juga memakai tahap per metode
CREATE OR REPLACE FUNCTION sewer.apply_progress() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_method text;
BEGIN
    IF NEW.asset_type = 'manhole' THEN
        v_method := 'ALL';
    ELSE
        SELECT method INTO v_method FROM sewer.lateral_pipe WHERE pipe_id = NEW.asset_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Pipa % tidak ditemukan', NEW.asset_id;
        END IF;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM sewer.ref_stage
                    WHERE asset_type = NEW.asset_type
                      AND method IN (v_method, 'ALL')
                      AND stage_code = NEW.stage_code) THEN
        RAISE EXCEPTION 'Tahap % tidak valid untuk % (metode %)',
            NEW.stage_code, NEW.asset_type, v_method;
    END IF;

    IF NEW.asset_type = 'manhole' THEN
        UPDATE sewer.manhole
           SET stage_code  = NEW.stage_code,
               actual_date = CASE WHEN NEW.stage_code = 'selesai' THEN NEW.log_date ELSE actual_date END
         WHERE manhole_id = NEW.asset_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Manhole % tidak ditemukan', NEW.asset_id;
        END IF;
    ELSE
        UPDATE sewer.lateral_pipe
           SET stage_code  = NEW.stage_code,
               actual_date = CASE WHEN NEW.stage_code = 'selesai' THEN NEW.log_date ELSE actual_date END
         WHERE pipe_id = NEW.asset_id;
    END IF;
    RETURN NEW;
END $$;

-- 4. Pipa yang masih memakai tahap lama dipindah ke tahap baru yang setara
SELECT 'Dipindah: ' || pipe_id || ' (' || method || ') ' || stage_code || ' > ' ||
       CASE
         WHEN method = 'Jacking' THEN CASE stage_code
              WHEN 'galian_shaft' THEN 'belum_mulai' WHEN 'jacking' THEN 'jacking_casing'
              ELSE 'jacking_pipe' END
         ELSE CASE stage_code
              WHEN 'galian_shaft' THEN 'galian' WHEN 'jacking' THEN 'pemasangan_pipa'
              WHEN 'pemasangan_manhole' THEN 'urugan_kembali' ELSE 'pengembalian_permukaan' END
       END
  FROM sewer.lateral_pipe
 WHERE stage_code IN ('galian_shaft','jacking','pemasangan_manhole','pekerjaan_selesai');

UPDATE sewer.lateral_pipe SET stage_code =
       CASE
         WHEN method = 'Jacking' THEN CASE stage_code
              WHEN 'galian_shaft' THEN 'belum_mulai' WHEN 'jacking' THEN 'jacking_casing'
              ELSE 'jacking_pipe' END
         ELSE CASE stage_code
              WHEN 'galian_shaft' THEN 'galian' WHEN 'jacking' THEN 'pemasangan_pipa'
              WHEN 'pemasangan_manhole' THEN 'urugan_kembali' ELSE 'pengembalian_permukaan' END
       END
 WHERE stage_code IN ('galian_shaft','jacking','pemasangan_manhole','pekerjaan_selesai');

UPDATE sewer.progress_log l SET stage_code =
       CASE
         WHEN p.method = 'Jacking' THEN CASE l.stage_code
              WHEN 'galian_shaft' THEN 'belum_mulai' WHEN 'jacking' THEN 'jacking_casing'
              ELSE 'jacking_pipe' END
         ELSE CASE l.stage_code
              WHEN 'galian_shaft' THEN 'galian' WHEN 'jacking' THEN 'pemasangan_pipa'
              WHEN 'pemasangan_manhole' THEN 'urugan_kembali' ELSE 'pengembalian_permukaan' END
       END
  FROM sewer.lateral_pipe p
 WHERE l.asset_type = 'lateral_pipe' AND l.asset_id = p.pipe_id
   AND l.stage_code IN ('galian_shaft','jacking','pemasangan_manhole','pekerjaan_selesai');

-- 5. Tahap lama khusus pipa dihapus (tahap manhole tidak disentuh)
DELETE FROM sewer.ref_stage
 WHERE asset_type = 'lateral_pipe' AND method = 'ALL'
   AND stage_code IN ('galian_shaft','jacking','pemasangan_manhole','pekerjaan_selesai');

-- 6. Pilihan untuk dropdown QGIS (Value Relation): satu baris per metode, termasuk belum_mulai
CREATE OR REPLACE VIEW sewer.v_pilihan_tahap_pipa AS
SELECT m.method, r.stage_order, r.stage_code, r.stage_label, r.cum_weight
  FROM (VALUES ('Jacking'), ('Open Trench')) m(method)
  JOIN sewer.ref_stage r ON r.asset_type = 'lateral_pipe' AND r.method IN (m.method, 'ALL')
 ORDER BY m.method, r.stage_order;

SELECT 'Tahap ' || method || ': ' || string_agg(stage_label || ' (' || cum_weight || '%)', ' > ' ORDER BY stage_order)
  FROM sewer.v_pilihan_tahap_pipa GROUP BY method;

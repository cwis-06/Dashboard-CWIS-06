-- =====================================================================
-- Pembaruan manhole dan pipa lateral CWIS-06 dari sheet "CWIS06 for SD"
-- (1. CWIS 06 INPUT UNTUK IE PIPA.xlsx) + koordinat dari CAD revisi
-- CWIS 06 SEWER PLAN - EDITED.dxf, 14 Desember 2026.
-- Dijalankan update_mh_pipa.bat dalam SATU transaksi: gagal di mana pun,
-- tidak ada yang berubah. Aman dijalankan ulang.
-- Jalur CWIS-05 (MHJ_0273 s.d. MHJ_0312) tidak dimasukkan; hanya manhole
-- sambungannya (MH-0283 dan MHJ_05_0278) sebagai manhole paket sebelah.
-- =====================================================================

DO $$ BEGIN
  IF to_regclass('sewer.bak_manhole_20261214') IS NULL OR to_regclass('sewer.bak_lateral_pipe_20261214') IS NULL THEN
    -- Belum pernah ada update hari ini: cadangan dibuat sekarang dan dipakai sebagai titik awal.
    CREATE TABLE sewer.bak_manhole_20261214         AS TABLE sewer.manhole;
    CREATE TABLE sewer.bak_lateral_pipe_20261214    AS TABLE sewer.lateral_pipe;
    CREATE TABLE sewer.bak_collecting_pipe_20261214 AS TABLE sewer.collecting_pipe;
    CREATE TABLE sewer.bak_persil_pipe_20261214     AS TABLE sewer.persil_pipe;
  END IF;
END $$;
-- Salinan kondisi tepat sebelum skrip ini (untuk berjaga-jaga).
DROP TABLE IF EXISTS sewer.bak_manhole_sebelum_sd, sewer.bak_lateral_pipe_sebelum_sd, sewer.bak_collecting_pipe_sebelum_sd;
CREATE TABLE sewer.bak_manhole_sebelum_sd         AS TABLE sewer.manhole;
CREATE TABLE sewer.bak_lateral_pipe_sebelum_sd    AS TABLE sewer.lateral_pipe;
CREATE TABLE sewer.bak_collecting_pipe_sebelum_sd AS TABLE sewer.collecting_pipe;

-- Trigger: ujung pipa yang menempel di manhole ikut pindah, apa pun arah garisnya.
CREATE OR REPLACE FUNCTION sewer.trg_mh_follow() RETURNS trigger
    LANGUAGE plpgsql
    AS $f$
BEGIN
    UPDATE sewer.lateral_pipe SET geom = CASE
             WHEN ST_Distance(ST_StartPoint(geom), OLD.geom) <= ST_Distance(ST_EndPoint(geom), OLD.geom)
             THEN ST_SetPoint(geom, 0, NEW.geom)
             ELSE ST_SetPoint(geom, ST_NPoints(geom) - 1, NEW.geom) END
     WHERE from_mh = NEW.manhole_id OR to_mh = NEW.manhole_id;
    UPDATE sewer.collecting_pipe SET geom = ST_SetPoint(geom, 0, NEW.geom)
     WHERE from_type = 'MH' AND from_id = NEW.manhole_id;
    UPDATE sewer.collecting_pipe SET geom = ST_SetPoint(geom, ST_NPoints(geom) - 1, NEW.geom)
     WHERE to_type = 'MH' AND to_id = NEW.manhole_id;
    UPDATE sewer.persil_pipe SET geom = ST_SetPoint(geom, 0, NEW.geom)
     WHERE from_type = 'MH' AND from_id = NEW.manhole_id;
    UPDATE sewer.persil_pipe SET geom = ST_SetPoint(geom, ST_NPoints(geom) - 1, NEW.geom)
     WHERE to_type = 'MH' AND to_id = NEW.manhole_id;
    RETURN NULL;
END $f$;

-- A. Kembalikan ke kondisi sebelum update pagi ini (sheet CWIS06 yang lama).
--    Progres/tahap pekerjaan dan tanggal TIDAK ikut dikembalikan.
ALTER TABLE sewer.manhole      DISABLE TRIGGER trg_mh_follow;
ALTER TABLE sewer.lateral_pipe DISABLE TRIGGER trg_lp_follow;
DELETE FROM sewer.collecting_pipe WHERE cp_id NOT IN (SELECT cp_id FROM sewer.bak_collecting_pipe_20261214);
DELETE FROM sewer.lateral_pipe WHERE pipe_id NOT IN (SELECT pipe_id FROM sewer.bak_lateral_pipe_20261214);
INSERT INTO sewer.lateral_pipe (pipe_id, from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, zone, location_name, existing_pavement, road_width_m, length_as_to_as_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, v_full_ms, shaft, plan_date, actual_date, stage_code, geom)
SELECT pipe_id, from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, zone, location_name, existing_pavement, road_width_m, length_as_to_as_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, v_full_ms, shaft, plan_date, actual_date, stage_code, geom FROM sewer.bak_lateral_pipe_20261214 b
 WHERE b.pipe_id NOT IN (SELECT pipe_id FROM sewer.lateral_pipe);
UPDATE sewer.lateral_pipe l SET
    geom = b.geom, length_as_to_as_m = b.length_as_to_as_m, length_net_m = b.length_net_m,
    up_gl = b.up_gl, up_ie = b.up_ie, up_depth = b.up_depth, lw_gl = b.lw_gl, lw_ie = b.lw_ie, lw_depth = b.lw_depth,
    drop_m = b.drop_m, slope_pct = b.slope_pct, depth_class = b.depth_class, location_name = b.location_name,
    existing_pavement = b.existing_pavement, road_width_m = b.road_width_m, method = b.method, diameter_mm = b.diameter_mm, shaft = b.shaft
  FROM sewer.bak_lateral_pipe_20261214 b
 WHERE b.pipe_id = l.pipe_id;
DELETE FROM sewer.manhole WHERE manhole_id NOT IN (SELECT manhole_id FROM sewer.bak_manhole_20261214);
UPDATE sewer.manhole m SET geom = b.geom
  FROM sewer.bak_manhole_20261214 b WHERE b.manhole_id = m.manhole_id AND NOT ST_Equals(b.geom, m.geom);
UPDATE sewer.collecting_pipe c SET geom = b.geom
  FROM sewer.bak_collecting_pipe_20261214 b WHERE b.cp_id = c.cp_id AND NOT ST_Equals(b.geom, c.geom);
UPDATE sewer.persil_pipe c SET geom = b.geom
  FROM sewer.bak_persil_pipe_20261214 b WHERE b.pp_id = c.pp_id AND NOT ST_Equals(b.geom, c.geom);
ALTER TABLE sewer.manhole      ENABLE TRIGGER trg_mh_follow;
ALTER TABLE sewer.lateral_pipe ENABLE TRIGGER trg_lp_follow;

-- B. Posisi manhole mengikuti sheet "CWIS06 for SD" (koordinat "BARU, 4 NOV 26" didahulukan).
--    MHJ_06_0752 sengaja tidak dipindah (posisi di sheet hanya posisi bantu gambar).
UPDATE sewer.manhole SET geom = ST_SetSRID(ST_MakePoint(442568.632, 9231031.913), 32749) WHERE manhole_id = 'MHJ_06_0190';  -- geser 0.29 m
UPDATE sewer.manhole SET geom = ST_SetSRID(ST_MakePoint(442578.440, 9231059.180), 32749) WHERE manhole_id = 'MHJ_06_0189';  -- geser 0.17 m
UPDATE sewer.manhole SET geom = ST_SetSRID(ST_MakePoint(442559.905, 9230394.041), 32749) WHERE manhole_id = 'MH_06_0247';  -- geser 1.99 m
UPDATE sewer.manhole SET geom = ST_SetSRID(ST_MakePoint(442558.421, 9230276.451), 32749) WHERE manhole_id = 'MH_06_0648';  -- geser 0.28 m
UPDATE sewer.manhole SET geom = ST_SetSRID(ST_MakePoint(443238.190, 9229617.105), 32749) WHERE manhole_id = 'MH_06_0292';  -- geser 0.95 m
UPDATE sewer.manhole SET geom = ST_SetSRID(ST_MakePoint(442939.086, 9229800.933), 32749) WHERE manhole_id = 'MH_06_0310';  -- geser 23.69 m
UPDATE sewer.manhole SET geom = ST_SetSRID(ST_MakePoint(442956.466, 9229850.151), 32749) WHERE manhole_id = 'MH_06_0311';  -- geser 21.38 m
UPDATE sewer.manhole SET geom = ST_SetSRID(ST_MakePoint(443204.317, 9229457.965), 32749) WHERE manhole_id = 'MHJ_06_0288';  -- geser 3.18 m
UPDATE sewer.manhole SET geom = ST_SetSRID(ST_MakePoint(442758.538, 9229626.310), 32749) WHERE manhole_id = 'MH-0283';  -- geser 5.90 m

-- B2. Manhole baru dari CAD revisi (koordinat ujung garis pipa di CAD)
INSERT INTO sewer.manhole (manhole_id, mh_type, location_name, existing_pavement, road_width_m, diameter_mm, depth_class, ground_elev, invert_elev, depth_m, geom) VALUES ('MH_06_0292B', 'Tertiary', 'Jl. Krodjo Asri 4', 'Paving Block', 3.000, 1000, '1-1.5', 3.24000, 1.75924, 1.48076, ST_SetSRID(ST_MakePoint(443232.018, 9229578.768), 32749)) ON CONFLICT (manhole_id) DO NOTHING;
INSERT INTO sewer.manhole (manhole_id, mh_type, location_name, existing_pavement, road_width_m, diameter_mm, depth_class, ground_elev, invert_elev, depth_m, geom) VALUES ('MH_06_0292C', 'Tertiary', 'Jl. Krodjo Asri 4', 'Paving Block', 3.000, 1000, '1.5-2', 3.24000, 1.67817, 1.56183, ST_SetSRID(ST_MakePoint(443225.828, 9229550.680), 32749)) ON CONFLICT (manhole_id) DO NOTHING;
INSERT INTO sewer.manhole (manhole_id, mh_type, location_name, existing_pavement, road_width_m, diameter_mm, depth_class, ground_elev, invert_elev, depth_m, geom) VALUES ('MH_06_0292D', 'Tertiary', 'Jl. Krodjo Asri 4', 'Paving Block', 3.000, 1000, '1.5-2', 3.21900, 1.63617, 1.58283, ST_SetSRID(ST_MakePoint(443233.499, 9229542.737), 32749)) ON CONFLICT (manhole_id) DO NOTHING;
INSERT INTO sewer.manhole (manhole_id, mh_type, location_name, existing_pavement, road_width_m, diameter_mm, depth_class, ground_elev, invert_elev, depth_m, geom) VALUES ('MH_06_0292E', 'Tertiary', 'Jl. Krodjo Asri 4', 'Paving Block', 3.000, 1000, '1.5-2', 3.02400, 1.49781, 1.52619, ST_SetSRID(ST_MakePoint(443216.771, 9229490.710), 32749)) ON CONFLICT (manhole_id) DO NOTHING;
INSERT INTO sewer.manhole (manhole_id, mh_type, location_name, existing_pavement, road_width_m, diameter_mm, depth_class, ground_elev, invert_elev, depth_m, geom) VALUES ('MH_06_0630A', 'Tertiary', 'Jl. Tlogo Lilin', 'Paving Block', 3.500, 1200, '3-4', 2.48000, -0.83014, 3.31014, ST_SetSRID(ST_MakePoint(442603.108, 9229844.295), 32749)) ON CONFLICT (manhole_id) DO NOTHING;
INSERT INTO sewer.manhole (manhole_id, is_reference, location_name, geom) VALUES ('MHJ_05_0278', true, 'Jl. Wolter Monginsidi (CWIS-05)', ST_SetSRID(ST_MakePoint(442595.731, 9229835.446), 32749)) ON CONFLICT (manhole_id) DO NOTHING;
INSERT INTO sewer.manhole (manhole_id, mh_type, location_name, existing_pavement, road_width_m, diameter_mm, depth_class, ground_elev, invert_elev, depth_m, geom) VALUES ('MH_06_0617B', 'Tertiary', 'Jl. Tlogo Lilin', 'Paving Block', 3.500, 1200, '2-3', 2.18000, -0.02000, 2.20000, ST_SetSRID(ST_MakePoint(442670.975, 9230047.826), 32749)) ON CONFLICT (manhole_id) DO NOTHING;

-- C. Pipa lateral yang tidak ada lagi di sheet (semua masih Belum Mulai)
DELETE FROM sewer.lateral_pipe WHERE pipe_id = 'MH_06_0617>MH_06_0617A' AND stage_code = 'belum_mulai';
DELETE FROM sewer.lateral_pipe WHERE pipe_id = 'MH_06_0617A>MH_06_0600' AND stage_code = 'belum_mulai';
DELETE FROM sewer.lateral_pipe WHERE pipe_id = 'MH_06_0630>MH_06_0617' AND stage_code = 'belum_mulai';
DELETE FROM sewer.lateral_pipe WHERE pipe_id = 'MH_06_0292>MH_06_0292A' AND stage_code = 'belum_mulai';
DELETE FROM sewer.lateral_pipe WHERE pipe_id = 'MH_06_0311>MH_06_0310' AND stage_code = 'belum_mulai';
DELETE FROM sewer.lateral_pipe WHERE pipe_id = 'MH_06_0310>MH_06_0310A' AND stage_code = 'belum_mulai';
DELETE FROM sewer.lateral_pipe WHERE pipe_id = 'MH_06_0292A>MH_06_0291' AND stage_code = 'belum_mulai';

-- D. Pipa lateral baru / dibalik arahnya
INSERT INTO sewer.lateral_pipe (from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, location_name, existing_pavement, road_width_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, shaft, geom) VALUES ('MH_06_0617', 'MH_06_0630', 'Tertiary', 'Open Trench', 'PVC Pipe', 200, '3 - 4', 'Jl. Tlogo Lilin', 'Paving Block', 3.500, 53.500, 2.66000, -0.56328, 3.22328, 2.61000, -0.68098, 3.29098, 0.02000, 0.22000, 278.340, NULL, ST_MakeLine(ARRAY[(SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0617'), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0630')])) ON CONFLICT (pipe_id) DO NOTHING;
INSERT INTO sewer.lateral_pipe (from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, location_name, existing_pavement, road_width_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, shaft, geom) VALUES ('MH_06_0630', 'MH_06_0630A', 'Tertiary', 'Open Trench', 'PVC Pipe', 200, '3 - 4', 'Jl. Tlogo Lilin', 'Paving Block', 3.500, 49.620, 2.61000, -0.70098, 3.31098, 2.48100, -0.81014, 3.29114, 0.02000, 0.22000, 296.300, NULL, ST_MakeLine(ARRAY[(SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0630'), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0630A')])) ON CONFLICT (pipe_id) DO NOTHING;
INSERT INTO sewer.lateral_pipe (from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, location_name, existing_pavement, road_width_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, shaft, geom) VALUES ('MH_06_0630A', 'MHJ_05_0278', 'Tertiary', 'Open Trench', 'PVC Pipe', 200, '3 - 4', 'Jl. Tlogo Lilin', 'Paving Block', 3.500, 10.520, 2.48000, -0.83014, 3.31014, 2.81000, -0.85329, 3.66329, 0.02000, 0.22000, 304.360, NULL, ST_MakeLine(ARRAY[(SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0630A'), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_05_0278')])) ON CONFLICT (pipe_id) DO NOTHING;
INSERT INTO sewer.lateral_pipe (from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, location_name, existing_pavement, road_width_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, shaft, geom) VALUES ('MH_06_0617B', 'MH_06_0617A', 'Tertiary', 'Open Trench', 'PVC Pipe', 200, '2 - 3', 'Jl. Tlogo Lilin', 'Paving Block', 3.500, 46.880, 2.18000, -0.02000, 2.20000, 2.48100, -0.12314, 2.60414, 0.02000, 0.22000, 26.500, NULL, ST_MakeLine(ARRAY[(SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0617B'), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0617A')])) ON CONFLICT (pipe_id) DO NOTHING;
INSERT INTO sewer.lateral_pipe (from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, location_name, existing_pavement, road_width_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, shaft, geom) VALUES ('MH_06_0617A', 'MH_06_0617', 'Tertiary', 'Open Trench', 'PVC Pipe', 200, '2 - 3', 'Jl. Tlogo Lilin', 'Paving Block', 3.500, 60.500, 2.48100, -0.14314, 2.62414, 2.66000, -0.27624, 2.93624, 0.02000, 0.22000, 48.220, NULL, ST_MakeLine(ARRAY[(SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0617A'), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0617')])) ON CONFLICT (pipe_id) DO NOTHING;
INSERT INTO sewer.lateral_pipe (from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, location_name, existing_pavement, road_width_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, shaft, geom) VALUES ('MH_06_0292A', 'MH_06_0292', 'Tertiary', 'Open Trench', 'PVC Pipe', 200, '1 - 2', 'Jl Abdul Khamid Raya 1', 'Paving Block', 3.000, 41.200, 3.46300, 1.97300, 1.49000, 3.45000, 1.88236, 1.56764, 0.02000, 0.22000, 27.080, NULL, ST_MakeLine(ARRAY[(SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0292A'), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0292')])) ON CONFLICT (pipe_id) DO NOTHING;
INSERT INTO sewer.lateral_pipe (from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, location_name, existing_pavement, road_width_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, shaft, geom) VALUES ('MH_06_0292', 'MH_06_0292B', 'Tertiary', 'Open Trench', 'PVC Pipe', 200, '1 - 2', 'Jl Abdul Khamid Raya 1', 'Paving Block', 3.000, 37.780, 3.45000, 1.86236, 1.58764, 3.24000, 1.77924, 1.46076, 0.02000, 0.22000, 29.480, NULL, ST_MakeLine(ARRAY[(SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0292'), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0292B')])) ON CONFLICT (pipe_id) DO NOTHING;
INSERT INTO sewer.lateral_pipe (from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, location_name, existing_pavement, road_width_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, shaft, geom) VALUES ('MH_06_0292B', 'MH_06_0292C', 'Tertiary', 'Open Trench', 'PVC Pipe', 200, '1 - 2', 'Jl. Krodjo Asri 4', 'Paving Block', 3.000, 27.760, 3.24000, 1.75924, 1.48076, 3.24000, 1.69817, 1.54183, 0.02000, 0.22000, 32.280, NULL, ST_MakeLine(ARRAY[(SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0292B'), ST_SetSRID(ST_MakePoint(443231.089, 9229574.848), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0292C')])) ON CONFLICT (pipe_id) DO NOTHING;
INSERT INTO sewer.lateral_pipe (from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, location_name, existing_pavement, road_width_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, shaft, geom) VALUES ('MH_06_0292C', 'MH_06_0292D', 'Tertiary', 'Open Trench', 'PVC Pipe', 200, '1 - 2', 'Jl. Krodjo Asri 4', 'Paving Block', 3.000, 10.000, 3.24000, 1.67817, 1.56183, 3.22000, 1.65617, 1.56383, 0.02000, 0.22000, 35.680, NULL, ST_MakeLine(ARRAY[(SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0292C'), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0292D')])) ON CONFLICT (pipe_id) DO NOTHING;
INSERT INTO sewer.lateral_pipe (from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, location_name, existing_pavement, road_width_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, shaft, geom) VALUES ('MH_06_0292D', 'MH_06_0292E', 'Tertiary', 'Open Trench', 'PVC Pipe', 200, '1 - 2', 'Jl. Krodjo Asri 4', 'Paving Block', 3.000, 53.800, 3.21900, 1.63617, 1.58283, 3.02400, 1.51781, 1.50619, 0.02000, 0.22000, 40.080, NULL, ST_MakeLine(ARRAY[(SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0292D'), ST_SetSRID(ST_MakePoint(443221.417, 9229505.384), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0292E')])) ON CONFLICT (pipe_id) DO NOTHING;
INSERT INTO sewer.lateral_pipe (from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, location_name, existing_pavement, road_width_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, shaft, geom) VALUES ('MH_06_0292E', 'MHJ_06_0288', 'Tertiary', 'Open Trench', 'PVC Pipe', 200, '1 - 2', 'Jl. Krodjo Asri 4', 'Paving Block', 3.000, 35.000, 3.02400, 1.49781, 1.52619, 3.31000, 1.42081, 1.88919, 0.02000, 0.22000, 44.580, NULL, ST_MakeLine(ARRAY[(SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0292E'), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0288')])) ON CONFLICT (pipe_id) DO NOTHING;
INSERT INTO sewer.lateral_pipe (from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, location_name, existing_pavement, road_width_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, shaft, geom) VALUES ('MH_06_0310', 'MH_06_0311', 'Secondary', 'Open Trench', 'PVC Pipe', 200, '1 - 2', 'Jl. Tlogo Indah', 'Paving Block', 4.000, 51.200, 3.60000, 2.11000, 1.49000, 3.32000, 1.99736, 1.32264, 0.02000, 0.22000, 27.210, NULL, ST_MakeLine(ARRAY[(SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0310'), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0311')])) ON CONFLICT (pipe_id) DO NOTHING;
INSERT INTO sewer.lateral_pipe (from_mh, to_mh, pipe_type, method, material, diameter_mm, depth_class, location_name, existing_pavement, road_width_m, length_net_m, up_gl, up_ie, up_depth, lw_gl, lw_ie, lw_depth, drop_m, slope_pct, q_design_m3day, shaft, geom) VALUES ('MH_06_0311', 'MH_06_0622', 'Tertiary', 'Open Trench', 'PVC Pipe', 200, '1 - 2', 'Jl. Tlogo Indah', 'Paving Block', 4.000, 33.000, 3.32000, 1.97736, 1.34264, 3.22000, 1.90476, 1.31524, 0.02000, 0.22000, 50.180, NULL, ST_MakeLine(ARRAY[(SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0311'), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MH_06_0622')])) ON CONFLICT (pipe_id) DO NOTHING;

-- E. Atribut pipa lateral mengikuti sheet (hanya baris yang berbeda yang diubah)
UPDATE sewer.lateral_pipe l SET
    location_name = v.loc, existing_pavement = v.pav, road_width_m = v.w, method = v.met, diameter_mm = v.dia,
    length_net_m = v.len, up_gl = v.ugl, up_ie = v.uie, up_depth = v.udp, lw_gl = v.lgl, lw_ie = v.lie, lw_depth = v.ldp,
    drop_m = COALESCE(v.drp, l.drop_m), slope_pct = COALESCE(v.slp, l.slope_pct), shaft = v.sh,
    depth_class = CASE WHEN greatest(v.udp, v.ldp) IS NULL THEN l.depth_class
                       ELSE floor(greatest(v.udp, v.ldp))::int || ' - ' || (floor(greatest(v.udp, v.ldp))::int + 1) END
  FROM (VALUES
  ('MHJ_06_0272>MHJ_06_0270', 'Jl. Wolter Monginsidi', 'Concrete', 12.805, 'Jacking', 800, 97.600, 2.40000, -3.66000, 6.06000, 2.32000, -3.71900, 6.03900, NULL::numeric, 0.06000::numeric, 'AR'),
  ('MHJ_06_0270>MHJ_06_0268', 'Jl. Wolter Monginsidi', 'Concrete', 12.775, 'Jacking', 800, 101.700, 2.32000, -3.73900, 6.05900, 2.16000, -3.80000, 5.96000, 0.02000::numeric, 0.06000::numeric, 'DR'),
  ('MHJ_06_0268>MHJ_06_0238', 'Jl. Wolter Monginsidi', 'Concrete', 12.870, 'Jacking', 800, 90.000, 2.16000, -3.82000, 5.98000, 1.92000, -3.87400, 5.79400, 0.02000::numeric, 0.06000::numeric, 'AR'),
  ('MHJ_06_0238>MHJ_06_0236', 'Jl. Wolter Monginsidi', 'Concrete', 12.920, 'Jacking', 800, 100.200, 1.92000, -3.89400, 5.81400, 1.60000, -3.95400, 5.55400, 0.02000::numeric, 0.06000::numeric, 'DR'),
  ('MHJ_06_0236>MHJ_06_0212', 'Jl. Wolter Monginsidi', 'Concrete', 13.010, 'Jacking', 800, 99.100, 1.60000, -3.97400, 5.57400, 1.86000, -4.03300, 5.89300, 0.02000::numeric, 0.06000::numeric, 'AR'),
  ('MHJ_06_0212>MHJ_06_0196', 'Jl. Wolter Monginsidi', 'Concrete', 13.035, 'Jacking', 800, 135.400, 1.86000, -4.05300, 5.91300, 1.65000, -4.13400, 5.78400, 0.02000::numeric, 0.06000::numeric, 'DR'),
  ('MHJ_06_0196>MHJ_06_0195', 'Jl. Wolter Monginsidi', 'Concrete', 13.020, 'Jacking', 800, 71.600, 1.65000, -4.15400, 5.80400, 1.64000, -4.19700, 5.83700, 0.02000::numeric, 0.06000::numeric, 'AR'),
  ('MHJ_06_0195>MHJ_06_0193', 'Jl. Wolter Monginsidi', 'Concrete', 13.055, 'Jacking', 800, 124.400, 1.64000, -4.21700, 5.85700, 1.55000, -4.29200, 5.84200, 0.02000::numeric, 0.06000::numeric, 'DR'),
  ('MHJ_06_0193>MHJ_06_0191', 'Jl. Wolter Monginsidi', 'Concrete', 13.110, 'Jacking', 800, 109.900, 1.55000, -4.31200, 5.86200, 1.73000, -4.37800, 6.10800, 0.02000::numeric, 0.06000::numeric, 'AR'),
  ('MHJ_06_0191>MHJ_06_0190', 'Jl. Wolter Monginsidi', 'Concrete', 12.995, 'Jacking', 800, 48.700, 1.73000, -4.39800, 6.12800, 1.77000, -4.42700, 6.19700, 0.02000::numeric, 0.06000::numeric, 'DR'),
  ('MHJ_06_0190>MHJ_06_0189', 'Jl. Wolter Monginsidi', 'Concrete', 13.080, 'Jacking', 800, 27.200, 1.77000, -4.44700, 6.21700, 1.82000, -4.46300, 6.28300, 0.02000::numeric, 0.06000::numeric, 'AR'),
  ('MHJ_06_0189>MHJ_06_0163', 'Jl. Wolter Monginsidi', 'Concrete', 13.100, 'Jacking', 800, 31.500, 1.82000, -4.48300, 6.30300, 1.54000, -4.50200, 6.04200, 0.02000::numeric, 0.06000::numeric, 'DR'),
  ('MHJ_06_0163>MHJ_06_0162', 'Jl. Wolter Monginsidi', 'Concrete', 13.170, 'Jacking', 800, 76.400, 1.54000, -4.52200, 6.06200, 1.49000, -4.56800, 6.05800, 0.02000::numeric, 0.06000::numeric, 'AR'),
  ('MHJ_06_0162>MHJ_06_0160', 'Jl. Wolter Monginsidi', 'Concrete', 12.975, 'Jacking', 800, 103.000, 1.49000, -4.58800, 6.07800, 1.47000, -4.65000, 6.12000, 0.02000::numeric, 0.06000::numeric, 'DR'),
  ('MHJ_06_0160>MHJ_06_0158', 'Jl. Wolter Monginsidi', 'Concrete', 13.035, 'Jacking', 800, 88.800, 1.47000, -4.67000, 6.14000, 1.46000, -4.72300, 6.18300, 0.02000::numeric, 0.06000::numeric, 'AR'),
  ('MHJ_06_0158>MHJ_06_02_0150', 'Jl. Wolter Monginsidi', 'Concrete', 12.965, 'Jacking', 800, 37.100, 1.46000, -4.74300, 6.20300, 1.73700, -4.76500, 6.50200, 0.02000::numeric, 0.06000::numeric, 'DR'),
  ('MHJ_06_0776>MHJ_06_0775', 'Jl. Ki Wongso Kusumo', 'Paving Block', 2.390, 'Jacking', 200, 28.300, 1.36000, -1.64000, 3.00000, 1.31000, -1.70226, 3.01226, NULL::numeric, 0.22000::numeric, 'AR'),
  ('MHJ_06_0775>MHJ_06_0773', 'Jl. Ki Wongso Kusumo', 'Paving Block', 3.580, 'Jacking', 200, 27.800, 1.31000, -1.72226, 3.03226, 1.34000, -1.78342, 3.12342, 0.02000::numeric, 0.22000::numeric, 'DR'),
  ('MHJ_06_0773>MHJ_06_0772A', 'Jl. Ki Wongso Kusumo', 'Paving Block', 3.565, 'Jacking', 200, 48.800, 1.34000, -1.80342, 3.14342, 1.35000, -1.91078, 3.26078, 0.02000::numeric, 0.22000::numeric, 'AR'),
  ('MHJ_06_0772A>MHJ_06_0771', 'Jl. Ki Wongso Kusumo', 'Paving Block', 2.575, 'Jacking', 200, 34.800, 1.35000, -1.93078, 3.28078, 1.39000, -2.00734, 3.39734, 0.02000::numeric, 0.22000::numeric, 'DR'),
  ('MHJ_06_0771>MHJ_06_0770', 'Jl. Ki Wongso Kusumo', 'Paving Block', 2.295, 'Jacking', 200, 23.400, 1.39000, -2.02734, 3.41734, 1.38000, -2.07882, 3.45882, 0.02000::numeric, 0.22000::numeric, 'AR'),
  ('MHJ_06_0770>MHJ_06_0755', 'Jl. Ki Wongso Kusumo / Jl. Karangsari', 'Paving Block', 2.740, 'Jacking', 200, 35.600, 1.38000, -2.09882, 3.47882, 1.35000, -2.17714, 3.52714, 0.02000::numeric, 0.22000::numeric, 'DR'),
  ('MHJ_06_0755>MHJ_06_0753', 'Jl. Karangsari / Jl. Ki Bei Wongso', 'Paving Block', 6.735, 'Jacking', 200, 66.100, 1.35000, -2.19714, 3.54714, 1.40000, -2.34256, 3.74256, 0.02000::numeric, 0.22000::numeric, 'AR'),
  ('MHJ_06_0753>MHJ_06_0752', 'Jl. Ki Bei Wongso', 'Paving Block', 4.650, 'Jacking', 200, 54.900, 1.40000, -2.53256, 3.93256, 1.45400, -2.65334, 4.10734, 0.19000::numeric, 0.22000::numeric, 'DR'),
  ('MHJ_06_0752>MHJ_06_0751', 'Jl. Ki Bei Wongso', 'Paving Block', 3.955, 'Jacking', 200, 66.400, 1.45400, -2.67334, 4.12734, 1.44900, -2.83004, 4.27904, 0.02000::numeric, 0.23600::numeric, 'AR'),
  ('MHJ_06_0751>MHJ_06_0747', 'Jl. Ki Bei Wongso', 'Paving Block', 4.500, 'Jacking', 200, 26.400, 1.44900, -2.85004, 4.29904, 1.44100, -2.91367, 4.35467, 0.02000::numeric, 0.24100::numeric, 'DR'),
  ('MHJ_06_0747>MHJ_06_0745', 'Jl. Ki Bei Wongso', 'Paving Block', 4.010, 'Jacking', 200, 64.600, 1.44100, -2.93367, 4.37467, 1.68800, -3.08935, 4.77735, 0.02000::numeric, 0.24100::numeric, 'AR'),
  ('MHJ_06_0745>MHJ_06_0744', 'Jl. Ki Bei Wongso', 'Concrete', 3.905, 'Jacking', 200, 48.400, 1.68800, -3.10935, 4.79735, 1.70100, -3.21583, 4.91683, 0.02000::numeric, 0.22000::numeric, 'DR'),
  ('MHJ_06_0744>MHJ_06_0743', 'Jl. Ki Bei Wongso / Jl.Genuksari / Jl. Kledung 1', 'Concrete', 4.075, 'Jacking', 200, 10.000, 1.70100, -3.23583, 4.93683, 1.64900, -3.25793, 4.90693, 0.02000::numeric, 0.22100::numeric, 'AR'),
  ('MHJ_06_0743>MHJ_06_0742', 'Jl. Kledung 1', 'Paving Block', 3.660, 'Jacking', 200, 39.800, 1.64900, -3.27793, 4.92693, 1.59400, -3.36549, 4.95949, 0.02000::numeric, 0.22000::numeric, 'DR'),
  ('MHJ_06_0742>MHJ_06_0741', 'Jl. Kledung 1', 'Paving Block', 2.760, 'Jacking', 200, 50.600, 1.59400, -3.38549, 4.97949, 1.59400, -3.49681, 5.09081, 0.02000::numeric, 0.22000::numeric, 'AR'),
  ('MHJ_06_0741>MHJ_06_0740', 'Jl. Kledung 1', 'Paving Block', 3.490, 'Jacking', 200, 52.300, 1.59400, -3.51681, 5.11081, 1.61800, -3.63187, 5.24987, 0.02000::numeric, 0.22000::numeric, 'DR'),
  ('MHJ_06_0740>MHJ_06_0739', 'Jl. Kledung 1', 'Paving Block', 4.280, 'Jacking', 200, 43.400, 1.61800, -3.65187, 5.26987, 1.66700, -3.74735, 5.41435, 0.02000::numeric, 0.22000::numeric, 'AR'),
  ('MHJ_06_0739>MHJ_06_0738', 'Jl. Kledung 1', 'Paving Block', 3.090, 'Jacking', 200, 22.900, 1.66700, -3.76735, 5.43435, 1.61200, -3.81773, 5.42973, 0.02000::numeric, 0.22000::numeric, 'DR'),
  ('MHJ_06_0738>MHJ_06_0737', 'Jl. Kledung 1', 'Paving Block', 3.165, 'Jacking', 200, 12.800, 1.61200, -3.83773, 5.44973, 1.78600, -3.86589, 5.65189, 0.02000::numeric, 0.22000::numeric, 'AR'),
  ('MHJ_06_0737>MHJ_06_0163', 'Jl. Kledung 1', 'Concrete', 4.485, 'Jacking', 200, 11.900, 1.78600, -3.88589, 5.67189, 1.54000, -3.91207, 5.45207, 0.02000::numeric, 0.22000::numeric, 'DR'),
  ('MH_06_0799>MH_06_0798', 'Jl. Ki Wongso Kusumo 2A', 'Paving Block', 3.145, 'Open Trench', 200, 11.400, 1.37000, -0.12000, 1.49000, 1.37000, -0.14850, 1.51850, NULL::numeric, 0.25000::numeric, NULL),
  ('MH_06_0798>MH_06_0798A', 'Jl. Ki Wongso Kusumo 2', 'Paving Block', 3.730, 'Open Trench', 200, 26.800, 1.37000, -0.16850, 1.53850, 1.37000, -0.22746, 1.59746, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0798A>MHJ_06_0773', 'Jl. Ki Wongso Kusumo 2', 'Paving Block', 3.445, 'Open Trench', 200, 28.400, 1.37000, -0.24746, 1.61746, 1.34000, -0.30994, 1.64994, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0754>MHJ_06_0753', 'Jl. Ki Bei Wongso', 'Paving Block', 4.735, 'Open Trench', 200, 63.500, 1.29000, -0.20000, 1.49000, 1.40000, -0.33970, 1.73970, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0759>MH_06_0758', 'Jl. Kranjansari', 'Paving Block', 1.965, 'Open Trench', 200, 29.300, 1.30000, -0.19000, 1.49000, 1.32000, -0.26325, 1.58325, NULL::numeric, 0.25000::numeric, NULL),
  ('MH_06_0758>MH_06_0757', 'Jl. Kranjansari', 'Paving Block', 3.265, 'Open Trench', 200, 28.600, 1.32000, -0.28325, 1.60325, 1.34000, -0.34617, 1.68617, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0757>MH_06_0757A', 'Jl. Kranjansari', 'Paving Block', 3.100, 'Open Trench', 200, 43.000, 1.34000, -0.36617, 1.70617, 1.34000, -0.46077, 1.80077, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0757A>MH_06_0756', 'Jl. Kranjansari', 'Paving Block', 3.610, 'Open Trench', 200, 49.800, 1.34000, -0.48077, 1.82077, 1.38000, -0.59033, 1.97033, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0756>MHJ_06_0755', 'Jl. Kranjansari', 'Paving Block', 4.770, 'Open Trench', 200, 5.300, 1.38000, -0.69033, 2.07033, 1.35000, -0.70199, 2.05199, 0.10000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0760>MH_06_0757', 'Jl. Ki Bei Wongso', 'Paving Block', 3.975, 'Open Trench', 200, 38.500, 1.35000, -0.14000, 1.49000, 1.34000, -0.22470, 1.56470, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0768>MH_06_0763', 'Jl. Karangsari Regency 2A', 'Paving Block', 3.275, 'Open Trench', 200, 56.500, 1.37000, -0.12000, 1.49000, 1.43000, -0.24430, 1.67430, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0763>MH_06_0762', 'Jl. Karangsari Regency 2A', 'Paving Block', 3.235, 'Open Trench', 200, 13.600, 1.43000, -0.26430, 1.69430, 1.33000, -0.29422, 1.62422, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0767>MH_06_0765', 'Jl. Karangsari Regency 1', 'Paving Block', 2.635, 'Open Trench', 200, 37.800, 1.61000, 0.12000, 1.49000, 1.38000, 0.03684, 1.34316, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0765>MH_06_0764', 'Jl. Karangsari Regency 1', 'Paving Block', 2.885, 'Open Trench', 200, 27.400, 1.38000, 0.01684, 1.36316, 1.42000, -0.04344, 1.46344, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0764>MH_06_0763', 'Jl. Karangsari Regency 1', 'Paving Block', 2.825, 'Open Trench', 200, 7.400, 1.42000, -0.06344, 1.48344, 1.43000, -0.07972, 1.50972, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0769>MH_06_0769A', 'Jl. Karangsari Regency 1B / Jl. Karangsari Regency 1', 'Paving Block', 2.780, 'Open Trench', 200, 39.900, 1.20000, -0.29000, 1.49000, 1.21000, -0.37778, 1.58778, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0769A>MH_06_0762', 'Jl. Karangsari Regency 1', 'Paving Block', 2.890, 'Open Trench', 200, 39.800, 1.21000, -0.39778, 1.60778, 1.33000, -0.48534, 1.81534, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0762>MH_06_0761', 'Jl. Karangsari Regency 1', 'Paving Block', 3.640, 'Open Trench', 200, 18.200, 1.33000, -0.50534, 1.83534, 1.43000, -0.54538, 1.97538, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0761>MH_06_0756', 'Jl. Karangsari Regency 1', 'Paving Block', 4.510, 'Open Trench', 200, 36.200, 1.43000, -0.56538, 1.99538, 1.38000, -0.64502, 2.02502, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0749>MH_06_0748', 'Jl. Genuksari Permai', 'Paving Block', 3.435, 'Open Trench', 200, 52.700, 1.37000, -0.12000, 1.49000, 1.39000, -0.23594, 1.62594, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0833>MH_06_0750', 'Jl. Genuksari Permai Gg Buntu', 'Paving Block', 5.710, 'Open Trench', 200, 42.300, 1.38000, -0.11000, 1.49000, 1.56000, -0.20306, 1.76306, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0750>MH_06_0750A', 'Jl. Genuksari Permai Gg Buntu', 'Paving Block', 4.855, 'Open Trench', 200, 30.200, 1.56000, -0.22306, 1.78306, 1.59000, -0.28950, 1.87950, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0750A>MH_06_0748', 'Jl. Genuksari Permai Gg Buntu', 'Paving Block', 3.965, 'Open Trench', 200, 18.400, 1.59000, -0.30950, 1.89950, 1.39000, -0.34998, 1.73998, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0748>MHJ_06_0747', 'Jl. Genuksari Permai / Jl Genuksari Permai Gg Buntu', 'Paving Block', 4.290, 'Open Trench', 200, 33.800, 1.39000, -0.50594, 1.89594, 1.44100, -0.58030, 2.02130, 0.27000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0734>MH_06_0733', 'Jl. Kledung', 'Paving Block', 2.765, 'Open Trench', 200, 42.100, 1.68000, 0.19000, 1.49000, 1.67000, 0.09738, 1.57262, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0733>MH_06_0732', 'Jl. Kledung', 'Paving Block', 2.675, 'Open Trench', 200, 54.200, 1.67000, 0.07738, 1.59262, 1.73000, -0.04186, 1.77186, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0732>MH_06_0731', 'Jl. Kledung', 'Paving Block', 3.040, 'Open Trench', 200, 20.500, 1.73000, -0.16186, 1.89186, 1.68000, -0.20696, 1.88696, 0.12000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0731>MH_06_0730', 'Jl. Kledung', 'Paving Block', 2.975, 'Open Trench', 200, 46.900, 1.68000, -0.50696, 2.18696, 1.71000, -0.61014, 2.32014, 0.30000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0730>MH_06_0729', 'Jl. Kledung', 'Paving Block', 2.955, 'Open Trench', 200, 54.800, 1.71000, -0.63014, 2.34014, 2.50000, -0.75070, 3.25070, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0729>MHJ_06_0189', 'Jl. Kledung', 'Paving Block', 4.485, 'Open Trench', 200, 16.700, 2.50000, -0.77070, 3.27070, 1.82000, -0.80744, 2.62744, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0735>MH_06_0732', 'Jl. Kledung', 'Paving Block', 4.525, 'Open Trench', 200, 44.100, 1.69000, 0.20000, 1.49000, 1.73000, 0.10298, 1.62702, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0736>MH_06_0731', 'Jl. Putat Permai', 'Paving Block', 2.755, 'Open Trench', 200, 49.300, 1.22000, -0.27000, 1.49000, 1.68000, -0.37846, 2.05846, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0711>MH_06_0710', 'Jl. Putat Permai 2', 'Paving Block', 1.870, 'Open Trench', 200, 38.100, 1.31000, -0.18000, 1.49000, 1.32000, -0.26382, 1.58382, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0710>MH_06_0709', 'Jl. Putat Permai 2', 'Paving Block', 2.235, 'Open Trench', 200, 8.400, 1.32000, -0.28382, 1.60382, 1.32000, -0.30230, 1.62230, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0709>MH_06_0708', 'Jl. Putat Permai 2', 'Paving Block', 3.030, 'Open Trench', 200, 26.400, 1.32000, -0.32230, 1.64230, 1.22000, -0.38038, 1.60038, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0708>MH_06_0707', 'Jl. Putat Permai / Jl. Putat Permai 2', 'Paving Block', 5.335, 'Open Trench', 200, 27.500, 1.22000, -0.40038, 1.62038, 1.59000, -0.46088, 2.05088, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0707>MH_06_0706', 'Jl. Putat Permai', 'Paving Block', 3.905, 'Open Trench', 200, 26.000, 1.59000, -0.48088, 2.07088, 1.61000, -0.53808, 2.14808, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0706>MH_06_0705', 'Jl. Putat Permai', 'Paving Block', 3.185, 'Open Trench', 200, 46.200, 1.61000, -0.55808, 2.16808, 1.61000, -0.65972, 2.26972, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0705>MHJ_06_0191', 'Jl. Putat Permai', 'Paving Block', 5.355, 'Open Trench', 200, 49.200, 1.61000, -0.67972, 2.28972, 1.73000, -0.78796, 2.51796, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0712>MH_06_0712A', 'Jl. Putat Permai 1', 'Paving Block', 3.030, 'Open Trench', 200, 13.800, 1.26000, -0.23000, 1.49000, 1.25000, -0.26036, 1.51036, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0712A>MH_06_0705', 'Jl. Putat Permai 1', 'Paving Block', 2.985, 'Open Trench', 200, 27.100, 1.25000, -0.28036, 1.53036, 1.61000, -0.33998, 1.94998, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0805>MH_06_0804', 'Jl. Karangsari', 'Paving Block', 3.535, 'Open Trench', 200, 45.800, 1.49000, 0.00000, 1.49000, 1.50000, -0.10076, 1.60076, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0804>MH_06_0803', 'Jl. Karangsari / Jl Karangsari 2', 'Paving Block', 3.065, 'Open Trench', 200, 38.000, 1.50000, -0.22076, 1.72076, 1.34000, -0.30436, 1.64436, 0.12000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0803>MH_06_0800', 'Jl. Karangsari', 'Paving Block', 3.170, 'Open Trench', 200, 16.900, 1.34000, -0.32436, 1.66436, 1.34000, -0.36154, 1.70154, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0800>MHJ_06_0745', 'Jl. Karangsari', 'Paving Block', 4.895, 'Open Trench', 200, 65.100, 1.34000, -0.40154, 1.74154, 1.68800, -0.54476, 2.23276, 0.04000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0806>MH_06_0804', 'Jl. Karangsari 2', 'Paving Block', 3.210, 'Open Trench', 200, 45.000, 1.48000, -0.01000, 1.49000, 1.50000, -0.10900, 1.60900, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0802>MH_06_0801', 'Jl. Karangsari 3', 'Paving Block', 2.945, 'Open Trench', 200, 52.400, 1.28000, -0.21000, 1.49000, 1.33000, -0.32528, 1.65528, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0801>MH_06_0800', 'Jl. Karangsari 3 / Jl. Karangsari', 'Paving Block', 3.665, 'Open Trench', 200, 11.200, 1.33000, -0.34528, 1.67528, 1.34000, -0.36992, 1.70992, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0837>MH_06_0836', 'Jl. Genuksari', 'Paving Block', 3.995, 'Open Trench', 200, 14.800, 1.73000, 0.24000, 1.49000, 1.78000, 0.20744, 1.57256, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0836>MH_06_0835', 'Jl. Genuksari', 'Paving Block', 3.950, 'Open Trench', 200, 21.800, 1.78000, 0.18744, 1.59256, 1.80000, 0.13948, 1.66052, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0835>MH_06_0831', 'Jl. Genuksari', 'Paving Block', 3.350, 'Open Trench', 200, 35.800, 1.80000, 0.11948, 1.68052, 1.29000, 0.03893, 1.25107, 0.02000::numeric, 0.22500::numeric, NULL),
  ('MH_06_0831>MH_06_0828', 'Jl. Genuksari', 'Paving Block', 2.930, 'Open Trench', 200, 45.800, 1.29000, -0.34107, 1.63107, 1.29000, -0.44183, 1.73183, 0.38000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0828>MH_06_0822', 'Jl. Genuksari', 'Paving Block', 2.955, 'Open Trench', 200, 23.600, 1.29000, -0.46183, 1.75183, 1.31000, -0.51375, 1.82375, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0827>MH_06_0826', 'Jl. Genuksari Permai', 'Paving Block', 2.800, 'Open Trench', 200, 25.600, 1.27000, -0.22000, 1.49000, 1.30000, -0.27632, 1.57632, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0826>MH_06_0825', 'Jl. Genuksari Permai', 'Paving Block', 2.980, 'Open Trench', 200, 46.500, 1.30000, -0.35632, 1.65632, 1.32000, -0.45862, 1.77862, 0.08000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0825>MH_06_0824', 'Jl. Genuksari Permai', 'Paving Block', 3.395, 'Open Trench', 200, 34.100, 1.32000, -0.47862, 1.79862, 1.41000, -0.55569, 1.96569, 0.02000::numeric, 0.22600::numeric, NULL),
  ('MH_06_0824>MH_06_0823', 'Jl. Genuksari Permai / Jl. Permaisari', 'Paving Block', 3.235, 'Open Trench', 200, 42.900, 1.41000, -0.57569, 1.98569, 1.48000, -0.66621, 2.14621, 0.02000::numeric, 0.21100::numeric, NULL),
  ('MH_06_0823>MH_06_0822', 'Jl. Permaisari / Jl. Permaisari 2', 'Paving Block', 3.200, 'Open Trench', 200, 66.300, 1.48000, -0.68621, 2.16621, 1.31000, -0.83140, 2.14140, 0.02000::numeric, 0.21900::numeric, NULL),
  ('MH_06_0822>MH_06_0822A', 'Jl. Permaisari / Jl. Genuksari', 'Paving Block', 2.995, 'Open Trench', 200, 44.500, 1.31000, -0.85140, 2.16140, 1.37000, -0.94841, 2.31841, 0.02000::numeric, 0.21800::numeric, NULL),
  ('MH_06_0822A>MH_06_0821', 'Jl. Genuksari', 'Paving Block', 3.030, 'Open Trench', 200, 44.500, 1.37000, -0.96841, 2.33841, 1.25000, -1.06542, 2.31542, 0.02000::numeric, 0.21800::numeric, NULL),
  ('MH_06_0821>MH_06_0820', 'Jl. Genuksari / Jl. Genuksari Gg 1', 'Paving Block', 3.985, 'Open Trench', 200, 30.700, 1.25000, -1.08542, 2.33542, 1.54000, -1.15665, 2.69665, 0.02000::numeric, 0.23200::numeric, NULL),
  ('MH_06_0820>MH_06_0819', 'Jl. Genuksari Gg 1', 'Paving Block', 2.505, 'Open Trench', 200, 36.000, 1.54000, -1.17665, 2.71665, 1.48000, -1.25585, 2.73585, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0819>MH_06_0817', 'Jl. Genuksari Gg 1 / Jl. Krajansari 2', 'Paving Block', 3.115, 'Open Trench', 200, 34.400, 1.48000, -1.27585, 2.75585, 1.41000, -1.35153, 2.76153, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0817>MH_06_0811', 'Jl. Krajansari 2', 'Paving Block', 3.130, 'Open Trench', 200, 58.100, 1.41000, -1.37153, 2.78153, 1.11000, -1.49935, 2.60935, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0811>MH_06_0810', 'Jl. Krajansari 2 / Jl. Krajansari', 'Paving Block', 3.490, 'Open Trench', 200, 31.700, 1.11000, -1.51935, 2.62935, 0.97000, -1.58909, 2.55909, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0810>MH_06_0810A', 'Jl. Krajansari / Jl. Krajansari 1', 'Paving Block', 3.100, 'Open Trench', 200, 40.800, 0.97000, -1.60909, 2.57909, 0.98000, -1.69885, 2.67885, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0810A>MHJ_06_0160', 'Jl. Krajansari', 'Paving Block', 4.320, 'Open Trench', 200, 40.700, 0.98000, -1.71885, 2.69885, 1.47000, -1.80839, 3.27839, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0840>MH_06_0839', 'Jl. Genuksari', 'Paving Block', 3.400, 'Open Trench', 200, 53.600, 1.48000, -0.01000, 1.49000, 1.45000, -0.12792, 1.57792, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0839>MH_06_0838', 'Jl. Genuksari', 'Paving Block', 3.675, 'Open Trench', 200, 28.900, 1.45000, -0.14792, 1.59792, 1.24000, -0.21150, 1.45150, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0838>MH_06_0821', 'Jl. Genuksari', 'Paving Block', 3.235, 'Open Trench', 200, 14.700, 1.24000, -0.43150, 1.67150, 1.25000, -0.46384, 1.71384, 0.22000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0841>MH_06_0838', 'Jl. Permaisari Utara', 'Paving Block', 4.965, 'Open Trench', 200, 64.900, 1.26000, -0.25000, 1.51000, 1.24000, -0.39278, 1.63278, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0818>MH_06_0818A', 'Jl. Genuksari Gg 2', 'Paving Block', 3.100, 'Open Trench', 200, 29.800, 1.39000, -0.10000, 1.49000, 1.39000, -0.16556, 1.55556, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0818A>MH_06_0817', 'Jl. Genuksari Gg 2', 'Paving Block', 4.175, 'Open Trench', 200, 29.500, 1.39000, -0.18556, 1.57556, 1.41000, -0.25046, 1.66046, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0823A>MH_06_0823', 'Jl. Permaisari 2', 'Paving Block', 3.000, 'Open Trench', 200, 38.000, 1.48000, -0.01000, 1.49000, 1.48000, -0.09360, 1.57360, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0832>MH_06_0832A', 'Jl. Permaisari Selatan', 'Paving Block', 2.980, 'Open Trench', 200, 20.800, 1.30000, -0.19000, 1.49000, 1.31000, -0.23576, 1.54576, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0832A>MH_06_0831', 'Jl. Permaisari Selatan', 'Paving Block', 2.610, 'Open Trench', 200, 25.700, 1.31000, -0.25576, 1.56576, 1.29000, -0.31230, 1.60230, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0829>MH_06_0828', 'Jl. Krajansari', 'Paving Block', 3.720, 'Open Trench', 200, 48.200, 1.39000, -0.10000, 1.49000, 1.29000, -0.20604, 1.49604, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0812>MH_06_0811', 'Jl. Krajansari', 'Paving Block', 4.115, 'Open Trench', 200, 8.000, 1.19000, -0.30000, 1.49000, 1.11000, -0.31760, 1.42760, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0843>MH_06_0810', 'Jl. Krajansari 1', 'Paving Block', 1.920, 'Open Trench', 200, 59.400, 0.98000, -0.51000, 1.49000, 0.97000, -0.64068, 1.61068, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0155>MH_06_0153', 'Jl. Genuksari Gg 1', 'Paving Block', 5.095, 'Open Trench', 200, 20.100, 1.46000, -0.03000, 1.49000, 1.28000, -0.08025, 1.36025, 0.02000::numeric, 0.25000::numeric, NULL),
  ('MH_06_0153>MH_06_0152', 'Jl. Genuksari Gg 1', 'Paving Block', 7.790, 'Open Trench', 200, 50.100, 1.28000, -0.10025, 1.38025, 1.89000, -0.21047, 2.10047, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0152>MH_06_0151', 'Jl. Genuksari Gg 1 / Jl Genuksari / Jl. Pasar Genuk', 'Concrete', 6.575, 'Open Trench', 200, 22.900, 1.89000, -0.23047, 2.12047, 1.33000, -0.28085, 1.61085, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0151>MH_06_0151A', 'Jl. Pasar Genuk', 'Concrete', 5.155, 'Open Trench', 200, 38.600, 1.33000, -0.30085, 1.63085, 1.30000, -0.38577, 1.68577, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0151A>MHJ_06_02_0150', 'Jl. Pasar Genuk', 'Concrete', 5.770, 'Open Trench', 200, 13.000, 1.30000, -0.40577, 1.70577, 1.54000, -0.43437, 1.97437, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0157>MH_06_0156', 'Jl. Pasar Genuk', 'Concrete', 6.955, 'Open Trench', 200, 49.900, 1.60000, 0.11000, 1.49000, 1.57000, 0.00022, 1.56978, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0156>MH_06_0152', 'Jl. Pasar Genuk', 'Concrete', 7.010, 'Open Trench', 200, 53.200, 1.57000, -0.01978, 1.58978, 1.89000, -0.13682, 2.02682, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0699>MH_06_0698', 'Jl. Bitaran 4 / Jl Bitaran 4 Gg 4 / Jl. Bitaran 4 Gg 5', 'Paving Block', 3.850, 'Open Trench', 200, 46.000, 3.15000, 1.66000, 1.49000, 3.16000, 1.55880, 1.60120, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0698>MH_06_0698A', 'Jl. Bitaran 4 Gg 2 / Jl. Bitaran 4 Gg 3 / Jl. Bitaran 4', 'Paving Block', 3.355, 'Open Trench', 200, 42.800, 3.16000, 1.53880, 1.62120, 3.15000, 1.44464, 1.70536, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0698A>MH_06_0697', 'Jl. Bitaran 4 / Jl. Bitaran 3 / Jl. Bitaran Sawah Asri', 'Paving Block', 5.545, 'Open Trench', 200, 53.100, 3.15000, 1.42464, 1.72536, 2.09000, 1.30782, 0.78218, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0697>MH_06_0696', 'Jl. Bitaran 3', 'Paving Block', 4.365, 'Open Trench', 200, 60.300, 2.09000, 0.37080, 1.71920, 1.99000, 0.23814, 1.75186, 0.93702::numeric, 0.22000::numeric, NULL),
  ('MH_06_0696>MH_06_0695', 'Jl. Bitaran 3', 'Paving Block', 4.095, 'Open Trench', 200, 55.000, 1.99000, 0.21814, 1.77186, 1.86000, 0.09714, 1.76286, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0695>MH_06_0694', 'Jl. Bitaran 3 / Jl. Bitaran 5', 'Paving Block', 3.630, 'Open Trench', 200, 5.000, 1.86000, 0.04850, 1.81150, 1.84000, 0.03750, 1.80250, 0.04864::numeric, 0.22000::numeric, NULL),
  ('MH_06_0694>MH_06_0693', 'Jl. Sentono / Jl. Bitaran 1', 'Concrete', 3.540, 'Open Trench', 200, 36.900, 1.84000, 0.01750, 1.82250, 1.73000, -0.06368, 1.79368, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0693>MH_06_0692', 'Jl. Sentono', 'Concrete', 3.495, 'Open Trench', 200, 24.000, 1.73000, -0.08368, 1.81368, 1.71000, -0.13648, 1.84648, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0692>MH_06_0688', 'Jl. Sentono / Jl. Bitaran 5', 'Concrete', 3.550, 'Open Trench', 200, 39.600, 1.71000, -0.15648, 1.86648, 1.65000, -0.24360, 1.89360, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0688>MH_06_0687', 'Jl. Sentono / Jl. Bitaran 4', 'Concrete', 3.570, 'Open Trench', 200, 48.100, 1.65000, -0.26360, 1.91360, 1.69000, -0.36942, 2.05942, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0687>MH_06_0686', 'Jl. Sentono / Jl. Bitaran 3', 'Concrete', 3.545, 'Open Trench', 200, 59.000, 1.69000, -0.38942, 2.07942, 1.60000, -0.51922, 2.11922, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0686>MHJ_06_0193', 'Jl. Sentono / Jl. Sentono 1', 'Concrete', 4.820, 'Open Trench', 200, 50.300, 1.60000, -0.53922, 2.13922, 1.55000, -0.64988, 2.19988, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0701>MH_06_0701A', 'Jl. Bitaran Sawah Asri Gg 1', 'Paving Block', 2.525, 'Open Trench', 200, 7.500, 2.13000, 0.64000, 1.49000, 2.13000, 0.62350, 1.50650, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0701A>MH_06_0701B', 'Jl. Bitaran Sawah Asri Gg 1', 'Paving Block', 2.440, 'Open Trench', 200, 2.900, 2.13000, 0.60350, 1.52650, 2.13000, 0.59712, 1.53288, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0701B>MH_06_0700', 'Jl. Bitaran Sawah Asri Gg 1', 'Paving Block', 2.490, 'Open Trench', 200, 36.000, 2.13000, 0.57712, 1.55288, 2.10000, 0.49792, 1.60208, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0700>MH_06_0697', 'Jl. Bitaran Sawah Asri Gg 1 / Jl. Bitaran Sawah Asri', 'Paving Block', 3.495, 'Open Trench', 200, 39.600, 2.10000, 0.47792, 1.62208, 2.09000, 0.39080, 1.69920, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0702>MH_06_0695', 'Jl. Bitaran 5', 'Paving Block', 4.825, 'Open Trench', 200, 36.600, 1.65000, 0.16000, 1.49000, 1.86000, 0.06850, 1.79150, NULL::numeric, 0.25000::numeric, NULL),
  ('MH_06_0720A>MH_06_0720', 'Jl. Bitaran 1', 'Paving Block', 3.540, 'Open Trench', 200, 24.000, 1.65000, 0.16000, 1.49000, 1.65000, 0.10720, 1.54280, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0724>MH_06_0724A', 'Jl. Sentono 5', 'Paving Block', 1.860, 'Open Trench', 200, 16.700, 1.68000, 0.19000, 1.49000, 1.68000, 0.15326, 1.52674, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0724A>MH_06_0692', 'Jl. Sentono 5', 'Paving Block', 2.395, 'Open Trench', 200, 16.600, 1.68000, 0.13326, 1.54674, 1.71000, 0.09674, 1.61326, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0704>MH_06_0687', 'Jl. Sentono 3', 'Paving Block', 3.885, 'Open Trench', 200, 47.700, 1.69000, 0.20000, 1.49000, 1.69000, 0.09506, 1.59494, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0723>MH_06_0722', 'Jl. Bitaran 2', 'Paving Block', 2.835, 'Open Trench', 200, 58.100, 1.67000, 0.18000, 1.49000, 1.66000, 0.05218, 1.60782, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0722>MH_06_0721', 'Jl. Bitaran 2', 'Paving Block', 2.615, 'Open Trench', 200, 43.200, 1.66000, 0.03218, 1.62782, 1.66000, -0.06286, 1.72286, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0721>MH_06_0720', 'Jl. Bitaran 2 / Jl. Bitaran 1', 'Paving Block', 4.360, 'Open Trench', 200, 51.100, 1.66000, -0.08286, 1.74286, 1.65000, -0.19528, 1.84528, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0720>MH_06_0719', 'Jl. Bitaran 1', 'Paving Block', 4.080, 'Open Trench', 200, 15.100, 1.65000, -0.21528, 1.86528, 1.67000, -0.24850, 1.91850, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0719>MH_06_0718', 'Jl. Bitaran 1', 'Paving Block', 4.010, 'Open Trench', 200, 23.500, 1.67000, -0.26850, 1.93850, 1.67000, -0.32020, 1.99020, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0718>MH_06_0717', 'Jl. Bitaran 1', 'Paving Block', 3.700, 'Open Trench', 200, 31.600, 1.67000, -0.45020, 2.12020, 1.67000, -0.51972, 2.18972, 0.13000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0717>MH_06_0716', 'Jl. Bitaran 1 / Jl. Sentono 5', 'Paving Block', 4.160, 'Open Trench', 200, 32.100, 1.67000, -0.53972, 2.20972, 1.66000, -0.61034, 2.27034, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0716>MH_06_0715', 'Jl. Bitaran 1', 'Paving Block', 5.680, 'Open Trench', 200, 46.400, 1.66000, -0.63034, 2.29034, 1.61000, -0.73242, 2.34242, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0715>MH_06_0714', 'Jl. Bitaran 1 / Jl. Bitaran', 'Paving Block', 4.435, 'Open Trench', 200, 31.700, 1.61000, -0.75242, 2.36242, 1.62000, -0.82216, 2.44216, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0714>MH_06_0713', 'Jl. Bitaran', 'Paving Block', 4.055, 'Open Trench', 200, 42.100, 1.62000, -0.84216, 2.46216, 1.62000, -0.93478, 2.55478, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0713>MHJ_06_0190', 'Jl. Bitaran', 'Concrete', 4.650, 'Open Trench', 200, 56.900, 1.62000, -0.95478, 2.57478, 1.77000, -1.07996, 2.84996, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0728>MH_06_0727', 'Jl. Bitaran', 'Paving Block', 3.790, 'Open Trench', 200, 14.800, 1.62000, 0.13000, 1.49000, 1.62000, 0.09744, 1.52256, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0727>MH_06_0726', 'Jl. Bitaran', 'Paving Block', 3.510, 'Open Trench', 200, 37.200, 1.62000, 0.07744, 1.54256, 1.61000, -0.00440, 1.61440, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0726>MH_06_0725', 'Jl. Bitaran', 'Paving Block', 3.130, 'Open Trench', 200, 13.800, 1.61000, -0.02440, 1.63440, 1.61000, -0.05476, 1.66476, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0725>MH_06_0715', 'Jl. Bitaran', 'Paving Block', 3.115, 'Open Trench', 200, 20.800, 1.61000, -0.07476, 1.68476, 1.61000, -0.12052, 1.73052, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0178>MH_06_0178A', 'Jl. Ratan Cilik 2', 'Concrete', 3.960, 'Open Trench', 200, 39.600, 1.78000, 0.29000, 1.49000, 1.78000, 0.20288, 1.57712, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0178A>MH_06_0177', 'Jl. Ratan Cilik 2', 'Concrete', 3.975, 'Open Trench', 200, 40.200, 1.78000, 0.18288, 1.59712, 1.78000, 0.09444, 1.68556, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0177>MH_06_0176', 'Jl. Ratan Cilik 2 / Jl. Ratan Cilik 2A', 'Concrete', 4.015, 'Open Trench', 200, 15.600, 1.78000, -0.00682, 1.78682, 1.66000, -0.04114, 1.70114, 0.10126::numeric, 0.22000::numeric, NULL),
  ('MH_06_0176>MH_06_0176A', 'Jl. Ratan Cilik 2 / Jl. Ratan Cilik 1C', 'Concrete', 3.520, 'Open Trench', 200, 29.100, 1.66000, -0.69866, 2.35866, 1.66400, -0.76268, 2.42668, 0.65752::numeric, 0.22000::numeric, NULL),
  ('MH_06_0176A>MH_06_0187', 'Jl. Ratan Cilik 2', 'Concrete', 3.540, 'Open Trench', 200, 36.900, 1.66400, -0.78268, 2.44668, 1.91000, -0.86386, 2.77386, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0187>MH_06_0186', 'Jl. Ratan Cilik 2 / Jl. Ratan Cilik 2C', 'Concrete', 3.535, 'Open Trench', 200, 28.600, 1.91000, -0.88386, 2.79386, 1.91000, -0.94678, 2.85678, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0186>MH_06_0185', 'Jl. Ratan Cilik 2', 'Concrete', 3.550, 'Open Trench', 200, 9.300, 1.91000, -0.96678, 2.87678, 2.08000, -0.98724, 3.06724, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0185>MH_06_0184', 'Jl. Ratan Cilik 2', 'Concrete', 4.625, 'Open Trench', 200, 32.200, 2.08000, -1.00724, 3.08724, 1.96000, -1.07808, 3.03808, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0184>MH_06_0184A', 'Jl. Ratan Cilik 2 / Jl. Bitaran Utara', 'Concrete', 3.810, 'Open Trench', 200, 38.200, 1.96000, -1.09808, 3.05808, 1.96200, -1.18212, 3.14412, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0184A>MH_06_0168', 'Jl. Bitaran Utara', 'Paving Block', 3.590, 'Open Trench', 200, 35.000, 1.96200, -1.20212, 3.16412, 1.84000, -1.27912, 3.11912, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0168>MH_06_0167', 'Jl. Bitaran Utara', 'Paving Block', 3.710, 'Open Trench', 200, 42.200, 1.84000, -1.29912, 3.13912, 1.65000, -1.39196, 3.04196, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0167>MH_06_0166', 'Jl. Bitaran Utara', 'Paving Block', 4.135, 'Open Trench', 200, 12.800, 1.65000, -1.41196, 3.06196, 1.70000, -1.44652, 3.14652, 0.02000::numeric, 0.27000::numeric, NULL),
  ('MH_06_0166>MH_06_0165', 'Jl. Bitaran Utara', 'Paving Block', 5.580, 'Open Trench', 200, 23.800, 1.70000, -1.46652, 3.16652, 1.71000, -1.53078, 3.24078, 0.02000::numeric, 0.27000::numeric, NULL),
  ('MH_06_0165>MH_06_0164', 'Jl. Bitaran Utara', 'Paving Block', 5.725, 'Open Trench', 200, 14.100, 1.71000, -1.55078, 3.26078, 1.51000, -1.58885, 3.09885, 0.02000::numeric, 0.27000::numeric, NULL),
  ('MH_06_0164>MHJ_06_0163', 'Jl. Bitaran Utara', 'Concrete', 5.515, 'Open Trench', 200, 59.300, 1.51000, -1.60885, 3.11885, 1.54000, -1.76896, 3.30896, 0.02000::numeric, 0.27000::numeric, NULL),
  ('MH_06_0188>MH_06_0184', 'Jl. Bitaran Utara 4', 'Concrete', 4.760, 'Open Trench', 200, 50.800, 1.83000, 0.34000, 1.49000, 1.96000, 0.22824, 1.73176, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0180>MH_06_0179', 'Jl. Ratan Cilik 2A', 'Paving Block', 3.380, 'Open Trench', 200, 49.300, 1.75000, 0.26000, 1.49000, 1.77000, 0.15154, 1.61846, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0179>MH_06_0177', 'Jl. Ratan Cilik 2A', 'Paving Block', 3.870, 'Open Trench', 200, 53.800, 1.77000, 0.13154, 1.63846, 1.78000, 0.01318, 1.76682, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0181>MH_06_0181A', 'Jl. Ratan Cilik 1', 'Paving Block', 3.220, 'Open Trench', 200, 46.600, 1.66000, 0.17000, 1.49000, 1.66000, 0.06748, 1.59252, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0181A>MH_06_0174', 'Jl. Ratan Cilik 1', 'Paving Block', 3.475, 'Open Trench', 200, 46.800, 1.66000, 0.04748, 1.61252, 1.67000, -0.05548, 1.72548, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0183>MH_06_0182', 'Jl. Langgar Deprok 2', 'Paving Block', 2.870, 'Open Trench', 200, 54.000, 1.42000, -0.07000, 1.49000, 1.75000, -0.18880, 1.93880, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0182>MH_06_0173', 'Jl. Langgar Deprok 2', 'Paving Block', 5.545, 'Open Trench', 200, 54.200, 1.75000, -0.20880, 1.95880, 1.79000, -0.32804, 2.11804, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0173>MH_06_0174', 'Jl. Langgar Deprok 2 / Jl. Ratan Cilik 1', 'Paving Block', 3.370, 'Open Trench', 200, 16.300, 1.79000, -0.34804, 2.13804, 1.67000, -0.38390, 2.05390, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0174>MH_06_0175', 'Jl. Ratan Cilik 1 / Jl. Ratan Cilik 1C', 'Paving Block', 4.850, 'Open Trench', 200, 55.000, 1.67000, -0.40390, 2.07390, 1.59000, -0.52490, 2.11490, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0175>MH_06_0176', 'Jl. Ratan Cilik 1C', 'Paving Block', 5.430, 'Open Trench', 200, 60.800, 1.59000, -0.54490, 2.13490, 1.66000, -0.67866, 2.33866, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0170>MH_06_0171', 'Jl. Ratan Cilik 1E', 'Paving Block', 3.285, 'Open Trench', 200, 49.400, 1.82000, 0.33000, 1.49000, 1.81000, 0.22132, 1.58868, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0171>MH_06_0172', 'Jl. Ratan Cilik 1E', 'Paving Block', 3.350, 'Open Trench', 200, 12.200, 1.81000, 0.20132, 1.60868, 1.82000, 0.17448, 1.64552, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0172>MH_06_0173', 'Jl. Ratan Cilik 1F / Jl. Ratan Cilik 1E', 'Paving Block', 3.090, 'Open Trench', 200, 32.300, 1.82000, 0.15448, 1.66552, 1.79000, 0.08342, 1.70658, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0169>MH_06_0168', 'Jl. Bitaran Utara 2', 'Paving Block', 3.565, 'Open Trench', 200, 29.500, 1.68000, 0.19000, 1.49000, 1.84000, 0.12510, 1.71490, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0144A>MH_06_0144', 'Jl. Ratan Cilik 3', 'Concrete', 2.470, 'Open Trench', 200, 41.000, 1.78000, 0.29000, 1.49000, 1.78000, 0.19980, 1.58020, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0144>MH_06_0145', 'Jl. Ratan Cilik 3', 'Concrete', 3.460, 'Open Trench', 200, 68.600, 1.78000, 0.17980, 1.60020, 1.77000, 0.02888, 1.74112, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0145>MH_06_0146', 'Jl. Ratan Cilik 3 / Jl. Ratan Cilik 3A', 'Paving Block', 4.075, 'Open Trench', 200, 23.900, 1.77000, 0.00888, 1.76112, 1.77000, -0.04370, 1.81370, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0146>MH_06_0147', 'Jl. Ratan Cilik 2A / Jl. Ratan Cilik 2B / Jl. Ratan Cilik 3A', 'Paving Block', 4.625, 'Open Trench', 200, 60.000, 1.77000, -0.06370, 1.83370, 1.77000, -0.19570, 1.96570, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0147>MH_06_0147A', 'Jl. Ratan Cilik 2A', 'Paving Block', 3.375, 'Open Trench', 200, 51.600, 1.77000, -0.21570, 1.98570, 1.77500, -0.32922, 2.10422, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0147A>MH_06_0187', 'Jl. Ratan Cilik 3B - Jl. Ratan Cilik 2C', 'Paving Block', 2.800, 'Open Trench', 200, 53.800, 1.77500, -0.34922, 2.12422, 1.91000, -0.46758, 2.37758, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0662>MH_06_0662A', 'Jl. Bitaran 5 Gg 3', 'Paving Block', 3.865, 'Open Trench', 200, 18.900, 3.10000, 1.61000, 1.49000, 3.13000, 1.56842, 1.56158, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0662A>MH_06_0661', 'Jl. Bitaran 5 Gg 3', 'Paving Block', 3.580, 'Open Trench', 200, 18.200, 3.13000, 1.54842, 1.58158, 3.32000, 1.50838, 1.81162, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0661>MH_06_0660', 'Jl. Bitaran 5 Gg 3', 'Paving Block', 3.300, 'Open Trench', 200, 43.400, 3.32000, 1.48838, 1.83162, 3.41000, 1.39290, 2.01710, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0660>MH_06_0659', 'Jl. Bitaran 5 Gg 3 / Jl. Bitaran 5', 'Paving Block', 3.025, 'Open Trench', 200, 30.500, 3.41000, 0.05202, 3.35798, 2.04000, -0.01508, 2.05508, 1.34088::numeric, 0.22000::numeric, NULL),
  ('MH_06_0659>MH_06_0658', 'Jl. Bitaran 5', 'Paving Block', 3.020, 'Open Trench', 200, 26.000, 2.04000, -0.03508, 2.07508, 1.98000, -0.09228, 2.07228, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0658>MH_06_0657', 'Jl. Bitaran 5 / Jl. Tanggul Angin 1', 'Paving Block', 3.250, 'Open Trench', 200, 13.800, 1.98000, -0.11228, 2.09228, 1.72000, -0.14264, 1.86264, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0657>MH_06_0656', 'Jl. Tanggul Angin 1', 'Paving Block', 3.540, 'Open Trench', 200, 26.400, 1.72000, -0.16264, 1.88264, 1.72000, -0.22072, 1.94072, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0656>MH_06_0655', 'Jl. Tanggul Angin 1', 'Paving Block', 4.080, 'Open Trench', 200, 20.800, 1.72000, -0.24072, 1.96072, 1.71000, -0.28648, 1.99648, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0655>MH_06_0653', 'Jl. Tanggul Angin 1', 'Paving Block', 3.995, 'Open Trench', 200, 32.000, 1.71000, -0.30648, 2.01648, 1.67000, -0.37688, 2.04688, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0653>MH_06_0652', 'Jl. Tanggul Angin 1', 'Paving Block', 3.230, 'Open Trench', 200, 22.800, 1.67000, -0.39688, 2.06688, 1.65000, -0.44704, 2.09704, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0652>MH_06_0651', 'Jl. Tanggul Angin 1', 'Paving Block', 4.005, 'Open Trench', 200, 7.600, 1.65000, -0.46704, 2.11704, 1.56000, -0.48376, 2.04376, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0651>MH_06_0650', 'Jl. Tanggul Angin 1', 'Paving Block', 4.670, 'Open Trench', 200, 13.300, 1.56000, -0.50376, 2.06376, 1.74000, -0.54100, 2.28100, 0.02000::numeric, 0.28000::numeric, NULL),
  ('MH_06_0650>MH_06_0649', 'Jl. Tanggul Angin 1', 'Concrete', 3.910, 'Open Trench', 200, 42.800, 1.74000, -0.92996, 2.66996, 1.58000, -1.04980, 2.62980, 0.38896::numeric, 0.28000::numeric, NULL),
  ('MH_06_0649>MHJ_06_0195', 'Jl. Tanggul Angin 1', 'Concrete', 5.265, 'Open Trench', 200, 55.600, 1.58000, -1.06980, 2.64980, 1.64000, -1.22548, 2.86548, 0.02000::numeric, 0.28000::numeric, NULL),
  ('MH_06_0652A>MH_06_0652', 'Jl. Robbi Rodliya', 'Paving Block', 3.350, 'Open Trench', 200, 35.000, 1.63000, 0.14000, 1.49000, 1.65000, 0.06300, 1.58700, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0664>MH_06_0663', 'Jl. Bitaran 5 Gg 2', 'Paving Block', 3.965, 'Open Trench', 200, 42.000, 1.76000, 0.27000, 1.49000, 1.79000, 0.17760, 1.61240, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0663>MH_06_0660', 'Jl. Bitaran 5 Gg 2 / Jl. Bitaran 5', 'Paving Block', 4.240, 'Open Trench', 200, 38.900, 1.79000, 0.15760, 1.63240, 3.41000, 0.07202, 3.33798, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0666>MH_06_0665', 'Jl. Bitaran 5 Gg 1A', 'Paving Block', 2.560, 'Open Trench', 200, 24.400, 1.88000, 0.39000, 1.49000, 1.96000, 0.33632, 1.62368, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0665>MH_06_0659', 'Jl. Bitaran 5 Gg 1A', 'Paving Block', 3.460, 'Open Trench', 200, 32.000, 1.96000, 0.31632, 1.64368, 2.04000, 0.24592, 1.79408, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0667>MH_06_0667A', 'Jl. Bitaran 5 Gg 1', 'Paving Block', 2.675, 'Open Trench', 200, 26.200, 1.85000, 0.36000, 1.49000, 1.75200, 0.30236, 1.44964, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0667A>MH_06_0658', 'Jl. Bitaran 5 Gg 1', 'Paving Block', 3.310, 'Open Trench', 200, 28.100, 1.75200, 0.28236, 1.46964, 1.98000, 0.22054, 1.75946, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0671>MH_06_0670', 'Jl. Sentani 2', 'Paving Block', 2.755, 'Open Trench', 200, 34.000, 1.64000, 0.15000, 1.49000, 1.69000, 0.07520, 1.61480, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0670>MH_06_0656', 'Jl. Sentani 2', 'Paving Block', 3.875, 'Open Trench', 200, 29.800, 1.69000, 0.05520, 1.63480, 1.72000, -0.01036, 1.73036, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0673>MH_06_0655', 'Jl. Tanggul Angin Dalam 1', 'Paving Block', 4.775, 'Open Trench', 200, 43.800, 1.82000, 0.33000, 1.49000, 1.71000, 0.23364, 1.47636, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0674>MH_06_0674A', 'Jl. Sentani 1', 'Paving Block', 1.685, 'Open Trench', 200, 27.700, 1.63000, 0.14000, 1.49000, 1.53600, 0.07906, 1.45694, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0674A>MH_06_0653', 'Jl. Sentani 1', 'Paving Block', 2.105, 'Open Trench', 200, 31.800, 1.53600, 0.05906, 1.47694, 1.67000, -0.01090, 1.68090, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0685>MH_06_0684', 'Jl. Tanggul Angin Dalam 2', 'Paving Block', 2.735, 'Open Trench', 200, 46.100, 1.56000, 0.07000, 1.49000, 1.55000, -0.03142, 1.58142, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0684>MH_06_0683', 'Jl. Tanggul Angin Dalam 2', 'Paving Block', 2.915, 'Open Trench', 200, 37.900, 1.55000, -0.05142, 1.60142, 1.56000, -0.13480, 1.69480, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0683>MH_06_0682', 'Jl. Tanggul Angin Dalam 2', 'Paving Block', 2.895, 'Open Trench', 200, 45.600, 1.56000, -0.15480, 1.71480, 1.51000, -0.25512, 1.76512, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0682>MH_06_0681', 'Jl. Tanggul Angin Dalam 2', 'Paving Block', 2.935, 'Open Trench', 200, 31.000, 1.51000, -0.27512, 1.78512, 1.94000, -0.34332, 2.28332, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0681>MH_06_0680', 'Jl. Tanggul Angin Dalam 2', 'Paving Block', 2.940, 'Open Trench', 200, 24.800, 1.94000, -0.36332, 2.30332, 1.84000, -0.41788, 2.25788, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0680>MH_06_0679', 'Jl. Tanggul Angin Dalam 2', 'Paving Block', 2.750, 'Open Trench', 200, 40.500, 1.84000, -0.43788, 2.27788, 1.80000, -0.52698, 2.32698, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0679>MH_06_0678', 'Jl. Tanggul Angin Dalam 2 / Jl. Tanggul Angin Dalam 1 / Jl. Tanggul Angin 2', 'Paving Block', 4.190, 'Open Trench', 200, 27.200, 1.80000, -0.54698, 2.34698, 2.00000, -0.60682, 2.60682, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0678>MH_06_0677', 'Jl. Tanggul Angin Dalam 1 / Jl. Tanggul Angin Dalam', 'Paving Block', 3.820, 'Open Trench', 200, 45.100, 2.00000, -0.62682, 2.62682, 1.77000, -0.72604, 2.49604, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0677>MH_06_0676', 'Jl. Tanggul Angin Dalam', 'Paving Block', 3.180, 'Open Trench', 200, 5.600, 1.77000, -0.74604, 2.51604, 1.70000, -0.75836, 2.45836, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0676>MH_06_0675', 'Jl. Tanggul Angin Dalam', 'Paving Block', 3.200, 'Open Trench', 200, 21.200, 1.70000, -0.77836, 2.47836, 1.71000, -0.82500, 2.53500, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0675>MH_06_0650', 'Jl. Tanggul Angin Dalam', 'Paving Block', 4.410, 'Open Trench', 200, 23.200, 1.71000, -0.84500, 2.55500, 1.74000, -0.90996, 2.64996, 0.02000::numeric, 0.28000::numeric, NULL),
  ('MH_06_0205>MH_06_0204', 'Jl. Tanggul Angin Dalam 4D', 'Paving Block', 2.475, 'Open Trench', 200, 42.500, 2.10000, 0.61000, 1.49000, 2.21000, 0.51650, 1.69350, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0204>MH_06_0203', 'Jl. Tanggul Angin Dalam 4D / Jl. Tanggul Angin Dalam 3', 'Paving Block', 3.825, 'Open Trench', 200, 43.400, 2.21000, 0.49650, 1.71350, 2.20000, 0.40102, 1.79898, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0203>MH_06_0202', 'Jl. Tanggul Angin Dalam 3', 'Paving Block', 3.720, 'Open Trench', 200, 21.900, 2.20000, 0.38102, 1.81898, 2.21000, 0.33284, 1.87716, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0202>MH_06_0201', 'Jl. Tanggul Angin Dalam 3', 'Paving Block', 3.705, 'Open Trench', 200, 34.000, 2.21000, 0.31284, 1.89716, 1.83000, 0.23804, 1.59196, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0201>MH_06_0200', 'Jl. Tanggul Angin Dalam 3', 'Paving Block', 4.100, 'Open Trench', 200, 22.000, 1.83000, 0.21804, 1.61196, 2.30000, 0.16964, 2.13036, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0200>MH_06_0199', 'Jl. Tanggul Angin Dalam 3', 'Paving Block', 4.150, 'Open Trench', 200, 59.100, 2.30000, 0.14964, 2.15036, 2.07000, 0.01962, 2.05038, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0199>MH_06_0198', 'Jl. Tanggul Angin Dalam 3', 'Paving Block', 4.910, 'Open Trench', 200, 25.800, 2.07000, -0.00038, 2.07038, 1.85000, -0.05714, 1.90714, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0198>MH_06_0198A', 'Jl. Tanggul Angin Dalam 3 / Jl. Tanggul Angin 2', 'Paving Block', 4.025, 'Open Trench', 200, 48.500, 1.85000, -0.07714, 1.92714, 1.77000, -0.18384, 1.95384, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0198A>MH_06_0197', 'Jl. Tanggul Angin 2', 'Paving Block', 4.210, 'Open Trench', 200, 23.700, 1.77000, -0.20384, 1.97384, 1.66000, -0.25598, 1.91598, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0197>MH_06_0197C', 'Jl. Tanggul Angin 2', 'Paving Block', 4.180, 'Open Trench', 200, 49.100, 1.66000, -0.27598, 1.93598, 1.98000, -0.38400, 2.36400, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0197C>MHJ_06_0196', 'Jl. Tanggul Angin 2', 'Paving Block', 5.765, 'Open Trench', 200, 56.000, 1.98000, -0.40400, 2.38400, 1.65000, -0.52720, 2.17720, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0197B>MH_06_0197A', 'Jl. Sendok 2', 'Paving Block', 1.785, 'Open Trench', 200, 28.000, 2.08500, 0.59500, 1.49000, 1.64700, 0.53340, 1.11360, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0197A>MH_06_0197', 'Jl. Sendok 2', 'Paving Block', 1.970, 'Open Trench', 200, 26.700, 1.64700, 0.51340, 1.13360, 1.66000, 0.45466, 1.20534, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0198C>MH_06_0198B', 'Jl. Sendok 3', 'Paving Block', 2.645, 'Open Trench', 200, 32.500, 1.77600, 0.28600, 1.49000, 1.77400, 0.21450, 1.55950, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0198B>MH_06_0198A', 'Jl. Sendok 3', 'Paving Block', 2.475, 'Open Trench', 200, 38.600, 1.77400, 0.19450, 1.57950, 1.77000, 0.10958, 1.66042, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0207>MH_06_0206', 'Jl. Tanggul Angin Dalam 4', 'Paving Block', 3.455, 'Open Trench', 200, 16.400, 2.17000, 0.68000, 1.49000, 2.17000, 0.64392, 1.52608, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0206>MH_06_0200', 'Jl. Tanggul Angin Dalam 4', 'Paving Block', 5.005, 'Open Trench', 200, 24.200, 2.17000, 0.62392, 1.54608, 2.30000, 0.57068, 1.72932, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0210>MH_06_0209', 'Jl. Tanggul Angin 2', 'Paving Block', 3.180, 'Open Trench', 200, 19.700, 1.79000, 0.30000, 1.49000, 1.83000, 0.25666, 1.57334, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0209>MH_06_0208', 'Jl. Tanggul Angin 2', 'Paving Block', 3.150, 'Open Trench', 200, 13.500, 1.83000, 0.23666, 1.59334, 1.76000, 0.20696, 1.55304, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0208>MH_06_0198', 'Jl. Tanggul Angin 2', 'Paving Block', 4.910, 'Open Trench', 200, 29.200, 1.76000, 0.18696, 1.57304, 1.85000, 0.12272, 1.72728, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0226>MH_06_0226A', 'Jl. Tanggul Angin Dalam 4', 'Paving Block', 3.285, 'Open Trench', 200, 26.700, 2.12000, 0.16000, 1.96000, 2.36300, 0.10126, 2.26174, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0226A>MH_06_0223', 'Jl. Tanggul Angin Dalam 4', 'Paving Block', 3.275, 'Open Trench', 200, 40.000, 2.36300, 0.08126, 2.28174, 2.04000, -0.00674, 2.04674, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0223>MH_06_0222', 'Jl. Tanggul Angin Dalam 4 / Jl. Tanggul Angin Dalam 4A', 'Paving Block', 3.520, 'Open Trench', 200, 28.100, 2.04000, -0.10674, 2.14674, 2.06000, -0.16856, 2.22856, 0.10000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0222>MH_06_0221', 'Jl. Tanggul Angin Dalam 4 / Jl. Tanggul Angin Dalam 4B', 'Concrete', 3.755, 'Open Trench', 200, 28.300, 2.06000, -1.06856, 3.12856, 2.66000, -1.13082, 3.79082, 0.90000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0221>MH_06_0221A', 'Jl. Tanggul Angin Dalam 4 / Jl. Tanggul Angin Dalam 3D', 'Soil', 3.000, 'Open Trench', 200, 47.000, 2.66000, -1.15082, 3.81082, 2.10800, -1.25422, 3.36222, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0221A>MH_06_0217', 'Jl. Tanggul Angin Dalam 3D', 'Soil', 3.000, 'Open Trench', 200, 45.300, 2.10800, -1.27422, 3.38222, 1.45000, -1.37388, 2.82388, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0217>MH_06_0216', 'Jl. Tanggul Angin Dalam 3D / Jl. Makam Ibrahim', 'Paving Block', 2.000, 'Open Trench', 200, 4.300, 1.45000, -1.39388, 2.84388, 1.57000, -1.40334, 2.97334, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0216>MH_06_0215', 'Jl. Makam Ibrahim', 'Paving Block', 2.670, 'Open Trench', 200, 31.100, 1.57000, -1.42334, 2.99334, 1.57000, -1.49176, 3.06176, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0215>MH_06_0214', 'Jl. Makam Ibrahim', 'Paving Block', 3.300, 'Open Trench', 200, 54.100, 1.57000, -1.51176, 3.08176, 1.54000, -1.63078, 3.17078, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0214>MH_06_0213', 'Jl. Makam Ibrahim', 'Paving Block', 3.500, 'Open Trench', 200, 33.200, 1.54000, -1.65078, 3.19078, 1.58000, -1.72382, 3.30382, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0213>MHJ_06_0212', 'Jl. Makam Ibrahim', 'Paving Block', 3.700, 'Open Trench', 200, 46.900, 1.58000, -1.74382, 3.32382, 1.86000, -1.84700, 3.70700, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0234>MH_06_0233', 'Jl. Tanggul Angin Dalam 4A', 'Paving Block', 2.600, 'Open Trench', 200, 24.000, 2.42000, 0.93000, 1.49000, 2.40000, 0.87720, 1.52280, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0233>MH_06_0232', 'Jl. Tanggul Angin Dalam 4A', 'Paving Block', 2.800, 'Open Trench', 200, 11.500, 2.40000, 0.85720, 1.54280, 2.44000, 0.83190, 1.60810, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0232>MH_06_0224A', 'Jl. Tanggul Angin Dalam 4A', 'Paving Block', 2.300, 'Open Trench', 200, 20.000, 2.44000, 0.81190, 1.62810, 2.47300, 0.76790, 1.70510, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0224>MH_06_0224A', 'Jl. Tanggul Rejo 4B', 'Paving Block', 2.300, 'Open Trench', 200, 13.200, 2.43000, 0.94000, 1.49000, 2.47300, 0.91096, 1.56204, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0224A>MH_06_0223', 'Jl. Tanggul Rejo 4B / Jl. Tanggul Angin Dalam 4A', 'Paving Block', 2.300, 'Open Trench', 200, 35.700, 2.47300, 0.81190, 1.66110, 2.04000, 0.73336, 1.30664, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0218>MH_06_0219', 'Jl. Tanggul Angin I', 'Paving Block', 2.200, 'Open Trench', 200, 44.300, 2.67000, 1.18000, 1.49000, 2.66000, 1.08254, 1.57746, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0219>MH_06_0221', 'Jl. Tanggul Angin Dalam 3A / Jl. Tanggul Angin Dalam 4', 'Paving Block', 3.500, 'Open Trench', 200, 26.200, 2.66000, 1.06254, 1.59746, 2.66000, 1.00490, 1.65510, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0230>MH_06_0229', 'Jl. Tanggul Angin Dalam 4B / Jl. Tanggul Angin Dalam 4E', 'Paving Block', 4.300, 'Open Trench', 200, 29.100, 2.03000, 0.54000, 1.49000, 2.08000, 0.47598, 1.60402, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0229>MH_06_0228', 'Jl. Tanggul Angin Dalam 4B / Jl. Tanggul Angin Dalam 4E', 'Paving Block', 3.800, 'Open Trench', 200, 55.700, 2.08000, 0.45598, 1.62402, 2.10000, 0.33344, 1.76656, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0228>MH_06_0228A', 'Jl. Tanggul Angin Dalam 4B', 'Paving Block', 3.500, 'Open Trench', 200, 33.900, 2.10000, 0.31344, 1.78656, 2.07800, 0.23886, 1.83914, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0228A>MH_06_0222', 'Jl. Tanggul Angin Dalam 4B', 'Paving Block', 3.800, 'Open Trench', 200, 32.900, 2.07800, 0.21886, 1.85914, 2.06000, 0.14648, 1.91352, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0258>MH_06_0257', 'Jl. Tanggul Rejo', 'Paving Block', 3.800, 'Open Trench', 200, 24.600, 2.53000, 1.04000, 1.49000, 2.57000, 0.98588, 1.58412, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0257>MH_06_0257A', 'Jl. Tanggul Rejo', 'Paving Block', 3.200, 'Open Trench', 200, 34.100, 2.57000, 0.96588, 1.60412, 2.60900, 0.89086, 1.71814, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0257A>MH_06_0256', 'Jl. Tanggul Rejo', 'Paving Block', 2.800, 'Open Trench', 200, 14.300, 2.60900, 0.87086, 1.73814, 2.62000, 0.83940, 1.78060, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0256>MH_06_0255', 'Jl. Tanggul Rejo', 'Paving Block', 3.500, 'Open Trench', 200, 15.100, 2.62000, 0.81940, 1.80060, 2.59000, 0.78618, 1.80382, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0255>MH_06_0255A', 'Jl. Tanggul Rejo', 'Paving Block', 3.400, 'Open Trench', 200, 41.100, 2.59000, 0.76618, 1.82382, 2.10200, 0.67576, 1.42624, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0255A>MH_06_0254', 'Jl. Tanggul Rejo', 'Paving Block', 3.000, 'Open Trench', 200, 29.400, 2.10200, 0.65576, 1.44624, 2.59000, 0.59108, 1.99892, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0254>MH_06_0253', 'Jl. Tanggul Rejo', 'Paving Block', 3.000, 'Open Trench', 200, 19.200, 2.59000, 0.57108, 2.01892, 2.43000, 0.52884, 1.90116, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0253>MH_06_0252', 'Jl. Tanggul Rejo', 'Concrete', 3.000, 'Open Trench', 200, 44.800, 2.43000, 0.50884, 1.92116, 2.30000, 0.41028, 1.88972, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0252>MH_06_0251', 'Jl. Tanggul Rejo', 'Concrete', 3.000, 'Open Trench', 200, 29.900, 2.30000, 0.39028, 1.90972, 2.34000, 0.32450, 2.01550, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0251>MH_06_0250', 'Jl. Tanggul Rejo', 'Concrete', 3.500, 'Open Trench', 200, 26.700, 2.34000, 0.30450, 2.03550, 2.42000, 0.24576, 2.17424, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0250>MH_06_0249', 'Jl. Tanggul Rejo', 'Concrete', 3.800, 'Open Trench', 200, 16.900, 2.42000, 0.22576, 2.19424, 2.44000, 0.18858, 2.25142, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0249>MH_06_0242', 'Jl. Tanggul Rejo', 'Concrete', 3.700, 'Open Trench', 200, 21.000, 2.44000, 0.16858, 2.27142, 2.42000, 0.12238, 2.29762, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0242>MH_06_0241', 'Jl. Tanggul Rejo', 'Concrete', 3.700, 'Open Trench', 200, 25.400, 2.42000, 0.10238, 2.31762, 2.25000, 0.04650, 2.20350, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0241>MH_06_0241A', 'Jl. Tanggul Rejo', 'Concrete', 3.400, 'Open Trench', 200, 18.400, 2.25000, 0.02650, 2.22350, 2.21400, -0.01398, 2.22798, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0241A>MH_06_0241C', 'Jl. Tanggul Rejo', 'Concrete', 3.400, 'Open Trench', 200, 10.800, 2.21400, -0.03398, 2.24798, 2.23900, -0.05774, 2.29674, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0241C>MH_06_0240', 'Jl. Tanggul Rejo', 'Concrete', 3.400, 'Open Trench', 200, 13.900, 2.23900, -0.07774, 2.31674, 2.25000, -0.10832, 2.35832, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0240>MH_06_0239', 'Jl. Tanggul Rejo', 'Concrete', 3.500, 'Open Trench', 200, 38.200, 2.25000, -0.12832, 2.37832, 2.20000, -0.21236, 2.41236, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0239>MHJ_06_0238', 'Jl. Tanggul Rejo', 'Concrete', 3.000, 'Open Trench', 200, 37.400, 2.20000, -0.23236, 2.43236, 1.92000, -0.31464, 2.23464, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0241B>MH_06_0241A', 'Jl. Tanggul Rejo 1B', 'Paving Block', 2.500, 'Open Trench', 200, 28.400, 2.21000, 0.25000, 1.96000, 2.21400, 0.18752, 2.02648, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0241D>MH_06_0241C', 'Jl. Tanggul Rejo 2A', 'Paving Block', 3.000, 'Open Trench', 200, 49.700, 2.41100, 0.45100, 1.96000, 2.23900, 0.34166, 1.89734, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0259>MH_06_0259A', 'Jl. Tanggul Rejo 4B', 'Paving Block', 2.500, 'Open Trench', 200, 29.100, 2.47000, 0.98000, 1.49000, 2.10200, 0.91598, 1.18602, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0259A>MH_06_0253', 'Jl. Tanggul Rejo 4B', 'Paving Block', 2.500, 'Open Trench', 200, 31.900, 2.10200, 0.89598, 1.20602, 2.43000, 0.82580, 1.60420, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0244>MH_06_0244A', 'Jl. Tanggul Rejo 3A', 'Paving Block', 2.400, 'Open Trench', 200, 29.100, 2.23000, 0.74000, 1.49000, 2.18400, 0.67598, 1.50802, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0244A>MH_06_0243', 'Jl. Tanggul Rejo 3A', 'Paving Block', 2.400, 'Open Trench', 200, 29.800, 2.18400, 0.65598, 1.52802, 2.39000, 0.59042, 1.79958, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0243>MH_06_0243A', 'Jl. Tanggul Rejo 3A / Jl. Tanggul Rejo 3C / Jl. Tanggul Rejo 3D', 'Paving Block', 2.600, 'Open Trench', 200, 32.200, 2.39000, 0.57042, 1.81958, 2.10200, 0.49958, 1.60242, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0243A>MH_06_0242', 'Jl. Tanggul Rejo 3A', 'Paving Block', 2.600, 'Open Trench', 200, 31.700, 2.10200, 0.45456, 1.64744, 2.42000, 0.38482, 2.03518, 0.04502::numeric, 0.22000::numeric, NULL),
  ('MH_06_0246>MH_06_0245', 'Jl. Tanggul Rejo 3C', 'Paving Block', 2.500, 'Open Trench', 200, 48.700, 2.15000, 0.66000, 1.49000, 2.23000, 0.55286, 1.67714, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0245>MH_06_0243', 'Jl. Tanggul Rejo 3C', 'Paving Block', 2.500, 'Open Trench', 200, 26.500, 2.23000, 0.53286, 1.69714, 2.39000, 0.47456, 1.91544, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0248>MH_06_0247', 'Jl. Tanggul Rejo 3D', 'Paving Block', 2.200, 'Open Trench', 200, 48.600, 2.31000, 0.82000, 1.49000, 2.35000, 0.71308, 1.63692, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0247>MH_06_0243', 'Jl. Tanggul Rejo 3D', 'Paving Block', 2.200, 'Open Trench', 200, 20.400, 2.35000, 0.69308, 1.65692, 2.39000, 0.64820, 1.74180, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0264>MH_06_0264A', 'Jl. Tanggul Rejo 1B', 'Paving Block', 2.400, 'Open Trench', 200, 34.000, 2.20000, 0.71000, 1.49000, 2.23200, 0.63520, 1.59680, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0264A>MH_06_0263', 'Jl. Tanggul Rejo 1B', 'Paving Block', 2.400, 'Open Trench', 200, 37.900, 2.23200, 0.61520, 1.61680, 2.22000, 0.53182, 1.68818, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0263>MH_06_0262', 'Jl. Tanggul Rejo 1B / Jl. Tanggul Rejo 1C', 'Paving Block', 2.400, 'Open Trench', 200, 24.800, 2.22000, 0.51182, 1.70818, 2.20000, 0.45726, 1.74274, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0262>MH_06_0240', 'Jl. Tanggul Rejo 1A / Jl. Tanggul Rejo 1C', 'Paving Block', 3.000, 'Open Trench', 200, 47.200, 2.20000, 0.43726, 1.76274, 2.25000, 0.33342, 1.91658, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0265>MH_06_0262', 'Jl. Tanggul Rejo 1A', 'Paving Block', 3.000, 'Open Trench', 200, 53.600, 2.19000, 0.70000, 1.49000, 2.20000, 0.58208, 1.61792, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0260>MH_06_0260A', 'Jl. Kauman - Jl. Tanggul Rejo 2B', 'Paving Block', 2.800, 'Open Trench', 200, 33.900, 2.21000, 0.72000, 1.49000, 2.07100, 0.64542, 1.42558, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0260A>MH_06_0241', 'Jl. Tanggul Rejo 2B / Jl. Tanggul Rejo', 'Paving Block', 2.800, 'Open Trench', 200, 33.900, 2.07100, 0.62542, 1.44558, 2.25000, 0.55084, 1.69916, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0647>MH_06_0647A', 'Jl. Kauman', 'Paving Block', 3.800, 'Open Trench', 200, 48.600, 2.87100, 1.38100, 1.49000, 2.83800, 1.27408, 1.56392, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0647A>MH_06_0646', 'Jl. Kauman / Jl. Kauman 10 / Jl. Kauman Sawah', 'Paving Block', 3.800, 'Open Trench', 200, 27.400, 2.83800, 1.03408, 1.80392, 2.71000, 0.97380, 1.73620, 0.24000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0646>MH_06_0645', 'Jl. Kauman', 'Paving Block', 3.600, 'Open Trench', 200, 29.800, 2.71000, 0.95380, 1.75620, 2.70000, 0.88824, 1.81176, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0645>MH_06_0644', 'Jl. Kauman / Jl. Kauman 9', 'Paving Block', 3.500, 'Open Trench', 200, 23.300, 2.70000, 0.86824, 1.83176, 2.71000, 0.81698, 1.89302, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0644>MH_06_0643', 'Jl. Kauman / Jl. Tanggul Rejo', 'Concrete', 4.800, 'Open Trench', 200, 13.600, 2.71000, 0.79698, 1.91302, 2.73000, 0.76706, 1.96294, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0643>MH_06_0642', 'Jl. Kauman', 'Concrete', 3.800, 'Open Trench', 200, 34.100, 2.73000, 0.74706, 1.98294, 2.87000, 0.67204, 2.19796, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0642>MH_06_0641', 'Jl. Kauman', 'Concrete', 3.600, 'Open Trench', 200, 37.300, 2.87000, 0.65204, 2.21796, 2.78000, 0.56998, 2.21002, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0641>MH_06_0640', 'Jl. Kauman', 'Concrete', 3.600, 'Open Trench', 200, 30.200, 2.78000, 0.54998, 2.23002, 2.52000, 0.48354, 2.03646, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0640>MH_06_0639', 'Jl. Kauman', 'Concrete', 3.500, 'Open Trench', 200, 32.300, 2.52000, 0.46354, 2.05646, 2.57000, 0.39248, 2.17752, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0639>MH_06_0639B', 'Jl. Kauman', 'Concrete', 3.500, 'Open Trench', 200, 40.400, 2.57000, 0.37248, 2.19752, 2.91600, 0.28360, 2.63240, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0639B>MH_06_0638', 'Jl. Kauman', 'Concrete', 3.500, 'Open Trench', 200, 45.600, 2.91600, 0.26360, 2.65240, 2.47000, 0.16328, 2.30672, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0638>MH_06_0635', 'Jl. Kauman', 'Concrete', 3.800, 'Open Trench', 200, 35.000, 2.47000, 0.14328, 2.32672, 2.31000, 0.06628, 2.24372, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0635>MH_06_0634', 'Jl. Kauman', 'Concrete', 4.000, 'Open Trench', 200, 13.300, 2.31000, 0.04628, 2.26372, 2.31000, 0.01702, 2.29298, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0634>MH_06_0633', 'Jl. Kauman / Jl. Kauman 2', 'Concrete', 3.500, 'Open Trench', 200, 43.800, 2.31000, -0.00298, 2.31298, 2.22000, -0.09934, 2.31934, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0633>MH_06_0632', 'Jl. Kauman', 'Concrete', 3.500, 'Open Trench', 200, 65.900, 2.22000, -0.11934, 2.33934, 2.14000, -0.26432, 2.40432, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0632>MHJ_06_0268', 'Jl. Kauman', 'Concrete', 3.500, 'Open Trench', 200, 26.600, 2.14000, -0.28432, 2.42432, 2.16000, -0.34284, 2.50284, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0647B>MH_06_0647A', 'Jl. Kauman Sawah', 'Paving Block', 3.000, 'Open Trench', 200, 39.800, 2.63500, 1.14500, 1.49000, 2.83800, 1.05744, 1.78056, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0648>MH_06_0634', 'Jl. Kauman 2', 'Paving Block', 3.000, 'Open Trench', 200, 44.300, 2.06000, 0.57000, 1.49000, 2.31000, 0.47254, 1.83746, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0642A>MH_06_0642', 'Jl. Kauman 8', 'Paving Block', 3.000, 'Open Trench', 200, 43.900, 2.76000, 1.27000, 1.49000, 2.87000, 1.17342, 1.69658, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0641A>MH_06_0641', 'Jl. Kauman 7', 'Paving Block', 3.000, 'Open Trench', 200, 32.900, 2.91600, 1.42600, 1.49000, 2.78000, 1.35362, 1.42638, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0640A>MH_06_0640', 'Jl. Kauman 6', 'Paving Block', 3.000, 'Open Trench', 200, 37.600, 2.91600, 1.42600, 1.49000, 2.52000, 1.34328, 1.17672, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0639A>MH_06_0639', 'Jl.Kauman 5', 'Paving Block', 3.000, 'Open Trench', 200, 58.300, 2.91600, 1.42600, 1.49000, 2.57000, 1.29774, 1.27226, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0637>MH_06_0637A', 'Jl. Tlogo Biru 1', 'Paving Block', 3.500, 'Open Trench', 200, 37.500, 1.95000, 0.46000, 1.49000, 2.91600, 0.37750, 2.53850, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0637A>MH_06_0635', 'Jl. Tlogo Biru 1 / Jl. Kauman 3', 'Paving Block', 3.500, 'Open Trench', 200, 52.900, 2.91600, 0.35750, 2.55850, 2.32000, 0.24112, 2.07888, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0636>MH_06_0635', 'Jl.Kauman 3', 'Paving Block', 3.500, 'Open Trench', 200, 9.400, 2.32000, 0.22112, 2.09888, 2.31000, 0.20044, 2.10956, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0612>MH_06_0612A', 'Jl. Kauman Sawah 2', 'Paving Block', 2.600, 'Open Trench', 200, 24.500, 2.77900, 1.28900, 1.49000, 2.93200, 1.23510, 1.69690, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0612A>MH_06_0612C', 'Jl. Kauman Sawah 2 / Jl. Kauman Sawah 2A / Jl. Kauman Sawah 2B', 'Paving Block', 2.700, 'Open Trench', 200, 28.100, 2.93200, 1.21384, 1.71816, 2.79900, 1.15202, 1.64698, 0.02126::numeric, 0.22000::numeric, NULL),
  ('MH_06_0612C>MH_06_0611', 'Jl. Kauman Sawah 2', 'Paving Block', 3.000, 'Open Trench', 200, 37.400, 2.79900, 1.13202, 1.66698, 2.92000, 1.04974, 1.87026, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0611>MH_06_0610', 'Jl. Kauman Sawah 2 / Jl. Kauman Sawah', 'Paving Block', 3.000, 'Open Trench', 200, 52.200, 2.92000, 1.02974, 1.89026, 2.90000, 0.91490, 1.98510, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0610>MH_06_0609', 'Jl. Kauman Sawah / Jl. Kauman 12', 'Paving Block', 2.500, 'Open Trench', 200, 26.500, 2.90000, 0.89490, 2.00510, 2.92000, 0.83660, 2.08340, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0609>MH_06_0608', 'Jl. Kauman 12', 'Paving Block', 2.000, 'Open Trench', 200, 26.400, 2.92000, 0.81660, 2.10340, 2.92000, 0.75852, 2.16148, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0608>MH_06_0605', 'Jl. Kauman 12 / Jl. Tlogo Biru 6', 'Paving Block', 2.000, 'Open Trench', 200, 50.300, 2.92000, 0.73852, 2.18148, 2.91000, 0.62786, 2.28214, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0605>MH_06_0604', 'Jl. Tlogo Biru / Jl. Kauman', 'Paving Block', 4.000, 'Open Trench', 200, 50.800, 2.91000, 0.60786, 2.30214, 2.85000, 0.49610, 2.35390, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0604>MH_06_0603', 'Jl. Tlogo Biru', 'Paving Block', 4.700, 'Open Trench', 200, 14.900, 2.85000, 0.47610, 2.37390, 2.84000, 0.44332, 2.39668, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0603>MH_06_0602', 'Jl. Tlogo Biru / Jl. Tlogo Biru 5', 'Paving Block', 4.000, 'Open Trench', 200, 28.500, 2.84000, 0.42332, 2.41668, 2.79000, 0.36062, 2.42938, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0602>MH_06_0601', 'Jl. Tlogo Biru', 'Paving Block', 4.000, 'Open Trench', 200, 42.200, 2.79000, 0.34062, 2.44938, 2.92000, 0.24778, 2.67222, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0601>MH_06_0601A', 'Jl. Tlogo Biru', 'Paving Block', 3.500, 'Open Trench', 200, 29.400, 2.92000, 0.22778, 2.69222, 2.66400, 0.16310, 2.50090, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0601A>MH_06_0600', 'Jl. Tlogo Biru', 'Paving Block', 3.500, 'Open Trench', 200, 58.300, 2.66400, 0.14310, 2.52090, 2.66000, 0.01484, 2.64516, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0600>MH_06_0599', 'Jl. Tlogo Biru / Jl. Tlogo Biru 2', 'Paving Block', 3.500, 'Open Trench', 200, 50.600, 2.66000, -0.00516, 2.66516, 2.61000, -0.11648, 2.72648, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0599>MH_06_0598', 'Jl. Tlogo Biru', 'Paving Block', 3.500, 'Open Trench', 200, 50.100, 2.61000, -0.13648, 2.74648, 2.51000, -0.24670, 2.75670, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0598>MH_06_0597', 'Jl. Tlogo Biru', 'Paving Block', 3.500, 'Open Trench', 200, 55.800, 2.51000, -0.26670, 2.77670, 2.56000, -0.38946, 2.94946, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0597>MHJ_06_0272', 'Jl. Tlogo Biru / Jl. Tlogo Biru 1', 'Paving Block', 3.500, 'Open Trench', 200, 45.900, 2.56000, -0.40946, 2.96946, 2.40000, -0.51044, 2.91044, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0612B>MH_06_0612A', 'Jl. Kauman Sawah 2A', 'Paving Block', 2.600, 'Open Trench', 200, 32.800, 2.89600, 1.40600, 1.49000, 2.93200, 1.33384, 1.59816, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0610B>MH_06_0610A', 'Jl. Kauman 11', 'Paving Block', 2.800, 'Open Trench', 200, 35.100, 2.91600, 1.42600, 1.49000, 2.91600, 1.34878, 1.56722, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0610A>MH_06_0610', 'Jl. Kauman 11 / Jl. Kauman Sawah', 'Paving Block', 2.800, 'Open Trench', 200, 9.600, 2.91600, 1.32878, 1.58722, 2.90000, 1.30766, 1.59234, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0607A>MH_06_0607', 'Jl. Kauman Sawah 1 / Jl. Kauman Sawah 1A', 'Paving Block', 3.000, 'Open Trench', 200, 31.500, 3.07800, 1.58800, 1.49000, 2.91000, 1.51870, 1.39130, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0607>MH_06_0609', 'Jl. Kauman Sawah 12 / Jl. Kauman Sawah 12A', 'Paving Block', 3.000, 'Open Trench', 200, 46.700, 2.91000, 1.49870, 1.41130, 2.92000, 1.39596, 1.52404, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0606>MH_06_0605', 'Jl. Tlogo Biru', 'Paving Block', 2.700, 'Open Trench', 200, 52.100, 2.91000, 1.42000, 1.49000, 2.91000, 1.30538, 1.60462, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0615>MH_06_0614', 'Jl. Tlogo Lilin 5', 'Paving Block', 2.800, 'Open Trench', 200, 44.600, 3.34000, 1.85000, 1.49000, 3.03000, 1.75188, 1.27812, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0614>MH_06_0613', 'Jl. Tlogo Lilin 5 / Jl. Tlogo Biru 5', 'Paving Block', 2.800, 'Open Trench', 200, 17.800, 3.03000, 1.73188, 1.29812, 2.91000, 1.69272, 1.21728, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0613>MH_06_0604', 'Jl. Tlogo Biru 5', 'Paving Block', 2.800, 'Open Trench', 200, 41.100, 2.91000, 1.67272, 1.23728, 2.85000, 1.58230, 1.26770, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0631>MH_06_0631A', 'Jl. Tlogo Biru 1', 'Paving Block', 2.300, 'Open Trench', 200, 29.600, 2.43000, 0.94000, 1.49000, 2.42500, 0.87488, 1.55012, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0631A>MH_06_0597', 'Jl. Tlogo Biru 1', 'Paving Block', 2.300, 'Open Trench', 200, 36.900, 2.42500, 0.85488, 1.57012, 2.56000, 0.77370, 1.78630, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0629>MH_06_0629A', 'Jl. Tlogo Sawah 3', 'Paving Block', 2.500, 'Open Trench', 200, 28.900, 2.55000, 1.06000, 1.49000, 3.39600, 0.99642, 2.39958, NULL::numeric, 0.22000::numeric, NULL),
  ('MH_06_0629A>MH_06_0626', 'Jl. Tlogo Sawah 3', 'Paving Block', 2.500, 'Open Trench', 200, 40.500, 3.39600, 0.97642, 2.41958, 3.47000, 0.88732, 2.58268, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0626>MH_06_0626A', 'Jl. Tlogo Sawah 3 / Jl. Tlogo Sawah / Jl. Tlogo Sawah 4', 'Paving Block', 2.600, 'Open Trench', 200, 25.700, 3.47000, 0.86732, 2.60268, 3.00800, 0.81078, 2.19722, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0626A>MH_06_0625', 'Jl. Tlogo Sawah / Jl. Tlogo Sawah 2', 'Paving Block', 3.400, 'Open Trench', 200, 13.700, 3.00800, 0.79078, 2.21722, 2.98000, 0.76064, 2.21936, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0625>MH_06_0624', 'Jl. Tlogo Sawah / Jl. Tlogo Biru', 'Paving Block', 3.700, 'Open Trench', 200, 30.600, 2.98000, 0.74064, 2.23936, 3.03000, 0.67332, 2.35668, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0624>MH_06_0624A', 'Jl. Tlogo Sawah', 'Paving Block', 3.500, 'Open Trench', 200, 48.700, 3.03000, 0.65332, 2.37668, 3.13600, 0.54618, 2.58982, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0624A>MH_06_0623', 'Jl. Tlogo Sawah', 'Paving Block', 3.500, 'Open Trench', 200, 48.800, 3.13600, 0.52618, 2.60982, 3.08000, 0.41882, 2.66118, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0623>MH_06_0622', 'Jl. Tlogo Sawah / Jl. Tlogo Indah', 'Paving Block', 4.000, 'Open Trench', 200, 29.600, 3.08000, 0.39882, 2.68118, 3.22000, 0.33370, 2.88630, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0622>MH_06_0621', 'Jl. Tlogo Indah / Jl. Tlogo Lilin', 'Paving Block', 4.000, 'Open Trench', 200, 43.800, 3.22000, 0.31370, 2.90630, 3.25000, 0.21734, 3.03266, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0621>MH_06_0620', 'Jl. Tlogo Lilin', 'Paving Block', 4.000, 'Open Trench', 200, 38.700, 3.25000, 0.19734, 3.05266, 3.40000, 0.11220, 3.28780, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0620>MH_06_0619', 'Jl. Tlogo Lilin', 'Paving Block', 3.300, 'Open Trench', 200, 46.800, 3.40000, 0.09220, 3.30780, 3.13000, -0.01076, 3.14076, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0619>MH_06_0618', 'Jl. Tlogo Lilin', 'Paving Block', 3.200, 'Open Trench', 200, 50.800, 3.13000, -0.03076, 3.16076, 2.66000, -0.14252, 2.80252, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0618>MH_06_0618D', 'Jl. Tlogo Lilin', 'Paving Block', 3.400, 'Open Trench', 200, 26.700, 2.66000, -0.16252, 2.82252, 2.76200, -0.22126, 2.98326, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0618D>MH_06_0618G', 'Jl. Tlogo Lilin', 'Paving Block', 3.400, 'Open Trench', 200, 50.300, 2.76200, -0.24126, 3.00326, 2.63200, -0.35192, 2.98392, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0618G>MH_06_0618H', 'Jl. Tlogo Lilin', 'Paving Block', 3.500, 'Open Trench', 200, 12.200, 2.63200, -0.37192, 3.00392, 2.59700, -0.39876, 2.99576, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0618H>MH_06_0617', 'Jl. Tlogo Lilin', 'Paving Block', 3.500, 'Open Trench', 200, 56.600, 2.59700, -0.41876, 3.01576, 2.66000, -0.54328, 3.20328, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0626C>MH_06_0626B', 'Jl. Kauman Sawah', 'Paving Block', 2.000, 'Open Trench', 200, 30.000, 2.91600, 1.42600, 1.49000, 2.91600, 1.36000, 1.55600, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0626B>MH_06_0626A', 'Jl. Kauman Sawah / Jl. Tlogo Sawah 4', 'Paving Block', 2.000, 'Open Trench', 200, 27.200, 2.91600, 1.34000, 1.57600, 3.00800, 1.28016, 1.72784, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0628>MH_06_0627', 'Jl. Kauman Sawah', 'Paving Block', 3.000, 'Open Trench', 200, 49.200, 3.34000, 1.85000, 1.49000, 3.32000, 1.74176, 1.57824, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0627>MH_06_0626', 'Jl. Kauman Sawah / Jl. Tlogo Sawah 4', 'Paving Block', 3.000, 'Open Trench', 200, 26.400, 3.32000, 1.34550, 1.97450, 3.47000, 1.28742, 2.18258, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0627A>MH_06_0627', 'Jl. Tlogo Sawah 4', 'Paving Block', 2.500, 'Open Trench', 200, 27.500, 2.91600, 1.42600, 1.49000, 3.32000, 1.36550, 1.95450, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0624B>MH_06_0624', 'Jl. Tlogo Biru', 'Paving Block', 3.000, 'Open Trench', 200, 30.800, 2.93400, 1.44400, 1.49000, 3.03000, 1.37624, 1.65376, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0618F>MH_06_0618C', 'Jl. Tlogo Lilin 2', 'Paving Block', 3.000, 'Open Trench', 200, 10.000, 2.99400, 1.50400, 1.49000, 3.09300, 1.48200, 1.61100, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0618C>MH_06_0618D', 'Jl. Tlogo Lilin 2', 'Paving Block', 3.000, 'Open Trench', 200, 22.400, 3.09300, 1.46200, 1.63100, 2.76200, 1.41272, 1.34928, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0618E>MH_06_0618B', 'Jl. Tlogo Lilin 3', 'Paving Block', 3.700, 'Open Trench', 200, 23.700, 2.89700, 1.40700, 1.49000, 3.08200, 1.35486, 1.72714, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0618B>MH_06_0618A', 'Jl. Tlogo Lilin 3', 'Paving Block', 3.700, 'Open Trench', 200, 49.000, 3.08200, 1.33486, 1.74714, 3.62100, 1.22706, 2.39394, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0618A>MH_06_0618', 'Jl. Tlogo Lilin 3', 'Paving Block', 3.700, 'Open Trench', 200, 38.900, 3.62100, 1.20706, 2.41394, 2.66000, 1.12148, 1.53852, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0298>MH_06_0297', 'Jl. Kalirejo 5', 'Paving Block', 2.700, 'Open Trench', 200, 49.000, 2.65000, 1.16000, 1.49000, 3.03000, 1.05220, 1.97780, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0297>MH_06_0296', 'Jl. Kalirejo 5', 'Paving Block', 3.300, 'Open Trench', 200, 23.200, 3.03000, 1.03220, 1.99780, 2.96000, 0.98116, 1.97884, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0296>MH_06_0295', 'Jl. Kalirejo 5', 'Paving Block', 3.300, 'Open Trench', 200, 23.700, 2.96000, 0.96116, 1.99884, 3.29000, 0.90902, 2.38098, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0295>MH_06_0294', 'Jl. Kalirejo 5 / Jl. Kalirejo / Jl Abdul Khamid', 'Paving Block', 3.300, 'Open Trench', 200, 15.300, 3.29000, 0.88902, 2.40098, 3.37000, 0.85536, 2.51464, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0294>MH_06_0293', 'Jl Abdul Khamid', 'Paving Block', 3.400, 'Open Trench', 200, 34.100, 3.37000, 0.83536, 2.53464, 3.36000, 0.76034, 2.59966, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0293>MH_06_0290', 'Jl Abdul Khamid', 'Paving Block', 3.000, 'Open Trench', 200, 25.100, 3.36000, 0.74034, 2.61966, 3.17000, 0.68512, 2.48488, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0290>MH_06_0290A', 'Jl Abdul Khamid / Jl Abdul Khamid Raya 1', 'Paving Block', 3.000, 'Open Trench', 200, 31.900, 3.17000, 0.66512, 2.50488, 3.25600, 0.59494, 2.66106, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0290A>MH_06_0289', 'Jl Abdul Khamid', 'Paving Block', 3.300, 'Open Trench', 200, 31.100, 3.25600, 0.57494, 2.68106, 3.16000, 0.50652, 2.65348, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0289>MH_06_0289A', 'Jl Abdul Khamid', 'Paving Block', 3.300, 'Open Trench', 200, 31.200, 3.16000, 0.48652, 2.67348, 2.96800, 0.41788, 2.55012, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0289A>MHJ_06_0287', 'Jl Abdul Khamid', 'Paving Block', 3.000, 'Open Trench', 200, 27.400, 2.96800, 0.39788, 2.57012, 2.87000, 0.33760, 2.53240, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0291>MH_06_0290', 'Jl Abdul Khamid Raya 1', 'Paving Block', 3.000, 'Open Trench', 200, 45.600, 3.07000, 1.58000, 1.49000, 3.17000, 1.47968, 1.69032, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0303>MH_06_0301', 'Jl. Kalirejo', 'Paving Block', 3.800, 'Open Trench', 200, 41.200, 3.53000, 2.04000, 1.49000, 3.42000, 1.94936, 1.47064, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0301>MH_06_0300', 'Jl. Kalirejo', 'Paving Block', 3.500, 'Open Trench', 200, 24.600, 3.42000, 1.74302, 1.67698, 3.51000, 1.68890, 1.82110, 0.20634::numeric, 0.22000::numeric, NULL),
  ('MH_06_0300>MH_06_0300A', 'Jl. Kalirejo', 'Paving Block', 3.300, 'Open Trench', 200, 42.400, 3.51000, 1.66890, 1.84110, 3.54800, 1.57562, 1.97238, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0300A>MH_06_0299', 'Jl. Kalirejo', 'Paving Block', 3.000, 'Open Trench', 200, 41.400, 3.54800, 1.55562, 1.99238, 3.65000, 1.46454, 2.18546, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0299>MH_06_0299A', 'Jl. Kalirejo', 'Paving Block', 3.000, 'Open Trench', 200, 36.700, 3.65000, 1.44454, 2.20546, 3.54800, 1.36380, 2.18420, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0299A>MHJ_06_0286', 'Jl. Kalirejo', 'Paving Block', 3.000, 'Open Trench', 200, 29.000, 3.54800, 1.34380, 2.20420, 3.28000, 1.28000, 2.00000, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0302C>MH_06_0302B', 'Jl. K.H. Abdul Rosyid 3', 'Paving Block', 2.000, 'Open Trench', 200, 32.100, 3.43600, 1.94600, 1.49000, 3.47500, 1.87538, 1.59962, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0302B>MH_06_0302A', 'Jl. K.H. Abdul Rosyid 3', 'Paving Block', 2.000, 'Open Trench', 200, 6.700, 3.47500, 1.85538, 1.61962, 3.54100, 1.84064, 1.70036, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0302A>MH_06_0302', 'Jl. K.H. Abdul Rosyid 3', 'Paving Block', 2.000, 'Open Trench', 200, 10.800, 3.54100, 1.82064, 1.72036, 3.37000, 1.79688, 1.57312, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0302>MH_06_0301', 'Jl. K.H. Abdul Rosyid 3 / Jl. K.H. Abdul Rosyid 1', 'Paving Block', 2.500, 'Open Trench', 200, 6.300, 3.37000, 1.77688, 1.59312, 3.42000, 1.76302, 1.65698, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0308>MH_06_0307', 'Jl. K.H. Abdul Rosyid 1', 'Paving Block', 3.300, 'Open Trench', 200, 44.600, 3.56000, 2.07000, 1.49000, 3.66000, 1.97188, 1.68812, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0307>MH_06_0306', 'Jl. K.H. Abdul Rosyid 1', 'Paving Block', 3.700, 'Open Trench', 200, 23.300, 3.66000, 1.95188, 1.70812, 3.85000, 1.90062, 1.94938, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0306>MH_06_0305', 'Jl. K.H. Abdul Rosyid 1', 'Paving Block', 4.300, 'Open Trench', 200, 28.100, 3.85000, 1.88062, 1.96938, 4.04000, 1.81880, 2.22120, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0305>MH_06_0305B', 'Jl. K.H. Abdul Rosyid 1', 'Paving Block', 3.800, 'Open Trench', 200, 28.000, 4.04000, 1.79880, 2.24120, 3.98600, 1.73720, 2.24880, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0305B>MH_06_0304', 'Jl. K.H. Abdul Rosyid 1 / Jl. K.H. Abdul Rosyid', 'Paving Block', 3.600, 'Open Trench', 200, 39.700, 3.98600, 1.71720, 2.26880, 4.12000, 1.62986, 2.49014, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0304>MH_06_0304A', 'Jl. K.H. Abdul Rosyid', 'Paving Block', 3.500, 'Open Trench', 200, 42.800, 4.12000, 1.60986, 2.51014, 3.77000, 1.51570, 2.25430, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0304A>MHJ_06_0285', 'Jl. K.H. Abdul Rosyid', 'Paving Block', 3.000, 'Open Trench', 200, 31.400, 3.77000, 1.49570, 2.27430, 3.26000, 1.42662, 1.83338, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0305A>MH_06_0305', 'Jl. K.H. Abdul Rosyid', 'Paving Block', 4.000, 'Open Trench', 200, 23.300, 3.98400, 2.49400, 1.49000, 4.04000, 2.44274, 1.59726, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0310A>MH_06_0310B', 'Jl. Tlogo Indah', 'Paving Block', 3.700, 'Open Trench', 200, 24.700, 3.67800, 2.18800, 1.49000, 3.77100, 2.13366, 1.63734, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0310B>MH_06_0309', 'Jl. Tlogo Indah', 'Paving Block', 4.200, 'Open Trench', 200, 37.900, 3.77100, 2.11366, 1.65734, 3.65000, 2.03028, 1.61972, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0309>MH_06_0309A', 'Jl. Tlogo Indah', 'Paving Block', 4.700, 'Open Trench', 200, 41.600, 3.65000, 2.01028, 1.63972, 3.68000, 1.91876, 1.76124, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0309A>MH_06_0309B', 'Jl. Tlogo Indah', 'Paving Block', 4.500, 'Open Trench', 200, 49.800, 3.68000, 1.89876, 1.78124, 3.54700, 1.78920, 1.75780, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0309B>MHJ_06_0284', 'Jl. Tlogo Indah', 'Paving Block', 3.000, 'Open Trench', 200, 19.400, 3.54700, 1.76920, 1.77780, 3.27000, 1.72652, 1.54348, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MH_06_0310C>MH_06_0310B', 'Jl. K.H. Abdul Rosyid', 'Paving Block', 3.000, 'Open Trench', 200, 23.800, 3.75800, 2.26800, 1.49000, 3.77100, 2.21564, 1.55536, 0.02000::numeric, 0.22000::numeric, NULL),
  ('MHJ_06_0288>MHJ_06_0288A', 'Jl. Kudu Raya', 'Concrete', 6.000, 'Jacking', 200, 47.100, 3.31000, 0.31000, 3.00000, 3.31000, 0.20638, 3.10362, NULL::numeric, 0.22000::numeric, 'AR'),
  ('MHJ_06_0288A>MHJ_06_0288B', 'Jl. Kudu Raya', 'Concrete', 6.000, 'Jacking', 200, 44.200, 3.31000, 0.18638, 3.12362, 3.31000, 0.08914, 3.22086, 0.02000::numeric, 0.22000::numeric, 'DR'),
  ('MHJ_06_0288B>MHJ_06_0287', 'Jl. Kudu Raya', 'Concrete', 6.000, 'Jacking', 200, 49.200, 3.31000, -0.01086, 3.32086, 2.87000, -0.11910, 2.98910, 0.10000::numeric, 0.22000::numeric, 'AR'),
  ('MHJ_06_0287>MHJ_06_0287A', 'Jl. Kudu Raya', 'Concrete', 6.000, 'Jacking', 200, 39.500, 2.87000, -0.13910, 3.00910, 2.87000, -0.22600, 3.09600, 0.02000::numeric, 0.22000::numeric, 'DR'),
  ('MHJ_06_0287A>MHJ_06_0286', 'Jl. Kudu Raya', 'Concrete', 6.000, 'Jacking', 200, 39.700, 2.87000, -0.24600, 3.11600, 3.28000, -0.33334, 3.61334, 0.02000::numeric, 0.22000::numeric, 'AR'),
  ('MHJ_06_0286>MHJ_06_0286A', 'Jl. Kudu Raya', 'Concrete', 6.000, 'Jacking', 200, 43.300, 3.28000, -0.35334, 3.63334, 3.28000, -0.44860, 3.72860, 0.02000::numeric, 0.22000::numeric, 'DR'),
  ('MHJ_06_0286A>MHJ_06_0285', 'Jl. Kudu Raya', 'Concrete', 6.000, 'Jacking', 200, 43.400, 3.28000, -0.46860, 3.74860, 3.26000, -0.56408, 3.82408, 0.02000::numeric, 0.22000::numeric, 'AR'),
  ('MHJ_06_0285>MHJ_06_0284', 'Jl. Kudu Raya', 'Concrete', 6.000, 'Jacking', 200, 55.500, 3.26000, -0.58408, 3.84408, 3.27000, -0.70618, 3.97618, 0.02000::numeric, 0.22000::numeric, 'DR'),
  ('MHJ_06_0284>MHJ_06_0284A', 'Jl. Kudu Raya', 'Concrete', 6.000, 'Jacking', 200, 59.100, 3.27000, -0.72618, 3.99618, 3.27000, -0.85620, 4.12620, 0.02000::numeric, 0.22000::numeric, 'AR'),
  ('MHJ_06_0284A>MH-0283', 'Jl. Kudu Raya', 'Concrete', 6.000, 'Jacking', 200, 49.600, 3.27000, -0.87620, 4.14620, 3.58400, -0.98532, 4.56932, 0.02000::numeric, 0.22000::numeric, 'DR')
  ) AS v(pid, loc, pav, w, met, dia, len, ugl, uie, udp, lgl, lie, ldp, drp, slp, sh)
 WHERE l.pipe_id = v.pid
   AND (l.location_name, l.existing_pavement, l.road_width_m, l.method, l.diameter_mm, l.length_net_m, l.up_gl, l.up_ie, l.up_depth, l.lw_gl, l.lw_ie, l.lw_depth, l.shaft)
       IS DISTINCT FROM
       (v.loc, v.pav, v.w, v.met, v.dia, v.len, v.ugl, v.uie, v.udp, v.lgl, v.lie, v.ldp, v.sh);

-- F. Pipa collecting Zona 2 (di sheet: "PIPA COLLECTING, OPEN TRENCH 200 ZONA 2") masuk ke layer pipa collecting.
--    Titik A/B/C bukan manhole utama, jadi tidak ditambahkan ke tabel manhole.
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0752B>MH_06_0752A', ST_MakeLine(ST_SetSRID(ST_MakePoint(442134.387, 9231268.878), 32749), ST_SetSRID(ST_MakePoint(442164.564, 9231253.214), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 33 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0752A>MHJ_06_0752', ST_MakeLine(ST_SetSRID(ST_MakePoint(442164.564, 9231253.214), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0752'))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 2 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0751C>MH_06_0751B', ST_MakeLine(ST_SetSRID(ST_MakePoint(442170.948, 9231249.737), 32749), ST_SetSRID(ST_MakePoint(442195.694, 9231232.777), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 28.8 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0751B>MH_06_0751A', ST_MakeLine(ST_SetSRID(ST_MakePoint(442195.694, 9231232.777), 32749), ST_SetSRID(ST_MakePoint(442219.940, 9231215.109), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 28.8 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0751A>MHJ_06_0751', ST_MakeLine(ST_SetSRID(ST_MakePoint(442219.940, 9231215.109), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0751'))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 1.8 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0747B>MH_06_0747A', ST_MakeLine(ST_SetSRID(ST_MakePoint(442223.656, 9231212.443), 32749), ST_SetSRID(ST_MakePoint(442242.471, 9231199.214), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 23 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0747A>MHJ_06_0747', ST_MakeLine(ST_SetSRID(ST_MakePoint(442242.471, 9231199.214), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0747'))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 3 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0745B>MH_06_0745A', ST_MakeLine(ST_SetSRID(ST_MakePoint(442258.643, 9231188.934), 32749), ST_SetSRID(ST_MakePoint(442300.484, 9231167.526), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 47 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0745A>MHJ_06_0745', ST_MakeLine(ST_SetSRID(ST_MakePoint(442300.484, 9231167.526), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0745'))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 3 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0744B>MH_06_0744A', ST_MakeLine(ST_SetSRID(ST_MakePoint(442307.916, 9231165.405), 32749), ST_SetSRID(ST_MakePoint(442349.415, 9231158.913), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 42 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0744A>MHJ_06_0744', ST_MakeLine(ST_SetSRID(ST_MakePoint(442349.415, 9231158.913), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0744'))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 3 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0741B>MH_06_0741A', ST_MakeLine(ST_SetSRID(ST_MakePoint(442422.967, 9231156.296), 32749), ST_SetSRID(ST_MakePoint(442450.255, 9231150.021), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 28 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0741A>MHJ_06_0741', ST_MakeLine(ST_SetSRID(ST_MakePoint(442450.255, 9231150.021), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0741'))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 3 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0739B>MH_06_0739A', ST_MakeLine(ST_SetSRID(ST_MakePoint(442542.749, 9231106.918), 32749), ST_SetSRID(ST_MakePoint(442504.187, 9231117.547), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 40 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0739A>MHJ_06_0739', ST_MakeLine(ST_SetSRID(ST_MakePoint(442504.187, 9231117.547), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0739'))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 3 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0738B>MH_06_0738A', ST_MakeLine(ST_SetSRID(ST_MakePoint(442549.940, 9231102.488), 32749), ST_SetSRID(ST_MakePoint(442557.646, 9231096.115), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 22 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0738A>MHJ_06_0738', ST_MakeLine(ST_SetSRID(ST_MakePoint(442557.646, 9231096.115), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0738'))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 3 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0775B>MH_06_0775A', ST_MakeLine(ST_SetSRID(ST_MakePoint(441949.090, 9231280.203), 32749), ST_SetSRID(ST_MakePoint(441951.725, 9231263.631), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 16.8 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0775A>MHJ_06_0775', ST_MakeLine(ST_SetSRID(ST_MakePoint(441951.725, 9231263.631), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0775'))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 7.6 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0775C>MH_06_0775A', ST_MakeLine(ST_SetSRID(ST_MakePoint(441954.060, 9231248.726), 32749), ST_SetSRID(ST_MakePoint(441951.725, 9231263.631), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 15.1 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0772C>MH_06_0772B', ST_MakeLine(ST_SetSRID(ST_MakePoint(441960.565, 9231236.186), 32749), ST_SetSRID(ST_MakePoint(442003.271, 9231232.128), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 42.9 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0772B>MHJ_06_0772A', ST_MakeLine(ST_SetSRID(ST_MakePoint(442003.271, 9231232.128), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0772A'))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 3 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0771B>MH_06_0771A', ST_MakeLine(ST_SetSRID(ST_MakePoint(442023.214, 9231231.111), 32749), ST_SetSRID(ST_MakePoint(442039.044, 9231235.152), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 16.3 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0771A>MHJ_06_0771', ST_MakeLine(ST_SetSRID(ST_MakePoint(442039.044, 9231235.152), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0771'))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 3 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0770B>MH_06_0770A', ST_MakeLine(ST_SetSRID(ST_MakePoint(442086.197, 9231219.285), 32749), ST_SetSRID(ST_MakePoint(442068.271, 9231226.810), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 19.4 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0770A>MHJ_06_0770', ST_MakeLine(ST_SetSRID(ST_MakePoint(442068.271, 9231226.810), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0770'))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 3.1 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0753B>MH_06_0753A', ST_MakeLine(ST_SetSRID(ST_MakePoint(442108.294, 9231236.977), 32749), ST_SetSRID(ST_MakePoint(442117.875, 9231275.906), 32749))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 40.1 m
INSERT INTO sewer.collecting_pipe (cp_id, geom) VALUES ('MH_06_0753A>MHJ_06_0753', ST_MakeLine(ST_SetSRID(ST_MakePoint(442117.875, 9231275.906), 32749), (SELECT geom FROM sewer.manhole WHERE manhole_id = 'MHJ_06_0753'))) ON CONFLICT (cp_id) DO NOTHING;  -- D200, L 3 m

-- F2. Pipa open trench tidak ada yang Primary (Primary hanya jalur jacking).
UPDATE sewer.lateral_pipe SET pipe_type = 'Tertiary' WHERE method = 'Open Trench' AND pipe_type = 'Primary';

-- G. Semua pipa lateral digambar dari manhole HULU ke HILIR (99 pipa lama tergambar terbalik).
--    Titik belok di tengah garis tetap dipertahankan.
ALTER TABLE sewer.lateral_pipe DISABLE TRIGGER trg_lp_follow;
UPDATE sewer.lateral_pipe l
   SET geom = (SELECT ST_SetPoint(ST_SetPoint(g.o, 0, a.geom), ST_NPoints(g.o) - 1, b.geom)
                 FROM (SELECT CASE WHEN ST_Distance(ST_StartPoint(l.geom), a.geom) > ST_Distance(ST_StartPoint(l.geom), b.geom)
                                   THEN ST_Reverse(l.geom) ELSE l.geom END AS o) g)
  FROM sewer.manhole a, sewer.manhole b
 WHERE a.manhole_id = l.from_mh AND b.manhole_id = l.to_mh
   AND (ST_Distance(ST_StartPoint(l.geom), a.geom) > 0.001 OR ST_Distance(ST_EndPoint(l.geom), b.geom) > 0.001);
ALTER TABLE sewer.lateral_pipe ENABLE TRIGGER trg_lp_follow;
UPDATE sewer.lateral_pipe SET length_as_to_as_m = round(ST_Length(geom)::numeric, 3)
 WHERE abs(coalesce(length_as_to_as_m, 0) - ST_Length(geom)) > 0.01;

-- H. Ujung collecting pipe / persil pipe lama ditempelkan lagi ke pipa lateral dan manhole.
UPDATE sewer.collecting_pipe c SET geom = ST_SetPoint(c.geom, 0, ST_ClosestPoint(l.geom, ST_StartPoint(c.geom)))
  FROM sewer.lateral_pipe l WHERE c.from_type = 'LP' AND c.from_id = l.pipe_id AND ST_Distance(ST_StartPoint(c.geom), l.geom) > 0.01;
UPDATE sewer.collecting_pipe c SET geom = ST_SetPoint(c.geom, ST_NPoints(c.geom) - 1, ST_ClosestPoint(l.geom, ST_EndPoint(c.geom)))
  FROM sewer.lateral_pipe l WHERE c.to_type = 'LP' AND c.to_id = l.pipe_id AND ST_Distance(ST_EndPoint(c.geom), l.geom) > 0.01;
UPDATE sewer.persil_pipe c SET geom = ST_SetPoint(c.geom, 0, ST_ClosestPoint(l.geom, ST_StartPoint(c.geom)))
  FROM sewer.lateral_pipe l WHERE c.from_type = 'LP' AND c.from_id = l.pipe_id AND ST_Distance(ST_StartPoint(c.geom), l.geom) > 0.01;
UPDATE sewer.persil_pipe c SET geom = ST_SetPoint(c.geom, ST_NPoints(c.geom) - 1, ST_ClosestPoint(l.geom, ST_EndPoint(c.geom)))
  FROM sewer.lateral_pipe l WHERE c.to_type = 'LP' AND c.to_id = l.pipe_id AND ST_Distance(ST_EndPoint(c.geom), l.geom) > 0.01;
UPDATE sewer.collecting_pipe c SET geom = ST_SetPoint(c.geom, 0, m.geom)
  FROM sewer.manhole m WHERE c.from_type = 'MH' AND c.from_id = m.manhole_id AND ST_Distance(ST_StartPoint(c.geom), m.geom) > 0.01
   AND c.cp_id IN (SELECT cp_id FROM sewer.bak_collecting_pipe_20261214);
UPDATE sewer.collecting_pipe c SET geom = ST_SetPoint(c.geom, ST_NPoints(c.geom) - 1, m.geom)
  FROM sewer.manhole m WHERE c.to_type = 'MH' AND c.to_id = m.manhole_id AND ST_Distance(ST_EndPoint(c.geom), m.geom) > 0.01
   AND c.cp_id IN (SELECT cp_id FROM sewer.bak_collecting_pipe_20261214);

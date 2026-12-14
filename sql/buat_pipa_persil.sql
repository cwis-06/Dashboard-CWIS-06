-- =====================================================================
-- Pipa persil otomatis CWIS-06 (14 Desember 2026, revisi 3)
-- Dipakai untuk house inlet yang TIDAK punya pipa persil di CAD
-- (pipa dari CAD dimasukkan lebih dulu oleh sql\persil_dari_cad.sql).
-- Aturan:
--   * Hanya ke pipa lateral OPEN TRENCH. Tidak ke pipa collecting dan
--     tidak ke pipa jacking.
--   * Garis TEGAK LURUS ke pipa terdekat (jalur terpendek), bukan dipaksa
--     masuk ke IC atau manhole. Titik tegak lurus didahulukan; titik di
--     ujung pipa (tikungan) dihitung 5 m lebih jauh.
--   * Jarak maksimum: maks_m meter. Lebih jauh dari itu dilewati (dilaporkan).
-- Pipa persil buatan tangan (di QGIS) tidak disentuh, dan house inlet yang
-- sudah punya pipa persil tidak dibuatkan lagi.
-- Pipa otomatis diberi kode PP-AUTO-<hi_id> dan dibuat ulang setiap dijalankan.
-- =====================================================================
DROP FUNCTION IF EXISTS sewer.buat_persil(numeric, numeric);
CREATE OR REPLACE FUNCTION sewer.buat_persil(maks_m numeric DEFAULT 15)
RETURNS TABLE (hasil text, jumlah bigint)
LANGUAGE plpgsql AS $$
BEGIN
    DELETE FROM sewer.persil_pipe WHERE pp_id LIKE 'PP-AUTO-%';

    DROP TABLE IF EXISTS _persil;
    CREATE TEMP TABLE _persil ON COMMIT DROP AS
    SELECT h.hi_id, h.geom AS hg, t.pt, t.d, t.tegak
      FROM sewer.house_inlet h
      LEFT JOIN LATERAL (
            SELECT k.pt, k.d, (k.f * k.len > 0.2 AND (1 - k.f) * k.len > 0.2) AS tegak FROM (
                SELECT ST_ClosestPoint(l.geom, h.geom) AS pt, ST_Distance(l.geom, h.geom) AS d,
                       ST_LineLocatePoint(l.geom, h.geom) AS f, ST_Length(l.geom) AS len
                  FROM sewer.lateral_pipe l
                 WHERE l.method = 'Open Trench' AND ST_DWithin(l.geom, h.geom, maks_m)
            ) k
             ORDER BY k.d + CASE WHEN k.f * k.len > 0.2 AND (1 - k.f) * k.len > 0.2 THEN 0 ELSE 5 END, k.d
             LIMIT 1
      ) t ON true
     WHERE NOT EXISTS (SELECT 1 FROM sewer.persil_pipe p
                        WHERE p.from_id = h.hi_id OR p.to_id = h.hi_id);

    INSERT INTO sewer.persil_pipe (pp_id, geom)
    SELECT 'PP-AUTO-' || hi_id, ST_MakeLine(hg, pt)
      FROM _persil WHERE pt IS NOT NULL AND d > 0.05;

    RETURN QUERY
    SELECT 'Otomatis ke pipa lateral open trench', count(*) FROM _persil WHERE pt IS NOT NULL AND d > 0.05
    UNION ALL SELECT '  (di antaranya tidak tegak lurus, di tikungan/ujung pipa)', count(*) FROM _persil WHERE pt IS NOT NULL AND NOT tegak AND d > 0.05
    UNION ALL SELECT 'Sudah menempel di pipa (tidak perlu garis)', count(*) FROM _persil WHERE d <= 0.05
    UNION ALL SELECT 'Dilewati: tidak ada pipa open trench dalam jarak batas', count(*) FROM _persil WHERE pt IS NULL;
END $$;

-- buat_persil(jarak maksimum dalam meter)
SELECT * FROM sewer.buat_persil(15);

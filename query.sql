SELECT sr.refId
FROM service_request sr
JOIN layanan.tindakan_medis tm ON sr.refId = tm.ID
WHERE tm.TANGGAL >= ':START_DATE'
  AND tm.TANGGAL < STR_TO_DATE(
        CONCAT(
            DATE_SUB(CURDATE(), INTERVAL 4 DAY),
            ' 00:00:00'
        ),
        '%Y-%m-%d %H:%i:%s'
      )
  AND tm.STATUS = 1
  AND sr.refId > ':LAST_ACN'
  AND sr.identifier LIKE '%ACSN%'
  AND NOT sr.id IS NULL
ORDER BY sr.refId ASC
LIMIT :LIMIT;
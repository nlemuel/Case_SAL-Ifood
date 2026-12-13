WITH estadias AS (
    SELECT
        CAST(ano_chegada AS INTEGER) AS ano,
        CAST(mes_chegada AS INTEGER) AS mes,
        CAST(nro_noites_fds AS INTEGER) AS noites_fds,
        CAST(nro_noites_dds AS INTEGER) AS noites_dds
    FROM dadosHotel_raw
    WHERE status_reserva = 'Confirmada'
      AND (
             (CAST(ano_chegada AS INTEGER) = 2015
              AND CAST(mes_chegada AS INTEGER) BETWEEN 7 AND 12)
          OR CAST(ano_chegada AS INTEGER) = 2016
          OR (CAST(ano_chegada AS INTEGER) = 2017
              AND CAST(mes_chegada AS INTEGER) BETWEEN 1 AND 6)
      )
),
mensal AS (
    SELECT
        CASE
            WHEN (ano = 2015 AND mes >= 7)
              OR (ano = 2016 AND mes <= 6)
                THEN '2015-2016'
            ELSE '2016-2017'
        END AS periodo,
        mes,
        COUNT(*) AS estadias_concluidas,
        AVG(noites_fds) AS media_noites_fds,
        MAX(noites_fds) AS max_noites_fds,
        AVG(noites_dds) AS media_noites_dds,
        MAX(noites_dds) AS max_noites_dds
    FROM estadias
    GROUP BY periodo, mes
),
comparacao AS (
    SELECT
        mes,

        MAX(CASE WHEN periodo = '2015-2016'
                 THEN estadias_concluidas END) AS estadias_15_16,
        MAX(CASE WHEN periodo = '2016-2017'
                 THEN estadias_concluidas END) AS estadias_16_17,

        MAX(CASE WHEN periodo = '2015-2016'
                 THEN media_noites_fds END) AS media_fds_15_16,
        MAX(CASE WHEN periodo = '2016-2017'
                 THEN media_noites_fds END) AS media_fds_16_17,

        MAX(CASE WHEN periodo = '2015-2016'
                 THEN max_noites_fds END) AS max_fds_15_16,
        MAX(CASE WHEN periodo = '2016-2017'
                 THEN max_noites_fds END) AS max_fds_16_17,

        MAX(CASE WHEN periodo = '2015-2016'
                 THEN media_noites_dds END) AS media_dds_15_16,
        MAX(CASE WHEN periodo = '2016-2017'
                 THEN media_noites_dds END) AS media_dds_16_17,

        MAX(CASE WHEN periodo = '2015-2016'
                 THEN max_noites_dds END) AS max_dds_15_16,
        MAX(CASE WHEN periodo = '2016-2017'
                 THEN max_noites_dds END) AS max_dds_16_17

    FROM mensal
    GROUP BY mes
)
SELECT
    mes,

    estadias_15_16,
    estadias_16_17,
    ROUND(
        100.0 * (estadias_16_17 - estadias_15_16)
        / NULLIF(estadias_15_16, 0),
        1
    ) AS yoy_estadias_pct,

    ROUND(media_fds_15_16, 2) AS media_fds_15_16,
    ROUND(media_fds_16_17, 2) AS media_fds_16_17,
    ROUND(
        100.0 * (media_fds_16_17 - media_fds_15_16)
        / NULLIF(media_fds_15_16, 0),
        1
    ) AS yoy_media_fds_pct,

    max_fds_15_16,
    max_fds_16_17,
    ROUND(
        100.0 * (max_fds_16_17 - max_fds_15_16)
        / NULLIF(max_fds_15_16, 0),
        1
    ) AS yoy_max_fds_pct,

    ROUND(media_dds_15_16, 2) AS media_dds_15_16,
    ROUND(media_dds_16_17, 2) AS media_dds_16_17,
    ROUND(
        100.0 * (media_dds_16_17 - media_dds_15_16)
        / NULLIF(media_dds_15_16, 0),
        1
    ) AS yoy_media_dds_pct,

    max_dds_15_16,
    max_dds_16_17,
    ROUND(
        100.0 * (max_dds_16_17 - max_dds_15_16)
        / NULLIF(max_dds_15_16, 0),
        1
    ) AS yoy_max_dds_pct

FROM comparacao
ORDER BY mes;
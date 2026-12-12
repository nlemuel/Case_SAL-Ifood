WITH reservas AS (
    SELECT
        CAST(ano_chegada AS INTEGER) AS ano,
        CAST(mes_chegada AS INTEGER) AS mes,
        status_reserva,

        CAST(
            NULLIF(
                NULLIF(TRIM(receita_por_noite), ''),
                'NULL'
            ) AS REAL
        ) AS diaria,

        CAST(nro_noites_fds AS INTEGER)
          + CAST(nro_noites_dds AS INTEGER) AS noites

    FROM dadosHotel_raw
),
periodos AS (
    SELECT
        CASE
            WHEN (ano * 100 + mes) BETWEEN 201507 AND 201606
                THEN '2015-07 a 2016-06'
            WHEN (ano * 100 + mes) BETWEEN 201607 AND 201706
                THEN '2016-07 a 2017-06'
        END AS periodo,
        status_reserva,
        diaria,
        noites
    FROM reservas
)
SELECT
    periodo,
    COUNT(*) AS quantidade_reservas,

    ROUND(
        SUM(CASE
            WHEN diaria IS NOT NULL
            THEN diaria * noites
        END),
        2
    ) AS valor_estimado_todos_status,

    ROUND(
        SUM(CASE
            WHEN status_reserva = 'Confirmada'
            THEN diaria * noites
        END),
        2
    ) AS valor_estimado_estadias_concluidas,

    SUM(CASE
        WHEN status_reserva = 'Confirmada'
         AND diaria IS NULL
        THEN 1 ELSE 0
    END) AS confirmadas_sem_diaria

FROM periodos
WHERE periodo IS NOT NULL
GROUP BY periodo
ORDER BY periodo;
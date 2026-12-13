WITH base AS (
    SELECT
        CAST(ano_chegada AS INTEGER) AS ano,
        CAST(mes_chegada AS INTEGER) AS mes,
        tipo_pgto,
        status_reserva
    FROM dadosHotel_raw
    WHERE
           (CAST(ano_chegada AS INTEGER) = 2015
            AND CAST(mes_chegada AS INTEGER) BETWEEN 7 AND 12)
        OR CAST(ano_chegada AS INTEGER) = 2016
        OR (CAST(ano_chegada AS INTEGER) = 2017
            AND CAST(mes_chegada AS INTEGER) BETWEEN 1 AND 6)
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
        tipo_pgto,

        SUM(CASE WHEN status_reserva = 'Confirmada'
                 THEN 1 ELSE 0 END) AS estadias_concluidas,

        SUM(CASE WHEN status_reserva = 'Cancelada'
                 THEN 1 ELSE 0 END) AS cancelamentos,

        SUM(CASE WHEN status_reserva = 'Ausente'
                 THEN 1 ELSE 0 END) AS ausencias

    FROM base
    GROUP BY periodo, mes, tipo_pgto
),
comparacao AS (
    SELECT
        mes,
        tipo_pgto,

        MAX(CASE WHEN periodo = '2015-2016'
                 THEN estadias_concluidas END) AS estadias_15_16,
        MAX(CASE WHEN periodo = '2016-2017'
                 THEN estadias_concluidas END) AS estadias_16_17,

        MAX(CASE WHEN periodo = '2015-2016'
                 THEN cancelamentos END) AS cancelamentos_15_16,
        MAX(CASE WHEN periodo = '2016-2017'
                 THEN cancelamentos END) AS cancelamentos_16_17,

        MAX(CASE WHEN periodo = '2015-2016'
                 THEN ausencias END) AS ausencias_15_16,
        MAX(CASE WHEN periodo = '2016-2017'
                 THEN ausencias END) AS ausencias_16_17

    FROM mensal
    GROUP BY mes, tipo_pgto
)
SELECT
    mes,
    tipo_pgto,

    estadias_15_16,
    estadias_16_17,
    ROUND(
        100.0 * (estadias_16_17 - estadias_15_16)
        / NULLIF(estadias_15_16, 0),
        1
    ) AS yoy_estadias_pct,

    cancelamentos_15_16,
    cancelamentos_16_17,
    ROUND(
        100.0 * (cancelamentos_16_17 - cancelamentos_15_16)
        / NULLIF(cancelamentos_15_16, 0),
        1
    ) AS yoy_cancelamentos_pct,

    ausencias_15_16,
    ausencias_16_17,
    ROUND(
        100.0 * (ausencias_16_17 - ausencias_15_16)
        / NULLIF(ausencias_15_16, 0),
        1
    ) AS yoy_ausencias_pct

FROM comparacao
ORDER BY mes, estadias_16_17 DESC, tipo_pgto;
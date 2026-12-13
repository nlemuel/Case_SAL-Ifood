WITH base AS (
    SELECT
        CAST(ano_chegada AS INTEGER) AS ano,
        CAST(mes_chegada AS INTEGER) AS mes,

        CASE
            WHEN (CAST(ano_chegada AS INTEGER) = 2015
                  AND CAST(mes_chegada AS INTEGER) >= 7)
              OR (CAST(ano_chegada AS INTEGER) = 2016
                  AND CAST(mes_chegada AS INTEGER) <= 6)
                THEN '2015-2016'
            ELSE '2016-2017'
        END AS periodo,

        CASE
            WHEN alimentacao IN ('SC', 'Undefined')
                THEN 'Sem alimentação'
            WHEN TRIM(alimentacao) = ''
                THEN 'Não informado'
            ELSE TRIM(alimentacao)
        END AS tipo_alimentacao,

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
        mes,
        tipo_alimentacao,
        periodo,
        COUNT(*) AS pedidos_registrados,
        SUM(CASE
            WHEN status_reserva = 'Confirmada' THEN 1
            ELSE 0
        END) AS estadias_concluidas
    FROM base
    GROUP BY mes, tipo_alimentacao, periodo
),
comparacao AS (
    SELECT
        mes,
        tipo_alimentacao,

        COALESCE(MAX(CASE
            WHEN periodo = '2015-2016' THEN pedidos_registrados
        END), 0) AS pedidos_15_16,

        COALESCE(MAX(CASE
            WHEN periodo = '2016-2017' THEN pedidos_registrados
        END), 0) AS pedidos_16_17,

        COALESCE(MAX(CASE
            WHEN periodo = '2015-2016' THEN estadias_concluidas
        END), 0) AS estadias_15_16,

        COALESCE(MAX(CASE
            WHEN periodo = '2016-2017' THEN estadias_concluidas
        END), 0) AS estadias_16_17

    FROM mensal
    GROUP BY mes, tipo_alimentacao
)
SELECT
    mes,
      CASE mes
        WHEN 1 THEN 'jan'
        WHEN 2 THEN 'fev'
        WHEN 3 THEN 'mar'
        WHEN 4 THEN 'abr'
        WHEN 5 THEN 'mai'
        WHEN 6 THEN 'jun'
        WHEN 7 THEN 'jul'
        WHEN 8 THEN 'ago'
        WHEN 9 THEN 'set'
        WHEN 10 THEN 'out'
        WHEN 11 THEN 'nov'
        WHEN 12 THEN 'dez'
    END AS nome_mes,
    tipo_alimentacao,
    pedidos_15_16,
    pedidos_16_17,
    estadias_15_16,
    estadias_16_17,

    ROUND(
        100.0 * (estadias_16_17 - estadias_15_16)
        / NULLIF(estadias_15_16, 0),
        1
    ) AS yoy_estadias_concluidas_pct

FROM comparacao
ORDER BY mes, estadias_16_17 DESC;
WITH base AS (
    SELECT
        CAST(ano_chegada AS INTEGER) AS ano,
        CAST(mes_chegada AS INTEGER) AS mes,
        status_reserva,
        CAST(cliente_recorrente AS INTEGER) AS cliente_recorrente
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
        COUNT(*) AS total_pedidos,

        SUM(CASE WHEN status_reserva = 'Confirmada'
                 THEN 1 ELSE 0 END) AS confirmados,

        SUM(CASE WHEN status_reserva = 'Cancelada'
                 THEN 1 ELSE 0 END) AS cancelados,

        SUM(CASE WHEN status_reserva = 'Ausente'
                 THEN 1 ELSE 0 END) AS ausentes,

        SUM(CASE WHEN cliente_recorrente = 1
                 THEN 1 ELSE 0 END) AS pedidos_recorrentes

    FROM base
    GROUP BY periodo, mes
),
comparacao AS (
    SELECT
        mes,

        MAX(CASE WHEN periodo = '2015-2016'
                 THEN total_pedidos END) AS total_15_16,
        MAX(CASE WHEN periodo = '2016-2017'
                 THEN total_pedidos END) AS total_16_17,

        MAX(CASE WHEN periodo = '2015-2016'
                 THEN confirmados END) AS confirmados_15_16,
        MAX(CASE WHEN periodo = '2016-2017'
                 THEN confirmados END) AS confirmados_16_17,

        MAX(CASE WHEN periodo = '2015-2016'
                 THEN cancelados END) AS cancelados_15_16,
        MAX(CASE WHEN periodo = '2016-2017'
                 THEN cancelados END) AS cancelados_16_17,

        MAX(CASE WHEN periodo = '2015-2016'
                 THEN ausentes END) AS ausentes_15_16,
        MAX(CASE WHEN periodo = '2016-2017'
                 THEN ausentes END) AS ausentes_16_17,

        MAX(CASE WHEN periodo = '2015-2016'
                 THEN pedidos_recorrentes END) AS recorrentes_15_16,
        MAX(CASE WHEN periodo = '2016-2017'
                 THEN pedidos_recorrentes END) AS recorrentes_16_17

    FROM mensal
    GROUP BY mes
)
SELECT
    mes,
    total_15_16,
    total_16_17,

    ROUND(
        100.0 * (total_16_17 - total_15_16)
        / NULLIF(total_15_16, 0),
        1
    ) AS yoy_total_pct,

    confirmados_15_16,
    confirmados_16_17,
    ROUND(
        100.0 * (confirmados_16_17 - confirmados_15_16)
        / NULLIF(confirmados_15_16, 0),
        1
    ) AS yoy_confirmados_pct,

    cancelados_15_16,
    cancelados_16_17,
    ROUND(
        100.0 * (cancelados_16_17 - cancelados_15_16)
        / NULLIF(cancelados_15_16, 0),
        1
    ) AS yoy_cancelados_pct,

    ausentes_15_16,
    ausentes_16_17,
    ROUND(
        100.0 * (ausentes_16_17 - ausentes_15_16)
        / NULLIF(ausentes_15_16, 0),
        1
    ) AS yoy_ausentes_pct,

    recorrentes_15_16,
    recorrentes_16_17,
    ROUND(
        100.0 * (recorrentes_16_17 - recorrentes_15_16)
        / NULLIF(recorrentes_15_16, 0),
        1
    ) AS yoy_recorrentes_pct

FROM comparacao
ORDER BY (mes + 5) % 12;
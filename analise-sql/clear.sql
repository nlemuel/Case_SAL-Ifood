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
anual AS (
    SELECT
        CASE
            WHEN (ano = 2015 AND mes >= 7)
              OR (ano = 2016 AND mes <= 6)
                THEN '2015-2016'
            ELSE '2016-2017'
        END AS periodo,

        CASE
            WHEN (ano = 2015 AND mes >= 7)
              OR (ano = 2016 AND mes <= 6)
                THEN 1
            ELSE 2
        END AS ordem,

        COUNT(*) AS total_pedidos,

        SUM(CASE WHEN status_reserva = 'Confirmada'
                 THEN 1 ELSE 0 END) AS pedidos_confirmados,

        SUM(CASE WHEN status_reserva = 'Cancelada'
                 THEN 1 ELSE 0 END) AS pedidos_cancelados,

        SUM(CASE WHEN status_reserva = 'Ausente'
                 THEN 1 ELSE 0 END) AS pedidos_ausentes,

        SUM(CASE WHEN cliente_recorrente = 1
                 THEN 1 ELSE 0 END) AS pedidos_recorrentes

    FROM base
    GROUP BY periodo, ordem
)
SELECT
    atual.periodo,
    atual.total_pedidos,
    atual.pedidos_confirmados,
    atual.pedidos_cancelados,
    atual.pedidos_ausentes,
    atual.pedidos_recorrentes,

    ROUND(
        100.0 * (atual.total_pedidos - anterior.total_pedidos)
        / NULLIF(anterior.total_pedidos, 0),
        1
    ) AS yoy_total_pedidos_pct,

    ROUND(
        100.0 * (atual.pedidos_confirmados - anterior.pedidos_confirmados)
        / NULLIF(anterior.pedidos_confirmados, 0),
        1
    ) AS yoy_confirmados_pct,

    ROUND(
        100.0 * (atual.pedidos_cancelados - anterior.pedidos_cancelados)
        / NULLIF(anterior.pedidos_cancelados, 0),
        1
    ) AS yoy_cancelados_pct,

    ROUND(
        100.0 * (atual.pedidos_ausentes - anterior.pedidos_ausentes)
        / NULLIF(anterior.pedidos_ausentes, 0),
        1
    ) AS yoy_ausentes_pct,

    ROUND(
        100.0 * (atual.pedidos_recorrentes - anterior.pedidos_recorrentes)
        / NULLIF(anterior.pedidos_recorrentes, 0),
        1
    ) AS yoy_recorrentes_pct

FROM anual AS atual
LEFT JOIN anual AS anterior
    ON anterior.ordem = atual.ordem - 1
ORDER BY atual.ordem;
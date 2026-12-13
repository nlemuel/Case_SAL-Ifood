WITH base AS (
    SELECT
        CAST(ano_chegada AS INTEGER) AS ano,
        CAST(mes_chegada AS INTEGER) AS mes,
        status_reserva,
        CAST(cliente_recorrente AS INTEGER) AS cliente_recorrente,
        CAST(
            REPLACE(
                NULLIF(NULLIF(TRIM(receita_por_noite), ''), 'NULL'),
                ',',
                '.'
            ) AS REAL
        ) AS diaria,
        CAST(nro_noites_fds AS INTEGER)
          + CAST(nro_noites_dds AS INTEGER) AS noites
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
                 THEN 1 ELSE 0 END) AS pedidos_recorrentes,
        ROUND(SUM(CASE
            WHEN status_reserva = 'Confirmada'
            THEN diaria * noites
        END), 2) AS receita_estimada

    FROM base
    GROUP BY periodo, ordem
)
SELECT
    atual.periodo,

    atual.total_pedidos,
    ROUND(
        100.0 * (atual.total_pedidos - anterior.total_pedidos)
        / NULLIF(anterior.total_pedidos, 0),
        1
    ) AS yoy_total_pedidos_pct,

    atual.pedidos_confirmados,
    ROUND(
        100.0 * (atual.pedidos_confirmados - anterior.pedidos_confirmados)
        / NULLIF(anterior.pedidos_confirmados, 0),
        1
    ) AS yoy_pedidos_confirmados_pct,

    atual.pedidos_cancelados,
    ROUND(
        100.0 * (atual.pedidos_cancelados - anterior.pedidos_cancelados)
        / NULLIF(anterior.pedidos_cancelados, 0),
        1
    ) AS yoy_pedidos_cancelados_pct,

    atual.pedidos_ausentes,
    ROUND(
        100.0 * (atual.pedidos_ausentes - anterior.pedidos_ausentes)
        / NULLIF(anterior.pedidos_ausentes, 0),
        1
    ) AS yoy_pedidos_ausentes_pct,

    atual.pedidos_recorrentes,
    ROUND(
        100.0 * (atual.pedidos_recorrentes - anterior.pedidos_recorrentes)
        / NULLIF(anterior.pedidos_recorrentes, 0),
        1
    ) AS yoy_pedidos_recorrentes_pct,

    atual.receita_estimada,
    ROUND(
        100.0 * (atual.receita_estimada - anterior.receita_estimada)
        / NULLIF(anterior.receita_estimada, 0),
        1
    ) AS yoy_receita_pct

FROM anual AS atual
LEFT JOIN anual AS anterior
    ON anterior.ordem = atual.ordem - 1
ORDER BY atual.ordem;
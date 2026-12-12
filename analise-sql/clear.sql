WITH reservas AS (
    SELECT
        CASE
            WHEN (CAST(ano_chegada AS INTEGER) = 2015
                  AND CAST(mes_chegada AS INTEGER) >= 7)
              OR (CAST(ano_chegada AS INTEGER) = 2016
                  AND CAST(mes_chegada AS INTEGER) <= 6)
                THEN '2015-07 a 2016-06'

            WHEN (CAST(ano_chegada AS INTEGER) = 2016
                  AND CAST(mes_chegada AS INTEGER) >= 7)
              OR (CAST(ano_chegada AS INTEGER) = 2017
                  AND CAST(mes_chegada AS INTEGER) <= 6)
                THEN '2016-07 a 2017-06'
        END AS periodo,
        status_reserva,
        CAST(cliente_recorrente AS INTEGER) AS cliente_recorrente
    FROM dadosHotel_raw
)
SELECT
    periodo,
    COUNT(*) AS total_pedidos,

    SUM(CASE
        WHEN status_reserva = 'Confirmada' THEN 1
        ELSE 0
    END) AS pedidos_confirmados,

    SUM(CASE
        WHEN status_reserva = 'Cancelada' THEN 1
        ELSE 0
    END) AS pedidos_cancelados,

    SUM(CASE
        WHEN status_reserva = 'Ausente' THEN 1
        ELSE 0
    END) AS pedidos_ausentes,

    SUM(CASE
        WHEN cliente_recorrente = 1 THEN 1
        ELSE 0
    END) AS pedidos_de_clientes_recorrentes

FROM reservas
WHERE periodo IS NOT NULL
GROUP BY periodo
ORDER BY periodo;
WITH pedidos AS (
    SELECT
        CAST(ano_chegada AS INTEGER) AS ano,
        CAST(mes_chegada AS INTEGER) AS mes,
        CAST(adultos AS INTEGER) AS adultos,
        CAST(criancas AS INTEGER) AS criancas,
        CAST(bebes AS INTEGER) AS bebes,
        status_reserva,

        CASE
            WHEN (CAST(ano_chegada AS INTEGER) = 2015
                  AND CAST(mes_chegada AS INTEGER) >= 7)
              OR (CAST(ano_chegada AS INTEGER) = 2016
                  AND CAST(mes_chegada AS INTEGER) <= 6)
                THEN '2015-2016'
            ELSE '2016-2017'
        END AS periodo,

        CASE
            WHEN CAST(adultos AS INTEGER) > 0
             AND CAST(criancas AS INTEGER) = 0
             AND CAST(bebes AS INTEGER) = 0
                THEN 'Apenas adultos'
            WHEN CAST(adultos AS INTEGER) > 0
             AND (CAST(criancas AS INTEGER) > 0
                  OR CAST(bebes AS INTEGER) > 0)
                THEN 'Adultos com crianças e/ou bebês'
            ELSE 'Sem adultos registrados'
        END AS perfil_reserva

    FROM dadosHotel_raw
    WHERE
           (CAST(ano_chegada AS INTEGER) = 2015
            AND CAST(mes_chegada AS INTEGER) BETWEEN 7 AND 12)
        OR CAST(ano_chegada AS INTEGER) = 2016
        OR (CAST(ano_chegada AS INTEGER) = 2017
            AND CAST(mes_chegada AS INTEGER) BETWEEN 1 AND 6)
)
SELECT
    periodo,
    perfil_reserva,
    COUNT(*) AS pedidos,
    SUM(CASE
        WHEN status_reserva = 'Confirmada' THEN 1
        ELSE 0
    END) AS pedidos_concluidos,
    SUM(CASE
    WHEN status_reserva = 'Cancelada' THEN 1
    ELSE 0
END) AS pedidos_cancelados,

SUM(CASE
    WHEN status_reserva = 'Ausente' THEN 1
    ELSE 0
END) AS pedidos_ausentes,
ROUND(
    100.0 * SUM(CASE
        WHEN status_reserva = 'Cancelada' THEN 1
        ELSE 0
    END) / NULLIF(COUNT(*), 0),
    1
) AS pct_pedidos_cancelados,

ROUND(
    100.0 * SUM(CASE
        WHEN status_reserva = 'Ausente' THEN 1
        ELSE 0
    END) / NULLIF(COUNT(*), 0),
    1
) AS pct_pedidos_ausentes,
    ROUND(
        100.0 * SUM(CASE
            WHEN status_reserva = 'Confirmada' THEN 1
            ELSE 0
        END) / NULLIF(COUNT(*), 0),
        1
    ) AS pct_pedidos_concluidos
FROM pedidos
GROUP BY periodo, perfil_reserva
ORDER BY periodo, pedidos DESC;
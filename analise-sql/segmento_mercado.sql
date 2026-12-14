WITH base AS (
    SELECT
        CAST(ano_chegada AS INTEGER) AS ano,
        CAST(mes_chegada AS INTEGER) AS mes,
        segmento_mercado,
        status_reserva,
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
receita_segmento AS (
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

        COALESCE(NULLIF(TRIM(segmento_mercado), ''), 'Não informado')
            AS segmento_mercado,

        SUM(CASE
            WHEN status_reserva = 'Confirmada'
            THEN diaria * noites
        END) AS receita_estimada

    FROM base
    GROUP BY periodo, ordem, segmento_mercado
),
total_periodo AS (
    SELECT
        periodo,
        SUM(receita_estimada) AS receita_total
    FROM receita_segmento
    GROUP BY periodo
),
participacao AS (
    SELECT
        rs.periodo,
        rs.ordem,
        rs.segmento_mercado,
        rs.receita_estimada,
        100.0 * rs.receita_estimada
            / NULLIF(tp.receita_total, 0) AS pct_faturamento
    FROM receita_segmento AS rs
    JOIN total_periodo AS tp
        ON rs.periodo = tp.periodo
)
SELECT
    atual.periodo,
    atual.segmento_mercado,
    ROUND(atual.receita_estimada, 2) AS receita_estimada,
    ROUND(atual.pct_faturamento, 1) AS pct_faturamento_periodo,

    ROUND(
        100.0 * (atual.receita_estimada - anterior.receita_estimada)
        / NULLIF(anterior.receita_estimada, 0),
        1
    ) AS yoy_receita_pct,

    ROUND(
        atual.pct_faturamento - anterior.pct_faturamento,
        1
    ) AS variacao_participacao_pp

FROM participacao AS atual
LEFT JOIN participacao AS anterior
    ON anterior.segmento_mercado = atual.segmento_mercado
   AND anterior.ordem = atual.ordem - 1
ORDER BY atual.ordem, atual.receita_estimada DESC;
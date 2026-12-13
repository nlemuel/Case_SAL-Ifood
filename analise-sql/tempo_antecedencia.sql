WITH base AS (
    SELECT
        CAST(ano_chegada AS INTEGER) AS ano,
        CAST(mes_chegada AS INTEGER) AS mes,
        CAST(tempo_antecedencia AS INTEGER) AS dias_antecedencia,
        status_reserva,

        CASE
            WHEN (CAST(ano_chegada AS INTEGER) = 2015
                  AND CAST(mes_chegada AS INTEGER) >= 7)
              OR (CAST(ano_chegada AS INTEGER) = 2016
                  AND CAST(mes_chegada AS INTEGER) <= 6)
                THEN '2015-2016'
            ELSE '2016-2017'
        END AS periodo,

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
receita_mensal AS (
    SELECT
        periodo,
        ano,
        mes,
        SUM(CASE
            WHEN status_reserva = 'Confirmada'
            THEN diaria * noites
        END) AS receita_estimada
    FROM base
    GROUP BY periodo, ano, mes
),
ranking_meses AS (
    SELECT
        periodo,
        ano,
        mes,
        receita_estimada,

        ROW_NUMBER() OVER (
            PARTITION BY periodo
            ORDER BY receita_estimada DESC, ano, mes
        ) AS ranking_maior,

        ROW_NUMBER() OVER (
            PARTITION BY periodo
            ORDER BY receita_estimada ASC, ano, mes
        ) AS ranking_menor

    FROM receita_mensal
),
meses_selecionados AS (
    SELECT
        periodo,
        ano,
        mes,
        receita_estimada,
        'Top 3 receita' AS grupo_receita
    FROM ranking_meses
    WHERE ranking_maior <= 3

    UNION ALL

    SELECT
        periodo,
        ano,
        mes,
        receita_estimada,
        '3 menores receitas' AS grupo_receita
    FROM ranking_meses
    WHERE ranking_menor <= 3
),
pedidos_selecionados AS (
    SELECT
        b.periodo,
        b.ano,
        b.mes,
        b.dias_antecedencia,
        b.status_reserva,
        m.grupo_receita,
        m.receita_estimada,

        CASE
            WHEN b.dias_antecedencia IS NULL THEN 'Sem informação'
            WHEN b.dias_antecedencia < 0 THEN 'Negativa - verificar'
            WHEN b.dias_antecedencia <= 7 THEN '00-07 dias'
            WHEN b.dias_antecedencia <= 30 THEN '08-30 dias'
            WHEN b.dias_antecedencia <= 90 THEN '31-90 dias'
            WHEN b.dias_antecedencia <= 180 THEN '91-180 dias'
            WHEN b.dias_antecedencia <= 365 THEN '181-365 dias'
            ELSE 'Mais de 365 dias'
        END AS faixa_antecedencia,

        CASE
            WHEN b.dias_antecedencia IS NULL THEN 7
            WHEN b.dias_antecedencia < 0 THEN 8
            WHEN b.dias_antecedencia <= 7 THEN 1
            WHEN b.dias_antecedencia <= 30 THEN 2
            WHEN b.dias_antecedencia <= 90 THEN 3
            WHEN b.dias_antecedencia <= 180 THEN 4
            WHEN b.dias_antecedencia <= 365 THEN 5
            ELSE 6
        END AS ordem_faixa

    FROM base AS b
    JOIN meses_selecionados AS m
        ON b.periodo = m.periodo
       AND b.ano = m.ano
       AND b.mes = m.mes
),
resumo_faixas AS (
    SELECT
        periodo,
        grupo_receita,
        ano,
        mes,
        receita_estimada,
        faixa_antecedencia,
        ordem_faixa,
        COUNT(*) AS pedidos_na_faixa,

        SUM(CASE WHEN status_reserva = 'Confirmada'
                 THEN 1 ELSE 0 END) AS concluidos,

        SUM(CASE WHEN status_reserva = 'Cancelada'
                 THEN 1 ELSE 0 END) AS cancelados,

        SUM(CASE WHEN status_reserva = 'Ausente'
                 THEN 1 ELSE 0 END) AS ausentes

    FROM pedidos_selecionados
    GROUP BY
        periodo, grupo_receita, ano, mes, receita_estimada,
        faixa_antecedencia, ordem_faixa
),
total_mes AS (
    SELECT
        periodo,
        ano,
        mes,
        COUNT(*) AS total_pedidos_mes,
        SUM(CASE
            WHEN status_reserva = 'Confirmada' THEN 1
            ELSE 0
        END) AS total_concluidos_mes
    FROM base
    GROUP BY periodo, ano, mes
)
SELECT
    r.periodo,
    r.grupo_receita,
    printf('%02d/%04d', r.mes, r.ano) AS mes,
    ROUND(r.receita_estimada, 2) AS receita_estimada,
    r.faixa_antecedencia,
    r.pedidos_na_faixa,
    r.concluidos AS pedidos_concluidos_na_faixa,

    ROUND(
        100.0 * r.pedidos_na_faixa / NULLIF(t.total_pedidos_mes, 0), 1) 
        AS pct_pedidos_no_mes,

    ROUND(100.0 * r.concluidos / NULLIF(r.pedidos_na_faixa, 0), 1)
        AS pct_concluidos,

    ROUND(100.0 * r.concluidos / NULLIF(t.total_concluidos_mes, 0), 1)
        AS pct_dos_concluidos_no_mes,

    ROUND(100.0 * r.cancelados / NULLIF(r.pedidos_na_faixa, 0), 1)
        AS pct_cancelados,

    ROUND(100.0 * r.ausentes / NULLIF(r.pedidos_na_faixa, 0), 1)
        AS pct_ausentes

FROM resumo_faixas AS r
JOIN total_mes AS t
    ON r.periodo = t.periodo
   AND r.ano = t.ano
   AND r.mes = t.mes
ORDER BY
    r.periodo,
    r.grupo_receita,
    r.ano,
    r.mes,
    r.ordem_faixa;
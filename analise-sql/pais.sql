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

        CASE
            WHEN pais IS NULL
              OR TRIM(pais) = ''
              OR UPPER(TRIM(pais)) = 'NULL'
                THEN 'País desconhecido'
            ELSE UPPER(TRIM(pais))
        END AS pais

    FROM dadosHotel_raw
    WHERE
           (CAST(ano_chegada AS INTEGER) = 2015
            AND CAST(mes_chegada AS INTEGER) BETWEEN 7 AND 12)
        OR CAST(ano_chegada AS INTEGER) = 2016
        OR (CAST(ano_chegada AS INTEGER) = 2017
            AND CAST(mes_chegada AS INTEGER) BETWEEN 1 AND 6)
),
paises AS (
    SELECT
        periodo,
        pais,
        COUNT(*) AS pedidos_pais
    FROM base
    GROUP BY periodo, pais
),
base_com_grupo AS (
    SELECT
        b.periodo,
        b.ano,
        b.mes,
        b.dias_antecedencia,
        b.status_reserva,
        CASE
            WHEN p.pedidos_pais < 30 THEN 'Outros'
            ELSE b.pais
        END AS pais
    FROM base AS b
    JOIN paises AS p
        ON b.periodo = p.periodo
       AND b.pais = p.pais
),
classificacao AS (
    SELECT
        periodo,
        ano,
        mes,
        pais,
        status_reserva,

        CASE
            WHEN dias_antecedencia IS NULL THEN 'Sem informação'
            WHEN dias_antecedencia < 0 THEN 'Negativa - verificar'
            WHEN dias_antecedencia <= 7 THEN '00-07 dias'
            WHEN dias_antecedencia <= 30 THEN '08-30 dias'
            WHEN dias_antecedencia <= 90 THEN '31-90 dias'
            WHEN dias_antecedencia <= 180 THEN '91-180 dias'
            WHEN dias_antecedencia <= 365 THEN '181-365 dias'
            ELSE 'Mais de 365 dias'
        END AS faixa_antecedencia,

        CASE
            WHEN dias_antecedencia IS NULL THEN 7
            WHEN dias_antecedencia < 0 THEN 8
            WHEN dias_antecedencia <= 7 THEN 1
            WHEN dias_antecedencia <= 30 THEN 2
            WHEN dias_antecedencia <= 90 THEN 3
            WHEN dias_antecedencia <= 180 THEN 4
            WHEN dias_antecedencia <= 365 THEN 5
            ELSE 6
        END AS ordem_faixa

    FROM base_com_grupo
),
resumo AS (
    SELECT
        periodo,
        ano,
        mes,
        pais,
        faixa_antecedencia,
        ordem_faixa,
        COUNT(*) AS pedidos,

        SUM(CASE WHEN status_reserva = 'Confirmada'
                 THEN 1 ELSE 0 END) AS concluidos,

        SUM(CASE WHEN status_reserva = 'Cancelada'
                 THEN 1 ELSE 0 END) AS cancelados,

        SUM(CASE WHEN status_reserva = 'Ausente'
                 THEN 1 ELSE 0 END) AS ausentes

    FROM classificacao
    GROUP BY
        periodo, ano, mes, pais, faixa_antecedencia, ordem_faixa
),
total_mes_pais AS (
    SELECT
        periodo,
        ano,
        mes,
        pais,
        SUM(pedidos) AS total_pedidos_mes_pais
    FROM resumo
    GROUP BY periodo, ano, mes, pais
)
SELECT
    r.periodo,
    printf('%02d/%04d', r.mes, r.ano) AS mes,
    r.pais,
    r.faixa_antecedencia,
    r.pedidos,

    ROUND(
        100.0 * r.pedidos / NULLIF(t.total_pedidos_mes_pais, 0),
        1
    ) AS pct_pedidos_mes_pais,

    r.concluidos AS pedidos_concluidos,
    ROUND(100.0 * r.concluidos / NULLIF(r.pedidos, 0), 1)
        AS pct_concluidos_na_faixa,

    r.cancelados AS pedidos_cancelados,
    ROUND(100.0 * r.cancelados / NULLIF(r.pedidos, 0), 1)
        AS pct_cancelados_na_faixa,

    r.ausentes AS pedidos_ausentes,
    ROUND(100.0 * r.ausentes / NULLIF(r.pedidos, 0), 1)
        AS pct_ausentes_na_faixa

FROM resumo AS r
JOIN total_mes_pais AS t
    ON r.periodo = t.periodo
   AND r.ano = t.ano
   AND r.mes = t.mes
   AND r.pais = t.pais
ORDER BY
    r.periodo,
    r.ano,
    r.mes,
    r.pais,
    r.ordem_faixa;
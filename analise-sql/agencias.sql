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
            WHEN agencia_turismo IS NULL
              OR TRIM(agencia_turismo) = ''
              OR UPPER(TRIM(agencia_turismo)) = 'NULL'
                THEN 'Sem agência/ID informado'
            ELSE TRIM(agencia_turismo)
        END AS agencia_turismo,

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
    WHERE (
       (CAST(ano_chegada AS INTEGER) = 2015
        AND CAST(mes_chegada AS INTEGER) IN (7, 8))
    OR (CAST(ano_chegada AS INTEGER) = 2016
        AND CAST(mes_chegada AS INTEGER) IN (6, 7, 8))
    OR (CAST(ano_chegada AS INTEGER) = 2017
        AND CAST(mes_chegada AS INTEGER) = 6)
)
),
agencia_mes AS (
    SELECT
        periodo,
        ano,
        mes,
        agencia_turismo,
        COUNT(*) AS pedidos_registrados,

        SUM(CASE
            WHEN status_reserva = 'Confirmada' THEN 1
            ELSE 0
        END) AS estadias_concluidas,

        COALESCE(SUM(CASE
            WHEN status_reserva = 'Confirmada'
            THEN diaria * noites
        END), 0) AS receita_estimada

    FROM base
    GROUP BY periodo, ano, mes, agencia_turismo
),
comparacao AS (
    SELECT
        *,
        SUM(receita_estimada) OVER (
            PARTITION BY periodo, ano, mes
        ) AS receita_total_mes,

        RANK() OVER (
            PARTITION BY periodo, ano, mes
            ORDER BY receita_estimada DESC
        ) AS ranking_receita

    FROM agencia_mes
)
SELECT
    periodo,
    printf('%02d/%04d', mes, ano) AS mes,
    agencia_turismo,
    pedidos_registrados,
    estadias_concluidas,
    ROUND(receita_estimada, 2) AS receita_estimada,

    ROUND(
        100.0 * receita_estimada / NULLIF(receita_total_mes, 0),
        1
    ) AS pct_receita_do_mes,

    ranking_receita

FROM comparacao
ORDER BY periodo, ano, mes, receita_estimada DESC;
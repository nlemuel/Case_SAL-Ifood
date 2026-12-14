# %%
import sqlite3
from pathlib import Path

import pandas as pd
import seaborn as sns
import matplotlib.pyplot as plt

# %%
caminho_banco = Path(r"C:/Workspace/Case_SAL-Ifood/dados/hotel.db")

query = """
SELECT
    CASE
        WHEN (CAST(ano_chegada AS INTEGER) = 2015
              AND CAST(mes_chegada AS INTEGER) >= 7)
          OR (CAST(ano_chegada AS INTEGER) = 2016
              AND CAST(mes_chegada AS INTEGER) <= 6)
            THEN '2015-2016'
        ELSE '2016-2017'
    END AS periodo,

    COUNT(*) AS total_pedidos,

    SUM(CASE WHEN status_reserva = 'Confirmada'
             THEN 1 ELSE 0 END) AS pedidos_confirmados,

    SUM(CASE WHEN status_reserva = 'Ausente'
             THEN 1 ELSE 0 END) AS pedidos_ausentes,

    SUM(CASE WHEN cliente_recorrente = '1'
             THEN 1 ELSE 0 END) AS pedidos_recorrentes,

    SUM(CASE WHEN status_reserva = 'Cancelada'
             THEN 1 ELSE 0 END) AS pedidos_cancelados,

    ROUND(SUM(CASE
        WHEN status_reserva = 'Confirmada'
        THEN
            CAST(
                REPLACE(
                    NULLIF(NULLIF(TRIM(receita_por_noite), ''), 'NULL'),
                    ',',
                    '.'
                ) AS REAL
            )
            * (
                CAST(nro_noites_fds AS INTEGER)
                + CAST(nro_noites_dds AS INTEGER)
            )
    END), 2) AS receita_estimada

FROM dadosHotel_raw
WHERE
       (CAST(ano_chegada AS INTEGER) = 2015
        AND CAST(mes_chegada AS INTEGER) BETWEEN 7 AND 12)
    OR CAST(ano_chegada AS INTEGER) = 2016
    OR (CAST(ano_chegada AS INTEGER) = 2017
        AND CAST(mes_chegada AS INTEGER) BETWEEN 1 AND 6)
GROUP BY periodo
ORDER BY periodo;
"""

with sqlite3.connect(caminho_banco) as conexao:
    df = pd.read_sql_query(query, conexao)

# %%
# Valores de cada período.
anterior = df[df["periodo"] == "2015-2016"].iloc[0]
atual = df[df["periodo"] == "2016-2017"].iloc[0]

def calcular_yoy(valor_anterior, valor_atual):
    if valor_anterior == 0:
        return None
    return (valor_atual - valor_anterior) / valor_anterior * 100

def formatar_quantidade(valor):
    return f"{valor:,.0f}".replace(",", ".")

def formatar_percentual(valor):
    if valor is None:
        return "N/A"
    return f"{valor:+.1f}%".replace(".", ",")

indicadores = [
    ("Reservas", "total_pedidos"),
    ("Reservas confirmadas", "pedidos_confirmados"),
    ("Ausentes", "pedidos_ausentes"),
    ("Pedidos recorrentes", "pedidos_recorrentes"),
    ("Cancelamentos", "pedidos_cancelados"),
]

linhas_tabela = []

for nome, coluna in indicadores:
    variacao = calcular_yoy(anterior[coluna], atual[coluna])

    linhas_tabela.append([
        nome,
        formatar_quantidade(anterior[coluna]),
        formatar_quantidade(atual[coluna]),
        formatar_percentual(variacao)
    ])

# %%
sns.set_theme(style="whitegrid")

melhor_periodo = df.loc[df["receita_estimada"].idxmax(), "periodo"]
paleta = {
    periodo: "#8f0000" if periodo == melhor_periodo else "#aeb7c2"
    for periodo in df["periodo"]
}

fig, (ax_grafico, ax_tabela) = plt.subplots(
    1,
    2,
    figsize=(15, 6),
    gridspec_kw={"width_ratios": [1, 1.5]}
)

# Gráfico de receita.
sns.barplot(
    data=df,
    x="periodo",
    y="receita_estimada",
    hue="periodo",
    palette=paleta,
    dodge=False,
    ax=ax_grafico
)

legenda = ax_grafico.get_legend()
if legenda:
    legenda.remove()

ax_grafico.set_title("Receita estimada por período fiscal")
ax_grafico.set_xlabel("Período")
ax_grafico.set_ylabel("Receita estimada — unidade não informada")
ax_grafico.ticklabel_format(axis="y", style="plain")

for barra in ax_grafico.patches:
    valor = barra.get_height()
    rotulo = f"{valor:,.0f}".replace(",", ".")
    ax_grafico.annotate(
        rotulo,
        (barra.get_x() + barra.get_width() / 2, valor),
        ha="center",
        va="bottom",
        xytext=(0, 5),
        textcoords="offset points"
    )

# Tabela de volumes e variação YoY.
ax_tabela.axis("off")
tabela = ax_tabela.table(
    cellText=linhas_tabela,
    colLabels=["Indicador", "2015–2016", "2016–2017", "YoY"],
    cellLoc="center",
    loc="center"
)

tabela.auto_set_font_size(False)
tabela.set_fontsize(10)
tabela.scale(1, 1.8)

ax_tabela.set_title("Volumes e variação percentual YoY", pad=18)

plt.tight_layout()
plt.show()

# %%
df
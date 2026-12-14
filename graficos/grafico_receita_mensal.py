# %%
import sqlite3
from pathlib import Path

import numpy as np
import pandas as pd
import seaborn as sns
import matplotlib.pyplot as plt
from matplotlib.patches import Patch
from matplotlib.ticker import FuncFormatter

# %%
caminho_banco = Path(r"C:/Workspace/Case_SAL-Ifood/dados/hotel.db")

query = """
WITH base AS (
    SELECT
        CAST(ano_chegada AS INTEGER) AS ano,
        CAST(mes_chegada AS INTEGER) AS mes,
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
)
SELECT
    CASE
        WHEN (ano = 2015 AND mes >= 7)
          OR (ano = 2016 AND mes <= 6)
            THEN '2015-2016'
        ELSE '2016-2017'
    END AS periodo,
    mes,
    ROUND(SUM(
        CASE
            WHEN status_reserva = 'Confirmada'
            THEN diaria * noites
        END
    ), 2) AS receita_estimada
FROM base
GROUP BY periodo, mes
ORDER BY periodo, mes;
"""

with sqlite3.connect(caminho_banco) as conexao:
    df = pd.read_sql_query(query, conexao)

# %%
# Transforma o resultado para ter uma linha por mês
# e uma coluna por período.
periodos = ["2015-2016", "2016-2017"]

mensal = (
    df.pivot(index="mes", columns="periodo", values="receita_estimada")
    .reindex(index=range(1, 13), columns=periodos)
)

mensal

# %%
sns.set_theme(style="whitegrid")

nomes_meses = [
    "jan", "fev", "mar", "abr", "mai", "jun",
    "jul", "ago", "set", "out", "nov", "dez"
]

x = np.arange(12)
largura = 0.38

receita_15_16 = mensal["2015-2016"].to_numpy()
receita_16_17 = mensal["2016-2017"].to_numpy()

# Variação percentual do mesmo mês entre os períodos.
yoy_mensal = np.where(
    receita_15_16 != 0,
    (receita_16_17 - receita_15_16) / receita_15_16 * 100,
    np.nan
)

top3_15_16 = mensal["2015-2016"].nlargest(3).index
top3_16_17 = mensal["2016-2017"].nlargest(3).index

# Prepara os valores que serão exibidos na tabela.
def formatar_numero(valor):
    if pd.isna(valor):
        return "N/A"
    return f"{valor:,.2f}".replace(",", "X").replace(".", ",").replace("X", ".")

def formatar_yoy(valor):
    if pd.isna(valor):
        return "N/A"
    return f"{valor:+.1f}%".replace(".", ",")

tabela_df = pd.DataFrame({
    "Mês": nomes_meses,
    "Receita 2015–2016": [formatar_numero(v) for v in receita_15_16],
    "Receita 2016–2017": [formatar_numero(v) for v in receita_16_17],
    "YoY": [formatar_yoy(v) for v in yoy_mensal]
})

# %%
fig = plt.figure(figsize=(16, 11))
grade = fig.add_gridspec(2, 1, height_ratios=[3.2, 1.8])

ax = fig.add_subplot(grade[0])
ax_tabela = fig.add_subplot(grade[1])
ax_tabela.axis("off")

barras_15_16 = ax.bar(
    x - largura / 2,
    receita_15_16,
    width=largura,
    color="#aeb7c2"
)

barras_16_17 = ax.bar(
    x + largura / 2,
    receita_16_17,
    width=largura,
    color="#8f0000"
)

# Contorno preto nos três meses de maior receita de cada período.
for mes, barra in enumerate(barras_15_16, start=1):
    if mes in top3_15_16:
        barra.set_edgecolor("#000000")
        barra.set_linewidth(2.5)

for mes, barra in enumerate(barras_16_17, start=1):
    if mes in top3_16_17:
        barra.set_edgecolor("#000000")
        barra.set_linewidth(2.5)

# YoY acima de cada par de barras.
for i, yoy in enumerate(yoy_mensal):
    if pd.notna(yoy):
        altura = max(receita_15_16[i], receita_16_17[i])
        ax.annotate(
            f"{yoy:+.0f}%",
            xy=(x[i], altura),
            xytext=(0, 7),
            textcoords="offset points",
            ha="center",
            color="#8f0000" if yoy > 0 else "#444444",
            fontweight="bold"
        )

ax.set_title("Receita estimada mensal — comparação entre períodos")
ax.set_xlabel("Mês de chegada")
ax.set_ylabel("Receita estimada (unidade do dado)")
ax.set_xticks(x)
ax.set_xticklabels(nomes_meses)
ax.set_ylim(0, np.nanmax(mensal.to_numpy()) * 1.18)
ax.yaxis.set_major_formatter(
    FuncFormatter(lambda valor, pos: f"{valor / 1_000_000:.1f} mi")
)

ax.legend(
    handles=[
        Patch(facecolor="#aeb7c2", label="2015–2016"),
        Patch(facecolor="#8f0000", label="2016–2017"),
        Patch(
            facecolor="white",
            edgecolor="#000000",
            linewidth=2,
            label="Top 3 meses de cada período"
        )
    ],
    loc="upper left"
)
ax.grid(axis="y", alpha=0.25)
ax.set_axisbelow(True)

# Tabela mensal com valores e YoY.
tabela = ax_tabela.table(
    cellText=tabela_df.values,
    colLabels=tabela_df.columns,
    cellLoc="center",
    loc="center"
)
tabela.auto_set_font_size(False)
tabela.set_fontsize(9)
tabela.scale(1, 1.35)

for mes in top3_15_16:
    tabela[(int(mes), 1)].get_text().set_color("#8f0000")
    tabela[(int(mes), 1)].get_text().set_weight("bold")

for mes in top3_16_17:
    tabela[(int(mes), 2)].get_text().set_color("#8f0000")
    tabela[(int(mes), 2)].get_text().set_weight("bold")

ax_tabela.set_title(
    "Receita estimada por mês e variação YoY",
    pad=10
)

plt.tight_layout()

# Como o código usa células #%%, caminho explícito evita depender de __file__.
caminho_saida = Path(
    r"C:/Workspace/Case_SAL-Ifood/graficos/receita_mensal_comparacao.png"
)
caminho_saida.parent.mkdir(parents=True, exist_ok=True)
fig.savefig(caminho_saida, dpi=150, bbox_inches="tight")

plt.show()
print(f"Gráfico salvo em: {caminho_saida}")
# %%

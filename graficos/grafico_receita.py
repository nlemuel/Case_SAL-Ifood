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

    ROUND(SUM(
        CASE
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
        END
    ), 2) AS receita_estimada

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
pd.set_option("display.float_format", lambda valor: f"{valor:,.2f}")
df

# %%
df.info()


# %%
# Cor neutra para os períodos menores e vermelho para a maior receita.
melhor_periodo = df.loc[df["receita_estimada"].idxmax(), "periodo"]

paleta = {
    periodo: "#8f0000" if periodo == melhor_periodo else "#aeb7c2"
    for periodo in df["periodo"]
}

# %%
sns.set_theme(style="whitegrid")
fig, ax = plt.subplots(figsize=(9, 5))

sns.barplot(
    data=df,
    x="periodo",
    y="receita_estimada",
    hue="periodo",
    palette=paleta,
    dodge=False,
    ax=ax
)

# Remove a legenda, pois o período já está indicado no eixo X.
legenda = ax.get_legend()
if legenda:
    legenda.remove()

ax.set_title("Receita estimada")
ax.set_xlabel("Período")
ax.set_ylabel("Receita estimada — unidade não informada")
ax.ticklabel_format(axis="y", style="plain")

for barra in ax.patches:
    valor = barra.get_height()
    ax.annotate(
        f"{valor:,.2f}".replace(",", "X").replace(".", ",").replace("X", "."),
        (barra.get_x() + barra.get_width() / 2, valor),
        ha="center",
        va="bottom",
        xytext=(0, 5),
        textcoords="offset points"
    )

plt.tight_layout()
plt.show()
# %%
import sqlite3
from pathlib import Path

import pandas as pd
import seaborn as sns
import matplotlib.pyplot as plt

# %%
banco = Path(r"C:/Workspace/Case_SAL-Ifood/dados/hotel.db")

query = """
SELECT
    CAST(ano_chegada AS INTEGER) AS ano,
    CAST(mes_chegada AS INTEGER) AS mes,
    CAST(tempo_antecedencia AS INTEGER) AS dias_antecedencia,
    alimentacao,
    status_reserva
FROM dadosHotel_raw
WHERE
       (CAST(ano_chegada AS INTEGER) = 2015
        AND CAST(mes_chegada AS INTEGER) BETWEEN 7 AND 12)
    OR CAST(ano_chegada AS INTEGER) = 2016
    OR (CAST(ano_chegada AS INTEGER) = 2017
        AND CAST(mes_chegada AS INTEGER) BETWEEN 1 AND 6);
"""

with sqlite3.connect(banco) as conexao:
    df = pd.read_sql_query(query, conexao)

# %%
# Períodos fiscais.
condicao_15_16 = (
    ((df["ano"] == 2015) & (df["mes"] >= 7))
    | ((df["ano"] == 2016) & (df["mes"] <= 6))
)
df["periodo"] = "2016-2017"
df.loc[condicao_15_16, "periodo"] = "2015-2016"

# Para analisar pedidos, em vez de estadias concluídas,
# remova a linha abaixo.
df = df[df["status_reserva"] == "Confirmada"].copy()

# O dicionário define SC e Undefined como sem alimentação.
df["alimentacao"] = (
    df["alimentacao"]
    .fillna("Não informado")
    .str.strip()
    .replace({"SC": "Sem alimentação", "Undefined": "Sem alimentação"})
)

faixas_corte = ["00-07", "08-30", "31-90", "91-180", "181-365", "366+"]
faixas_grafico = list(reversed(faixas_corte))

df["faixa"] = pd.cut(
    df["dias_antecedencia"],
    bins=[-1, 7, 30, 90, 180, 365, float("inf")],
    labels=faixas_corte
)

# %%
sns.set_theme(style="white")
fig, axes = plt.subplots(1, 2, figsize=(15, 6))

for ax, periodo in zip(axes, ["2015-2016", "2016-2017"]):
    dados = df[df["periodo"] == periodo]

    contagens = (
        dados.groupby(["alimentacao", "faixa"], observed=True)
        .size()
        .unstack(fill_value=0)
        .reindex(columns=faixas_grafico, fill_value=0)
    )

    percentuais = contagens.div(
        contagens.sum(axis=0).replace(0, pd.NA),
        axis=1
    ) * 100

    anotacoes = percentuais.copy().astype(object)
    for linha in range(len(contagens.index)):
        for coluna in range(len(contagens.columns)):
            n = int(contagens.iloc[linha, coluna])
            pct = percentuais.iloc[linha, coluna]
            anotacoes.iloc[linha, coluna] = (
                f"{pct:.0f}%\n(n={n})" if n and pd.notna(pct) else ""
            )

    sns.heatmap(
        percentuais,
        annot=anotacoes,
        fmt="",
        cmap="YlOrRd",
        vmin=0,
        vmax=100,
        linewidths=0.5,
        cbar_kws={"label": "% das estadias concluídas na faixa"},
        ax=ax
    )

    ax.set_title(periodo)
    ax.set_xlabel("Antecedência da reserva (dias)")
    ax.set_ylabel("Tipo de alimentação")

fig.suptitle(
    "Alimentação escolhida por faixa de antecedência",
    fontsize=14,
    fontweight="bold"
)
plt.tight_layout()
plt.show()
# %%

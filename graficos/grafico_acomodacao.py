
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
    tipo_quarto,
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
# Identificação dos períodos
condicao_15_16 = (
    ((df["ano"] == 2015) & (df["mes"] >= 7))
    | ((df["ano"] == 2016) & (df["mes"] <= 6))
)

df["periodo"] = "2016-2017"
df.loc[condicao_15_16, "periodo"] = "2015-2016"

# Considera somente reservas confirmadas
df = df[df["status_reserva"] == "Confirmada"].copy()

# Tratamento dos tipos de acomodação
df["tipo_quarto"] = (
    df["tipo_quarto"]
    .fillna("Não informado")
    .str.strip()
    .replace("", "Não informado")
)

# %%
# Classificação da antecedência
faixas_corte = [
    "00-07", "08-30", "31-90",
    "91-180", "181-365", "366+"
]

faixas_grafico = list(reversed(faixas_corte))

df["faixa"] = pd.cut(
    df["dias_antecedencia"],
    bins=[-1, 7, 30, 90, 180, 365, float("inf")],
    labels=faixas_corte
)

# %%
# Construção dos mapas de calor
sns.set_theme(style="white")

fig, axes = plt.subplots(1, 2, figsize=(17, 8))

for ax, periodo in zip(
    axes,
    ["2015-2016", "2016-2017"]
):

    dados = df[df["periodo"] == periodo]

    contagens = (
        dados.groupby(
            ["tipo_quarto", "faixa"],
            observed=True
        )
        .size()
        .unstack(fill_value=0)
        .reindex(columns=faixas_grafico, fill_value=0)
    )

    # Percentual por faixa de antecedência
    percentuais = contagens.div(
        contagens.sum(axis=0).replace(0, pd.NA),
        axis=1
    ) * 100

    # Anotações com percentual e quantidade
    anotacoes = percentuais.copy().astype(object)

    for linha in range(len(contagens.index)):
        for coluna in range(len(contagens.columns)):

            n = int(contagens.iloc[linha, coluna])
            pct = percentuais.iloc[linha, coluna]

            anotacoes.iloc[linha, coluna] = (
                f"{pct:.0f}%\n(n={n})"
                if n and pd.notna(pct)
                else ""
            )

    sns.heatmap(
        percentuais,
        annot=anotacoes,
        fmt="",
        cmap="YlGnBu",
        vmin=0,
        vmax=100,
        linewidths=0.4,
        cbar_kws={
            "label": "Distribuição percentual por faixa de antecedência"
        },
        ax=ax
    )

    ax.set_title(periodo)
    ax.set_xlabel("Antecedência da reserva (dias)")
    ax.set_ylabel("Tipo de acomodação")

fig.suptitle(
    "Acomodação reservada por faixa de antecedência",
    fontsize=14,
    fontweight="bold"
)

plt.tight_layout()

# Salva o gráfico
caminho_saida = (
    Path.cwd() / "acomodacao_antecedencia_comparacao.png"
)

fig.savefig(
    caminho_saida,
    dpi=150,
    bbox_inches="tight"
)

plt.show()
# %%
df[df["tipo_quarto"] == "L"].groupby(
    ["periodo", "status_reserva"]
).size()
# %%

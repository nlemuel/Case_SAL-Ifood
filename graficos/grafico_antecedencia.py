# %%
import sqlite3
from pathlib import Path

import numpy as np
import pandas as pd
import seaborn as sns
import matplotlib.pyplot as plt
from matplotlib.lines import Line2D
from matplotlib.patches import Patch

# %%
caminho_banco = Path(r"C:/Workspace/Case_SAL-Ifood/dados/hotel.db")

query = """
SELECT
    CAST(ano_chegada AS INTEGER) AS ano,
    CAST(mes_chegada AS INTEGER) AS mes,
    CAST(tempo_antecedencia AS INTEGER) AS dias_antecedencia,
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
        AND CAST(mes_chegada AS INTEGER) BETWEEN 1 AND 6);
"""

with sqlite3.connect(caminho_banco) as conexao:
    df = pd.read_sql_query(query, conexao)

# %%
# Receita estimada por reserva.
df["receita_estimada"] = df["diaria"] * df["noites"]

# Identifica o período fiscal de cada reserva.
condicao_15_16 = (
    ((df["ano"] == 2015) & (df["mes"] >= 7))
    | ((df["ano"] == 2016) & (df["mes"] <= 6))
)

df["periodo"] = np.where(
    condicao_15_16,
    "2015-2016",
    "2016-2017"
)

# Faixas de antecedência.
# Os rótulos de pd.cut precisam seguir a ordem crescente dos intervalos.
faixas_corte = [
    "00-07",
    "08-30",
    "31-90",
    "91-180",
    "181-365",
    "366+"
]

# Ordem de exibição no gráfico: maior antecedência primeiro.
faixas_grafico = list(reversed(faixas_corte))

df["faixa_antecedencia"] = pd.cut(
    df["dias_antecedencia"],
    bins=[-1, 7, 30, 90, 180, 365, np.inf],
    labels=faixas_corte
)

# %%
# Receita mensal estimada: somente estadias concluídas.
receita_mensal = (
    df[df["status_reserva"] == "Confirmada"]
    .groupby(["periodo", "ano", "mes"], as_index=False)
    .agg(receita_estimada=("receita_estimada", "sum"))
)

# Seleciona os três meses de maior e menor receita em cada período.
meses_selecionados = []

for periodo in ["2015-2016", "2016-2017"]:
    dados_periodo = receita_mensal[receita_mensal["periodo"] == periodo]

    top3 = dados_periodo.nlargest(3, "receita_estimada").copy()
    top3["grupo_receita"] = "Top 3 receita"

    menores3 = dados_periodo.nsmallest(3, "receita_estimada").copy()
    menores3["grupo_receita"] = "3 menores receitas"

    meses_selecionados.extend([top3, menores3])

meses_selecionados = pd.concat(meses_selecionados, ignore_index=True)

# Mantém somente os pedidos dos meses selecionados.
df_selecionado = df.merge(
    meses_selecionados[
        ["periodo", "ano", "mes", "receita_estimada", "grupo_receita"]
    ],
    on=["periodo", "ano", "mes"],
    how="inner"
)

# %%
# Calcula volumes e percentuais por mês e faixa.
resumo = (
    df_selecionado
    .groupby(
        ["periodo", "grupo_receita", "ano", "mes", "faixa_antecedencia"],
        observed=False
    )
    .agg(
        pedidos=("status_reserva", "size"),
        concluidos=(
            "status_reserva",
            lambda status: (status == "Confirmada").sum()
        ),
        cancelados=(
            "status_reserva",
            lambda status: (status == "Cancelada").sum()
        ),
        ausentes=(
            "status_reserva",
            lambda status: (status == "Ausente").sum()
        )
    )
    .reset_index()
)

chaves_mes = ["periodo", "grupo_receita", "ano", "mes"]

totais_mes = (
    df_selecionado
    .groupby(chaves_mes)
    .agg(total_pedidos_mes=("status_reserva", "size"))
    .reset_index()
)

totais_concluidos_mes = (
    df_selecionado[df_selecionado["status_reserva"] == "Confirmada"]
    .groupby(chaves_mes)
    .agg(total_concluidos_mes=("status_reserva", "size"))
    .reset_index()
)

resumo = resumo.merge(totais_mes, on=chaves_mes, how="left")
resumo = resumo.merge(totais_concluidos_mes, on=chaves_mes, how="left")
resumo["total_concluidos_mes"] = resumo["total_concluidos_mes"].fillna(0)

resumo["pct_pedidos_mes"] = (
    100 * resumo["pedidos"] / resumo["total_pedidos_mes"]
)

resumo["pct_concluidos_na_faixa"] = (
    100 * resumo["concluidos"] / resumo["pedidos"]
)

resumo["pct_dos_concluidos_mes"] = np.where(
    resumo["total_concluidos_mes"] > 0,
    100 * resumo["concluidos"] / resumo["total_concluidos_mes"],
    np.nan
)

# Tabela com os percentuais e números para conferir e usar nas anotações do PPT.
resumo[
    [
        "periodo",
        "grupo_receita",
        "ano",
        "mes",
        "faixa_antecedencia",
        "pedidos",
        "pct_pedidos_mes",
        "concluidos",
        "pct_concluidos_na_faixa",
        "pct_dos_concluidos_mes"
    ]
].round(1)

# %%
sns.set_theme(style="whitegrid")

nomes_meses = {
    1: "jan", 2: "fev", 3: "mar", 4: "abr",
    5: "mai", 6: "jun", 7: "jul", 8: "ago",
    9: "set", 10: "out", 11: "nov", 12: "dez"
}

cores_faixa = {
    "Top 3 receita": "#8f0000",
    "3 menores receitas": "#aeb7c2"
}

for periodo in ["2015-2016", "2016-2017"]:
    fig, axes = plt.subplots(
        2, 3,
        figsize=(16, 9),
        sharey=True
    )

    for linha, grupo in enumerate(
        ["Top 3 receita", "3 menores receitas"]
    ):
        meses_grupo = meses_selecionados[
            (meses_selecionados["periodo"] == periodo)
            & (meses_selecionados["grupo_receita"] == grupo)
        ]

        # Maior receita primeiro no Top 3; menor receita primeiro no grupo inferior.
        meses_grupo = meses_grupo.sort_values(
            "receita_estimada",
            ascending=(grupo == "3 menores receitas")
        )

        for coluna, (_, mes_info) in enumerate(meses_grupo.iterrows()):
            ax = axes[linha, coluna]

            ano = int(mes_info["ano"])
            mes = int(mes_info["mes"])
            receita_mes = mes_info["receita_estimada"]

            dados_mes = resumo[
                (resumo["periodo"] == periodo)
                & (resumo["grupo_receita"] == grupo)
                & (resumo["ano"] == ano)
                & (resumo["mes"] == mes)
            ].set_index("faixa_antecedencia").reindex(faixas_grafico)

            x = np.arange(len(faixas))

            # Barras: parcela dos pedidos do mês em cada faixa.
            # Barras: destaca as três faixas com maior parcela dos pedidos do mês.
            valores = dados_mes["pct_pedidos_mes"].fillna(0)
            top3_faixas = valores.nlargest(3).index

            cores_barras = [
                "#8f0000" if faixa in top3_faixas else "#aeb7c2"
                for faixa in dados_mes.index
            ]

            ax.bar(
                x,
                valores,
                color=cores_barras,
                alpha=0.9
            )

            # Linha: taxa de conclusão dentro de cada faixa.
            ax.plot(
                x,
                dados_mes["pct_concluidos_na_faixa"],
                color="#174a6e",
                marker="o",
                linewidth=2
            )

            total_pedidos = int(dados_mes["pedidos"].sum())
            total_concluidos = int(dados_mes["concluidos"].sum())

            ax.set_title(
                f"{nomes_meses[mes]}/{ano}\n"
                f"Receita: {receita_mes:,.0f} | "
                f"Pedidos: {total_pedidos} | "
                f"Concluídos: {total_concluidos}"
            )

            ax.set_xticks(x)
            ax.set_xticklabels(faixas_grafico, rotation=35, ha="right")
            ax.set_ylim(0, 105)
            ax.set_xlabel("Dias de antecedência")

            if coluna == 0:
                ax.set_ylabel("Percentual (%)")

    fig.suptitle(
        f"Antecedência e conclusão por mês — {periodo}",
        fontsize=15,
        fontweight="bold"
    )

    fig.legend(
        handles=[
            Patch(
                facecolor=cores_faixa["Top 3 receita"],
                alpha=0.8,
                label="% dos pedidos do mês na faixa"
            ),
            Line2D(
                [0], [0],
                color="#174a6e",
                marker="o",
                label="% concluídos dentro da faixa"
            )
        ],
        loc="upper center",
        ncol=2,
        bbox_to_anchor=(0.5, 0.94)
    )

    plt.tight_layout(rect=[0, 0, 1, 0.90])

    # Salva cada período na pasta graficos do projeto.
    pasta_saida = Path(r"C:/Workspace/Case_SAL-Ifood/graficos")
    pasta_saida.mkdir(parents=True, exist_ok=True)

    nome_arquivo = f"antecedencia_top_e_menores_{periodo}.png"
    fig.savefig(pasta_saida / nome_arquivo, dpi=150, bbox_inches="tight")

    plt.show()
# %%

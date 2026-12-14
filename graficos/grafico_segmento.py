# %%
import sqlite3
from pathlib import Path

import numpy as np
import pandas as pd
import seaborn as sns
import matplotlib.pyplot as plt
from matplotlib.patches import Patch

# %%
caminho_banco = Path(r"C:/Workspace/Case_SAL-Ifood/dados/hotel.db")

query = """
SELECT
    CAST(ano_chegada AS INTEGER) AS ano,
    CAST(mes_chegada AS INTEGER) AS mes,
    CAST(tempo_antecedencia AS INTEGER) AS dias_antecedencia,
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
        AND CAST(mes_chegada AS INTEGER) BETWEEN 1 AND 6);
"""

with sqlite3.connect(caminho_banco) as conexao:
    df = pd.read_sql_query(query, conexao)

# %%
# Define os períodos e calcula a receita estimada por reserva.
condicao_15_16 = (
    ((df["ano"] == 2015) & (df["mes"] >= 7))
    | ((df["ano"] == 2016) & (df["mes"] <= 6))
)

df["periodo"] = np.where(condicao_15_16, "2015-2016", "2016-2017")

df["receita_estimada"] = np.where(
    df["status_reserva"] == "Confirmada",
    df["diaria"] * df["noites"],
    0
)

df["segmento_mercado"] = (
    df["segmento_mercado"]
    .fillna("Não informado")
    .str.strip()
    .replace("", "Não informado")
)

# Os rótulos do pd.cut seguem do menor para o maior prazo.
faixas_corte = [
    "00-07", "08-30", "31-90",
    "91-180", "181-365", "366+"
]

# No gráfico, exibe do maior para o menor prazo.
faixas_grafico = list(reversed(faixas_corte))

df["faixa_antecedencia"] = pd.cut(
    df["dias_antecedencia"],
    bins=[-1, 7, 30, 90, 180, 365, np.inf],
    labels=faixas_corte
)

# %%
# Resume pedidos e receita por faixa e segmento.
resumo = (
    df.groupby(
        ["periodo", "faixa_antecedencia", "segmento_mercado"],
        observed=True
    )
    .agg(
        pedidos=("status_reserva", "size"),
        pedidos_concluidos=(
            "status_reserva",
            lambda status: (status == "Confirmada").sum()
        ),
        receita_estimada=("receita_estimada", "sum")
    )
    .reset_index()
)

# Participação do segmento na receita da própria faixa.
total_receita_faixa = resumo.groupby(
    ["periodo", "faixa_antecedencia"]
)["receita_estimada"].transform("sum")

resumo["pct_receita_na_faixa"] = np.where(
    total_receita_faixa > 0,
    100 * resumo["receita_estimada"] / total_receita_faixa,
    0
)

# Participação do segmento no faturamento estimado de todo o período.
receita_segmento_periodo = (
    resumo.groupby(["periodo", "segmento_mercado"], as_index=False)
    ["receita_estimada"].sum()
)

receita_total_periodo = receita_segmento_periodo.groupby(
    "periodo"
)["receita_estimada"].transform("sum")

receita_segmento_periodo["pct_receita_periodo"] = np.where(
    receita_total_periodo > 0,
    100 * receita_segmento_periodo["receita_estimada"]
        / receita_total_periodo,
    0
)

# %%
# Tabela para conferir a participação geral dos canais.
receita_segmento_periodo.sort_values(
    ["periodo", "receita_estimada"],
    ascending=[True, False]
).round(1)

# %%
# Gráfico: um painel por faixa; destaque dos três maiores
# segmentos por receita dentro daquela faixa e período.
sns.set_theme(style="whitegrid")

cores_top3 = ["#8f0000", "#e87500", "#2878a5"]
cor_demais = "#c7cbd1"

for periodo in ["2015-2016", "2016-2017"]:
    fig, axes = plt.subplots(2, 3, figsize=(16, 9))
    axes = axes.flatten()

    for ax, faixa in zip(axes, faixas_grafico):
        dados_faixa = resumo[
            (resumo["periodo"] == periodo)
            & (resumo["faixa_antecedencia"] == faixa)
        ].sort_values("receita_estimada", ascending=False)

        if dados_faixa.empty:
            ax.set_visible(False)
            continue

        cores = [
            cores_top3[i] if i < 3 else cor_demais
            for i in range(len(dados_faixa))
        ]

        barras = ax.barh(
            dados_faixa["segmento_mercado"],
            dados_faixa["pct_receita_na_faixa"],
            color=cores
        )

        ax.invert_yaxis()
        ax.set_title(f"Antecedência: {faixa} dias")
        ax.set_xlabel("% da receita estimada na faixa")
        ax.set_ylabel("")
        ax.set_xlim(0, max(100, dados_faixa["pct_receita_na_faixa"].max() * 1.2))

        # Percentual, receita e número de pedidos para dar contexto.
        for barra, (_, linha) in zip(barras, dados_faixa.iterrows()):
            ax.annotate(
                f"{linha['pct_receita_na_faixa']:.1f}%"
                f" | n={int(linha['pedidos'])}",
                (barra.get_width(), barra.get_y() + barra.get_height() / 2),
                xytext=(4, 0),
                textcoords="offset points",
                va="center",
                fontsize=8
            )

    fig.suptitle(
        f"Segmentos de mercado por antecedência — {periodo}",
        fontsize=15,
        fontweight="bold"
    )

    fig.legend(
        handles=[
            Patch(facecolor=cores_top3[0], label="1º por receita na faixa"),
            Patch(facecolor=cores_top3[1], label="2º por receita na faixa"),
            Patch(facecolor=cores_top3[2], label="3º por receita na faixa"),
            Patch(facecolor=cor_demais, label="Demais segmentos")
        ],
        loc="upper center",
        ncol=4,
        bbox_to_anchor=(0.5, 0.94)
    )

    plt.tight_layout(rect=[0, 0, 1, 0.90])

    pasta_saida = Path(r"C:/Workspace/Case_SAL-Ifood/graficos")
    pasta_saida.mkdir(parents=True, exist_ok=True)

    caminho_imagem = pasta_saida / f"segmentos_antecedencia_{periodo}.png"
    fig.savefig(caminho_imagem, dpi=150, bbox_inches="tight")
    plt.show()

    print(f"Gráfico salvo em: {caminho_imagem}")
# %%

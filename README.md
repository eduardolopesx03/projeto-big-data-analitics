# Análise Sociodemográfica e Econômica do Brasil com SQL

Projeto prático da disciplina de **Big Data e Analytics** — Engenharia de Software, Universidade Católica do Salvador (UCSal), Salvador, 2026.

**Autores:**
- Leon Nascimento Moreira
- Eduardo Lopes de Cerqueira

## Sobre o projeto

Neste trabalho a gente pegou os dados do IBGE (Estatísticas Brasil) e usou SQL para analisar indicadores sociais, demográficos e econômicos das 27 unidades federativas do Brasil (os 26 estados mais o Distrito Federal). A base reúne população, área territorial, IDH, rendimento domiciliar per capita, matrículas no ensino fundamental, finanças públicas e frota de veículos.

A ideia era transformar um CSV bruto e meio bagunçado em informação organizada e útil para decisão. Com os dados na mão, tentamos responder a quatro perguntas:

1. Onde a população está mais concentrada no território?
2. Como as cinco regiões se comparam em desenvolvimento e renda?
3. Quais estados têm frota de veículos acima da média do país?
4. Onde estão os estados em situação de maior vulnerabilidade social?

Todas as consultas foram escritas em **SQL puro** e rodadas em um banco **SQLite**, que a gente acessou pelo R usando o pacote `sqldf` (ele usa o RSQLite por trás). Uma coisa que a gente fez de propósito: cada uma das quatro consultas já devolve uma coluna de classificação (um status ou uma categoria) calculada pelo próprio SQL com `CASE WHEN`, a partir das regras de negócio de cada desafio. Assim o banco entrega o resultado já organizado, e o comentário que vem depois parte dessa coluna, e não de uma leitura feita à mão.

## O que era para ser feito (proposta da professora)

O projeto pedia para a gente fazer a ingestão e persistência de um dataset público do IBGE em um SGBD relacional e resolver quatro desafios técnicos, sempre com SQL puro:

- **Desafio 1 — Densidade demográfica:** calcular a densidade (população ÷ área) dentro da própria query, com alias e ordenação decrescente.
- **Desafio 2 — Agregação macrorregional:** agrupar por região e calcular ao mesmo tempo a média de IDH e de renda per capita.
- **Desafio 3 — Linha de corte dinâmica:** achar os estados com frota acima da média nacional, calculando essa média por **subconsulta** (sem valor fixo no código).
- **Desafio 4 — Vulnerabilidade social:** usar vários operadores lógicos (AND, OR, NOT) para filtrar estados com renda per capita abaixo de R$ 1.500 e mais de 200.000 matrículas no ensino fundamental.

Além das queries, o enunciado pedia uma interpretação analítica abaixo de cada consulta e boas práticas de organização do código SQL.

## Como a gente resolveu

### Ingestão e limpeza
O arquivo `IBGE_Estatisicas_Brasil.csv` vem com alguns problemas que a gente teve que tratar antes de carregar:
- codificação `latin1` (senão os acentos quebram);
- colunas separadas por ponto e vírgula (`;`);
- decimal com vírgula (ex.: `164173,429`) — por isso usamos `read.csv2`, que já trata os dois casos;
- nomes de coluna corrompidos, que renomeamos;
- a gente também conferiu valores nulos e a base não tem nenhum.

A coluna de **Região** não vem no arquivo: a gente derivou ela a partir do primeiro dígito do código do IBGE (1=Norte, 2=Nordeste, 3=Sudeste, 4=Sul, 5=Centro-Oeste).

### Os quatro desafios
- **Desafio 1:** `ROUND(Populacao / AreaTerritorial_km2, 2)` com alias `DensidadeCalculada`, ordenado em ordem decrescente, e um `CASE WHEN` que classifica a UF por faixa de adensamento (Muito alta → Muito baixa). O valor bateu com a densidade oficial do IBGE em todas as linhas.
- **Desafio 2:** `GROUP BY Regiao` com `AVG(IDH)`, `AVG(RendimentoPerCapita)` e `SUM(Populacao)`, mais um `CASE WHEN` que combina as duas médias para dar um perfil de desenvolvimento à região.
- **Desafio 3:** filtro `WHERE TotalVeiculos > (SELECT AVG(TotalVeiculos) FROM ibge)` — a média é calculada dinamicamente pela subconsulta, então o corte se ajusta sozinho se a base mudar. Um `CASE WHEN` separa a frota por porte.
- **Desafio 4:** filtro com `AND`, `OR` e `NOT` e um `CASE WHEN` que classifica o nível de vulnerabilidade combinando renda e IDH.

## Principais resultados

- **Densidade:** o Distrito Federal lidera com 489 hab/km²; no outro extremo ficam os estados da Amazônia, com territórios enormes e pouca gente.
- **Regiões:** Sudeste, Sul e Centro-Oeste entram como "Alto desenvolvimento". Curiosamente, a maior renda média não é do Sudeste, e sim do Centro-Oeste (~R$ 2.349), provavelmente por causa do agronegócio e do DF.
- **Frota:** só 8 das 27 UFs ficaram acima da média, quase todas do Sudeste e do Sul (com Bahia e Goiás como exceções). São Paulo sozinho passa de 32 milhões de veículos.
- **Vulnerabilidade:** 11 estados, todos do Norte e do Nordeste. O Maranhão é o único caso "Crítica" (renda de R$ 945 e IDH abaixo de 0,70).

No conjunto, renda, frota e densidade se concentram no Sudeste, Sul e Centro-Oeste, enquanto os estados mais vulneráveis estão no Norte e no Nordeste.

## Arquivos do repositório

| Arquivo | Descrição |
|---|---|
| `analise_ibge.R` | Script em R com a ingestão, a limpeza e as quatro consultas SQL |
| `relatorio_ibge_sql.pdf` | Relatório completo com as queries, tabelas de resultado e a interpretação de cada desafio |
| `apresentacao_ibge_sql.pdf` | Slides da apresentação do trabalho |
| `enunciado_projeto.pdf` | Enunciado do projeto prático (proposta da professora) |

> Observação: o arquivo `IBGE_Estatisicas_Brasil.csv` não está versionado aqui. Ele é baixado direto do portal do IBGE (seção de estatísticas por unidade federativa) e deve ficar na mesma pasta do script.

## Como rodar

Precisa ter o R instalado. O próprio script já instala o pacote `sqldf` se ele não estiver presente.

```r
# coloque o IBGE_Estatisicas_Brasil.csv na mesma pasta do script e rode:
source("analise_ibge.R")
```

Ao rodar, o script imprime no console as quatro análises e ainda salva dois gráficos na pasta de trabalho: `idh_por_regiao.png` e `frota_acima_media.png`.

## Tecnologias

- **R** + pacote `sqldf` (SQLite via RSQLite)
- **SQL** (consultas puras)

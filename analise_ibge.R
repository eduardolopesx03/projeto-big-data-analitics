if (!requireNamespace("sqldf", quietly = TRUE)) {
  install.packages("sqldf", repos = "https://cloud.r-project.org")
}
library(sqldf)

caminho_csv <- "IBGE_Estatisicas_Brasil.csv"

ibge <- read.csv2(
  caminho_csv,
  fileEncoding   = "latin1",
  stringsAsFactors = FALSE,
  check.names    = FALSE
)

stopifnot(ncol(ibge) == 14)

names(ibge) <- c(
  "UF", "Codigo", "Gentilico", "Governador", "Capital",
  "AreaTerritorial_km2", "Populacao", "Densidade",
  "MatriculasFundamental", "IDH", "Receitas", "Despesas",
  "RendimentoPerCapita", "TotalVeiculos"
)

cols_num <- c("AreaTerritorial_km2", "Populacao", "Densidade",
              "MatriculasFundamental", "IDH", "Receitas", "Despesas",
              "RendimentoPerCapita", "TotalVeiculos", "Codigo")
for (c in cols_num) {
  if (is.character(ibge[[c]])) {
    ibge[[c]] <- as.numeric(gsub(",", ".", ibge[[c]]))
  }
}

primeiro_digito <- substr(as.character(ibge$Codigo), 1, 1)
ibge$Regiao <- factor(
  primeiro_digito,
  levels = c("1", "2", "3", "4", "5"),
  labels = c("Norte", "Nordeste", "Sudeste", "Sul", "Centro-Oeste")
)
ibge$Regiao <- as.character(ibge$Regiao)

cat("\n==== Base carregada e limpa:", nrow(ibge), "estados,",
    ncol(ibge), "colunas ====\n")
print(utils::head(ibge[, c("UF", "Codigo", "Regiao", "Populacao", "IDH")]))

cat("\n\n===== ANÁLISE 1: Densidade demográfica (População / Área) =====\n")
# alem do calculo, a propria query ja classifica a UF por faixa de adensamento
analise1 <- sqldf("
  SELECT UF,
         Populacao,
         AreaTerritorial_km2,
         ROUND(Populacao / AreaTerritorial_km2, 2) AS DensidadeCalculada,
         CASE
           WHEN Populacao / AreaTerritorial_km2 >= 100 THEN 'Muito alta'
           WHEN Populacao / AreaTerritorial_km2 >=  50 THEN 'Alta'
           WHEN Populacao / AreaTerritorial_km2 >=  20 THEN 'Média'
           WHEN Populacao / AreaTerritorial_km2 >=   5 THEN 'Baixa'
           ELSE 'Muito baixa'
         END AS ClasseAdensamento
  FROM ibge
  ORDER BY DensidadeCalculada DESC
")
print(analise1)

cat("\n\n===== ANÁLISE 2: Indicadores agregados por Região =====\n")
# perfil da regiao a partir do IDH e da renda medios (regra de negocio combinada)
analise2 <- sqldf("
  SELECT Regiao,
         COUNT(*)                           AS QtdEstados,
         SUM(Populacao)                     AS PopulacaoTotal,
         ROUND(AVG(IDH), 3)                 AS IDH_Medio,
         ROUND(AVG(RendimentoPerCapita), 2) AS Rendimento_Medio,
         CASE
           WHEN AVG(IDH) >= 0.750
            AND AVG(RendimentoPerCapita) >= 2000 THEN 'Alto desenvolvimento'
           WHEN AVG(IDH) >= 0.700                                      THEN 'Desenvolvimento intermediário'
           ELSE 'Baixo desenvolvimento'
         END AS PerfilRegiao
  FROM ibge
  GROUP BY Regiao
  ORDER BY IDH_Medio DESC
")
print(analise2)

cat("\n\n===== ANÁLISE 3: Estados com frota acima da média nacional =====\n")
# subconsulta dinamica no filtro + classificacao por porte da frota
analise3 <- sqldf("
  SELECT UF,
         Regiao,
         TotalVeiculos,
         CASE
           WHEN TotalVeiculos >= 10000000 THEN 'Frota muito grande'
           WHEN TotalVeiculos >=  5000000 THEN 'Frota grande'
           ELSE 'Frota média-alta'
         END AS PorteFrota
  FROM ibge
  WHERE TotalVeiculos > (SELECT AVG(TotalVeiculos) FROM ibge)
  ORDER BY TotalVeiculos DESC
")
print(analise3)

cat("\n\n===== ANÁLISE 4: Vulnerabilidade social (AND/OR/NOT) =====\n")
# filtro com operadores logicos + nivel de vulnerabilidade calculado pelo banco
analise4 <- sqldf("
  SELECT UF,
         Regiao,
         RendimentoPerCapita,
         MatriculasFundamental,
         IDH,
         CASE
           WHEN RendimentoPerCapita < 1100 AND IDH < 0.700 THEN 'Crítica'
           WHEN RendimentoPerCapita < 1300 OR  IDH < 0.690 THEN 'Alta'
           ELSE 'Moderada'
         END AS NivelVulnerabilidade
  FROM ibge
  WHERE RendimentoPerCapita < 1500
    AND MatriculasFundamental > 200000
    AND NOT (Regiao = 'Sul' OR Regiao = 'Sudeste')
  ORDER BY RendimentoPerCapita ASC
")
print(analise4)

cat("\n\n===== Gráficos =====\n")
# dois graficos simples para apoiar a leitura (salvos como png na pasta de trabalho)
png("idh_por_regiao.png", width = 900, height = 500)
barplot(setNames(analise2$IDH_Medio, analise2$Regiao),
        main = "IDH médio por região", ylab = "IDH médio",
        col = "gray70", las = 1, ylim = c(0, 0.9))
dev.off()

png("frota_acima_media.png", width = 950, height = 540)
op <- par(mar = c(9, 5, 4, 2))
barplot(setNames(analise3$TotalVeiculos / 1e6, analise3$UF),
        main = "Frota dos estados acima da média (milhões de veículos)",
        ylab = "Veículos (milhões)", col = "gray70", las = 2)
par(op)
dev.off()

cat("Gráficos salvos: idh_por_regiao.png e frota_acima_media.png\n")
cat("\n\n==== Fim das 4 análises ====\n")

# Run from the project root with Rscript --vanilla rating_regression.R
df_0 <- read.csv("output/df.csv", encoding="UTF-8", na.strings="")
stopifnot(!anyDuplicated(df_0$id))
d <- subset(df_0, is.finite(rating) & is.finite(metacritic))
fit <- lm(metacritic ~ rating, data=d)
n <- nobs(fit)
stats <- summary(fit)

# HC3 covariance, following mode_trends.R
X <- model.matrix(fit)
bread <- solve(crossprod(X))
meat <- crossprod(X * (resid(fit) / (1 - hatvalues(fit))))
se <- sqrt(diag(bread %*% meat %*% bread))
b <- coef(fit)
half <- qt(.975, df.residual(fit)) * se
t <- b / se
logp <- log(2) + pt(-abs(t), df.residual(fit), log.p=TRUE)
# Format tiny two-sided p-values without rounding them to zero.
exponent <- floor(logp/log(10))
p_text <- sprintf("%.5fe%+d", exp(logp-exponent*log(10)), exponent)
results <- data.frame(term=names(b), estimate=b, HC3_se=se, HC3_low=b-half,
                      HC3_high=b+half, HC3_t=t, p=p_text, log10_p=logp/log(10),
                      n=n, excluded=nrow(df_0)-n, r2=stats$r.squared,
                      adjusted_r2=stats$adj.r.squared, residual_sd=sigma(fit),
                      pearson=cor(d$rating,d$metacritic),
                      spearman=cor(d$rating,d$metacritic,method="spearman"))
print(results)
stem <- "output/analysis/df/metacritic_by_rating"
dir.create(dirname(stem), recursive=TRUE, showWarnings=FALSE)
write.csv(results, paste0(stem,".csv"), row.names=FALSE)

# Match the full-sample scatterplots in paper_figures/build.R.
draw <- function(paper=FALSE) {
  ink <- "#152E47"
  gray <- "#51677C"
  par(mar=if(paper) c(4.4,5.4,1,1.5) else c(5,5.4,5.6,1.5), las=1, bty="n", fg=ink, col.lab=ink, col.axis=gray)
  plot(d$rating,d$metacritic,type="n",axes=FALSE,xlim=c(1,5),ylim=c(20,100),
       xlab="Player rating (out of 5)",ylab="Metacritic score (out of 100)")
  axis(1,at=seq(1,5,.5),tick=FALSE,cex.axis=.88)
  axis(2,at=seq(20,100,10),tick=FALSE)
  abline(h=seq(20,100,10),col="#DAE4EC")
  points(d$rating,d$metacritic,pch=16,cex=.43,col=adjustcolor("#175BAA",.24))
  x <- range(d$rating)
  lines(x,predict(fit,data.frame(rating=x)),lwd=3,col="#BC510E")
  if(!paper) mtext("Metacritic score by player rating",3,adj=0,line=3.45,font=2,cex=1.36,col=ink)
  subtitle <- sprintf("df_0    /    %s games    /    %+.2f points per rating unit    /    95%% CI [%.2f, %.2f]    /    R\u00b2 = %.4f",
                      format(n,big.mark=","),b[2],b[2]-half[2],b[2]+half[2],stats$r.squared)
  if(!paper) mtext(subtitle,3,adj=0,line=1.65,col=gray,cex=.94)
  if(!paper) mtext("Each dot represents one game. The orange line shows the fitted mean. The slope interval uses HC3 standard errors.",
        1,adj=0,line=3.75,cex=.8,col=gray)
}
font <- if (.Platform$OS.type=="windows") "Arial" else "sans"
cairo_pdf(paste0(stem,".pdf"),width=9.4,height=5.9,family=font)
draw()
invisible(dev.off())
png(paste0(stem,".png"),width=9.4,height=5.9,units="in",res=150,type="cairo",family=font)
draw()
invisible(dev.off())

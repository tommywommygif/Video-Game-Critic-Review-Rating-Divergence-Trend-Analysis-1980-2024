# Run from the project root with Rscript historical_gaps.R
d <- read.csv("output/df.csv", colClasses="character")
stopifnot(all(d$historical %in% c("True","False")))
g <- subset(d, historical=="True")
g$year <- as.integer(substr(g$released,1,4))
g$signed <- as.numeric(g$rating_review_difference)
g$absolute <- abs(g$signed)
stopifnot(!anyDuplicated(g$id), all(is.finite(g$year)), all(is.finite(g$signed)),
          all(abs(g$signed - (20*as.numeric(g$rating)-as.numeric(g$metacritic))) < 1e-8))
out <- "output/analysis/historical"
dir.create(out, recursive=TRUE, showWarnings=FALSE)
write.csv(g[order(g$year),c("id","name","year","signed","absolute")],
          file.path(out,"games.csv"),row.names=FALSE)
years <- seq(min(g$year),max(g$year),length.out=200)
fit_gap <- function(key, data=g) {
  y <- data[[key]]
  x <- (data$year-2000)/10
  m <- lm(y ~ x)
  X <- model.matrix(m)
  A <- solve(crossprod(X)) %*% t(X)
  V <- tcrossprod(sweep(A,2,resid(m)/(1-hatvalues(m)),"*"))
  df <- df.residual(m)
  b <- unname(coef(m)[2])
  se <- sqrt(V[2,2])
  k <- qt(.975,df)
  a <- unname(coef(m)[1])
  ase <- sqrt(V[1,1])
  list(stats=data.frame(gap=key,n=length(y),mean=mean(y),points_per_decade=b,
       lower=b-k*se,upper=b+k*se,p=2*pt(-abs(b/se),df),r2=summary(m)$r.squared,
       intercept_2000=a,intercept_se=ase,intercept_lower=a-k*ase,intercept_upper=a+k*ase,
       intercept_t=a/ase,intercept_p=2*pt(-abs(a/ase),df),slope_se=se,slope_t=b/se,
       df=df,adjusted_r2=summary(m)$adj.r.squared,pearson_r=cor(x,y),
       residual_sd=sigma(m),sd=sd(y),median=median(y)),
       line=a+b*(years-2000)/10)
}
keys <- c("signed","absolute")
fits <- lapply(keys,fit_gap)
stats <- do.call(rbind,lapply(fits,function(f) f$stats))
write.csv(stats,file.path(out,"trends.csv"),row.names=FALSE)
print(stats)
print(table(sign(g$signed)))
for(key in keys) print(fit_gap(key,subset(g,name!="Pac-Man"))$stats)
draw <- function(){
  par(mfrow=c(2,1),mar=c(4.4,5.4,1,1.5),las=1,bty="n",
      fg="#152E47",col.lab="#152E47",col.axis="#51677C")
  for(i in 1:2){
    y <- g[[keys[i]]]
    plot(g$year,y,type="n",axes=FALSE,xlab="Release year",
         ylab=c("Player minus critic score (points)","Absolute gap (points)")[i])
    axis(1,at=seq(1980,2025,5),tick=FALSE,cex.axis=.88)
    axis(2,tick=FALSE)
    abline(h=axTicks(2),col="#DAE4EC")
    if(i==1) abline(h=0,col="#51677C",lty=3)
    points(g$year,y,pch=16,cex=.9,col=adjustcolor(c("#175BAA","#007976")[i],.8))
    lines(years,fits[[i]]$line,lwd=3,col="#BC510E")
  }
}
font <- if (.Platform$OS.type=="windows") "Arial" else "sans"
cairo_pdf(file.path(out,"historical_gaps.pdf"),width=9.4,height=10.4,family=font)
draw()
dev.off()
png(file.path(out,"historical_gaps.png"),width=9.4,height=10.4,units="in",res=144)
draw()
dev.off()
stopifnot(file.copy(file.path(out,"historical_gaps.pdf"),"paper_figures/overleaf",overwrite=TRUE))

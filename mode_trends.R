# Run from the project root. Only output/df.csv is required.
options(scipen=6)
dest <- "output/analysis"
dir.create(dest, recursive=TRUE, showWarnings=FALSE)
d <- read.csv("output/df.csv", encoding="UTF-8", na.strings="")
stopifnot(!anyDuplicated(d$id), all(is.finite(d$rating_review_difference)),
          all(abs(d$rating_review_difference - (20*d$rating-d$metacritic)) < 1e-8))
origin <- as.Date("1972-11-29")
d$decade <- as.numeric(as.Date(d$released)-origin)/3652.5
d$signed <- d$rating_review_difference
d$absolute <- abs(d$signed)
dated <- d[is.finite(d$decade),]
save_table <- function(tab,name) write.csv(tab,file.path(dest,name),row.names=FALSE)

# Reconstruct the nested sample cutoffs only for the six-row reference table.
cutoffs <- c(NA_integer_,5,10,30,50,100)
decades <- do.call(rbind,lapply(seq_along(cutoffs),function(i) {
  threshold <- cutoffs[i]
  s <- if(is.na(threshold)) dated else subset(dated, ratings_count>=threshold)
  data.frame(sample=paste0("df_",i-1),minimum_ratings=threshold,dated_games=nrow(s),
             signed_per_decade=unname(coef(lm(signed~decade,s))[2]),
             absolute_per_decade=unname(coef(lm(absolute~decade,s))[2]))
}))
save_table(decades,"decade_changes.csv")
cutoff_labels <- ifelse(is.na(cutoffs),"None",as.character(cutoffs))
year <- as.integer(substr(dated$released,1,4))
bins <- cut(year,c(1979,1999,2004,2009,2014,2019,2024),
            labels=c("1980-1999","2000-2004","2005-2009","2010-2014","2015-2019","2020-2024"))
stopifnot(!anyNA(bins))
cohorts <- do.call(rbind,lapply(levels(bins),function(period) {
  s <- dated[bins==period,]
  data.frame(period,n=nrow(s),player=mean(20*s$rating),critic=mean(s$metacritic),
             signed=mean(s$signed),absolute=mean(s$absolute),r=cor(s$rating,s$metacritic))
}))
save_table(cohorts,"cohorts.csv")

modes <- c("singleplayer","multiplayer")
games <- subset(dated,primary_mode %in% modes)
games$mode <- factor(games$primary_mode, levels=modes)
# HC3 covariance handles unequal residual variance across dates and modes.
hc3 <- function(fit) {
  X <- model.matrix(fit)
  bread <- solve(crossprod(X))
  meat <- crossprod(X * (resid(fit)/(1-hatvalues(fit))))
  bread %*% meat %*% bread
}
estimate <- function(fit) {
  j <- length(coef(fit))
  b <- unname(coef(fit)[j])
  se <- sqrt(hc3(fit)[j,j])
  delta <- qt(.975,df.residual(fit))*se
  data.frame(points_per_decade=b,HC3_se=se,low=b-delta,high=b+delta,
             p=2*pt(-abs(b/se),df.residual(fit)))
}
groups <- split(games,games$mode)
rows <- list(); tests <- list()
for (outcome in c("signed","absolute")) {
  fits <- lapply(groups,function(s) lm(reformulate("decade",outcome),data=s))
  if(outcome=="signed") signed_fits <- fits
  for (m in modes) {
    f <- fits[[m]]; s <- groups[[m]]
    rows[[length(rows)+1]] <- data.frame(outcome,mode=m,n=nrow(s),
      earliest=min(s$released),latest=max(s$released),intercept=unname(coef(f)[1]),
      estimate(f),r=cor(s$decade,s[[outcome]]),r2=summary(f)$r.squared,residual_sd=sigma(f))
  }
  # The interaction coefficient directly tests multiplayer minus singleplayer slope.
  pooled <- lm(reformulate("decade * mode",outcome),games)
  contrast <- estimate(pooled)
  stopifnot(abs(contrast$points_per_decade-diff(sapply(fits,function(f) coef(f)[2])))<1e-9)
  tests[[outcome]] <- data.frame(outcome,contrast="multiplayer minus singleplayer",contrast)
}
slopes <- do.call(rbind,rows)
tests <- do.call(rbind,tests)
save_table(slopes,"mode_trends.csv")
save_table(tests,"mode_interactions.csv")
print(decades); print(slopes); print(tests)

# Check whether different release windows drive the interaction test.
window <- c(max(sapply(groups,function(s) min(s$decade))),
            min(sapply(groups,function(s) max(s$decade))))
common <- subset(games,decade>=window[1] & decade<=window[2])
shared <- do.call(rbind,lapply(c("signed","absolute"),function(outcome) {
  model <- lm(reformulate("decade * mode",outcome),common)
  data.frame(outcome,earliest=min(common$released),latest=max(common$released),
    solo_n=sum(common$mode==modes[1]),multi_n=sum(common$mode==modes[2]),
    solo_slope=unname(coef(model)[2]),multi_slope=unname(coef(model)[2]+coef(model)[4]),
    estimate(model))
}))
save_table(shared,"mode_shared_window.csv")
print(shared)

# At a common release date, compare fitted levels separately from slopes.
# The mean date of the overlap sample is chosen without using the scores.
reference <- mean(common$decade)
levels_at_date <- do.call(rbind,lapply(c("signed","absolute"),function(outcome) {
  model <- lm(reformulate("decade * mode",outcome),games)
  X <- cbind(1,reference,c(0,1),c(0,reference))
  fitted <- as.numeric(X %*% coef(model))
  delta <- X[2,]-X[1,]
  se <- sqrt(as.numeric(t(delta) %*% hc3(model) %*% delta))
  half <- qt(.975,df.residual(model))*se
  data.frame(outcome,date=origin+round(reference*3652.5),singleplayer=fitted[1],
             multiplayer=fitted[2],difference=diff(fitted),low=diff(fitted)-half,
             high=diff(fitted)+half,p=2*pt(-abs(diff(fitted)/se),df.residual(model)))
}))
save_table(levels_at_date,"mode_levels.csv")
print(levels_at_date)

# Calendar labels correspond to exact day offsets; no extrapolation beyond each mode.
draw <- function(absolute=FALSE,paper=FALSE) {
  ink <- "#18334C"; gray <- "#50667A"
  colors <- c("#175BAA","#B94A0C")
  par(mar=if(paper) c(4.4,5.2,2.7,1.7) else c(5.6,5.2,6.3,1.7),las=1,bty="n",fg=ink,col.lab=ink,col.axis=gray)
  grid <- lapply(groups,function(s) seq(min(s$decade),max(s$decade),length.out=300))
  bands <- lapply(seq_along(modes),function(i) {
    X <- cbind(1,grid[[i]])
    f <- if(absolute) lm(absolute~decade,groups[[i]]) else signed_fits[[i]]
    mid <- as.vector(X %*% coef(f))
    half <- qt(.975,df.residual(f))*sqrt(rowSums((X %*% hc3(f))*X))
    cbind(mid,mid-half,mid+half)
  })
  plot(range(games$decade),range(unlist(bands)),type="n",axes=FALSE,
       xlab="Release year",ylab=if(absolute) "Absolute score difference (points)" else "Player score minus critic score (points)")
  yrs <- seq(1980,2025,5)
  axis(1,at=as.numeric(as.Date(paste0(yrs,"-01-01"))-origin)/3652.5,labels=yrs,
       tick=FALSE,cex.axis=.88)
  ax <- axTicks(2)
  axis(2,at=ax,tick=FALSE,cex.axis=.86)
  abline(h=ax,col="#DFE6ED")
  abline(h=0,col="#8899A9",lty=3)
  for(i in 1:2) {
    xx <- grid[[i]]; b <- bands[[i]]
    polygon(c(xx,rev(xx)),c(b[,2],rev(b[,3])),border=NA,col=adjustcolor(colors[i],.13))
    lines(xx,b[,1],lwd=2.8,lty=i,col=colors[i])
  }
  if(!paper) mtext("Player and critic scores by release year",3,line=4.3,adj=0,font=2,cex=1.36,col=ink)
  if(!paper) mtext(if(absolute) "Fitted absolute gap by primary gameplay mode" else "Fitted signed gap by primary gameplay mode",3,line=2.65,adj=0,col=gray,cex=.97)
  legend("topleft",inset=c(0,if(paper) -.115 else -.16),xpd=NA,bty="n",horiz=TRUE,lty=1:2,lwd=2.8,
         col=colors,text.col=colors,cex=.9,
         legend=if(paper) c("Singleplayer","Multiplayer") else sprintf("%s  (n = %s)",c("Singleplayer","Multiplayer"),
                         formatC(slopes$n[1:2],format="d",big.mark=",")))
  if(!paper) mtext("Shading shows pointwise 95% HC3 confidence intervals for each mean. Lines span observed dates only.",
        1,adj=0,line=4.25,cex=.77,col=gray)
}
font <- if (.Platform$OS.type=="windows") "Arial" else "sans"
cairo_pdf(file.path(dest,"mode_trends.pdf"),width=9,height=5.5,family=font)
draw(); invisible(dev.off())
png(file.path(dest,"mode_trends.png"),width=1440,height=880,res=160,type="cairo",family=font)
draw(); invisible(dev.off())

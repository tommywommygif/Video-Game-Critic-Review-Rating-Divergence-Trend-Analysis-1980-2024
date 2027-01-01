# From the project root: Rscript --vanilla mode_piecewise.R
d <- read.csv("output/df.csv",na.strings="",encoding="UTF-8")
modes <- c("singleplayer","multiplayer")
d$date <- as.Date(d$released)
d$gap <- 20*d$rating-d$metacritic
stopifnot(!anyDuplicated(d$id), all(abs(d$gap-d$rating_review_difference)<1e-8))
games <- subset(d,primary_mode %in% modes & !is.na(date))
groups <- split(games,factor(games$primary_mode,levels=modes))
run_piecewise <- function(absolute=FALSE) {
if(absolute) {
  games$gap <- abs(games$gap)
  groups <- split(games,factor(games$primary_mode,levels=modes))
}
stem <- paste0("output/analysis/mode_piecewise_2006",if(absolute) "_absolute" else "")
dir.create(dirname(stem),showWarnings=FALSE,recursive=TRUE)
origin <- as.Date("2006-01-01")
time <- function(date,cut=origin) as.numeric(date-cut)/3652.5

hc3 <- function(f) {
  X <- model.matrix(f)
  A <- solve(crossprod(X))
  A %*% crossprod(X * (resid(f)/(1-hatvalues(f)))) %*% A
}
contrast <- function(f,L) {
  b <- drop(L %*% coef(f))
  se <- sqrt(rowSums((L %*% hc3(f))*L))
  hw <- qt(.975,df.residual(f))*se
  data.frame(estimate=b,HC3_se=se,low=b-hw,high=b+hw,
             p=2*pt(-abs(b/se),df.residual(f)))
}
fit_split <- function(data,cut=origin,jump=FALSE) {
  data$t <- time(data$date,cut)
  data$hinge <- pmax(data$t,0)
  data$post <- as.integer(data$t>=0)
  if(jump) lm(gap~t+hinge+post,data) else lm(gap~t+hinge,data)
}
analyze <- function(label,cut=origin,jump=FALSE,samples=groups) {
  fits <- lapply(samples,fit_split,cut=cut,jump=jump)
  L <- rbind(before=c(0,1,0),after=c(0,1,1),change=c(0,0,1))
  if(jump) L <- rbind(cbind(L,0),level_jump=c(0,0,0,1))
  rows <- lapply(modes,function(m) {
    s <- samples[[m]]
    f <- fits[[m]]
    data.frame(model=label,mode=m,cut,n_before=sum(s$date<cut),
               n_after=sum(s$date>=cut),term=rownames(L),contrast(f,L),row.names=NULL)
  })
  # Fully interacted regression tests whether the slope changes differ by mode.
  pooled <- do.call(rbind,samples)
  pooled$multi <- as.integer(pooled$primary_mode=="multiplayer")
  f <- update(fit_split(pooled,cut,jump), . ~ . * multi,
              data=transform(pooled,t=time(date,cut),hinge=pmax(time(date,cut),0),
                             post=as.integer(date>=cut)))
  delta <- contrast(f,cbind(0*L,L))
  stopifnot(max(abs(delta$estimate-(rows[[2]]$estimate-rows[[1]]$estimate)))<1e-7)
  rbind(do.call(rbind,rows),data.frame(model=label,mode="multi minus single",cut,
        n_before=sum(pooled$date<cut),n_after=sum(pooled$date>=cut),
        term=rownames(L),delta,row.names=NULL))
}
common <- lapply(groups,function(s) subset(s,date>=min(groups[[2]]$date) &
                                              date<=max(groups[[2]]$date)))
results <- rbind(analyze("continuous"),analyze("allow jump",jump=TRUE),
                 analyze("2006 in earlier period",as.Date("2007-01-01")),
                 analyze("shared dates",samples=common))
for(k in c(3,5)) {
  nearby <- lapply(groups,function(s) subset(s, abs(time(date))<k/10))
  results <- rbind(results,analyze(paste("jump within",k,"years"),jump=TRUE,samples=nearby))
}
annual <- aggregate(gap ~ primary_mode + year,transform(games,year=format(date,"%Y")),
                    function(x) c(n=length(x),mean=mean(x)))
write.csv(annual,paste0(stem,"_annual.csv"),row.names=FALSE)
write.csv(results,paste0(stem,".csv"),row.names=FALSE)
print(subset(results,model=="continuous"),digits=4)

draw <- function(paper=FALSE) {
  ink <- "#18334C"; gray <- "#50667A"; colors <- c("#175BAA","#B94A0C")
  par(mar=if(paper) c(4.4,5.2,2.7,1.7) else c(5.6,5.2,6.3,1.7),las=1,bty="n",fg=ink,col.lab=ink,col.axis=gray)
  bands <- lapply(groups,function(s) {
    x <- sort(c(0,seq(min(time(s$date)),max(time(s$date)),length.out=300)))
    data.frame(x,contrast(fit_split(s),cbind(1,x,pmax(x,0))))
  })
  z <- do.call(rbind,bands)
  plot(range(z$x),range(z$low,z$high),type="n",axes=FALSE,
       xlab="Release year",ylab=if(absolute) "Absolute score difference (points)" else "Player score minus critic score (points)")
  yrs <- c(seq(1980,2000,5),2006,2010,2015,2020,2025)
  axis(1,time(as.Date(paste0(yrs,"-01-01"))),yrs,tick=FALSE,cex.axis=.88)
  axis(2,tick=FALSE,cex.axis=.86)
  abline(h=axTicks(2),col="#DFE6ED")
  abline(h=0,v=0,col="#8899A9",lty=3)
  for(i in 1:2) {
    b <- bands[[i]]
    polygon(c(b$x,rev(b$x)),c(b$low,rev(b$high)),border=NA,col=adjustcolor(colors[i],.13))
    lines(b$x,b$estimate,col=colors[i],lty=i,lwd=2.8)
  }
  if(!paper) mtext(if(absolute) "Absolute player-critic gap by release year" else "Signed player-critic gap by release year",3,line=4.3,adj=0,font=2,cex=1.36,col=ink)
  if(!paper) mtext(if(absolute) "Slopes can change on January 1, 2006. Smaller gaps indicate closer agreement."
        else "Slopes can change on January 1, 2006. Negative gaps mean critics scored games higher.",
        3,line=2.65,adj=0,col=gray,cex=.94)
  legend("topleft",inset=c(0,if(paper) -.115 else -.16),xpd=NA,bty="n",horiz=TRUE,lty=1:2,lwd=2.8,
         col=colors,text.col=colors,cex=.9,
         legend=if(paper) c("Singleplayer","Multiplayer") else sprintf("%s (%s before, %s from 2006)",c("Singleplayer","Multiplayer"),
                        results$n_before[c(1,4)],results$n_after[c(1,4)]))
  if(!paper) mtext("Shading shows pointwise 95% HC3 confidence intervals for the mean. Each line spans observed release dates.",
        1,adj=0,line=4.25,cex=.76,col=gray)
}
font <- if (.Platform$OS.type=="windows") "Arial" else "sans"
cairo_pdf(paste0(stem,".pdf"),width=9,height=5.5,family=font)
draw(); invisible(dev.off())
png(paste0(stem,".png"),width=1440,height=880,res=160,type="cairo",family=font)
draw(); invisible(dev.off())

list(draw=draw,results=results)
}
signed_model <- run_piecewise()
absolute_model <- run_piecewise(TRUE)

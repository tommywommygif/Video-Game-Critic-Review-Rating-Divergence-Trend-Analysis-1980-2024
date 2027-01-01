# Run from the repository root with Rscript analysis.R.
options(stringsAsFactors=FALSE, warn=1, scipen=6)
out <- "output/analysis"
dir.create(out, recursive=TRUE, showWarnings=FALSE)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE","English_United States.utf8"))
font <- if (.Platform$OS.type=="windows") "Arial" else "sans"
save_csv <- function(x, file) write.csv(x, file, row.names=FALSE, na="",fileEncoding="UTF-8")
read_data <- function(n) {
  ext <- if(n=="missing_metacritic") ".csv.gz" else ".csv"
  d <- read.csv(file.path("output",paste0(n,ext)), encoding="UTF-8",
                na.strings="",colClasses=c(id="integer",name="character",released="character"))
  stopifnot(!anyDuplicated(d$id))
  # Skip costly category expansion only when neither outcome is observable.
  # Keep the full partition size for exclusion counts.
  total <- nrow(d)
  if(n=="missing_metacritic") d <- subset(d,!is.na(ratings_count) | !is.na(rating))
  # Only the name field of the source ESRB object is used.
  valid <- grepl('"name":"[^"]+"',d$esrb_rating)
  d$esrb_rating <- ifelse(valid,sub('.*"name":"([^"]+)".*','\\1',d$esrb_rating),NA_character_)
  d$days <- as.numeric(as.Date(d$released)-as.Date("1972-11-29"))
  d$player100 <- 20*d$rating
  d$gap <- d$rating_review_difference
  d$absolute_gap <- abs(d$gap)
  attr(d,"partition_size") <- total
  d
}
sets <- c("df",paste0("df_",1:5),"missing_metacritic","missing_player_rating")
blue <- "#205BB3"; red <- "#D3343C"; green <- "#138344"; ink <- "#172F44"
teal <- "#087F83"; orange <- "#CE641E"; gray <- "#788593"
labels <- c(gap="Player minus critic score (points)", absolute_gap="Absolute gap (points)",
            player100="Player score (out of 100)",metacritic="Critic score (out of 100)",
            ratings_count="Ratings per game")
group_names <- c(esrb="ESRB rating",genre="Genre",tag="Tag",platform="Platform",
                 studio="Studio family",mode="Primary mode")
palette_for <- function(field, g) {
  if (field=="platform") {
    z <- rep("#10AABF",length(g))
    z[grepl("Dreamcast|SEGA|Genesis|Atari (2600|5200|7800|Lynx|Flashback|XEGS)|Jaguar|Neo Geo|3DO|Game Gear|Coleco|Ouya|Intellivision|Vectrex|TurboGrafx",g,ignore.case=TRUE)] <- gray
    z[grepl("Nintendo|Wii|GameCube|Game Boy|NES|Virtual Boy",g)] <- red
    z[grepl("PlayStation|^PS",g)] <- blue
    z[grepl("Xbox",g)] <- green
    z[grepl("Android|iOS|Phone|BlackBerry|Symbian|mobile",g,ignore.case=TRUE)] <- "#DB5098"
    z[g=="PC"] <- "#14171C"
    return(z)
  }
  pal <- c(Nintendo=red,PlayStation=blue,Xbox=green,Valve="#C35D29",Indie="#8050AD",
           Ubisoft="#228BAA",EA="#984D62",Sega="#416BA6",Capcom="#BC870F",
           "Other studios"=gray,Unmapped=gray,"Missing credit"=gray,
           singleplayer=blue,multiplayer=orange,"both/other"=teal)
  if(field %in% c("studio","mode")) return(ifelse(g %in% names(pal),pal[g],teal))
  rep(teal,length(g))
}

# Never count a game twice within the same category.
members <- function(v) {
  v[is.na(v)] <- ""
  parts <- strsplit(v,"|",fixed=TRUE)
  m <- data.frame(i=rep(seq_along(v),lengths(parts)),g=trimws(unlist(parts)))
  unique(m[nzchar(m$g),])
}
rules <- read.csv("studio_rules.csv",encoding="UTF-8")
credits <- function(d) {
  m <- members(d$developers)
  dev <- sort(unique(m$g))
  key <- rep(NA_integer_,length(dev))
  for (j in seq_len(nrow(rules))) {
    hit <- grepl(paste0("^(?:",rules$pattern[j],")(?:$|\\b)"),dev,perl=TRUE,ignore.case=TRUE)
    key[hit & is.na(key)] <- j
  }
  lookup <- data.frame(developer=dev,studio=rules$studio[key],
                       games=tabulate(match(m$g,dev),length(dev)))
  lookup$studio[is.na(key)] <- "Unmapped"
  idx <- match(m$g,dev)
  s <- lookup$studio[idx]
  indie <- grepl("(^|\\|)Indie(\\||$)",d$genres,ignore.case=TRUE)
  # A genre proxy is used only when no credited studio has a mapping.
  s[s=="Unmapped" & indie[m$i] & !m$i %in% m$i[s!="Unmapped"]] <- "Indie"
  missing <- setdiff(seq_len(nrow(d)),m$i)
  group <- function(values,unknown,absent) {
    keep <- values!=unknown | !m$i %in% m$i[values!=unknown]
    unique(data.frame(i=c(m$i[keep],missing),g=c(values[keep],rep(absent,length(missing)))))
  }
  list(studio=group(s,"Unmapped","Missing credit"),
       dev=lookup[order(-lookup$games),])
}

# Arbitrary real responses are allowed. The offset exponential uses a fitted
# intercept and scale, with curvature profiled on the original response scale.
fit_shape <- function(x,y,shape,base) {
  width <- diff(range(x)); left <- min(x)
  project <- function(u) {
    ux <- u-mean(u)
    b <- sum(ux*(y-mean(y)))/sum(ux^2)
    a <- mean(y)-b*mean(u)
    list(a=a,b=b,rss=sum((y-a-b*u)^2))
  }
  k <- NA_real_
  if (shape=="exponential") {
    t <- (x-left)/width
    loss <- function(k) project(expm1(k*t))$rss
    cand <- lapply(list(c(-8,-0.01),c(0.01,8)),function(b) optimize(loss,b))
    k <- cand[[which.min(sapply(cand,"[[","objective"))]]$minimum
  }
  transform <- switch(shape,linear=function(v) v,logarithmic=function(v) log1p(v-base),
                      exponential=function(v) expm1(k*(v-left)/width))
  f <- project(transform(x))
  list(predict=function(v) f$a+f$b*transform(v),a=f$a,b=f$b,k=k,base=base,left=left,width=width)
}

regress <- function(d,field,response,folder) {
  ids <- which(is.finite(d[[field]]) & is.finite(d[[response]]))
  x <- d[[field]][ids]; y <- d[[response]][ids]; n <- length(y)
  time <- field=="days"
  model <- lm(y~x)
  e <- resid(model); h <- hatvalues(model); cook <- cooks.distance(model)
  stu <- rstudent(model)
  slope <- unname(coef(model)[2])
  # HC3 sandwich variance for the slope of a one-predictor model.
  xc <- x-mean(x)
  se <- sqrt(sum((xc*e/(1-h))^2))/sum(xc^2)
  ci <- slope+c(-1,1)*qt(.975,n-2)*se
  shapes <- c("linear","logarithmic","exponential")
  # Fix the domain before CV so even the earliest held-out release has a valid log.
  base <- min(0,x)
  folds <- sample(rep(1:5,length.out=n))
  cv <- sapply(shapes,function(s) {
    errors <- numeric(n)
    for (j in 1:5) {
      test <- folds==j
      f <- fit_shape(x[!test],y[!test],s,base)
      errors[test] <- y[test]-f$predict(x[test])
    }
    sqrt(mean(errors^2))
  })
  best <- if(min(cv)<0.99*cv[1]) names(which.min(cv)) else "linear"
  fit <- fit_shape(x,y,best,base)
  grid <- seq(min(x),max(x),length.out=300)
  pred <- fit$predict(grid)
  flagged <- abs(stu)>3 | cook>4/n
  anomalies <- data.frame(id=d$id[ids],name=d$name[ids],x=x,y=y,residual=e,
                          studentized=stu,cooks_distance=cook,large_residual=abs(stu)>3,
                          influential=cook>4/n)
  stem <- paste(response,"by",field,sep="_")
  save_csv(anomalies[order(-cook)[flagged[order(-cook)]],],file.path(folder,paste0(stem,"_flags.csv")))
  # Draw binned point counts to keep the PDF compact for large tables.
  filename <- file.path(folder,paste0(stem,".pdf"))
  cairo_pdf(filename,width=8.5,height=5.1,family=font)
  on.exit(dev.off())
  par(mar=c(5.6,4.8,4.6,1.4),fg=ink,col.axis=ink,col.lab=ink,las=1,bty="n")
  xlab <- if(time) "Days since 29 Nov 1972 (Pong)" else "Games in series"
  plot(x,y,type="n",xlab=xlab,ylab=labels[response],ylim=range(y,pred),cex.axis=.86)
  abline(h=axTicks(2),col="#E3EAF0")
  if(response=="gap") abline(h=0,col="#97A5AC")
  xi <- round((x-min(x))/diff(range(x))*250)
  yi <- round((y-min(y))/diff(range(y))*145)
  kbin <- xi+251*yi+1L
  counts <- tabulate(kbin); bins <- which(counts>0)
  points(min(x)+(bins-1)%%251*diff(range(x))/250,min(y)+(bins-1)%/%251*diff(range(y))/145,
         pch=16,cex=.36,col=rgb(.06,.36,.55,.18+.75*log1p(counts[bins])/log1p(max(counts))))
  lines(grid,coef(model)[1]+slope*grid,col=orange,lwd=2.4,lty=if(best=="linear") 1 else 2)
  if(best!="linear") lines(grid,pred,col=teal,lwd=2.6)
  mtext(paste(labels[response],"by",if(time) "release date" else "series size"),
        side=3,adj=0,line=2.5,font=2,cex=1.22,col=ink)
  mtext(sprintf("%s    /    n = %s    /    linear slope = %.3g %s    /    R² = %.4f",
        basename(folder),format(n,big.mark=","),slope*if(time)365.25 else 1,
        if(time) "per year" else "per game",summary(model)$r.squared),
        3,adj=0,line=1.1,cex=.86,col=ink)
  mtext(paste("Darker bins contain more games. Orange: OLS.",
         if(best!="linear") paste("Teal:",best,"fit.") else ""),1,line=4.3,adj=0,cex=.74,col=gray)
  data.frame(sample=basename(folder),outcome=response,x=field,n=n,excluded=attr(d,"partition_size")-n,
             xmin=min(x),xmax=max(x),before_pong=if(time) sum(x<0) else NA,
             after_snapshot=if(time) sum(x>as.numeric(as.Date("2026-06-28")-as.Date("1972-11-29"))) else NA,
             intercept=unname(coef(model)[1]),slope=slope,
             slope_per_year=if(time) slope*365.25 else NA,HC3_low=ci[1],HC3_high=ci[2],
             slope_p_HC3=2*pt(-abs(slope/se),n-2),pearson=cor(x,y),spearman=cor(x,y,method="spearman"),
             r2=summary(model)$r.squared,residual_sd=sigma(model),large_residuals=sum(abs(stu)>3),
             influential=sum(cook>4/n),top_influence=d$name[ids[which.max(cook)]],
             rmse_linear=cv[[1]],rmse_log=cv[[2]],rmse_exp=cv[[3]],selected=best,
             fit_a=fit$a,fit_b=fit$b,fit_k=fit$k,log_base_offset=fit$base,
             fitted_start=pred[1],fitted_end=tail(pred,1))
}

# Distribution statistics refer to games inside each category.
describe <- function(y) {
  y <- sort(y); n <- length(y)
  q <- unname(quantile(y,c(.25,.5,.75))); w <- q[3]-q[1]
  lo <- q[1]-1.5*w; hi <- q[3]+1.5*w
  gaps <- diff(y); j <- if(n>1) which.max(gaps) else NA_integer_
  peaks <- NA_integer_; modes <- NA_character_
  if(n>=20) {
    if(y[n]==y[1]) {
      peaks <- 1L; modes <- as.character(y[1])
    } else {
      est <- density(y,n=512)
      ix <- which(diff(sign(diff(est$y)))==-2)+1L
      ix <- ix[est$y[ix]>=.15*max(est$y)]
      peaks <- length(ix)
      modes <- paste(round(est$x[ix],2),collapse=" | ")
    }
  }
  data.frame(n=n,median=q[2],mean=mean(y),sd=sd(y),
    rms_from_median=sqrt(mean((y-q[2])^2)),mad=mad(y,constant=1),
    min=y[1],max=y[n],range=y[n]-y[1],q1=q[1],q3=q[3],iqr=w,
    lower_fence=lo,upper_fence=hi,outliers_low=sum(y<lo),outliers_high=sum(y>hi),
    gap_from=y[j],gap_to=y[j+1],largest_gap=if(n>1)gaps[j] else NA_real_,
    density_peaks=peaks,peak_locations=modes,small_group=n<20)
}

bar_pages <- function(z,field,response,path,subtitle,overview=FALSE) {
  cairo_pdf(path,width=10,height=6.4,family=font,onefile=TRUE)
  on.exit(dev.off())
  for (start in seq(1,nrow(z),by=18)) {
    b <- z[start:min(nrow(z),start+17),]
    names <- b$group
    names <- ifelse(nchar(names)>34,paste0(substr(names,1,31),"..."),names)
    cols <- palette_for(field,b$group)
    par(mar=c(11,5,5.2,1.2),fg=ink,col.axis=ink,col.lab=ink,bty="n",las=1)
    span <- range(0,b$q1,b$q3)
    pad <- max(.1,diff(span)*.12)
    pos <- as.vector(barplot(b$median,ylim=span+c(-pad,pad),col=cols,border=NA,
                             axes=FALSE,space=.42,ylab=labels[response]))
    axis(2,cex.axis=.83,las=1)
    abline(h=0,col=ink,lwd=.8)
    segments(pos,b$q1,pos,b$q3,lwd=3.4,col="white")
    segments(pos,b$q1,pos,b$q3,lwd=1.3,col=ink)
    points(pos,b$median,pch=21,bg="white",col=ink,cex=.83)
    axis(1,at=pos,labels=paste0(names,"  (",b$n,")"),las=2,cex.axis=.74,tick=FALSE)
    mtext(paste(group_names[field]," / ",labels[response],sep=""),3,adj=0,line=3,font=2,
          col=ink,cex=1.22)
    mtext(sprintf("%s    /    %s    /    %s",subtitle,
           if(overview) "18 largest groups" else sprintf("Groups %d-%d of %d",start,start+nrow(b)-1,nrow(z)),
           "Median bars, Q1-Q3 lines, game counts in parentheses"),3,adj=0,line=1.55,col=ink,cex=.83)
    mtext(if(field=="platform") "Nintendo red   /   PlayStation blue   /   Xbox green   /   Other consoles gray   /   PC black   /   Mobile pink   /   Other cyan"
          else if(field=="studio") "Studio families are approximate. Indie includes a genre proxy. Games can contribute to multiple studios."
          else "Ordered by group size. Treat small groups cautiously.",3,line=.32,adj=0,cex=.74,col=gray)
  }
}

categories <- function(d,m,field,response,folder) {
  m <- m[is.finite(d[[response]][m$i]),]
  stopifnot(!anyDuplicated(m),nrow(m)>0)
  groups <- split(m$i,m$g)
  y <- d[[response]]
  stats <- do.call(rbind,lapply(groups,function(ii) describe(y[ii])))
  z <- data.frame(group=names(groups),stats,row.names=NULL)
  # Store game IDs as well as counts for outliers, including multi-label membership.
  f <- match(m$g,z$group)
  pick <- y[m$i]<z$lower_fence[f] | y[m$i]>z$upper_fence[f]
  ii <- m$i[pick]
  stem <- file.path(folder,paste(response,"by",field,sep="_"))
  save_csv(data.frame(group=m$g[pick],id=d$id[ii],name=d$name[ii],value=y[ii]),
           paste0(stem,"_outliers.csv"))
  z <- z[order(-z$n,z$group),]
  save_csv(z,paste0(stem,".csv"))
  bar_pages(z,field,response,paste0(stem,".pdf"),basename(folder))
  if(nrow(z)>18)
    bar_pages(head(z,18),field,response,paste0(stem,"_overview.pdf"),basename(folder),TRUE)
  data.frame(sample=basename(folder),response=response,field=field,
             games=length(unique(m$i)),excluded=attr(d,"partition_size")-length(unique(m$i)),
             categories=nrow(z),memberships=sum(z$n),small_groups=sum(z$small_group))
}

set.seed(19721129)
models <- list(); coverage <- list()
for (s in sets) {
  message("Analyzing ",s)
  d <- read_data(s)
  folder <- file.path(out,s)
  dir.create(folder,showWarnings=FALSE,recursive=TRUE)
  paired <- startsWith(s,"df")
  dev <- credits(d)
  save_csv(dev$dev,file.path(folder,"developer_lookup.csv"))
  fields <- list(platform=members(d$platform),studio=dev$studio)
  if(paired) {
    stopifnot(all(is.finite(d$gap)),all(abs(d$gap-(d$player100-d$metacritic))<1e-8))
    tags <- members(d$tags)
    tags <- tags[!grepl("single[ -]?player|multi[ -]?player",tags$g,ignore.case=TRUE),]
    fields <- c(fields,list(esrb=members(d$esrb_rating),genre=members(d$genres),
                            tag=tags,mode=members(d$primary_mode)))
    stopifnot(nrow(fields$mode)==nrow(d))
  }
  outcomes <- if(paired) "gap" else c("ratings_count",
                if(s=="missing_metacritic") "player100" else "metacritic")
  for (y in outcomes) {
    for (x in if(paired) c("days","game_series_count") else "days")
      models[[length(models)+1]] <- regress(d,x,y,folder)
    for (field in names(fields))
      coverage[[length(coverage)+1]] <- categories(d,fields[[field]],field,y,folder)
  }
  if(paired) models[[length(models)+1]] <- regress(d,"days","absolute_gap",folder)
}
results <- do.call(rbind,models)
coverage <- do.call(rbind,coverage)
stopifnot(nrow(results)==22,nrow(coverage)==44,all(is.finite(results$slope)))
save_csv(results,file.path(out,"regressions.csv"))
save_csv(coverage,file.path(out,"coverage.csv"))
writeLines(capture.output(sessionInfo()),file.path(out,"session.txt"))
message("Finished ",nrow(results)," regressions and ",nrow(coverage)," category comparisons.")


# Show the two interpretations of disagreement on a common scale.
threshold_plot <- function(preview=FALSE) {
  if (preview) png(file.path(out,"thresholds.png"),width=1410,height=780,res=150,type="cairo",family=font) else
    cairo_pdf(file.path(out,"thresholds.pdf"),width=9.4,height=5.2,family=font)
  on.exit(dev.off())
  par(mar=c(4.4,8.4,5.6,1.5),las=1,bty="n",col.axis=ink,fg=ink)
  plot(NA,xlim=c(-3.5,.15),ylim=c(.45,6.55),axes=FALSE,xlab="",ylab="")
  axis(1,at=seq(-3.5,0,.5),cex.axis=.88)
  axis(2,at=6:1,labels=c("Base","5+","10+","30+","50+","100+"),tick=FALSE)
  abline(v=seq(-3.5,0,.5),col="#E4EBEF")
  abline(v=0,col=gray)
  for (measure in c("gap","absolute_gap")) {
    z <- results[results$x=="days" & results$outcome==measure,]
    y <- 6:1 + if(measure=="gap") .14 else -.14
    color <- if(measure=="gap") blue else orange
    segments(3652.5*z$HC3_low,y,3652.5*z$HC3_high,y,col=color,lwd=2.5)
    points(z$slope_per_year*10,y,col=color,pch=16,cex=1.15)
  }
  mtext("How the release-date trend changes with the player rating threshold",3,adj=0,line=3.5,
        col=ink,font=2,cex=1.17)
  mtext("Signed gap",3,adj=0,line=1.85,col=blue,font=2)
  mtext("Absolute gap",3,adj=.32,line=1.85,col=orange,font=2)
  mtext("OLS estimates with 95% HC3 intervals",3,adj=1,line=1.85,col=gray,cex=.83)
  mtext("The base sample requires both scores. Only the other rows apply rating count thresholds.",3,
        adj=0,line=.42,col=gray,cex=.83)
  mtext("Estimated change in points per decade of release date",1,line=2.75,col=ink)
}
threshold_plot()


threshold_plot(TRUE)

##################################
## NHL AWARD PREDICTION PROJECT ##
##################################

## PQ: Predicting the NHL Awards for the 22-23 season
## SQs: Determine the most important predictors in determining an NHL award.
##      Do certain markets have more influence over votes? (TOR vs Columbus)
##      Do media (voting persons) and advanced hockey metrics agree on the "best"
##      players?

## Data was downloaded from Hockey-Reference.com and NHL.com
## Included statistics (stats, advstats, miscstats) from NHL seasons 2016-17 to
##  2022-23 (prediction). Also downloaded the votes for several awards (Norris,
##  Hart (MVP), Calder (Rookie), Selke (Best defensive fwd), All-star teams).

## Data for each player was combined for each season (3 stats csv files) and 
##  their votes for these awards (Selke, Norris, MVP) were added which
## created 3 csv files for each season. The award file with stats for each player
## were concatenated together creating 3 csv files (Selke, Norris, MVP) and data
## was imputed (missing votes = 0) and some columns removed. Data pre-processing
## was done in Python.

## Potential response variable
##    i) total number of voting points 
##    ii) voting shares (proportion of point total) - may make the most sense since
##  one season there was less media (only 100) compared the usual over 200
##    iii) multi-class ordinal response with 6 classes: k=1:1st place vote,..., 
##    k =6: no vote at all (interesting but may need much more research)

## Potential models:
# gonna do number 1 as the response - proportion of total vote points because of 20_21
# there were only 100 voters
## ii) linear regression, LASSO (variable selection), Ridge, Decision Tree, Random Forest,
## GAM - spline fitting, kernel, LOESS for each predictor
# PLS regression or PC Regression

## libraries
library(MASS)  # loaded before tidyverse so dplyr::select is not masked
library(tidyverse)
require(gridExtra)
library(stargazer)
library(VGAM)  # logitlink
library(rpart.plot)  # prp

## run from the project root so the relative data paths resolve

## all plots go to one PDF
dir.create("outputs", showWarnings = FALSE)
pdf("outputs/norris_plots.pdf")

############################################
##            1. NORRIS                   ##
##            2. SELKE                    ##
##            3. HART                     ##
############################################

## import data
norris <-  read.csv(file="data/clean/cleaned_norris.csv" )
# mvp <- read.csv(file="data/clean/cleaned_MVP.csv", sep=",", header=TRUE)
# selke <- read.csv(file="data/clean/cleaned_selke.csv")

# convert year to factor variable
col2factor <-  c("year")
norris <- norris %>% mutate_at(col2factor, as.factor)

###########################
##  Response Variable    ##
###########################

#aggregate the data by year and count the total number of voting points
# use percentage for 20_21 to get on same scale as the rest
# use voting points as the response
norris %>%
  group_by(year) %>% 
  summarise(total_votes = sum(Votes))

norris %>% 
  group_by(year) %>% 
  filter(year != "20_21") %>%
  summarise(total_votes = sum(Votes)) %>%
  summarise(mean(total_votes))

# #  year  total_votes, avg voting points per year = 4580 without 20_21
# <fct>       <dbl>
# 1 16_17        4342
# 2 17_18        4264
# 3 18_19        4446
# 4 19_20        4420
# 5 20_21        2600
# 6 21_22        5070

## voting points are different for every year -- hard to determine error rates if
## we re-calculate all years based on average?

# Response: vote share = Hockey-Reference Vote% (points earned as % of
# maximum possible) rescaled to 0-1. Normalizes for voter-panel size
# changing across seasons.
norris <- norris %>%
  mutate(prop_of_votes = Vote./100)

norris_response <- dplyr::select(norris,-c(Place, Votes, Vote., X1st, X2nd, X3rd, X4th, X5th))


# # Determine total number of voting points available for each season to get the 
# # proportion of points as the response
# norris_response <- norris %>%
#   group_by(year) %>%     
#   mutate(vote_pts_available = sum(Votes)) %>%  
#   ungroup() %>%
#   mutate(proportion_of_votes = Votes/vote_pts_available) %>%  
#   select(-c(Place, Votes, vote_pts_available, Vote., X1st, X2nd, X3rd, X4th, X5th))

##########################################
## SPLIT INTO TRAINING AND TESTING DATA ##
##########################################

# Training uses full-season stats; 2022-23 input is a Feb snapshot.
# Rate stats transfer, counting stats read low, biasing predictions down

# 80/20 random split of pooled 2016-17 to 2021-22 player-seasons, used to compare models. 
# rows are not independent -- the same player's other seasons, and other players
# from the same season in training while a season of his is in test. Test MSEs are
# optimistic as estimates of future-season performance.

# Alternative option: train on past seasons only
# and predict the next (forward-chaining), so every test season is
# strictly future. Player overlap across seasons is not leakage
# in that setup -- at prediction time the players and their history are
# known. 
# The 2022-23 result already works this way: that season was never in training.

n  <- dim(norris_response)[1]   # 1132 by 43
seed <- 42
set.seed(seed)
flag <- sort(sample(n, 0.2*n, replace = FALSE)) 
train <- norris_response[-flag,]
rownames(train) <- NULL  # reset index
test <- norris_response[flag,]
rownames(test) <- NULL  # reset index

# # create dictionary to refer to player and year from row index
# # drop player and year from the data then
# idx2name <- vector()
# name2idx <- vector()
# for (i in seq_len(nrow(norris_response))) {
#   key <- norris_response[i,"year"]
#   value <- norris_response[i, "Player"]
#   idx2name[as.character(key)] <- as.character(value)
# }

# reference dataframe for player and year 
ref_train <- train %>% dplyr::select(Player, year)
train <- train %>% dplyr::select(-c(Player, year))  #drop these columns from the training data
ref_test <- test %>% dplyr::select(Player, year)
test <- test %>% dplyr::select(-c(Player, year))

############################################
##                EDA                     ##
############################################

dim(train)  # 906 by 41
summary(train)

## Histogram of response and predictors based on receiving votes for Norris

#create a histogram with sqrt y-axis to better see the distribution
ggplot(train, aes(x=prop_of_votes))+
  geom_histogram(color="black", fill="grey", bins = 10) +
  scale_y_sqrt()+
  ylab("# of players (sqrt scale)") +
  xlab("Proportion of max number of votes") +
  ggtitle("Distribution of Norris Trophy Training Data") +
  theme(plot.title = element_text(hjust = 0.5))

## histogram of some predictors for players who have votes vs others who don't
pred_hist_data <- train %>% 
  select(G, A, PP.1, PIM, CF, CA, GC, OPS, prop_of_votes) %>%
  mutate(has_votes = as.factor(as.numeric(prop_of_votes > 0)))

#calculate the means of each group
dummy <- pred_hist_data %>%
  group_by(has_votes) %>%
  summarize_all(mean)

dens_G <- ggplot(pred_hist_data, aes(x=G, color=has_votes))  +
  geom_density(fill="grey", alpha=0.75) +
  geom_vline(data = dummy, aes(xintercept = G, color = has_votes), linetype="dashed")+ 
  theme(legend.position="none")
dens_A <- ggplot(pred_hist_data, aes(x=A, color=has_votes))  +
  geom_density(fill="grey", alpha=0.75,show.legend = FALSE )+
  geom_vline(data = dummy, aes(xintercept = A, color = has_votes), linetype="dashed")+ 
  theme(legend.position="none")
dens_PP.1 <- ggplot(pred_hist_data, aes(x=PP.1, color=has_votes))  +
  geom_density(fill="grey", alpha=0.75, show.legend = FALSE)+
  geom_vline(data = dummy, aes(xintercept = PP.1, color = has_votes), linetype="dashed")+ 
  theme(legend.position="none")
dens_PIM <- ggplot(pred_hist_data, aes(x=PIM, color=has_votes))  +
  geom_density(fill="grey", alpha=0.75, show.legend = FALSE)+
  geom_vline(data = dummy, aes(xintercept = PIM, color = has_votes), linetype="dashed")+ 
  theme(legend.position="none")
dens_CF <- ggplot(pred_hist_data, aes(x=CF, color=has_votes))  +
  geom_density(fill="grey", alpha=0.75)+
  geom_vline(data = dummy, aes(xintercept = CF, color = has_votes), linetype="dashed")+ 
  theme(legend.position="none")
dens_CA <- ggplot(pred_hist_data, aes(x=CA, color=has_votes))  +
  geom_density(fill="grey", alpha=0.75)+
  geom_vline(data = dummy, aes(xintercept = CA, color = has_votes), linetype="dashed")+ 
  theme(legend.position="none")
dens_GC <- ggplot(pred_hist_data, aes(x=GC, color=has_votes))  +
  geom_density(fill="grey", alpha=0.75)+
  geom_vline(data = dummy, aes(xintercept = GC, color = has_votes), linetype="dashed")+ 
  theme(legend.position="none")
dens_OPS <- ggplot(pred_hist_data, aes(x=OPS, color=has_votes))  +
  geom_density(fill="grey", alpha=0.75)+
  geom_vline(data = dummy, aes(xintercept = OPS, color = has_votes), linetype="dashed")+ 
  theme(legend.position="none")


# plot the histograms
grid.arrange(dens_G, dens_A, dens_PP.1, dens_PIM, ncol=2, nrow=2)
grid.arrange(dens_CF, dens_CA, dens_GC, dens_OPS, ncol=2, nrow=2)

# scatter plots
pred_scatter_data <- train %>% 
  select(PGA, HIT, OPS, CF, prop_of_votes) %>%
  mutate(has_votes = as.factor(as.numeric(prop_of_votes > 0)))
plt1 <- ggplot(pred_scatter_data, aes(x=PGA, y= prop_of_votes))  +
  geom_point()+
  geom_smooth(method=lm) #add linear trend line
plt2 <- ggplot(pred_scatter_data, aes(x=HIT, y= prop_of_votes))  +
  geom_point()+
  geom_smooth(method=lm) #add linear trend line
plt3 <- ggplot(pred_scatter_data, aes(x=CF, y= prop_of_votes))  +
  geom_point()+
  geom_smooth(method=lm) #add linear trend line
plt4 <- ggplot(pred_scatter_data, aes(x=OPS, y= prop_of_votes))  +
  geom_point()+
  geom_smooth(method=lm) #add linear trend line
grid.arrange(plt1,plt2,plt3,plt4)

# correlation matrix for predictors -c(PTS,SH,SH.1)
cor_matrix = round(cor(train),2)
corrplot::corrplot(cor_matrix, tl.cex=0.6)

cor_matrix <- as.data.frame(cor_matrix)
cor_matrix[abs(cor_matrix) < 0.8 | cor_matrix ==1 ] <- ""
cor_matrix <- as.data.frame(cor_matrix)
cor_matrix <- mutate_all(cor_matrix, function(x) as.numeric(as.character(x)))

### EDA observations:
#
# players who have votes clearly have more goals, and assists. Large proportion
# of dman have significant toi throughout the year -- (TOI) is total and isn't
# per game.
# Total Corsi For and Corsi Against are also slightly higher for dman who received votes
# Goals created (GC) is significantly higher for players who have votes.
# high correlations between offensive statistical categories such as G, A, pts, GC, etc.
# a lot of predictors have similar offensive statistics
# look at dropping some of these predictors to reduce multicollinearity and improve model performance:
#   Drop Fenwick categories -- similar statistic as Corsi
#   Drop Pts -- aggregate of G + A
#   dropCols <- c("FF", "FA", "PTS")

plots1 <- c(1:10,41)
# scatter plots of predictors
plot(train[,plots1])

############################################
##             MODELS                     ##
############################################

### 0. BASELINE MODEL
# baseline model: predict the mean of the response for all players
mean(train$prop_of_votes)  #0.034
mean((test$prop_of_votes - mean(train$prop_of_votes))^2)  #0.00579

### 1. REGRESSION
library(car)
library(regclass)  #vif?

# regression with all predictors
modlm <- lm(prop_of_votes ~. , data= train)
summary(modlm)

# drop PTS, SH, SH.1
train <- train %>% dplyr::select(-c(PTS,SH,SH.1))
test <- test %>% dplyr::select(-c(PTS,SH,SH.1))
modlm <- lm(prop_of_votes ~. , data= train)
summary(modlm)
vif(modlm)
# drop predictors that are not significant and really high VIF (high correlation)

modlm <- lm(prop_of_votes ~. , data= train)
summary(modlm)
summary(modlm)$r.squared  #0.3366
predict <- predict(modlm, train[,-38])
mean((predict - train[,38])^2)
predict_lm <- predict(modlm,test[,-38])
mean((predict_lm - test[,38])^2)   #0.00579

n <- dim(train)[1]
sse <- sum((predict - train[,38])^2) 
sst <- sum((train[,38] - mean(train[,38]))^2)
rsq <- 1 - (sse/ sst)
rsq
#model assumptions
resids <- stdres(modlm)
fits <- modlm$fitted.values
plot(fits,resids)
hist(resids)
qqPlot(resids)
plot(train$G, resids)
par(mfrow = c(2, 2))
plot(modlm)
# stargazer(summary(modlm))

### 2. LASSO REGRESSION
library(glmnet)
cvfit <- cv.glmnet(as.matrix(train[,-38]), train[,38]) # 10 fold cross-validation to determine hyper-parameter
plot(cvfit) # cv curve
cvfit$lambda.min    # 0.0004740253

lasso.model <- glmnet(as.matrix(train[,-38]), train[,38],  alpha=1, family="gaussian", lambda = cvfit$lambda.min ) # refit model with lambda.min
coef(lasso.model)   # coef
lasso.model$dev.ratio   # R2 = 0.3196
predict <- predict(lasso.model, as.matrix(train[,-38]), s="lambda.min")
mean((predict - train[,38])^2)   # 0.00525
predict_lasso <- predict(lasso.model, as.matrix(test[,-38]), s="lambda.min")
mean((predict_lasso - test[,38])^2)   # 0.00583

summary(lasso.model$beta)
## logit transformed regression
  # between (0,1)
library(car)
eps = 0.001 # might need to make sure >0  add epsilon
train_logit <- train %>% 
  mutate(prop_of_votes = ifelse(prop_of_votes==0, prop_of_votes + eps, prop_of_votes)) %>%
  mutate(prop_of_votes_logit = logitlink(prop_of_votes)) %>%
  select(-c(prop_of_votes))

#create a histogram wit to better see the distribution
ggplot(train_logit, aes(x=prop_of_votes_logit))+
  geom_histogram(color="black", fill="grey", bins = 10) +
  ylab("# of players (sqrt scale)") +
  xlab("Proportion of max number of votes") +
  ggtitle("Distribution of Norris Trophy Training Data") 

ggplot(train, aes(x=A, y= prop_of_votes)) +
  geom_point()
ggplot(train_logit, aes(x=A, y= prop_of_votes_logit)) +
  geom_point()
ggplot(test, aes(x=A, y= prop_of_votes)) +
  geom_point()

### 3. LOGIT REGRESSION
logit_model <- lm(prop_of_votes_logit ~ ., data= train_logit)  
summary(logit_model)
summary(logit_model)$r.squared

#model assumptions
resids <- stdres(logit_model)
fits <- logit_model$fitted.values
plot(fits,resids)
hist(resids)
qqPlot(resids)
plot(train$G, resids)

#training error
predict <- predict(logit_model, train_logit[,-38])
mean((predict - train_logit[,38])^2)  #0.82305
# test error
test_logit <- test %>%
  mutate(prop_of_votes = ifelse(prop_of_votes==0, prop_of_votes + eps, prop_of_votes)) %>%
  mutate(prop_of_votes_logit = logitlink(prop_of_votes)) %>%
  select(-c(prop_of_votes))
ggplot(test_logit, aes(x=A, y= prop_of_votes_logit)) +
  geom_point()
predict_logit <- predict(logit_model, test_logit[,-38])
mean((predict_logit - test_logit[,38])^2)   # 0.89305

### 4. BETA REGRESSION
library(betareg)
eps = 0.001 # might need to make sure >0  add epsilon
train_beta <- train %>% 
  mutate(prop_of_votes = ifelse(prop_of_votes==0, prop_of_votes + eps, prop_of_votes))
beta.model <- betareg(prop_of_votes ~ ., data= train_beta, link="logit") 
summary(beta.model)
summary(beta.model)$pseudo.r.squared  #0.4316
par(mfrow=c(2,2))
plot(beta.model)

#train error
predict_beta_tr <- predict(beta.model, train_beta, type="response")
mean((predict_beta_tr - train_beta[,38])^2)  #0.003916

#test error
test_beta <- test %>% 
  mutate(prop_of_votes = ifelse(prop_of_votes==0, prop_of_votes + eps, prop_of_votes))
predict_beta <- predict(beta.model, test_beta, type="response")
mean((predict_beta - test_beta[,38])^2)  #0.005922


## NON-PARAMETRIC
### 5. RANDOM FOREST
library(randomForest) 
library(caret)

# 5 folds for cross validation from training data for caret::train function
train_control <- trainControl(method = "cv", number = 5, search = 'grid')

## hyper parameter fitting: mtry - # of variables to sample at each node (1-4)
##                         ntree - # of trees to grow
fit <- train(prop_of_votes~., data= train, method="rf", trControl= train_control)
# mtry = 19 optimal value for RMSE 0.074
modelRF <- randomForest(prop_of_votes~., data= train, mtry=19, importance=TRUE)
importance(modelRF)
varImpPlot(modelRF)
## Rsquared = 0.5991
#training error
predict <- predict(modelRF, train[,-38])
mean((predict - train[,38])^2)     # 0.00055

#testing error
predict_RF <- predict(modelRF, test[,-38])
mean((predict_RF - test[,38])^2)     # 0.0036

n <- dim(train)[1]
sse <- sum((predict - train[,38])^2) 
sst <- sum((train[,38] - mean(train[,38]))^2)
rsq <- 1 - (sse/ sst)   # this doesn't match up with Rsquared above..

### 6. DECISION TREE
library(rpart)  # decision tree
fit <- rpart(prop_of_votes~., data=train, method="anova")
opt <- which.min(fit$cptable[, "xerror"]); 
cp1 <- fit$cptable[opt, "CP"] # cost complexity =0.01
plotcp(fit)
printcp(fit)
model_tree <- prune(fit,cp=cp1);
summary(model_tree)
prp(model_tree)

print(model_tree)
pred_tr <- predict(model_tree, train[,-38])
mean((pred_tr - train[,38])^2)   # 0.00213

pred_tree <- predict(model_tree, test[,-38])
mean((pred_tree - test[,38])^2)   # 0.004
n <- dim(train)[1]
mse <- mean((pred_tr - train[,38])^2) 
sst <- sum((train[,38] - mean(train[,38]))^2)
rsq <- 1 - ((n*mse)/ sst)

# 7. KNN REGRESSION
library(caret)
# 5-fold cross validation to tune hyper-parameters k
set.seed(seed)
preProc <- preProcess(x = train[,-38])  # scale and mean center data for knn reg
train_knn <- predict(preProc, train)
test_knn <- predict(preProc, test)
knn_fit <- train(prop_of_votes~., 
                 data= train_knn,
                 method= 'knn',
                 tuneGrid   = expand.grid(k = 1:100),
                 trControl= train_control)

knn_fit   # k=4, RMSE=0.053
knn.model <- knnreg(train_knn[,-38], train_knn[,38], k=4) 
pred_tr <- predict(knn.model, train[,-38])
mean((pred_tr - train_knn[,38])^2)   #0.0971
knn.pred <- predict(knn.model, test_knn[,-38])
mean((knn.pred - test_knn[,38])^2)    # 0.00512

############################################
##            PREDICTION                  ##
############################################

## Predict Norris trophy winner using RF model and 2022-23 data (Feb snapshot)
## import data and make adjustments needed
norris_2223 <-  read.csv(file="data/clean/cleaned_22_23Norris.csv" )
norris_2223_ref <- norris_2223 %>% dplyr::select(Player)
norris_2223 <- norris_2223 %>% dplyr::select(-c(Player,PTS,SH,SH.1))

predict_norris <- predict(modelRF, norris_2223)
predict_norris <- cbind(norris_2223_ref,predict_norris, norris_2223)
predict_norris <- predict_norris %>% arrange(desc(predict_norris))
predict_norris[1:10,c("Player","predict_norris")]

write.csv(predict_norris[, c("Player", "predict_norris")],
          "outputs/norris_2022_23_predictions.csv", row.names = FALSE)

        
dev.off()

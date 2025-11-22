rm(list = ls(all = T))
# Clear plotting device to avoid overlapping plots
while(!is.null(dev.list())) dev.off()

# setwd("...") # Set path if needed

# Set random seed to ensure reproducible tie-breaking results
set.seed(123) 

# ==============================================================================
# 1. Data Loading and Preprocessing
# ==============================================================================
data = read.csv("Data/gamelogs/nba_team_game_logs_2010_2024.csv")
data = data[which(data$MIN == 48),]
data$SEASON_YEAR = substr(data$SEASON_YEAR,start = 6, stop = 7)
numeric_column = sapply(data, is.numeric)
cols_to_scale = c(10,11,13,14,16,17,19,20, 22:28)
cols_useful = c(1,2,6,8)

WEST_rank = read.csv("Data/ranks/west_regular_rank_2010_2024.csv")
EAST_rank = read.csv("Data/ranks/east_regular_rank_2010_2024.csv")

# Ensure ID sorting
WEST_rank = WEST_rank[order(WEST_rank$id),]
EAST_rank = EAST_rank[order(EAST_rank$id),]

EAST_id = EAST_rank$id
WEST_id = WEST_rank$id

names(WEST_rank)[which(names(WEST_rank)!= "id")] <- as.character(c(10:24))
names(EAST_rank)[which(names(EAST_rank)!= "id")] <- as.character(c(10:24))

# Read and fix playoff lists (Note: paths might be swapped in original code, keeping logic)
EAST_playoff = read.csv("Data/playoff/nba_playoff_team_west_2010_2023.csv", check.names = FALSE) 
WEST_playoff = read.csv("Data/playoff/nba_playoff_team_east_2010_2023.csv", check.names = FALSE)

# Construct data_interested
data_interested = data.frame()
for(year in 10:24){
  df = data[data$SEASON_YEAR == year,]
  if(nrow(df) > 0){
    tmpdf = df[,cols_to_scale]
    tmpdf = scale(tmpdf)
    df[,cols_to_scale] = tmpdf
    data_interested = rbind(data_interested, df[,c(cols_useful,cols_to_scale)])
  }
}
rm(year, tmpdf, df)
data_interested$WL = ifelse(data_interested$WL == "W", 1, 0)

# ==============================================================================
# 2. Function Definitions (Return Score)
# ==============================================================================

model_probit = function(data){
  tryCatch({
    glm(WL ~ ., family = binomial(link = "probit"), data = data[,c(4:19)])
  }, error = function(e) { return(NULL) })
}

Index = function(year, team, k, model){ 
  df = data_interested[data_interested$SEASON_YEAR == year & data_interested$TEAM_ID == team,]
  if(nrow(df) == 0) return(0)
  df = df[order(df$GAME_DATE),c(5:19)]
  use_k = min(k, nrow(df))
  if(use_k == 0) return(0)
  pred = predict(model, newdata = df[1:use_k,], type = "response")
  return(sum(pred)/k)
}

# Method A: Addition (For Kendall Tau)
get_scores_add = function(year, region, k, model){ 
  rank_idx = list()
  rankn = list()
  for(i in region){
    rank_idx = c(rank_idx, Index(year, i, k, model))
    df = data_interested[data_interested$SEASON_YEAR == year & data_interested$TEAM_ID == i,]$WL
    use_k = min(k, length(df))
    if(use_k > 0) rankn = c(rankn, sum(df[1:use_k])/k) else rankn = c(rankn, 0)
  }
  total_score = Reduce(`+`, list(unlist(rank_idx), unlist(rankn)))
  return(total_score)
}

# Method B: Multiplication (For Kendall Tau & Top N)
get_scores_mult = function(year, region, k, model){ 
  rank_idx = list()
  rankn = list()
  for(i in region){
    rank_idx = c(rank_idx, Index(year, i, k, model))
    df = data_interested[data_interested$SEASON_YEAR == year & data_interested$TEAM_ID == i,]$WL
    use_k = min(k, length(df))
    if(use_k > 0) rankn = c(rankn, sum(df[1:use_k])/k) else rankn = c(rankn, 0)
  }
  total_score = unlist(rank_idx) * unlist(rankn)
  return(total_score)
}

get_scores_naive = function(year, region, k){
  rank_list = list()
  for(i in region){
    df = data_interested[data_interested$SEASON_YEAR == year & data_interested$TEAM_ID == i,]$WL
    use_k = min(k, length(df))
    if(use_k > 0) rank_list = c(rank_list, sum(df[1:use_k])/k) else rank_list = c(rank_list, 0)
  }
  return(unlist(rank_list))
}

diff.rank = function(rank1, rank2){ 
  return(cor(as.numeric(rank1), as.numeric(rank2), method = "kendall", use = "pairwise.complete.obs"))
}

# ==============================================================================
# 3. Main Loop (First 60 Games)
# ==============================================================================

max_k = 60 

total_tau = array(0, dim = c(2,3,max_k))

west_acc_list = list()
for(n in 2:7) {
  west_acc_list[[paste0("Top", n)]] = array(0, dim = c(2, max_k))
}

Region = list(EAST_id, WEST_id)
RANK = list(EAST_rank, WEST_rank)

for(k in 1:max_k){
  if(k %% 5 == 0) print(paste("Processing Game k =", k))
  
  for(conf in 1:2){
    calc_top_n = (conf == 2)
    tau = matrix(nrow = 3, ncol = 15)
    
    if(calc_top_n){
      acc_n_storage = list()
      for(n in 2:7) acc_n_storage[[paste0("Top", n)]] = matrix(nrow = 2, ncol = 15)
    }
    
    current_ids = Region[[conf]]
    
    for(year in 10:24){
      train_data = data_interested[which(data_interested$SEASON_YEAR != year),]
      model = model_probit(train_data)
      
      # 1. Get Scores
      scores_naive = get_scores_naive(year, current_ids, k)
      
      if(!is.null(model)){
        scores_add = get_scores_add(year, current_ids, k, model)
        scores_mult = get_scores_mult(year, current_ids, k, model)
      } else {
        scores_add = scores_naive
        scores_mult = scores_naive
      }
      
      # 2. Convert to Rank (For Kendall Tau - use min to match general ranking habits)
      rank_naive_res = rank(-scores_naive, ties.method = 'min')
      rank_add_res = rank(-scores_add, ties.method = 'min')
      rank_mult_res = rank(-scores_mult, ties.method = 'min')
      
      # 3. Actual Rank
      sorted_rank_df = RANK[[conf]][order(RANK[[conf]]$id), ]
      rank_actual = sorted_rank_df[, as.character(year)]
      
      # --- Tau ---
      valid_idx = !is.na(rank_actual)
      tau[1, year-9] = diff.rank(rank_actual[valid_idx], rank_naive_res[valid_idx])
      tau[2, year-9] = diff.rank(rank_actual[valid_idx], rank_add_res[valid_idx])
      tau[3, year-9] = diff.rank(rank_actual[valid_idx], rank_mult_res[valid_idx])
      
      # --- West Top N (2-7) Accuracy (Strict Selection) ---
      if(calc_top_n){
        for(n in 2:7){
          actual_top_n = current_ids[which(rank_actual <= n)]
          
          # Strict selection of top n (random sort for ties)
          rank_strict_naive = rank(-scores_naive, ties.method = "random")
          rank_strict_mult = rank(-scores_mult, ties.method = "random")
          
          pred_naive = current_ids[which(rank_strict_naive <= n)]
          pred_mult = current_ids[which(rank_strict_mult <= n)]
          
          acc_n_storage[[paste0("Top", n)]][1, year-9] = length(intersect(pred_naive, actual_top_n)) / n
          acc_n_storage[[paste0("Top", n)]][2, year-9] = length(intersect(pred_mult, actual_top_n)) / n
        }
      }
    }
    
    total_tau[conf,,k] = rowMeans(tau, na.rm=TRUE)
    
    if(calc_top_n){
      for(n in 2:7){
        west_acc_list[[paste0("Top", n)]][, k] = rowMeans(acc_n_storage[[paste0("Top", n)]], na.rm=TRUE)
      }
    }
  }
}

# ==============================================================================
# 4. Plotting
# ==============================================================================

draw_original_style = function(filename, data_naive, data_our, title_text, ylab_text){
  # Save to Visualization folder
  filepath = paste0("Visualization/", filename)
  png(filepath, width = 800, height = 600)
  
  plot(data_naive, ylim = c(0,1), xlab = "k", ylab = ylab_text, main = title_text, type="l", col="black", lwd=1)
  lines(data_our, col = "red", lwd=1)    
  
  # Draw points (Baseline black dots, Our Model black dots on red line)
  points(data_naive, col="black", pch=1)
  points(data_our, col="black", pch=1) 
  
  legend("bottomright", legend=c("Naive", "Model"), col=c("black", "red"), lty=1, pch=1)
  
  dev.off()
}

# 1. Kendall Tau
draw_original_style("West_Tau_Add.png", total_tau[2,1,], total_tau[2,2,], "West - Kendall Tau (Add vs Naive)", "Kendall Tau")
draw_original_style("West_Tau_Mult.png", total_tau[2,1,], total_tau[2,3,], "West - Kendall Tau (Mult vs Naive)", "Kendall Tau")
draw_original_style("East_Tau_Add.png", total_tau[1,1,], total_tau[1,2,], "East - Kendall Tau (Add vs Naive)", "Kendall Tau")
draw_original_style("East_Tau_Mult.png", total_tau[1,1,], total_tau[1,3,], "East - Kendall Tau (Mult vs Naive)", "Kendall Tau")

# 2. West Top N Accuracy
for(n in 2:7){
  fname = paste0("West_Top", n, "_Accuracy.png")
  tname = paste0("West - Top ", n, " Accuracy")
  
  naive_data = west_acc_list[[paste0("Top", n)]][1, ]
  our_data = west_acc_list[[paste0("Top", n)]][2, ]
  
  draw_original_style(fname, naive_data, our_data, tname, "Accuracy")
}

print("All plots generated successfully.")

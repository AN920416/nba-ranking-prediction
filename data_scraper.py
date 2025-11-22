import pandas as pd
import os
import time
from nba_api.stats.static import teams
from nba_api.stats.endpoints import playoffpicture
from nba_api.stats.endpoints import teamgamelogs

DATA_DIR = os.path.join("Data")
GAMELOGS_DIR = os.path.join(DATA_DIR, "gamelogs")
PLAYOFF_DIR = os.path.join(DATA_DIR, "playoff")

os.makedirs(GAMELOGS_DIR, exist_ok=True)
os.makedirs(PLAYOFF_DIR, exist_ok=True)

# ==========================================
# 1. Get Team List
# ==========================================
print("Fetching NBA Teams list...")
nba_teams = teams.get_teams()
nba_teams_df = pd.DataFrame(nba_teams)
# print(nba_teams_df.head())

# ==========================================
# 2. Get Playoff Picture (2010-2023)
# ==========================================
print("Starting Playoff Picture retrieval (2010-2023)...")

# Season IDs for playoffs (e.g., 22010 for 2010-11 season playoffs)
# Note: 220xx represents the season starting year. 
seasonLst = ["22010", "22011", "22012", "22013", "22014", "22015", 
             "22016", "22017", "22018", "22019", "22022", "22023"]

west_playoff_team_list = pd.DataFrame()
east_playoff_team_list = pd.DataFrame()

for y in seasonLst:
    try:
        print(f"Fetching Playoff Picture for season ID: {y}")
        playoff = playoffpicture.PlayoffPicture(season_id=y, timeout=30)
        
        # Dataframe 0 is West, 1 is East (Usually)
        # Based on NBA API structure:
        # Index 0: West Conf Playoff Picture
        # Index 1: East Conf Playoff Picture
        west = playoff.get_data_frames()[0]
        east = playoff.get_data_frames()[1]

        # Extract High Seed and Low Seed teams for West
        west_teams = []
        # Add High Seeds (1-4 usually)
        if "HIGH_SEED_TEAM_ID" in west.columns:
            for t in west["HIGH_SEED_TEAM_ID"].values:
                west_teams.append(t)
        # Add Low Seeds (5-8 usually) - Reversed to match bracket order typically
        if "LOW_SEED_TEAM_ID" in west.columns:
            for t in west["LOW_SEED_TEAM_ID"].iloc[::-1].values:
                west_teams.append(t)
        
        # Extract High Seed and Low Seed teams for East
        east_teams = []
        if "HIGH_SEED_TEAM_ID" in east.columns:
            for t in east["HIGH_SEED_TEAM_ID"].values:
                east_teams.append(t)
        if "LOW_SEED_TEAM_ID" in east.columns:
            for t in east["LOW_SEED_TEAM_ID"].iloc[::-1].values:
                east_teams.append(t)

        # Append to dataframe as a column with the year/season ID
        # We use pd.Series to handle potential length mismatches if any (though playoffs are usually fixed)
        west_playoff_team_list[y] = pd.Series(west_teams)
        east_playoff_team_list[y] = pd.Series(east_teams)
        
        time.sleep(1) # Sleep to prevent API timeout

    except Exception as e:
        print(f"Error fetching playoffs for {y}: {e}")
        continue

# Save Playoff CSVs to the Data/playoff directory
west_playoff_team_list.to_csv(os.path.join(PLAYOFF_DIR, "nba_playoff_team_west_2010_2023.csv"), index=False)
east_playoff_team_list.to_csv(os.path.join(PLAYOFF_DIR, "nba_playoff_team_east_2010_2023.csv"), index=False)
print("Saved Playoff data to Data/playoff.")


# ==========================================
# 3. Get Game Logs of All Teams (2010-2024)
# ==========================================
print("Starting Game Logs retrieval (2010-2024)...")

# We iterate through years 2010 to 2024.
# Season format for API: "YYYY-YY" (e.g., "2009-10" for year 2010 in your file naming convention)
# Your R code uses `substr(SEASON_YEAR, 6, 7)` to get the year.
# Typically:
# Year 2010 file -> Season "2009-10"
# Year 2024 file -> Season "2023-24"

for year in range(2010, 2025):
    season_str = f"{year-1}-{str(year)[-2:]}" # Converts 2010 to '2009-10'
    print(f"Fetching Game Logs for Season: {season_str} (File Year: {year})")
    
    season_game_logs = pd.DataFrame()
    
    # Iterate through all teams to get their logs for this specific season
    for t in nba_teams_df['full_name']:
        try:
            team_id = nba_teams_df.loc[nba_teams_df['full_name'] == t, "id"].values[0]
            
            # Fetch logs
            team_logs = teamgamelogs.TeamGameLogs(
                team_id_nullable=team_id, 
                timeout=30, 
                season_nullable=season_str
            )
            df = team_logs.get_data_frames()[0]
            
            # Concatenate to the season dataframe
            season_game_logs = pd.concat([season_game_logs, df], ignore_index=True)
            
            # Sleep briefly to be nice to the API
            time.sleep(0.6) 
            
        except Exception as e:
            print(f"Error fetching logs for {t} in {season_str}: {e}")
            continue
    
    # Save individual season file to Data/gamelogs
    output_path = os.path.join(GAMELOGS_DIR, f"nba_team_game_logs_{year}.csv")
    season_game_logs.to_csv(output_path, index=False)
    print(f"Saved: {output_path}")

# ==========================================
# 4. Combine Game Logs into One File
# ==========================================
print("Combining all game logs...")

game_logs_combined = pd.DataFrame()

# Loop through the files we just created (or existing ones)
for y in range(2010, 2025):
    file_path = os.path.join(GAMELOGS_DIR, f"nba_team_game_logs_{y}.csv")
    try:
        if os.path.exists(file_path):
            df = pd.read_csv(file_path)
            game_logs_combined = pd.concat([game_logs_combined, df], ignore_index=True)
        else:
            print(f"Warning: File not found {file_path}")
    except Exception as e:
        print(f"Error reading {file_path}: {e}")

# Save the final combined file inside Data/gamelogs
combined_path = os.path.join(GAMELOGS_DIR, "nba_team_game_logs_2010_2024.csv")
game_logs_combined.to_csv(combined_path, index=False)
print(f"Saved combined game logs to: {combined_path}")

print("All tasks completed successfully.")
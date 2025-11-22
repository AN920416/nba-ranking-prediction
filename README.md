# NBA Regular Season Ranking Prediction using Probit Models

![Python](https://img.shields.io/badge/Python-3.8%2B-blue)
![R](https://img.shields.io/badge/R-4.0%2B-blue)
![Course](https://img.shields.io/badge/Course-Fin%207047-lightgrey)
![Status](https://img.shields.io/badge/Status-Academic%20Project-success)

>This project serves as the final capstone for the course **Fin 7047: Quantitative Analysis**.

## Project Overview

This project investigates the predictability of NBA regular season rankings using historical game data from **2010 to 2024**. By employing a **Probit Regression Model**, we analyze standardized game statistics (e.g., FG%, Rebounds, Turnovers) to derive an "expected winning probability" that captures implicit team strength beyond simple win/loss records.

The study demonstrates that a **hybrid approach** (combining Probit model estimates with baseline win percentages) significantly outperforms traditional methods in forecasting final standings during the **early stages of the season (first 30 games)**.

### Key Features
* **End-to-End Pipeline**: Automated data scraping (Python) $\rightarrow$ Data Processing $\rightarrow$ Statistical Modeling (R) $\rightarrow$ Validation.
* **Advanced Modeling**: Utilized Probit models to estimate latent team strength.
* **Rigorous Validation**: Implemented a **Leave-One-Year-Out Cross-Validation** strategy to ensure robust temporal testing.
* **Custom Indicators**: Designed and tested three distinct predictive indicators against a naive baseline.

---

## Methodology

### 1. Data Collection (Python)
We utilized the `nba_api` to scrape comprehensive data for all 30 NBA teams across 15 seasons (2010-2024), including:
* **Game Logs**: Detailed box scores for every game.
* **Playoff Pictures**: Historical seeding and conference standings.
* *Note: Data is standardized annually to remove long-term trends such as pace inflation.*

### 2. The Probit Model (R)
We treat the game result ($Y \in \{0,1\}$) as the dependent variable and game statistics ($X$) as independent variables. The model estimates the probability of winning based on team performance metrics:

$$P(Y=1|X) = \Phi(X'\beta)$$

### 3. Predictive Indicators
We compared three indicators against a **Baseline** (current win %):
* **Indicator 1 (Pure Model)**: Average estimated winning probability from the Probit model.
* **Indicator 2 (Average)**: Average of Probit prediction and Baseline win %.
* **Indicator 3 (Product)**: Product of Probit prediction and Baseline win % (*Best Performer*).

---

## Key Results

The analysis reveals that game outcomes in the early season are highly stochastic. Our **Hybrid Indicator (Indicator 3)** successfully filters out noise by leveraging statistical expectations.

* **Early Season Accuracy**: The model shows higher Kendall's Tau rank correlation with final standings compared to the baseline during the first 0-40 games.
* **Selection Accuracy**: The model is particularly effective at identifying the Top $N$ teams (Playoff contenders) early in the season.

*(Visualizations of the results can be generated using the `predict.R` script)*

---

## Repository Structure

```text
.
├── Data/
│   ├── gamelogs/           # Generated CSVs of game logs
│   ├── playoff/            # Generated CSVs of playoff data
│   └── ranks/              # Final standings for validation
├── Visualization/          # Output plots (Kendall Tau, Accuracy curves)
├── data_scraper.py         # Python script for fetching NBA data
├── predict.R               # R script for modeling and prediction
└── README.md               # Project documentation
```

---

## Getting Started

### Prerequisites
* **Python 3.x**
* **R 4.x**

### Step 1: Install Dependencies

**Python:**
```bash
pip install pandas nba_api
```

**R:**
No external packages are strictly required for the core logic (uses base `glm`), but standard data manipulation libraries are recommended.

### Step 2: Fetch Data
Run the Python scraper to download game logs and playoff data. This will create the `Data/` directory structure.

```bash
python data_scraper.py
```

### Step 3: Run Prediction Model
Open `predict.R` in RStudio or run via command line. This script will:
1.  Load and preprocess the scraped data.
2.  Train the Probit model using Leave-One-Year-Out CV.
3.  Calculate predictions and compare them with actual rankings.
4.  Generate performance plots in the `Visualization/` folder.

```R
source("predict.R")
```

---

## Author

* **Chao-An Wang** - *Department of Economics*
* **Yi-Ming Yao** - *Department of Mathematics*

---

## References
1.  **NBA API**: [swar/nba_api](https://github.com/swar/nba_api)
2.  **Kendall's Tau**: Kendall, M. G. (1938). "A New Measure of Rank Correlation". *Biometrika*.
# 📊 Online Retail Revenue & Customer Analytics

> **An end-to-end data analytics project transforming 1M+ retail transactions into actionable sales, customer, and retention insights using PostgreSQL, SQL, RFM analysis, cohort analysis, and Tableau.**

---

## 🔎 Project Overview

This project analyzes transaction-level data from a UK-based non-store online retailer to understand:

- Sales performance
- Product performance
- Country-wise sales
- Customer purchasing behavior
- Repeat customer behavior
- Customer value
- Customer segmentation
- Customer retention

The project follows an end-to-end analytics workflow:

**Raw Data → Data Cleaning → SQL Analysis → Customer Segmentation → Cohort Analysis → Tableau Dashboards → Business Insights**

The analysis covers transactions from **December 2009 to December 2011**.

---

# 🎯 Business Objectives

The project was designed to answer the following business questions:

- How much revenue and how many orders does the business generate?
- How does revenue change over time?
- Which products generate the most revenue?
- Which countries contribute the most revenue?
- What proportion of customers make repeat purchases?
- Which customers are the most valuable?
- Which valuable customers may be at risk?
- How does customer behavior change over time?
- How does retention vary across customer cohorts?
- What actions can the business take based on these findings?

---

# 🗂️ Dataset

### Online Retail II

The project uses the **Online Retail II** dataset from the **UCI Machine Learning Repository**.

The dataset contains transactions from a UK-based, registered, non-store online retailer that mainly sells unique all-occasion giftware. The dataset contains **1,067,371 transaction records** and covers the period from **01/12/2009 to 09/12/2011**.

### Source

**UCI Machine Learning Repository:**  
https://archive.ics.uci.edu/dataset/502/online+retail+ii

**Dataset DOI:**  
https://doi.org/10.24432/C5CG6D

### Main Fields

| Field | Description |
|---|---|
| InvoiceNo | Transaction / invoice number |
| StockCode | Product code |
| Description | Product description |
| Quantity | Quantity purchased |
| InvoiceDate | Transaction date and time |
| UnitPrice | Product price in GBP |
| CustomerID | Customer identifier |
| Country | Customer's country |

The original dataset contains missing values, which were considered during the data preparation process.

### Dataset Availability

The raw dataset is **not included in this GitHub repository because of its file size**.

It is available from the official UCI Machine Learning Repository using the source above.

The dataset was downloaded and processed locally for this project.

---

# 🛠️ Tools & Technologies

| Tool | Purpose |
|---|---|
| **PostgreSQL** | Data storage, cleaning and analysis |
| **SQL** | Sales, product, country and customer analysis |
| **RFM Analysis** | Customer segmentation |
| **Cohort Analysis** | Customer retention analysis |
| **Tableau** | Interactive dashboards and visualization |
| **Microsoft Word** | Detailed business analysis report |
| **CSV / Excel data** | Source transaction data |

---

# 🧹 Data Preparation & Cleaning

The raw transaction data was processed in PostgreSQL before performing the analysis.

### Main steps

- Loaded raw transaction data into PostgreSQL
- Examined transaction quality
- Identified exact duplicate records
- Removed duplicate transaction rows from the final analysis dataset
- Identified cancelled transactions
- Excluded cancelled transactions from the sales analysis
- Removed transactions with invalid quantity or price
- Created cleaned and analysis-ready tables
- Created customer-level datasets
- Prepared RFM analysis tables
- Prepared customer cohort datasets
- Prepared monthly customer activity data
- Prepared retention analysis data

### Important Data Consideration

Customer-level analysis depends on the availability of **Customer ID**.

Therefore, customer metrics such as repeat customer analysis, RFM segmentation, and cohort analysis are based on transactions that can be attributed to identifiable customers.

This distinction is important when comparing overall transaction revenue with customer-attributed revenue.

---

# 📈 Sales Performance

The overall sales analysis produced the following key metrics:

| Metric | Result |
|---|---:|
| 💰 **Total Revenue** | **£20,476,260.45** |
| 🧾 **Total Orders** | **40,077** |
| 👥 **Total Customers** | **5,878** |
| 🛒 **Average Order Value** | **£510.92** |
| 🔁 **Repeat Customer Rate** | **72.4%** |

---

# 📊 Tableau Dashboard 1 — Sales Performance

The first dashboard provides an interactive overview of the company's sales performance.

### Dashboard Includes

- Total Revenue
- Total Orders
- Total Customers
- Average Order Value
- Monthly Revenue Trend
- Top 10 Products by Revenue
- Top 10 Countries by Revenue
- Interactive Invoice Date filter

### Dashboard Preview

![Sales Performance Dashboard](images/Dashboard1.png)

---

# 👥 Customer Purchase Behavior

Customers were analyzed based on their purchasing frequency.

| Customer Type | Customers | Revenue |
|---|---:|---:|
| **Repeat Customers** | **4,255** | **£16,814,531.71** |
| **One-Time Customers** | **1,623** | **£560,272.56** |

### Key Finding

**72.4% of customers are repeat customers.**

This indicates that returning customers represent a significant part of the identifiable customer base and makes customer retention an important area for business analysis.

---

# 🎯 RFM Customer Segmentation

RFM analysis was used to evaluate customers based on three dimensions:

### Recency
How recently a customer made a purchase.

### Frequency
How often a customer made purchases.

### Monetary
How much revenue a customer generated.

Customers were scored across these dimensions and classified into meaningful customer segments.

### Customer Segments

- 🏆 Champions
- 💰 Big Spenders
- ⚠️ At Risk (High Value)
- ❤️ Loyal Customers
- ⚠️ At Risk
- 🆕 New Customer
- 👀 Needs Attention
- 💤 Lost / Hibernating
- Other

---

# 💎 RFM Segment Results

| Segment | Customers | Avg. Monetary Value | Total Revenue |
|---|---:|---:|---:|
| **Champions** | **1,332** | **£8,947.13** | **£11,917,581.13** |
| **Big Spenders** | 541 | £3,883.02 | £2,100,713.56 |
| **At Risk (High Value)** | 259 | £4,087.67 | £1,058,706.81 |
| **Lost / Hibernating** | 1,519 | £415.60 | £631,290.25 |
| **At Risk** | 574 | £969.23 | £556,339.00 |
| **Loyal Customers** | 378 | £1,071.84 | £405,153.97 |
| **Needs Attention** | 645 | £554.63 | £357,734.16 |
| **New Customer** | 354 | £599.58 | £212,251.42 |
| **Other** | 276 | £489.25 | £135,033.95 |

### RFM Observation

**Champions** are the most valuable customer segment, contributing the largest share of customer-attributed revenue.

The **At Risk (High Value)** segment is also important because these customers have generated significant historical value but have not purchased recently.

> **Note:** The "New Customer" classification uses a project-defined **60-day customer-age cutoff**. This is a project methodology choice and is not presented as an industry-standard threshold.

---

# 🔄 Cohort & Retention Analysis

Cohort analysis was used to understand customer retention over time.

Customers were grouped according to their **first purchase month**, after which their purchasing activity was tracked across subsequent months.

### Cohort analysis helps identify:

- Customer retention after acquisition
- Changes in customer activity over time
- Differences between acquisition cohorts
- The rate at which customer activity declines after the initial purchase

### Retention Heatmap

The Tableau heatmap visualizes customer retention across cohorts and months since acquisition.

Recent cohorts naturally contain fewer future months because the dataset ends on **09/12/2011**. Therefore, blank cells for later months represent periods where sufficient historical data does not yet exist, rather than zero retention.

---

# 📊 Tableau Dashboard 2 — Customer Analysis & Retention

The second dashboard focuses on customer value, segmentation and retention.

### Dashboard Includes

- Repeat Customer Rate
- RFM Segment Distribution
- RFM Revenue Contribution
- Customer Value vs Recency
- Cohort Retention Heatmap
- Interactive RFM segment analysis

### Dashboard Preview

![Customer Analysis & Retention Dashboard](images/Dashboard2.png)

---

# 🌍 Country Analysis

The analysis shows that the **United Kingdom is the dominant market**.

### Top Countries by Revenue

| Country | Revenue |
|---|---:|
| **United Kingdom** | **£17,410,196.12** |
| EIRE | £658,767.31 |
| Netherlands | £554,038.09 |
| Germany | £425,019.71 |
| France | £350,456.09 |
| Australia | £169,283.46 |
| Spain | £108,332.49 |
| Switzerland | £100,685.59 |
| Sweden | £91,869.82 |
| Denmark | £68,580.69 |

The UK is the core market, while international markets can be evaluated separately for growth opportunities.

---

# 🛍️ Product Performance

Products were evaluated primarily by **revenue generated**.

Operational/service-related codes such as **M, DOT and POST** were excluded from the Top 10 product ranking to keep the analysis focused on merchandise.

### Top Products by Revenue

| Product | Revenue |
|---|---:|
| **REGENCY CAKESTAND 3 TIER** | **£330,590.32** |
| WHITE HANGING HEART T-LIGHT HOLDER | £257,546.20 |
| PAPER CRAFT , LITTLE BIRDIE | £168,469.60 |
| PARTY BUNTING | £148,318.28 |
| JUMBO BAG RED RETROSPOT | £145,961.83 |
| ASSORTED COLOUR BIRD ORNAMENT | £129,324.49 |
| PAPER CHAIN KIT 50'S CHRISTMAS | £117,760.29 |
| MEDIUM CERAMIC TOP STORAGE JAR | £81,700.92 |
| CHILLI LIGHTS | £80,540.88 |
| ROTATING SILVER ANGELS T-LIGHT HLDR | £71,300.40 |

---

# 💡 Key Business Insights

### 1. Repeat customers are highly important

**72.4% of identifiable customers are repeat customers**, showing strong repeat purchasing behavior.

This makes retention an important area for the business.

---

### 2. Champions drive the highest customer value

Champions include **1,332 customers** and generated approximately **£11.92M** in customer-attributed revenue.

They represent customers with strong purchasing behavior across recency, frequency and monetary value.

---

### 3. High-value customers can become a retention risk

The **At Risk (High Value)** segment contains customers with meaningful historical spending but high recency values.

Re-engaging these customers could help protect previously generated customer value.

---

### 4. The UK is the core market

The UK generated approximately **£17.41M in revenue**, making it by far the largest market in the analysis.

---

### 5. Product performance should be evaluated using multiple metrics

A product's sales quantity and revenue contribution can tell different stories.

Using both measures gives a more complete understanding of product performance.

---

### 6. Customer retention changes over time

Cohort analysis provides a view of how customer activity changes after acquisition and helps identify differences between customer cohorts.

---

### 7. Revenue is concentrated among valuable customers

The top 10 customers contribute approximately **16.04% of customer-attributed revenue**.

This highlights the importance of protecting high-value customer relationships while continuing to build a broader repeat customer base.

---

# 💼 Business Recommendations

### 🎯 Retain high-value customers

Prioritize **At Risk (High Value)** customers with targeted re-engagement campaigns and personalized offers.

### ⭐ Reward Champions and loyal customers

Use loyalty benefits, exclusive offers and personalized recommendations to encourage continued purchases.

### 🔄 Convert one-time customers into repeat customers

Use follow-up communication, relevant product recommendations and targeted incentives to encourage a second purchase.

### 📦 Monitor product performance

Evaluate products using:

- Revenue
- Quantity sold
- Average selling price
- Customer purchasing behavior

### 🌍 Monitor international markets

The UK remains the primary market, while international markets can be analyzed for opportunities with strong revenue or order value.

### 📅 Monitor customer retention

Continue tracking cohort retention to understand whether newer customer groups are becoming more or less engaged over time.

---

# 🧠 Analytical Techniques

This project demonstrates practical application of:

- Data Cleaning
- Exploratory Data Analysis
- SQL Aggregation
- Revenue Analysis
- Order Analysis
- Product Analysis
- Country Analysis
- Customer Analysis
- Repeat Customer Analysis
- RFM Segmentation
- Customer Scoring
- Cohort Analysis
- Retention Analysis
- Data Visualization
- Interactive Dashboard Development
- Business Insight Generation

---

# 🗃️ SQL Analysis Workflow

The SQL work is organized into four stages.

### `01_data_cleaning.sql`

Handles transaction preparation, validation and cleaning.

### `02_sales_analysis.sql`

Analyzes:

- Revenue
- Orders
- Average Order Value
- Monthly sales
- Product performance
- Country performance

### `03_customer_analysis.sql`

Analyzes:

- Customer purchasing behavior
- Repeat vs one-time customers
- Customer revenue
- Customer-level metrics

### `04_rfm_cohort_analysis.sql`

Handles:

- RFM scoring
- Customer segmentation
- Customer cohorts
- Monthly customer activity
- Retention analysis

---

# 📁 Project Structure

```text
Online-Retail-Revenue-Customer-Analytics/
│
├── images/
│   ├── Dashboard1.png
│   └── Dashboard2.png
│
├── Report/
│   └── RETAIL SALES ANALYSIS Report.docx
│
├── sql/
│   ├── 01_data_cleaning.sql
│   ├── 02_sales_analysis.sql
│   ├── 03_customer_analysis.sql
│   └── 04_rfm_cohort_analysis.sql
│
├── tableau/
│   └── Online_Retail_Analysis.twbx
│
└── README.md
```

> The raw `data/` folder is intentionally not included in the GitHub repository because the original dataset file is large. The dataset can be obtained from the UCI Machine Learning Repository using the source provided above.

---

# 📦 Project Deliverables

### SQL Analysis
SQL scripts for data preparation, sales analysis, customer analysis, RFM segmentation and cohort retention analysis.

### Tableau Workbook
A packaged `.twbx` workbook containing the two interactive dashboards.

### Business Report
A detailed report containing analysis findings, business insights, recommendations and conclusions.

### Dashboard Screenshots
Dashboard previews are available in the `images` folder.

---

# 🚀 End-to-End Workflow

```text
                 RAW DATA
                    │
                    ▼
             DATA CLEANING
                    │
                    ▼
              POSTGRESQL
                    │
                    ▼
              SQL ANALYSIS
                    │
          ┌─────────┴─────────┐
          ▼                   ▼
    SALES ANALYSIS       CUSTOMER ANALYSIS
                              │
                    ┌─────────┴─────────┐
                    ▼                   ▼
              RFM SEGMENTATION    COHORT ANALYSIS
                    │                   │
                    └─────────┬─────────┘
                              ▼
                       TABLEAU DASHBOARDS
                              │
                              ▼
                     BUSINESS INSIGHTS
                              │
                              ▼
                    RECOMMENDATIONS
```

---

# 📌 Final Project Outcome

The project converts raw transaction data into a complete business analytics solution covering:

**Sales → Products → Markets → Customers → Customer Value → Retention → Business Actions**

It demonstrates the ability to work through an end-to-end analytics workflow, from data preparation and SQL analysis to customer segmentation, retention analysis and interactive business intelligence dashboards.

---

# 👤 About

**Akash Singh**

MCA Student | Aspiring Data Analyst

Interested in:

**Data Analytics • SQL • Business Intelligence • Tableau • Data Visualization**

---

## 📚 Dataset Citation

Chen, D. (2012). **Online Retail II**. UCI Machine Learning Repository.

DOI: **10.24432/C5CG6D**

Dataset source:  
https://archive.ics.uci.edu/dataset/502/online+retail+ii
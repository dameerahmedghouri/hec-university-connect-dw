import pandas as pd
from pathlib import Path
from datetime import datetime

# Project folder
base_folder = Path(
    r"C:\Users\Dell\OneDrive\Desktop\DWH PUBLICATIONS"
)

# Read staging file
staging_path = base_folder / "publications_staging.csv"

df = pd.read_csv(staging_path, dtype=str)

# Standardize column names
df.columns = (
    df.columns
    .str.strip()
    .str.lower()
    .str.replace(r"\s+", "_", regex=True)
)

# Required columns
required_columns = [
    "paper_id",
    "journal_id",
    "publication_date",
    "paper_title",
    "citations",
    "impact_factor",
    "author_count"
]

missing_columns = [
    col for col in required_columns
    if col not in df.columns
]

if missing_columns:
    raise ValueError(
        f"Missing columns: {missing_columns}"
    )

# Keep required columns
df = df[required_columns].copy()

# Clean text values
for column in df.columns:

    df[column] = df[column].map(
        lambda x: x.strip() if isinstance(x, str) else x
    )

# Replace empty strings with missing values
df = df.replace(r"^\s*$", pd.NA, regex=True)

# Remove completely empty rows
df = df.dropna(how="all")

# Remove exact duplicate rows
before = len(df)

df = df.drop_duplicates()

duplicates_removed = before - len(df)

# Standardize publication dates
def standardize_date(value):

    if pd.isna(value):
        return pd.NA

    date_formats = [
        "%Y-%m-%d",
        "%d-%b-%Y",
        "%d/%m/%Y",
        "%d-%B-%Y",
        "%m/%d/%Y"
    ]

    for date_format in date_formats:

        try:
            date = datetime.strptime(
                str(value).strip(),
                date_format
            )

            return date.strftime("%Y-%m-%d")

        except ValueError:
            continue

    return pd.NA


df["publication_date"] = (
    df["publication_date"].apply(standardize_date)
)

# Convert numeric columns
numeric_columns = [
    "citations",
    "impact_factor",
    "author_count"
]

for column in numeric_columns:

    df[column] = pd.to_numeric(
        df[column],
        errors="coerce"
    )

# Save cleaned data
cleaned_path = base_folder / "fact_publication_cleaned.csv"

df.to_csv(
    cleaned_path,
    index=False
)

print("\nDATA CLEANING COMPLETED!")
print("Total Records:", len(df))
print("Duplicates Removed:", duplicates_removed)
print("Cleaned File:", cleaned_path)
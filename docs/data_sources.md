# Data sources

| Source | Role |
| --- | --- |
| [Microsoft AdventureWorks](https://github.com/microsoft/sql-server-samples/tree/master/samples/databases/adventure-works) | Official SQL Server sample and project context |
| [Pinned postgresDBSamples conversion](https://github.com/morenoh149/postgresDBSamples/tree/2bdc9539762092912655e1b82b7433d3151389dc/adventureworks) | PostgreSQL DDL and converted CSVs used for the analysis |
| [Lorin Thwaits's conversion](https://github.com/lorint/AdventureWorks-for-Postgres) | Conversion credited by the selected source |

The preferred source contained all eight scoped tables. Retrieved on **December 6, 2026** (Pacific time) at commit `2bdc9539762092912655e1b82b7433d3151389dc`. The conversion script identifies AdventureWorks 2014 OLTP as its input, and the bundled `AWBuildVersion.csv` reports database build `12.0.1800`. The commit identifies the exact converted snapshot.

Microsoft's official sample-code repository carries an [MIT license](https://github.com/microsoft/sql-server-samples/blob/master/license.txt). The [credited conversion repository](https://github.com/lorint/AdventureWorks-for-Postgres/blob/master/LICENSE) also carries an MIT license. The pinned postgresDBSamples tree has licenses for other samples and no repository-wide or AdventureWorks-specific license file. The redistribution terms for this bundled snapshot therefore remain unverified. Keep the retrieved files local and preserve upstream attribution and license notices when applicable.

## Aggregate figure publication scope

The six README PNGs are original plots of computed totals, percentages and comparisons from the fictitious AdventureWorks sample. They display short dimension labels such as territory and category names. The plots contain no copied source artwork, individual records, customer identifiers, source CSV content as a table, or embedded workbooks. The U.S. copyright distinction between underlying information and a source's original selection or arrangement supports preparing these independently composed aggregate charts for publication. [U.S. Supreme Court opinion in Feist](https://supreme.justia.com/cases/federal/us/499/340/) · [U.S. Copyright Office Circular 33](https://www.copyright.gov/circs/circ33.pdf)

Attribute Microsoft AdventureWorks 2014 OLTP as the original sample and the pinned postgresDBSamples conversion, credited to Lorin Thwaits, as the analytical input. The two MIT notices establish the terms of their respective upstream repositories. The conversion archive's redistribution terms remain unverified. The project limits data-derived image publication to the six aggregate README figures. The raw snapshot, generated CSVs, workbook screenshots, and data-filled Excel and Tableau artifacts stay local. [Microsoft sample license](https://github.com/microsoft/sql-server-samples/blob/master/license.txt) · [Lorin Thwaits conversion license](https://github.com/lorint/AdventureWorks-for-Postgres/blob/master/LICENSE) · [Pinned conversion](https://github.com/morenoh149/postgresDBSamples/tree/2bdc9539762092912655e1b82b7433d3151389dc/adventureworks)

## Retrieve the same files

Run from the repository root in a fresh checkout. The command skips existing files. Use the recorded hashes below to verify any files already present. This retrieves files only.

```sh
set -eu
commit=2bdc9539762092912655e1b82b7433d3151389dc
base="https://raw.githubusercontent.com/morenoh149/postgresDBSamples/$commit/adventureworks"
destination=data/raw/adventureworks
mkdir -p "$destination/data"
for file in README.md install.sql data/AWBuildVersion.csv data/SalesOrderHeader.csv \
    data/SalesOrderDetail.csv data/Customer.csv data/Product.csv \
    data/ProductCategory.csv data/ProductSubcategory.csv data/SalesTerritory.csv \
    data/ProductCostHistory.csv; do
  if [ ! -e "$destination/$file" ]; then
    curl -fsSL "$base/$file" -o "$destination/$file.tmp"
    mv "$destination/$file.tmp" "$destination/$file"
  fi
done
(cd "$destination" && shasum -a 256 README.md install.sql data/*.csv)
```

The upstream `install.sql` references the full conversion and its supporting tables. Use the [local setup guide](database_setup.md) to load the eight-table subset. The [local schema](database_schema.md) documents relationships to external tables. See [initial inventory](initial_data_inventory.md) and [data dictionary](data_dictionary.md).

## SHA-256 hashes

```text
3d3d3ec5a09f2430ec59cbe040f0b3b021c5ebe05fc5789b731e3c1b38beee94  README.md
2cdd995c22003ec179b85d6f47c047b813d8220a7b75342c6b4ea4e455ed41c5  install.sql
3f70815b6185104a46a591f4db2845f698348f82d7b400882aa79a776497fcc5  data/AWBuildVersion.csv
53f01ec2145319ff143cc86e185b8f84922ffd015aa0bf21843744be5e04efe6  data/Customer.csv
858f3026074c4401905022d4d0453b4dd91ba10159de7b3b2ff047ddd2d203cc  data/Product.csv
fd9d6e8d865d305d1e4420813fa54a2adf5d4d6f55941c5482e2662e52e50891  data/ProductCategory.csv
3d194787112f9726116c0d862e771fe27e8e0024af39f1912c248f2c30853e7f  data/ProductCostHistory.csv
e4466b5283419c409c737d5ddfc8e545031824feedf60408cbdc8b19b2fc63d0  data/ProductSubcategory.csv
1f3fd7add36fa39738d5add8e6eff59d51f6698049a1d8037f74e43cfe133d2f  data/SalesOrderDetail.csv
5d58ab62e3d78ec9024c2391259c5cc3f4bba8d23575d99f7dde94702ac3e287  data/SalesOrderHeader.csv
cef6eb24785b74e8caa956855372d74acbebab038d3836422a36e8ee3fa7be80  data/SalesTerritory.csv
```

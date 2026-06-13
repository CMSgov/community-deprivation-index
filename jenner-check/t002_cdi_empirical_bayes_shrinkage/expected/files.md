These URLs are tied to a specific run and expire when that run is reaped.
Re-running the bundle (./run_jenner.sh t002_cdi_empirical_bayes_shrinkage) regenerates them.

## Files

| name | content_type | size_bytes | url |
|------|--------------|-----------|-----|
| listing.txt | text/plain | 1524 | https://api.jenneranalytics.com/v1/run/r_019ec1e119797d70bc0027125081f21d/files/listing.txt?token=b4a3af373b7b4bf68e3528a878950844 |

## Datasets

| name | rows | columns | preview_url |
|------|------|---------|-------------|
| bg_vars | 8 | ['FIPS_BG', 'Unemp_perc', 'Unemp_perc_moe'] | https://api.jenneranalytics.com/v1/run/r_019ec1e119797d70bc0027125081f21d/datasets/bg_vars?token=b4a3af373b7b4bf68e3528a878950844 |
| shrink1 | 8 | ['fips_bg', 'unemp_perc', 'unemp_perc_moe', 'bg_count', 'unemp_perc_sqdiff', 'unemp_perc_trct'] | https://api.jenneranalytics.com/v1/run/r_019ec1e119797d70bc0027125081f21d/datasets/shrink1?token=b4a3af373b7b4bf68e3528a878950844 |
| shrink2 | 8 | ['fips_bg', 'unemp_perc', 'unemp_perc_moe', 'bg_count', 'unemp_perc_sqdiff', 'unemp_perc_trct', 'shrunkflg_Unemp_perc', 'Unemp_perc_shrunk', 't2_Unemp_perc', 's2_Unemp_perc', 'w_Unemp_perc'] | https://api.jenneranalytics.com/v1/run/r_019ec1e119797d70bc0027125081f21d/datasets/shrink2?token=b4a3af373b7b4bf68e3528a878950844 |
| trct_vars | 3 | ['FIPS_TRCT', 'Unemp_perc_trct'] | https://api.jenneranalytics.com/v1/run/r_019ec1e119797d70bc0027125081f21d/datasets/trct_vars?token=b4a3af373b7b4bf68e3528a878950844 |


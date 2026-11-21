# pnix catalog

`catalog/` holds curated package keywords used by `pnix-search`. Each distro has
one TSV file: `<distro>-catalog.tsv` (for example `void-catalog.tsv`).

## Format

The file is tab-separated with six columns:

```tsv
# keywords	package	desc	tags	profiles	note
soạn thảo,office,word,excel,soan thao	libreoffice	Bộ văn phòng đầy đủ	office,doc	office	-
gõ tiếng việt,go tieng viet,unikey,ime	fcitx5-unikey	Bộ gõ Unikey cho Fcitx5	input,vi	-	cần logout
```

| Column | Meaning |
| --- | --- |
| `keywords` | Comma-separated search terms, including accented and unaccented Vietnamese |
| `package` | Bare package name, no version (`^[a-z0-9][a-z0-9+._-]*$`) |
| `desc` | Short description, at most 80 characters |
| `tags` | Comma-separated tags, or `-` |
| `profiles` | Suggested profile names, or `-` |
| `note` | Free-form note (for example "cần logout"), or `-` |

Rules:

- Lines starting with `#` are comments; blank lines are ignored.
- Do not put tabs or newlines inside a field.
- Prefer both accented and unaccented forms for Vietnamese keywords.
- A package may appear only once per file.

## Validation

```sh
cd pnix-cores
scripts/catalog-check.sh
scripts/catalog-check.sh --strict
```

The checker validates column count, package names, description length and
duplicates.

## License

Catalog data is CC0-1.0, like the rest of `pnix-profiles`.

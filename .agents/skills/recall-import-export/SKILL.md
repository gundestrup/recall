---
name: recall-import-export
description: Use when changing or debugging import and export of cards in the Recall Rails app — the CSV, JSON and XML services, file formats, duplicate heads, partial failures and rollback, spreadsheet formula protection, and who may import or export.
---

# Recall Import and Export

Six services in `app/services/` (`Csv`, `Json` and `Xml`, each with `ImportService` and `ExportService`), called from `PilesController`. `docs/import-export-authorization.md` is canonical for permissions.

## Contract

- Import: `Service.import_cards(content, pile, user)` returns a hash with `:success`, `:imported_count`, `:skipped_count`, `:renamed_count`, `:renamed_cards`, `:errors`, or only `:success` and `:error`. The upload field is `dump[file]`.
- Export: `Service.export_pile(pile, cards)` returns a string. The **caller** chooses the cards: all for the owner or an admin, otherwise only published ones. Without `cards`, a service exports every card, drafts included.
- `head` and `front` are required. `back` and `note` are optional.

| | CSV | JSON | XML |
|---|---|---|---|
| Front and back | Plain text | HTML | HTML in CDATA |
| Location of cards | Rows after the header | `cards` | `//pile/cards/card` |
| Parser | `csv` gem, guesses `, ; tab |` | `JSON` | Nokogiri |

## Gotchas

- **Imported cards are always published.** `published`, `position` and the pile's own data in the file are ignored. Cards are added in file order after the existing ones, so exporting and importing again publishes drafts.
- **Duplicate heads** get a suffix, such as `Heart (2)`. `generate_unique_head` is copied in all three import services: change them together. It compares with `unicode_lower`, so æ, ø and å are handled.
- **An invalid card is skipped and counted.** An unexpected exception undoes the whole import instead. Keep this difference: in CSV and JSON it depends on the message starting with `Row processing failed:` or `Card processing failed:`.
- **CSV formula protection**: a cell that starts with `=`, `+`, `-`, `@`, tab or carriage return is exported with a leading `'`. A text that already has the `'` gets one more, and import takes exactly one away, so a card comes back unchanged. Both use `CsvExportService::FORMULA`.
- CSV files must be UTF-8; others are refused.
- `PilesController::MAX_IMPORT_BYTES` limits the size of an uploaded file. Larger ones are refused before they are read.
- Every imported card runs its callbacks: counters, search index and broadcasts. The front page statistics may be 5 minutes old; `ApplicationRecord.expire_statistics_cache` clears them.
- Export routes accept both GET and POST, so the ability check is the only protection.

## Security

- Keep `authorize! :import` and `authorize! :export` as the first line of the action.
- Keep Nokogiri's default parse options. Options such as `noent` or `dtdload` would open the app to XXE attacks.
- Imported HTML is untrusted. It is safe only because Action Text cleans it when it is shown, so never use `raw` or `html_safe` on it.
- Log the exception class, not the file's content.

## Adding a format

Add both services, the `*_import` and `*_export` routes, the controller actions (also in the `set_pile` list), the buttons in `app/views/piles/_importexport.html.erb`, texts in `en.yml` and `da.yml`, tests, and a line in the document above.

## Tests

`test/services/*_{import,export}_service_test.rb`, `test/services/import_order_test.rb`, `test/controllers/piles_controller_test.rb`.

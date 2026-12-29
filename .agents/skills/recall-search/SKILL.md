---
name: recall-search
description: Use when changing or debugging search in the Recall Rails app — SQLite FTS5 through activerecord-searchable, the Searchable concern, SearchService, search index tables, reindexing, and case-insensitive comparison of æ, ø and å with unicode_lower.
---

# Recall Search

Search uses SQLite FTS5 through the `activerecord-searchable` gem, wrapped by `app/models/concerns/searchable.rb`. `docs/database.md` is canonical.

## Which method to use

| Need | Method |
|---|---|
| Everything on the search page, for one user | `SearchService.new(query:, sort:, user:).results` |
| Cards by head, front or back | `Card.search_by_rich_text(text, %i[head front back])` |
| Categories or piles by name | `Model.search_by_name(text)` |
| All indexed fields of a model | `Model.search_by_content(text)` |

- Always combine with `accessible_by(ability)`. The search methods do no permission checks.
- `Card.search_by_name` fails with an SQL error, because cards have a `head` and no `name`.
- Blank text gives **nothing** from `search_text`, `search_by_name` and `search_by_content`, but **everything** from `search_by_rich_text`.
- Every word must match, and each matches the start of a word: `kardio` finds `kardiologi`, `logi` does not.
- `SearchService` returns at most `RESULT_LIMIT` rows of each kind. `total_count` counts every match, and `limited` tells that some are left out.
- `SearchService` keeps the relevance order only for categories and piles with `sort: "relevance"`. Cards are then sorted by newest.

## The search page

`search/index` searches while the visitor types (`live_search_controller.js`, see `docs/stimulus.md`). The results sit in the Turbo frame `search_results` with `target: "_top"`, so their links open whole pages. Everything that changes with the search must be inside the frame. Each search counts toward the visitor's request limit (300 per 5 minutes).

## Changing the indexed fields

An FTS5 table cannot be altered, so it must be dropped and created again.

1. Change the `searchable do ... end` block in the model.
2. Write a migration that drops the `*_search_index` table and creates it with the new columns.
3. Keep the tokenizer the other tables use. The gem's generator writes `tokenize='porter'`, which is wrong here:

   ```ruby
   create_virtual_table :pile_search_index, :fts5, [ "name", "description", "tokenize='unicode61 remove_diacritics 0'" ]
   ```

4. Rebuild the index in the migration: `Pile.reindex_all`.
5. For a newly searchable model, also add it to `RebuildSearchIndexesAfterFixtures` in `test/test_helper.rb` to `SampleSeeder` in `db/seeds/sample_seeder.rb`, and to `OldSiteImport` in `lib/old_site_import.rb`.

If the block and the table disagree, saving a record raises `ActiveRecord::Searchable::SchemaError`.

## Gotchas

- The index follows records through commit callbacks. `update_all`, `insert_all`, raw SQL and fixtures skip it: call `reindex_all` on the model afterwards.
- `Searchable::QuerySanitizer` is prepended to the gem in `config/initializers/searchable.rb`. Without it, æ, ø and å are removed from queries. Check it when the gem is upgraded.
- Never pass user text to `search` as a hand-built FTS5 string. `Searchable::Query.build` quotes each word.
- `search` adds a join and a rank order. Use `reorder` to sort in another way.
- `unicode_lower` is a Ruby function registered on each Rails connection (`config/initializers/sqlite_unicode.rb`). It does not exist in the `sqlite3` command-line tool, so never use it in an index or a schema default.
- Compare without case in SQL with `where("unicode_lower(name) = ?", text.downcase)`. `uniqueness: { case_sensitive: false }` already uses it.

## Tests

`test/unit/concerns/searchable_test.rb`, `test/unit/concerns/searchable_fields_test.rb`, `test/services/search_service_test.rb`, `test/controllers/search_controller_test.rb`, `test/system/search_test.rb`. Include a Danish word in new tests.

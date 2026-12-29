---
name: recall-content
description: Use when changing category types, categories, piles or cards in the Recall Rails app — publication rules, counter caches (counter_culture), card order (positioning), slugs (friendly_id), Action Text, image uploads (Active Storage) and SQLite migrations.
---

# Recall Content Models

The hierarchy is `CategoryType` → `Category` → `Pile` → `Card`. `AGENTS.md`, `docs/database.md` and `db/schema.rb` are canonical. This skill covers what the model code does not make obvious.

## Who sees what

- A record is public only when it **and every level above it** is published. Use `record.public?`, or `Model.accessible_by(ability)` for lists. The `published` scope checks only the record's own flag.
- For "what a guest may see", use `Ability.new(nil)`, as the sitemap, feeds and statistics do.
- A card has no user. Its owner is `card.owner` (the pile's user).

## Workflow

1. Read the model, its concerns (`app/models/concerns/`) and the controller.
2. Check which side effects a write must have: counters, search index, broadcasts, `updated_at`. The table below shows what skips them.
3. Write a focused test, for example in `test/unit/card_test.rb`, `pile_test.rb` or `category_test.rb`.
4. If a list row changes, also follow the `recall-caching-realtime` skill.

| Write | Callbacks (counters, search, broadcasts) | `updated_at` |
|---|---|---|
| `save`, `update!` | Yes | Yes |
| `destroy` | Yes | – |
| `increment!(:popularity)` | No | No |
| `update_all`, `insert_all`, `delete_all`, raw SQL | No | No |
| counter_culture's own counter updates | No | No |

## Gotchas

### Counters (counter_culture)

- `Card` maintains `cards_count` on pile, category, category type and user. `Pile` maintains `piles_count` on category, category type and user. `Category` maintains `categories_count` on its type.
- A counter follows only changes to the model that declares it. When a parent moves, our own callbacks take the counts below it along: `Pile#move_cards_count` (new category) and `Category#move_counts_to_new_type` (new type). A new counter further down the hierarchy must be added there too. There is no such callback for giving a pile to another user.
- After bulk writes, run `bin/rails backfill_counter_culture:backfill_all`.

### Unique names

- A card's head is unique in its pile, and a pile's name in its category, whatever the case. The models validate it, so forms show an error. Unique indexes on `(pile_id, lower(head))` and `(category_id, lower(name))` back this up.
- The validation is stricter than the index: SQLite's `lower()` folds only A-Z, so only the validation sees that `Æble` and `æBLE` are the same. Writes that skip validation need their own check with `unicode_lower` (see `recall-search`).

### Slugs (friendly_id)

- Find by slug with `Model.friendly.find(params[:id])`.
- Renaming a record keeps its old slug, so links keep working.
- A slug is unique in the whole table: a second pile with the same name gets a UUID suffix.
- Names such as "New", "Edit" and "Admin" are reserved and fail validation with "Friendly is reserved" (`config/initializers/friendly_id.rb`).
- A name of digits only gets the kind of record in front (`card-1984`), and `/cards/12` and `/piles/12` look for the id first (`find_by_old_address`), because links to the old site use ids. Some older cards still have a number as slug.
- `admin:slugs_generate` fills in missing slugs only. Do not reset existing ones: no slug history is kept, so old links would break.

### Order of cards (positioning)

- `positioned on: :pile` appends new cards and closes gaps on delete. Do not set positions by hand when creating cards. Read with `by_position`.
- Cards from the old site may have a head of more than 200 characters. The length is checked only when the head changes, so those cards can still be moved and published. Do not make that check unconditional.
- The move up/down buttons call `CardsController#move_up` and `#move_down`, which use the gem's relative `before:`/`after:` positioning. `PilesController#sort` uses the same relative moves for a submitted order. Both wrap position changes in `Card.suppressing_turbo_broadcasts`, because replacing one row cannot show that several rows changed order.

### Rich text and images

- Cards use `has_rich_text :front` and `:back`; there are no such columns. Preload with `includes(:rich_text_front, :rich_text_back)`. Use `front_text` and `back_text` for plain text.
- The image limits (PNG, JPEG, GIF or WebP, at most 5 MB) are set and enforced in `config/initializers/active_storage.rb`. `app/views/cards/_editors.html.erb` gives them to the editor; the names of the types are also in its text (`cards.editors.refused`).
- Images are resized with `blob.representation` in `app/views/active_storage/blobs/_blob.html.erb`. This needs the libvips system library.

## Migrations

- Create them with `bin/rails generate migration`. Keep integer primary keys, because the search index joins on `rowid`.
- Migrating also rewrites the model annotations (`lib/tasks/auto_annotate.rake`). Review and keep those changes.
- During a deploy, the old and the new version share the database for a few seconds. A migration must work with both.

## Tests

`test/unit/{category_type,category,pile,card}_test.rb`, `test/integration/unpublished_content_test.rb`, `test/integration/duplicate_names_test.rb`, `test/integration/card_images_test.rb`, `test/system/card_sorting_test.rb`, and `test/controllers/admin/maintenance_tasks_behaviour_test.rb` for counter repair.

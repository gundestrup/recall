# frozen_string_literal: true

# The history of YJIT measurements added a row on every app start and nothing
# removed old rows. The admin page now shows only the live runtime numbers.
class DropYjitStats < ActiveRecord::Migration[8.1]
  def change
    drop_table :yjit_stats do |t|
      t.bigint "code_gc_count"
      t.bigint "code_region_size"
      t.bigint "compiled_block_count"
      t.bigint "compiled_iseq_count"
      t.string "environment"
      t.bigint "freed_page_count"
      t.json "full_stats"
      t.bigint "inline_code_iseq_count"
      t.bigint "inline_code_size"
      t.bigint "invalidation_count"
      t.bigint "live_page_count"
      t.bigint "outlined_code_iseq_count"
      t.bigint "outlined_code_size"
      t.float "ratio_in_yjit"
      t.string "ruby_version"
      t.string "yjit_version"
      t.timestamps
      t.index ["created_at"], name: "index_yjit_stats_on_created_at"
      t.index ["environment", "created_at"], name: "index_yjit_stats_on_environment_and_created_at"
      t.index ["environment"], name: "index_yjit_stats_on_environment"
    end
  end
end

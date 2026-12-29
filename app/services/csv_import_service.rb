# frozen_string_literal: true

# Service for importing cards from CSV files into piles
class CsvImportService
  require 'csv'

  # Expected CSV headers - simple format
  REQUIRED_HEADERS = %w[head front].freeze
  OPTIONAL_HEADERS = %w[back note].freeze

  class << self
    include CardImport

    def import_cards(csv_content, pile, _user)
      content = utf8_content(csv_content)
      return error_result("CSV file must use UTF-8 encoding") unless content.valid_encoding?

      rows = parse_csv(content)
      return error_result("Empty CSV file") if rows.empty?

      missing_headers = missing_headers_in(rows)
      return error_result("Missing required headers: #{missing_headers.join(', ')}") if missing_headers.any?

      import_rows(rows, pile)
    rescue StandardError => e
      Rails.logger.error("[CsvImportService] unexpected #{e.class} during import")
      error_result("Processing failed: #{e.message}")
    end

    private

    def utf8_content(csv_content)
      content = csv_content.to_s.dup
      content.force_encoding(Encoding::UTF_8) if content.encoding == Encoding::BINARY
      # Excel starts its "CSV UTF-8" files with a byte order mark.
      content.delete_prefix!("\uFEFF") if content.valid_encoding?
      content
    end

    def missing_headers_in(rows)
      # A spreadsheet can leave empty columns at the end.
      REQUIRED_HEADERS - rows.first.headers.compact
    end

    # An invalid row is skipped, but an unexpected failure undoes the whole import.
    def import_rows(rows, pile)
      result = empty_result

      pile.transaction do
        rows.each.with_index(2) do |row, line| # line 1 is the header
          card_result = process_card_row(row, pile, line)
          tally(result, card_result, "Row #{line}")
          abort_import(result, card_result[:exception]) if card_result[:exception]
        end
      end

      finish(result)
    end

    def abort_import(result, exception_message)
      result[:error] = "Processing failed: #{exception_message}"
      discard_tally(result)
      raise ActiveRecord::Rollback
    end

    def parse_csv(content)
      # Parse CSV with proper quote handling
      # Ruby's CSV automatically handles:
      # - Fields containing commas when quoted: "field,with,commas"
      # - Escaped quotes: "field with ""quoted"" text"
      # - Different separators (comma, semicolon, tab)

      first_line = content.lines.first.to_s
      separator = detect_separator(first_line)

      CSV.parse(content,
               headers: true,
               header_converters: :downcase,
               col_sep: separator,
               quote_char: '"'
              )
    end

    def detect_separator(line)
      # Common separators to try
      separators = [ ',', ';', "\t", '|' ]

      separators.max_by { |sep| line.count(sep) } || ','
    end

    def process_card_row(row, pile, line)
      save_card(pile, text_of(row, 'head'), text_of(row, 'front')) do
        { back: text_of(row, 'back'), note: text_of(row, 'note') }
      end
    rescue StandardError => e
      Rails.logger.error("[CsvImportService] unexpected #{e.class} while processing row #{line}")
      error_result("Row processing failed: #{e.message}").merge(exception: e.message)
    end

    # Without the apostrophe that CsvExportService puts in front of formulas.
    def text_of(row, column)
      text = row[column]
      text = text.delete_prefix("'") if text&.match?(CsvExportService::FORMULA)
      text&.strip
    end
  end
end

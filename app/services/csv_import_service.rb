# frozen_string_literal: true

# Service for importing cards from CSV files into piles
class CsvImportService
  require 'csv'

  # Expected CSV headers - simple format
  REQUIRED_HEADERS = %w[head front].freeze
  OPTIONAL_HEADERS = %w[back note].freeze

  class << self
    def import_cards(csv_content, pile, user)
      result = {
        success: false,
        imported_count: 0,
        skipped_count: 0,
        renamed_count: 0,
        renamed_cards: [],
        errors: [],
      }

      begin
        csv_content = csv_content.to_s.dup
        csv_content.force_encoding(Encoding::UTF_8) if csv_content.encoding == Encoding::BINARY
        return error_result("CSV file must use UTF-8 encoding") unless csv_content.valid_encoding?

        csv_content.delete_prefix!("\uFEFF") # Excel starts its "CSV UTF-8" files with a byte order mark.

        rows = parse_csv(csv_content)
        return error_result("Empty CSV file") if rows.empty?

        # Validate headers
        headers = rows.first.headers.compact # A spreadsheet can leave empty columns at the end.
        missing_headers = REQUIRED_HEADERS - headers
        if missing_headers.any?
          return error_result("Missing required headers: #{missing_headers.join(', ')}")
        end

        # Process each row
        pile.transaction do
          rows.each_with_index do |row, index|
            card_result = process_card_row(row, pile, user, index + 2) # +2 for header and 0-based index

            if card_result[:success]
              result[:imported_count] += 1

              # Track renamed cards
              if card_result[:was_renamed]
                result[:renamed_count] += 1
                result[:renamed_cards] << {
                  original: card_result[:original_head],
                  new: card_result[:new_head],
                }
              end
            else
              result[:skipped_count] += 1
              result[:errors] << "Row #{index + 2}: #{card_result[:error]}"

              next unless card_result[:error].start_with?("Row processing failed:")

              result[:error] = "Processing failed: #{card_result[:error].delete_prefix('Row processing failed: ')}"
              result[:imported_count] = 0
              result[:skipped_count] = 0
              result[:renamed_count] = 0
              result[:renamed_cards] = []
              raise ActiveRecord::Rollback
            end
          end
        end

        result[:success] = result[:imported_count] > 0
        result

      rescue StandardError => e
        Rails.logger.error("[CsvImportService] unexpected #{e.class} during import")
        error_result("Processing failed: #{e.message}")
      end
    end

    private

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

    def process_card_row(row, pile, user, row_number)
      begin
        # Extract and validate required fields
        head = text_of(row, 'head')
        front = text_of(row, 'front')

        return error_result("Head is required") if head.blank?
        return error_result("Front is required") if front.blank?

        # Get optional fields
        back = text_of(row, 'back')
        note = text_of(row, 'note')

        # Handle duplicate card heads by adding suffix
        original_head = head
        head = generate_unique_head(head, pile)

        # Create the card with automatic values
        # Note: Cards don't have a user attribute - they belong to pile, pile belongs to user
        # Position: set to 0 initially, the 'positioned' gem will update it on save
        card = pile.cards.build(
          head: head,
          note: note,
          published: true  # Always set to true for imported cards
        )

        # Set rich text content
        card.front = front
        card.back = back if back.present?

        if card.save
          # Track if the name was changed for reporting
          was_renamed = head != original_head
          { success: true, was_renamed: was_renamed, original_head: original_head, new_head: head }
        else
          error_result("Validation failed: #{card.errors.full_messages.join(', ')}")
        end

      rescue StandardError => e
        Rails.logger.error("[CsvImportService] unexpected #{e.class} while processing row #{row_number}")
        error_result("Row processing failed: #{e.message}")
      end
    end

    # Without the apostrophe that CsvExportService puts in front of formulas.
    def text_of(row, column)
      text = row[column]
      text = text.delete_prefix("'") if text&.match?(CsvExportService::FORMULA)
      text&.strip
    end

    def generate_unique_head(head, pile)
      return head unless pile.cards.where("unicode_lower(head) = ?", head.downcase).exists?

      suffix = 2
      loop do
        new_head = "#{head} (#{suffix})"
        unless pile.cards.where("unicode_lower(head) = ?", new_head.downcase).exists?
          return new_head
        end
        suffix += 1
      end
    end

    def error_result(message)
      {
        success: false,
        error: message,
      }
    end
  end
end

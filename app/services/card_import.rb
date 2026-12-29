# frozen_string_literal: true

# Steps shared by the card import services: saving one card, keeping the tally and building results.
module CardImport
  private

  def empty_result
    {
      success: false,
      imported_count: 0,
      skipped_count: 0,
      renamed_count: 0,
      renamed_cards: [],
      errors: [],
    }
  end

  def tally(result, card_result, label)
    if card_result[:success]
      result[:imported_count] += 1
      record_rename(result, card_result) if card_result[:was_renamed]
    else
      result[:skipped_count] += 1
      result[:errors] << "#{label}: #{card_result[:error]}"
    end
  end

  def record_rename(result, card_result)
    result[:renamed_count] += 1
    result[:renamed_cards] << { original: card_result[:original_head], new: card_result[:new_head] }
  end

  # For an import that is rolled back: nothing was imported after all.
  def discard_tally(result)
    result.merge!(imported_count: 0, skipped_count: 0, renamed_count: 0, renamed_cards: [])
  end

  def finish(result)
    result[:success] = result[:imported_count] > 0
    result
  end

  # The block returns the optional fields, so they are only read once head and front are known to be there.
  def save_card(pile, head, front)
    return error_result("Head is required") if head.blank?
    return error_result("Front is required") if front.blank?

    optional = yield
    new_head = generate_unique_head(head, pile)
    card = build_card(pile, new_head, front, optional)
    return error_result("Validation failed: #{card.errors.full_messages.join(', ')}") unless card.save

    { success: true, was_renamed: new_head != head, original_head: head, new_head: new_head }
  end

  # Cards belong to a pile, not to a user, and imported cards are always published.
  # The 'positioned' gem sets the position on save.
  def build_card(pile, head, front, optional)
    card = pile.cards.build(head: head, note: optional[:note], published: true)
    card.front = front
    card.back = optional[:back] if optional[:back].present?
    card
  end

  def generate_unique_head(head, pile)
    return head unless head_taken?(head, pile)

    suffix = 2
    suffix += 1 while head_taken?("#{head} (#{suffix})", pile)
    "#{head} (#{suffix})"
  end

  def head_taken?(head, pile)
    pile.cards.where("unicode_lower(head) = ?", head.downcase).exists?
  end

  def error_result(message)
    { success: false, error: message }
  end
end

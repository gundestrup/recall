# frozen_string_literal: true

module LearningHelper
  # "Learn", followed by the number of cards the signed-in user has waiting in the pile or category.
  def learn_button_text(resource)
    due = user_signed_in? ? study_queue_for(resource).due_count : 0
    return t("piles.show.learn") if due.zero?

    "#{t("piles.show.learn")} · #{t("piles.study.due_count", count: due)}"
  end

  def study_queue_for(resource)
    case resource
    when Category then CategoryQueue.new(current_user, resource)
    when Pile then StudyQueue.new(current_user, resource.cards.published)
    end
  end

  def review_button(due_count)
    link_to review_path, class: "button is-primary" do
      icon_label(:learn, t("reviews.show.button", count: due_count))
    end
  end

  def recall_color(recall)
    case recall
    when 0.85.. then "is-success"
    when 0.6.. then "is-warning"
    else "is-danger"
    end
  end
end

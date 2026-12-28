# frozen_string_literal: true

module TestDataFactory
  # Creates test data with proper validation compliance
  def self.create_test_pile(user: nil, category: nil, published: false)
    user ||= users(:two)
    category ||= categories(:one)

    category.update!(published: true) if published

    pile = category.piles.create!(
      name: "Test Pile",
      user: user,
      published: published
    )

    # Create cards with proper validation
    create_test_cards(pile, count: 1)
    pile
  end

  def self.create_test_cards(pile, count: 1)
    cards = []
    count.times do |i|
      card = pile.cards.create!(
        head: "Test Card #{i + 1}",
        front: "Test Question #{i + 1}",
        back: "Test Answer #{i + 1}",
        position: i + 1,
        published: true
      )

      # Add Action Text content
      card.front.update(body: "Test Front Content #{i + 1}")
      card.back.update(body: "Test Back Content #{i + 1}")

      cards << card
    end
    cards
  end

  def self.create_test_category(name: "Test Category", published: false, user: nil)
    category_type = category_types(:one)

    Category.create!(
      name: name,
      category_type: category_type,
      published: published
    )
  end

  def self.create_private_pile(user: nil)
    user ||= users(:two)
    category = create_test_category("Private Category", false, user)

    category.piles.create!(
      name: "Private Pile",
      user: user,
      published: false
    )
  end

  def self.setup_admin_user
    admin = users(:one)
    admin_role = Role.find_or_create_by!(name: "admin", description: "Administrator")
    admin.roles << admin_role unless admin.has_role?(:admin)
    admin
  end

  private

  def self.users
    @users ||= {}
  end

  def self.users(key = nil)
    return @users[key] if key && @users[key]
    @users
  end

  def self.categories
    @categories ||= {}
  end

  def self.categories(key = nil)
    return @categories[key] if key && @categories[key]
    @categories
  end

  def self.category_types
    @category_types ||= {}
  end

  def self.category_types(key = nil)
    return @category_types[key] if key && @category_types[key]
    @category_types
  end
end

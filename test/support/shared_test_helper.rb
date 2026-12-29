# frozen_string_literal: true

module SharedTestHelper
  # Common setup for controller tests
  def setup_authenticated_user
    @user = users(:two)
    @admin = users(:one)

    # Ensure proper admin role setup
    admin_role = Role.find_or_create_by!(name: "admin", description: "Administrator")
    @admin.roles << admin_role unless @admin.has_role?(:admin)

    # Set devise mapping for controller tests
    if defined?(@request) && @request
      @request.env["devise.mapping"] = Devise.mappings[:user]
    end

    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
  end

  def setup_test_data
    @category = categories(:one)
    @category.update!(published: true)
    @pile = @category.piles.create!(
      name: "Test Pile",
      user: @user,
      published: true
    )

    # Create cards with proper validation
    @card = @pile.cards.create!(
      head: "Test Card",
      front: "Test Question",
      back: "Test Answer",
      position: 1,
      published: true
    )

    # Add Action Text content
    @card.front.update(body: "Test Front Content")
    @card.back.update(body: "Test Back Content")
  end

  def setup_private_data
    @private_category = Category.create!(
      name: "Private Category",
      category_type: category_types(:one),
      published: false
    )
    @private_pile = @private_category.piles.create!(
      name: "Private Pile",
      user: @user,
      published: false
    )
    @private_card = @private_pile.cards.create!(
      head: "Private Card",
      front: "Private Front",
      back: "Private Back",
      position: 1,
      published: false
    )

    # Create another user's pile for authorization testing
    @other_user = @admin  # Use admin as other user
    @other_pile = @category.piles.create!(
      name: "Other Pile",
      user: @other_user,
      published: false
    )
    @other_card = @other_pile.cards.create!(
      head: "Other Card",
      front: "Other Front",
      back: "Other Back",
      position: 1,
      published: false
    )
  end

  def sign_in_user
    sign_in @user if defined?(sign_in) && @user
  end

  def sign_in_admin
    sign_in @admin if defined?(sign_in) && @admin
  end
end

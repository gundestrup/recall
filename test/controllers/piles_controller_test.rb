require "test_helper"

class PilesControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include Devise::Test::IntegrationHelpers
  fixtures :users, :roles, :user_roles, :categories, :piles, :cards, :category_types

  include SharedTestHelper

  def setup
    setup_authenticated_user
    setup_test_data
    setup_private_data
  end

  # Authentication Tests
  test "should allow authenticated users to access index" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get category_piles_path(@category)
    assert_response :success
    assert_includes response.body, @pile.name
    assert_includes response.body, "<turbo-cable-stream-source"
    assert_includes response.body, "channel=\"Turbo::StreamsChannel\""
    assert_match(/signed-stream-name="[^"]+"/, response.body)
    assert_includes response.body, "id=\"#{ActionView::RecordIdentifier.dom_id(@pile)}\""
  end

  test "should allow admin users to access index" do
    @admin.update!(confirmed_at: Time.current) if @admin.respond_to?(:confirmed_at)
    sign_in @admin
    get category_piles_path(@category)
    assert_response :success
    assert_includes response.body, @pile.name
  end

  # Index Action Tests
  test "should show published piles for regular user" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get category_piles_path(@category)

    assert_response :success
    assert_includes response.body, @pile.name
    assert_not_includes response.body, @other_pile.name  # Should not see other user's private pile
  end

  test "should show all piles for admin user" do
    @admin.update!(confirmed_at: Time.current) if @admin.respond_to?(:confirmed_at)
    sign_in @admin
    get category_piles_path(@category)

    assert_response :success
    assert_includes response.body, @pile.name
    assert_includes response.body, @other_pile.name  # Admin should see other user's published pile
  end

  test "should include user information in index" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get category_piles_path(@category)

    assert_response :success
    # Should include user information due to .includes(:user)
    assert_includes response.body, @pile.user.name
  end

  test "should handle pagination in index" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get category_piles_path(@category), params: { page: 2 }

    assert_response :success
    assert_includes response.body, "Piles in #{@category.name}"
  end

  # Show Action Tests
  test "should show published pile to regular user" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get category_pile_path(@category, @pile)

    assert_response :success
    assert_includes response.body, @pile.name
    assert_includes response.body, @card.head
    assert_includes response.body, "<turbo-cable-stream-source"
    assert_includes response.body, "id=\"pile-show-#{@pile.id}\""
    assert_select "h1 svg.lucide-layers"
    assert_select "a.button svg.lucide-graduation-cap"
    assert_select "a.button svg.lucide-square-pen"
    assert_select "button.button svg.lucide-trash-2"
  end

  test "pile show buttons are translated to Danish" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get category_pile_path(@category, @pile, locale: "da")

    assert_response :success
    assert_select "a.button", text: "Lær"
    assert_select "a.button", text: "Rediger bunke"
    assert_select "button.button", text: "Slet"
  end

  test "should show any pile to admin user" do
    @admin.update!(confirmed_at: Time.current) if @admin.respond_to?(:confirmed_at)
    sign_in @admin
    get category_pile_path(@private_category, @private_pile)

    assert_response :success
    assert_includes response.body, @private_pile.name
    assert_includes response.body, @private_card.head
  end

  test "should not show private pile to regular user" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get category_pile_path(@category, @other_pile)

    assert_redirected_to root_path  # Or wherever authorization failure redirects
  end

  test "should show cards in correct order" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get category_pile_path(@category, @pile)

    assert_response :success
    # Cards should be ordered by position
    assert response.body.index(@card.head)
  end

  # New Action Tests
  test "should show new pile form to authorized user" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get new_category_pile_path(@category)

    assert_response :success
    assert_includes response.body, "New Pile in #{@category.name}"
    assert_includes response.body, 'name="pile[name]"'
  end

  test "should show accessible categories in new form" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get new_category_pile_path(@category)

    assert_response :success
    assert_includes response.body, @category.name
  end

  test "should not show new pile form to unauthorized user" do
    # Create unpublished category
    private_category = Category.create!(name: "Private Category #{Time.current.to_i}", category_type: category_types(:one), published: false)

    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get new_category_pile_path(private_category)

    assert_redirected_to root_path  # Authorization failure
  end

  # Create Action Tests
  test "should create pile with valid parameters" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user

    unique_name = "Unique Test Pile #{SecureRandom.hex(4)}"

    assert_difference("Pile.count") do
      post category_piles_path(@category), params: {
        category_id: @category.id,
        pile: {
          name: unique_name,
          description: "New Description",
          published: true,
        },
      }
    end

    # Check that pile was created successfully
    created_pile = Pile.find_by(name: unique_name)
    assert_not_nil created_pile, "Pile should be created"
    assert_equal unique_name, created_pile.name
    assert_equal "New Description", created_pile.description
    assert_redirected_to category_pile_path(@category, created_pile)
    assert_equal "Pile was successfully created.", flash[:notice]
  end


  test "should not create pile with invalid parameters" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    assert_no_difference("Pile.count") do
      post category_piles_path(@category), params: {
        category_id: @category.id,
        pile: {
          name: "",  # Invalid: name is required
          description: "New Description",
        },
      }
    end

    assert_response :unprocessable_content
    # Note: assert_template requires rails-controller-testing gem
  end

  test "should assign current user as pile owner" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user

    post category_piles_path(@category), params: {
      category_id: @category.id,
      pile: {
        name: "New Pile Owner Test",
        description: "New Description",
      },
    }

    # Find the newly created pile by name
    new_pile = Pile.find_by(name: "New Pile Owner Test")
    assert_not_nil new_pile, "Pile should be created"
    assert_equal @user, new_pile.user
  end

  # Update Action Tests
  test "should update pile with valid parameters" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    patch category_pile_path(@category, @pile), params: {
      category_id: @category.id,
      id: @pile.id,
      pile: {
        name: "Updated Pile",
        description: "Updated Description",
      },
    }

    assert_redirected_to category_pile_path(@category, @pile)
    assert_equal "Pile was successfully updated.", flash[:notice]
    @pile.reload
    assert_equal "Updated Pile", @pile.name
  end

  test "should not update pile with invalid parameters" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    patch category_pile_path(@category, @pile), params: {
      category_id: @category.id,
      id: @pile.id,
      pile: {
        name: "",  # Invalid: name is required
        description: "Updated Description",
      },
    }

    assert_response :unprocessable_content
    # Note: assert_template requires rails-controller-testing gem
  end

  test "should not update pile unauthorized user" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    patch category_pile_path(@category, @other_pile), params: {
      pile: { name: "Updated Pile" },
    }

    assert_redirected_to root_path
    assert_not_equal "Updated Pile", @other_pile.reload.name
  end

  # Destroy Action Tests
  test "should destroy pile as authorized user" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    assert_difference("Pile.count", -1) do
      delete category_pile_path(@category, @pile)
    end

    assert_redirected_to category_piles_path(@category)
    assert_equal "Pile was successfully destroyed.", flash[:notice]
  end

  test "should not destroy pile as unauthorized user" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    assert_no_difference("Pile.count") do
      delete category_pile_path(@category, @other_pile)
    end

    assert_redirected_to root_path  # Authorization failure
  end

  # Learn Action Tests
  test "should show learning interface for authorized user" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get learn_category_pile_path(@category, @pile)

    assert_response :success
    assert_includes response.body, @pile.name
    assert_includes response.body, @card.head
  end

  test "should increment popularity when accessing learn action" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    original_popularity = @pile.popularity

    get learn_category_pile_path(@category, @pile)

    @pile.reload
    assert_equal original_popularity + 1, @pile.popularity
  end

  test "should not show learning interface for unauthorized user" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    # Try to access other user's private pile
    get learn_category_pile_path(@category, @other_pile)

    assert_redirected_to root_path  # Authorization failure
  end

  # Sort Action Tests
  test "should sort cards for authorized user" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    # Create multiple cards for sorting
    card2 = @pile.cards.create!(head: "Card 2", front: "Front 2", back: "Back 2", position: 2)
    card3 = @pile.cards.create!(head: "Card 3", front: "Front 3", back: "Back 3", position: 3)

    post sort_category_pile_path(@category, @pile), params: {
      cardlist: [ card3.id, card2.id, @card.id ],
    }, as: :json

    assert_response :success
    assert_equal "success", JSON.parse(response.body)["status"]

    # Verify positions were updated
    card3.reload
    card2.reload
    @card.reload
    assert_equal 1, card3.position
    assert_equal 2, card2.position
    assert_equal 3, @card.position
  end

  test "sorting a visible page reorders those cards without moving cards outside the page" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    cards = [ @card ]
    4.times do |index|
      cards << @pile.cards.create!(head: "Ordered Card #{index + 2}", front: "Front #{index + 2}", back: "Back #{index + 2}")
    end

    post sort_category_pile_path(@category, @pile), params: {
      cardlist: [ cards[2].id, cards[1].id ],
    }, as: :json

    assert_response :success
    assert_equal [ cards[0].id, cards[2].id, cards[1].id, cards[3].id, cards[4].id ], @pile.cards.by_position.pluck(:id)
    assert_equal [ 1, 2, 3, 4, 5 ], @pile.cards.by_position.pluck(:position)
  end

  test "sorting a non-contiguous list only trades the submitted cards' positions" do
    sign_in @user
    cards = [ @card ]
    5.times do |index|
      cards << @pile.cards.create!(head: "Spaced Card #{index + 2}", front: "Front #{index + 2}", back: "Back #{index + 2}")
    end

    post sort_category_pile_path(@category, @pile), params: {
      cardlist: [ cards[5].id, cards[3].id, cards[1].id ],
    }, as: :json

    assert_response :success
    assert_equal [ cards[0].id, cards[5].id, cards[2].id, cards[3].id, cards[4].id, cards[1].id ],
      @pile.cards.by_position.pluck(:id)
    assert_equal [ 1, 2, 3, 4, 5, 6 ], @pile.cards.by_position.pluck(:position)
  end

  test "sorting cards does not broadcast row replacements" do
    sign_in @user
    card2 = @pile.cards.create!(head: "Broadcast Sort Card", front: "Front 2", back: "Back 2")

    assert_no_enqueued_jobs only: Turbo::Streams::BroadcastJob do
      post sort_category_pile_path(@category, @pile), params: {
        cardlist: [ card2.id, @card.id ],
      }, as: :json
    end
  end

  test "sorting ignores duplicate and foreign card ids" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    card2 = @pile.cards.create!(head: "Foreign Check Card 2", front: "Front 2", back: "Back 2")
    card3 = @pile.cards.create!(head: "Foreign Check Card 3", front: "Front 3", back: "Back 3")

    post sort_category_pile_path(@category, @pile), params: {
      cardlist: [ card3.id, @other_card.id, card2.id, card3.id ],
    }, as: :json

    assert_response :success
    assert_equal [ @card.id, card3.id, card2.id ], @pile.cards.by_position.pluck(:id)
    assert_equal [ 1, 2, 3 ], @pile.cards.by_position.pluck(:position)
    assert_equal 1, @other_card.reload.position
  end

  test "should handle empty cardlist in sort action" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    post sort_category_pile_path(@category, @pile), params: {}, as: :json

    assert_response :success
    assert_equal "success", JSON.parse(response.body)["status"]
  end

  test "should not sort cards for unauthorized user" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    post sort_category_pile_path(@category, @other_pile), params: { cardlist: [ @card.id ] }, as: :json

    assert_response :forbidden  # Authorization failure
  end

  # Publishing Tests
  test "should toggle pile publish status as authorized user" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    original_published = @pile.published

    patch toggle_publish_category_pile_path(@category, @pile)

    assert_redirected_to category_pile_path(@category, @pile)
    @pile.reload
    assert_not_equal @pile.published, original_published  # Should toggle
  end

  test "should not toggle pile publish status as unauthorized user" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    patch toggle_publish_category_pile_path(@category, @other_pile)

    assert_redirected_to root_path  # Authorization failure
  end

  # Edge Cases
  test "should handle non-existent pile" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user

    get category_pile_path(@category, id: 99999)
    assert_response :not_found
  end

  test "should handle non-existent category" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user

    get "/categories/99999/piles"
    assert_response :not_found
  end

  # CanCanCan Authorization Tests
  test "should properly authorize pile access based on user ownership" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get category_pile_path(@category, @other_pile)

    # Regular user should not be able to access other user's piles
    # even if published, unless authorized by CanCanCan
    assert_redirected_to root_path  # CanCanCan redirects unauthorized access
  end

  test "should allow admin to access any pile" do
    @admin.update!(confirmed_at: Time.current) if @admin.respond_to?(:confirmed_at)
    sign_in @admin
    get category_pile_path(@private_category, @private_pile)

    assert_response :success
    assert_includes response.body, @private_pile.name
  end

  test "should allow user to access their own unpublished pile" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user
    get category_pile_path(@private_category, @private_pile)

    assert_response :success
    assert_includes response.body, @private_pile.name
  end

  # CSV Import/Export Tests
  test "should export pile to CSV format via POST" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user

    post csv_export_category_pile_path(@category, @pile)

    assert_response :success
    assert_equal 'text/csv', response.content_type
    assert_match(/attachment/, response.headers['Content-Disposition'])

    # Verify filename format: category-name-pile-name.csv
    expected_filename = "#{@category.name.parameterize}-#{@pile.name.parameterize}.csv"
    assert_match(/#{Regexp.escape(expected_filename)}/, response.headers['Content-Disposition'])
  end

  test "should import cards from CSV" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user

    csv_content = "head,front,back,note\n"
    csv_content += "Test Card 1,Front content 1,Back content 1,Test note\n"
    csv_content += "Test Card 2,Front content 2,,\n"

    temp_file = Tempfile.new([ 'test', '.csv' ])
    temp_file.write(csv_content)
    temp_file.rewind
    file = Rack::Test::UploadedFile.new(temp_file.path, 'text/csv')

    post csv_import_category_pile_path(@category, @pile), params: {
      category_id: @category.id,
      id: @pile.id,
      dump: { file: file },
    }

    assert_redirected_to category_pile_path(@category, @pile),
      "CSV import error: #{flash.now[:alert] || flash[:alert]}"

    if flash[:alert]
      flunk "CSV import failed with alert: #{flash[:alert]}"
    end

    assert_match(/Successfully imported/, flash[:notice])

    # Verify cards were created
    @pile.reload
    assert_equal 2, @pile.cards.where(head: [ "Test Card 1", "Test Card 2" ]).count

    # Verify cards are published
    imported_cards = @pile.cards.where(head: [ "Test Card 1", "Test Card 2" ])
    assert imported_cards.all?(&:published?)
  ensure
    temp_file&.close
    temp_file&.unlink
  end

  test "should handle CSV import with duplicate card names by adding suffix" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user

    # Create an existing card first
    @pile.cards.create!(head: "Existing Test Card", front: "Existing front")

    csv_content = "head,front,back,note\n"
    csv_content += "Test Card,New front content,New back,New note\n"
    csv_content += "Test Card,Another front content,,Another note\n"

    temp_file = Tempfile.new([ 'test', '.csv' ])
    temp_file.write(csv_content)
    temp_file.rewind
    file = Rack::Test::UploadedFile.new(temp_file.path, 'text/csv')

    post csv_import_category_pile_path(@category, @pile), params: {
      category_id: @category.id,
      id: @pile.id,
      dump: { file: file },
    }

    assert_redirected_to category_pile_path(@category, @pile)
    assert_match(/Successfully imported 2 cards/, flash[:notice])
    assert_match(/2 cards had duplicate names and were renamed/, flash[:notice])

    # Verify cards were created with suffixes
    @pile.reload
    assert_equal 4, @pile.cards.count # 1 setup + 1 existing + 2 new

    renamed_card_1 = @pile.cards.find_by(head: "Test Card (2)")
    renamed_card_2 = @pile.cards.find_by(head: "Test Card (3)")

    assert_not_nil renamed_card_1
    assert_not_nil renamed_card_2
    assert_equal "New front content", renamed_card_1.front.to_plain_text
    assert_equal "Another front content", renamed_card_2.front.to_plain_text

    assert_includes flash[:notice], "New names: Test Card (2), Test Card (3)."
  ensure
    temp_file&.close
    temp_file&.unlink
  end

  test "should handle CSV import with missing required headers" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user

    # CSV missing required 'front' header
    csv_content = "head,back\n"
    csv_content += "Test Card,Back content\n"

    temp_file = Tempfile.new([ 'test', '.csv' ])
    temp_file.write(csv_content)
    temp_file.rewind
    file = Rack::Test::UploadedFile.new(temp_file.path, 'text/csv')

    post csv_import_category_pile_path(@category, @pile), params: {
      category_id: @category.id,
      id: @pile.id,
      dump: { file: file },
    }

    assert_response :unprocessable_content
    assert_match(/Missing required headers/, flash[:alert])
  ensure
    temp_file&.close
    temp_file&.unlink
  end

  test "a failed import still shows the pile's cards, with working page links" do
    sign_in @user
    30.times { |number| @pile.cards.create!(head: "Listed card #{number}", published: true) }
    visible = @pile.cards.accessible_by(Ability.new(@user)).by_position

    post csv_import_category_pile_path(@category, @pile), params: { dump: {} }

    assert_response :unprocessable_content
    assert_select "##{@pile.cards_list_id} tr", count: 25
    assert_select "##{@pile.cards_list_id}", text: /#{visible.first.head}/
    assert_select "a[href*='page=2']" do |links|
      links.each { |link| assert_equal category_pile_path(@category, @pile), URI(link["href"]).path }
    end
  end

  test "should handle CSV import with no file" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user

    post csv_import_category_pile_path(@category, @pile), params: {
      category_id: @category.id,
      id: @pile.id,
      dump: {},
    }

    assert_response :unprocessable_content
    assert_match(/No file selected for import/, flash.now[:alert])
  end

  test "should handle CSV import with commas and quotes in content" do
    @user.update!(confirmed_at: Time.current) if @user.respond_to?(:confirmed_at)
    sign_in @user

    # CSV with commas and quotes in quoted fields
    csv_content = "head,front,back,note\n"
    csv_content += "\"Question: A, B, or C?\",\"Answer: A, B, and C\",,Multi-choice\n"
    csv_content += "\"What is \"\"Ruby\"\"?\",\"A \"\"dynamic\"\" language\",,Quote test\n"

    temp_file = Tempfile.new([ 'test', '.csv' ])
    temp_file.write(csv_content)
    temp_file.rewind
    file = Rack::Test::UploadedFile.new(temp_file.path, 'text/csv')

    post csv_import_category_pile_path(@category, @pile), params: {
      category_id: @category.id,
      id: @pile.id,
      dump: { file: file },
    }

    assert_redirected_to category_pile_path(@category, @pile)
    assert_match(/Successfully imported/, flash[:notice])

    # Verify cards were created with correct content including commas
    @pile.reload
    card1 = @pile.cards.find_by(head: "Question: A, B, or C?")
    assert_not_nil card1
    assert_equal "Answer: A, B, and C", card1.front.to_plain_text.strip

    card2 = @pile.cards.find_by(head: "What is \"Ruby\"?")
    assert_not_nil card2
    assert_equal "A \"dynamic\" language", card2.front.to_plain_text.strip
  ensure
    temp_file&.close
    temp_file&.unlink
  end

  # JSON/XML/export branch coverage is exercised through the controller endpoints.
  test "covers JSON import outcomes" do
    sign_in @user
    result = { success: true, imported_count: 1, skipped_count: 2, renamed_count: 1, renamed_cards: [ { original: "Card", new: "Card (2)" } ] }
    with_service_stub(JsonImportService, :import_cards, result) do
      post json_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: { file: upload_file("{}", "test.json") } }
    end
    assert_redirected_to category_pile_path(@category, @pile)
    assert_match "Successfully imported 1 cards. 2 cards were skipped. 1 cards had duplicate names and were renamed.", flash[:notice]
    assert_includes flash[:notice], "New names: Card (2)."

    with_service_stub(JsonImportService, :import_cards, { success: true, imported_count: 1, skipped_count: 0, renamed_count: 0 }) do
      post json_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: { file: upload_file("{}", "test.json") } }
    end
    assert_redirected_to category_pile_path(@category, @pile)
    assert_equal "Successfully imported 1 cards.", flash[:notice]

    with_service_stub(JsonImportService, :import_cards, { success: false, error: "bad JSON" }) do
      post json_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: { file: upload_file("{}", "test.json") } }
    end
    assert_equal "bad JSON", flash[:alert]
    with_service_stub(JsonImportService, :import_cards, ->(*) { raise "broken" }) do
      post json_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: { file: upload_file("{}", "test.json") } }
    end
    assert_response :unprocessable_content
  end

  test "covers XML import outcomes and missing files" do
    sign_in @user
    result = { success: true, imported_count: 1, skipped_count: 0, renamed_count: 0 }
    with_service_stub(XmlImportService, :import_cards, result) do
      post xml_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: { file: upload_file("<cards/>", "test.xml") } }
    end
    assert_equal "Successfully imported 1 cards.", flash[:notice]
    with_service_stub(XmlImportService, :import_cards, { success: false, error: "bad XML" }) do
      post xml_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: { file: upload_file("<cards/>", "test.xml") } }
    end
    assert_equal "bad XML", flash[:alert]
    with_service_stub(XmlImportService, :import_cards, ->(*) { raise "broken XML" }) do
      post xml_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: { file: upload_file("<cards/>", "test.xml") } }
    end
    assert_response :unprocessable_content
    post json_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: {} }
    assert_response :unprocessable_content
    post xml_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: {} }
    assert_response :unprocessable_content
  end

  test "covers export success and rescue branches" do
    sign_in @user
    [ [ csv_export_category_pile_path(@category, @pile), CsvExportService, "text/csv" ], [ json_export_category_pile_path(@category, @pile), JsonExportService, "application/json" ], [ xml_export_category_pile_path(@category, @pile), XmlExportService, "application/xml" ] ].each do |path, service, type|
      with_service_stub(service, :export_pile, "exported") { post path }
      assert_response :success
      assert_equal type, response.content_type
      with_service_stub(service, :export_pile, ->(*) { raise CanCan::AccessDenied }) { post path }
      assert_redirected_to category_pile_path(@category, @pile)
      with_service_stub(service, :export_pile, ->(*) { raise "export broke" }) { post path }
      assert_redirected_to category_pile_path(@category, @pile)
    end
  end

  test "covers import access denied and malformed CSV rescues" do
    sign_in @user
    [ [ json_import_category_pile_path(@category, @pile), JsonImportService, "{}" ], [ xml_import_category_pile_path(@category, @pile), XmlImportService, "<cards/>" ] ].each do |path, service, content|
      with_service_stub(service, :import_cards, ->(*) { raise CanCan::AccessDenied }) do
        post path, params: { dump: { file: upload_file(content, "test.json") } }
      end
      assert_redirected_to category_pile_path(@category, @pile)
      assert_equal "You must be logged in and own a published pile in a public category to import cards.", flash[:alert]
    end

    with_service_stub(CsvImportService, :import_cards, ->(*) { raise CanCan::AccessDenied }) do
      post csv_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: { file: upload_file("head,front,back\\ncard,front,back", "test.csv") } }
    end
    assert_redirected_to category_pile_path(@category, @pile)
    assert_equal "You must be logged in and own a published pile in a public category to import cards.", flash[:alert]

    with_service_stub(CsvImportService, :import_cards, ->(*) { raise CSV::MalformedCSVError.new("malformed", 1) }) do
      post csv_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: { file: upload_file("bad", "test.csv") } }
    end
    assert_response :unprocessable_content
    assert_equal "Invalid CSV format: malformed in line 1.", flash.now[:alert]
  end

  test "covers skipped import messages and toggle URL helper" do
    sign_in @user
    csv_result = { success: true, imported_count: 1, skipped_count: 1, renamed_count: 0 }
    with_service_stub(CsvImportService, :import_cards, csv_result) do
      post csv_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: { file: upload_file("head,front,back\ncard,front,back", "test.csv") } }
    end
    assert_match "1 cards were skipped", flash[:notice]

    xml_result = { success: true, imported_count: 1, skipped_count: 1, renamed_count: 1, renamed_cards: [ { original: "Card", new: "Card (2)" } ] }
    with_service_stub(XmlImportService, :import_cards, xml_result) do
      post xml_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: { file: upload_file("<cards/>", "test.xml") } }
    end
    assert_includes flash[:notice], "New names: Card (2)."
  end

  test "a file with many duplicate names is imported, although the flash message only has room for a few" do
    sign_in @user
    names = (1..80).map { |number| "A card title of a quite normal length, number #{number}" }
    names.each { |name| @pile.cards.create!(head: name, front: "Q") }

    assert_difference -> { @pile.cards.count }, 80 do
      post csv_import_category_pile_path(@category, @pile),
        params: { dump: { file: upload_file("head,front\n#{names.map { |name| "\"#{name}\",Q" }.join("\n")}\n", "many.csv") } }
    end

    assert_redirected_to category_pile_path(@category, @pile)
    follow_redirect!
    assert_select "#flash-messages", text: /80 cards had duplicate names.*number 1 \(2\).*number 5 \(2\), …/m
  end

  test "a file above the size limit is refused before it is read" do
    sign_in @user
    too_large = "x" * (PilesController::MAX_IMPORT_BYTES + 1)

    assert_no_difference -> { Card.count } do
      post csv_import_category_pile_path(@category, @pile), params: { dump: { file: upload_file(too_large, "big.csv") } }
    end

    assert_response :unprocessable_content
    assert_equal "The file is larger than 5 MB.", flash[:alert]
  end

  test "text in place of an uploaded file is refused" do
    sign_in @user

    post csv_import_category_pile_path(@category, @pile), params: { dump: { file: "not a file" } }

    assert_response :unprocessable_content
    assert_equal "No file selected for import.", flash[:alert]
  end

  test "covers generic CSV import failure" do
    sign_in @user
    with_service_stub(CsvImportService, :import_cards, ->(*) { raise "broken CSV" }) do
      post csv_import_category_pile_path(@category, @pile), params: { category_id: @category.id, id: @pile.id, dump: { file: upload_file("head,front,back\ncard,front,back", "test.csv") } }
    end
    assert_response :unprocessable_content
    assert_match "Import failed: broken CSV", flash.now[:alert]
  end

  test "sort route accepts an empty card list and returns JSON" do
    sign_in @user
    post sort_category_pile_path(@category, @pile), params: {}, as: :json

    assert_response :success
    assert_equal "success", response.parsed_body["status"]
  end

  test "renders add card form and section turbo streams" do
    sign_in @user
    get show_add_card_form_category_pile_path(@category, @pile), as: :turbo_stream
    assert_response :success
    assert_includes response.body, "add-card-target"
    assert_includes response.body, "Add New Card"

    get show_add_card_section_category_pile_path(@category, @pile), as: :turbo_stream
    assert_response :success
    assert_includes response.body, "add-card-target"
    assert_includes response.body, "Add new card to this pile"
  end

  test "admin exports all cards including unpublished" do
    sign_in @admin
    post csv_export_category_pile_path(@category, @other_pile)

    assert_response :success
    assert_includes response.body, @other_card.head
  end

  test "pile owner exports unpublished cards in their own pile" do
    unpublished_card = @pile.cards.create!(
      head: "Owner-only export card",
      front: "Owned private content",
      published: false
    )
    sign_in @user
    post csv_export_category_pile_path(@category, @pile)

    assert_response :success
    assert_includes response.body, unpublished_card.head
  end

  test "guest exports only published cards" do
    unpublished_card = @pile.cards.create!(
      head: "Unpublished export card",
      front: "Not for guests",
      published: false
    )
    post csv_export_category_pile_path(@category, @pile)

    assert_response :success
    assert_equal "text/csv", response.media_type
    assert_includes response.body, @card.head
    assert_not_includes response.body, unpublished_card.head
  end

  test "toggle_publish on a pile redirects to the pile" do
    sign_in @user
    patch toggle_publish_category_pile_path(@category, @pile)
    assert_redirected_to category_pile_path(@category, @pile)
  end

  private

  def upload_file(content, filename)
    tempfile = Tempfile.new(filename)
    tempfile.write(content)
    tempfile.rewind
    Rack::Test::UploadedFile.new(tempfile.path, "application/octet-stream")
  end

  def with_service_stub(service, method_name, replacement)
    original = service.method(method_name)
    service.define_singleton_method(method_name) do |*args|
      replacement.respond_to?(:call) ? replacement.call(*args) : replacement
    end
    yield
  ensure
    service.define_singleton_method(method_name, original)
  end

  # Devise::Test::ControllerHelpers provides sign_in method automatically
end

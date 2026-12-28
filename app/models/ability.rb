class Ability
  include CanCan::Ability

  def initialize(user)
    user ||= User.new

    if user.has_role?(:admin)
      admin_abilities
    elsif user.persisted?
      user_abilities(user)
    else
      guest_abilities
    end
  end

  private

  # -------------------------------------------------
  # Admin
  # -------------------------------------------------
  def admin_abilities
    can :manage, :all
    can :access, :admin

    # Health monitoring and background jobs access
    can :access, :health_monitoring
    can :manage, :background_jobs

    # Import/Export: admins can export and import all piles
    can :export, Pile
    can :import, Pile
  end

  # -------------------------------------------------
  # Logged in user (non-admin)
  # -------------------------------------------------
  def user_abilities(user)
    base_read_abilities

    public_category = { published: true, category_type: { published: true } }
    public_pile = { published: true, category: public_category }

    # Owners can read their own piles and cards regardless of publication state.
    # Management remains subject to the publication hierarchy below.
    can :manage, Pile, user_id: user.id, published: true, category: public_category
    can :read, Pile, user_id: user.id
    can :manage, Card, pile: { user_id: user.id, published: true, category: public_category }
    can :read, Card, pile: { user_id: user.id }

    # Learning own piles regardless of published state
    can :learn, Pile, user_id: user.id

    # Create piles in publicly visible categories
    can :create, Pile, category: public_category
    can :update, UserPreference, user_id: user.id

    # Export: users can export published piles + their own unpublished piles
    can :export, Pile, public_pile
    can :export, Pile, user_id: user.id

    # Import: users can only import to their own published piles in public categories
    can :import, Pile, user_id: user.id, published: true, category: public_category
  end

  # -------------------------------------------------
  # Guest
  # -------------------------------------------------
  def guest_abilities
    base_read_abilities

    # Export: guests can export published piles only
    can :export, Pile, published: true,
        category: { published: true, category_type: { published: true } }

    # Import: guests cannot import (must be logged in)
    cannot :import, Pile
  end

  # -------------------------------------------------
  # Shared read access (guest + user)
  # -------------------------------------------------
  def base_read_abilities
    # Category Types (admin only - not publicly accessible)
    # Categories
    public_category = { published: true, category_type: { published: true } }

    can :read, Category, public_category

    # Piles (must belong to a published category in a published category type)
    can :read, Pile,
        published: true,
        category: public_category

    # Cards (must belong to a published pile in a published category/type)
    can :read, Card,
        published: true,
        pile: {
          published: true,
          category: public_category,
        }

    # Learning published piles
    can :learn, Pile,
        published: true,
        category: public_category

    # Feeds - open to all users (guests, regular users, admins)
    # Feeds only show published content, so they're safe for public access
    can :read, :feeds
  end
end
